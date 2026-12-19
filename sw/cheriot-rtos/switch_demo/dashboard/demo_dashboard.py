#!/usr/bin/env python3
"""Live dashboard for the CHERIoT on/off demo (two apps, one function pointer).

SW0 on the Genesys 2 selects what runs:
    up    CHERIoT on:  switch_demo.ihex       (CHERIoT-RTOS, app1/app2 are compartments)
    down  CHERIoT off: switch_demo_rv32.ihex  (same app code, plain RV32)

Flipping SW0 resets the SoC (croc_xilinx.sv). This script notices the reset over
JTAG, restarts OpenOCD (its script runs hyperbus_init) and loads the image for
the new switch position. The CPU RESET button works the same way.

    python3 demo_dashboard.py \\
        --openocd-cfg ~/Documents/semester_project/croc/xilinx/scripts/openocd.genesys2.tcl \\
        --cheri ~/Documents/semester_project/xilinx_bitstreams/switch_demo.ihex \\
        --rv32  ~/Documents/semester_project/xilinx_bitstreams/switch_demo_rv32.ihex
    python3 demo_dashboard.py --sim        # no board: emulated firmware, switch in the browser

Close picocom and stop your own OpenOCD first: this script owns the UART and JTAG.

Every UART line is shown in the UART window. These ones also drive the picture
(main.cc, app1.cc, app2.cc):
    CHERIoT on|off
    main: app1_init()|app2_init()|app2_packet()|app1_run()
    app1: good() @ <addr>
    app1: bad()  @ <addr>
    app1: ptr    @ <&ptr> = <ptr>
    app1: ptr.<field> = <value>         CHERIoT only: tag, base, len, otype, perms
    app2: rec_buf @ <addr>, <len> bytes
    app2: rec_buf[<i>] = <byte>         i >= len is past the end
    app2: CHERI <cause>                 CHERIoT only: the overflow trapped
    app1: ptr() -> <ptr>                the value app1 is about to call
    app1: good()|bad()                  followed by the ASCII art
"""

import argparse
import collections
import json
import queue
import re
import socket
import subprocess
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ANSI = re.compile(r"\x1b\[[0-9;]*m")
NUM = re.compile(r"0x[0-9a-fA-F]+|\d+")
RULES = [(kind, re.compile(rx)) for kind, rx in (
    ("mode", r"CHERIoT (on|off)"),
    ("phase", r"main: (app\d_\w+)\(\)"),
    ("fn", r"app1: (good|bad)\(\) +@ (\S+)"),
    ("map", r"app1: ptr +@ (\S+) = (\S+)"),
    ("cap", r"app1: ptr\.(\w+) += (.*)"),
    ("buf", r"app2: rec_buf @ (\S+), (\d+) bytes"),
    ("w", r"app2: rec_buf\[(\d+)\] = (\S+)"),
    ("ptr", r"app1: ptr\(\) -> (\S+)"),
    ("out", r"app1: (good|bad)\(\)"),
    ("trap", r"app2: CHERI (\S+)"),
)]
MAX_PKT = 64  # app2.cc MAX_PKT
INDEX_HTML = Path(__file__).with_name("index.html")

GPIO_EN, GPIO_IN = 0x03005080, 0x03005100

CAT_ART = ["  /\\_/\\", " ( ^.^ )", "  > w <", " /|   |\\", "(_|   |_)"]
SKULL_ART = ["   _____", "  /     \\", " | () () |", "  \\  ^  /", "   |||||"]


def parse_line(raw):
    """One UART line as an event; lines matching RULES carry their parsed args as well."""
    text = ANSI.sub("", raw).rstrip("\r\n")
    for kind, rx in RULES:
        m = rx.fullmatch(text)
        if m:
            args = [a.strip() for a in m.groups()]
            args = [(int(a, 16) if a.startswith("0x") else int(a)) if NUM.fullmatch(a) else a for a in args]
            return {"type": kind, "args": args, "text": text}
    return {"type": "uart", "text": text}


class Hub:
    """Fans events out to every open browser tab and keeps the current run for late joiners."""

    def __init__(self, managed):
        self.lock = threading.Lock()
        self.clients = set()
        self.history = collections.deque(maxlen=3000)
        self.status = {"type": "status", "connected": False, "source": "starting..."}
        self.board_state = {"type": "board", "state": "loading" if managed else "running",
                            "mode": None, "sw": None, "msg": ""}
        self.phase = None
        self.pending = False  # a packet was sent and app2 has not finished it yet

    def _fanout(self, event):
        for q in list(self.clients):
            q.put(event)

    def publish(self, event):
        event = {**event, "ts": time.time()}
        with self.lock:
            self.history.append(event)
            if event["type"] == "phase":
                self.phase = event["args"][0] if event["args"] else None
                self.pending = False
            elif event["type"] == "mode":
                self.phase, self.pending = None, False
            self._fanout(event)

    def line(self, raw):
        self.publish(parse_line(raw))

    def set_status(self, connected, source):
        with self.lock:
            status = {"type": "status", "connected": connected, "source": source}
            if status != self.status:
                self.status = status
                self._fanout(status)

    def board(self, state, mode=None, sw=None, msg=""):
        with self.lock:
            self.board_state = {"type": "board", "state": state, "mode": mode, "sw": sw, "msg": msg}
            if state == "loading":
                self.history.clear()
                self.phase, self.pending = None, False
            self._fanout(self.board_state)

    def try_send(self):
        with self.lock:
            if self.board_state["state"] != "running":
                return "board is not running"
            if self.phase != "app2_packet" or self.pending:
                return "app2 is not waiting for a packet"
            self.pending = True
            return None

    def subscribe(self):
        q = queue.Queue()
        with self.lock:
            self.clients.add(q)
            return q, [self.status, self.board_state, *self.history]

    def unsubscribe(self, q):
        with self.lock:
            self.clients.discard(q)


class SerialDevice:
    """The real board: reads lines from the UART and writes packets to it."""

    def __init__(self, hub, port, baud, char_delay):
        self.hub, self.port, self.baud, self.char_delay = hub, port, baud, char_delay
        self.tx = queue.Queue()
        threading.Thread(target=self._run, daemon=True).start()

    def send(self, payload):
        self.tx.put(payload.hex().encode() + b"\n")

    def _run(self):
        import serial  # pyserial (apt: python3-serial); handles the non-standard 625000 baud

        while True:
            try:
                with serial.Serial(self.port, self.baud, timeout=0.05) as ser:
                    self.hub.set_status(True, f"{self.port} @ {self.baud} baud")
                    buf = b""
                    while True:
                        self._drain_tx(ser)
                        buf += ser.read(4096)
                        while b"\n" in buf:
                            raw, buf = buf.split(b"\n", 1)
                            self.hub.line(raw.decode("utf-8", errors="replace"))
            except (serial.SerialException, OSError) as e:
                self.hub.set_status(False, f"{self.port}: {e}")
                time.sleep(1)

    def _drain_tx(self, ser):
        while True:
            try:
                packet = self.tx.get_nowait()
            except queue.Empty:
                return
            # The RTOS build polls the UART with thread_millisecond_wait(10);
            # faster bytes overflow the RX FIFO.
            for b in packet:
                ser.write(bytes([b]))
                ser.flush()
                time.sleep(self.char_delay)


class Board:
    """Owns OpenOCD: loads the image that matches SW0 and reloads after every SoC reset."""

    def __init__(self, hub, openocd, cfg, images, tcl_port):
        self.hub, self.openocd, self.tcl_port = hub, openocd, tcl_port
        self.cfg = Path(cfg).expanduser().resolve()
        self.images = {k: Path(v).expanduser().resolve() for k, v in images.items()}
        self.proc = self.sock = None
        self.sw = None
        self.out = collections.deque(maxlen=20)
        threading.Thread(target=self._run, daemon=True).start()

    def close(self):
        self._stop()

    def _run(self):
        while True:
            try:
                self._boot()
                self._watch()
            except Exception as e:  # noqa: BLE001 - any failure: start over with a fresh OpenOCD
                self.hub.board("error", msg=str(e))
                time.sleep(2)

    def _boot(self):
        self.hub.board("loading", msg="starting OpenOCD")
        self._start()
        self._cmd(f"mww {GPIO_EN:#x} 1")
        self.sw = self._read(GPIO_IN) & 1
        mode = "cheri" if self.sw else "rv32"
        image = self.images[mode]
        self.hub.board("loading", mode, self.sw, f"loading {image.name}")
        reply = self._cmd(f"croc_run {{{image}}}", timeout=180)
        if re.search(r"error|fail", reply, re.I):
            raise RuntimeError(f"croc_run: {reply}")
        self.hub.board("running", mode, self.sw)

    def _watch(self):
        """Return once the SoC has been reset (GPIO enable cleared) or OpenOCD is gone."""
        warned = False
        while True:
            time.sleep(0.5)
            if (self._read(GPIO_EN) & 1) == 0:
                return
            if (self._read(GPIO_IN) & 1) != self.sw and not warned:
                # Only happens with a bitstream without the SW0 reset in croc_xilinx.sv.
                self.hub.board("error", None, self.sw, "SW0 changed but the SoC was not reset: press CPU RESET")
                warned = True

    def _read(self, addr):
        return int(self._cmd(f"read_memory {addr:#x} 32 1", timeout=3).split()[0], 0)

    def _start(self):
        self._stop()
        self.out.clear()
        self.proc = subprocess.Popen(
            [self.openocd, "-f", self.cfg.name], cwd=self.cfg.parent,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1)
        ready = threading.Event()
        threading.Thread(target=self._pump, args=(self.proc, ready), daemon=True).start()
        if not ready.wait(60) or self.proc.poll() is not None:
            raise RuntimeError("OpenOCD did not start: " + " | ".join(list(self.out)[-3:]))
        # OpenOCD opens the TCL port only after its config script ("Ready ...") has finished.
        for _ in range(50):
            try:
                self.sock = socket.create_connection(("127.0.0.1", self.tcl_port), timeout=5)
                return
            except ConnectionRefusedError:
                time.sleep(0.2)
        raise RuntimeError(f"OpenOCD TCL port {self.tcl_port} not reachable")

    def _pump(self, proc, ready):
        for line in proc.stdout:
            line = line.rstrip()
            self.out.append(line)
            if not re.fullmatch(r"(0x[0-9a-fA-F]+\s*)+", line):  # OpenOCD echoes our SW0 polls
                print("openocd:", line)
            if "Ready for Remote Connections" in line:
                ready.set()
        ready.set()  # exited: let _start report it

    def _stop(self):
        if self.sock:
            try:
                self.sock.close()
            except OSError:
                pass
            self.sock = None
        if self.proc and self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(3)
            except subprocess.TimeoutExpired:
                self.proc.kill()
                self.proc.wait()
        self.proc = None

    def _cmd(self, cmd, timeout=5):
        """One command over OpenOCD's TCL port (6666); returns the Tcl result."""
        self.sock.settimeout(timeout)
        self.sock.sendall(cmd.encode() + b"\x1a")
        buf = b""
        while not buf.endswith(b"\x1a"):
            chunk = self.sock.recv(4096)
            if not chunk:
                raise ConnectionError("OpenOCD closed the TCL port")
            buf += chunk
        return buf[:-1].decode(errors="replace").strip()


class SimDevice:
    """Emulates both firmware builds without hardware; the browser flips SW0."""

    ADDR = {
        "cheri": {"good": 0x80006A10, "bad": 0x80006A48, "ptr": 0x80007C10, "buf": 0x80007D20},
        "rv32": {"good": 0x80000254, "bad": 0x80000290, "ptr": 0x80000A20, "buf": 0x80000A00},
    }
    CAP = ["tag   = 1", "base  = 0x80006a00", "len   = 0x00000200", "otype = 0x0", "perms = GL LG LM LD MC EX "]
    char_delay = 0.0

    def __init__(self, hub):
        self.hub = hub
        self.sw = 1
        self.gen = 0
        self.packets = queue.Queue()
        self.hub.set_status(True, "simulation")
        self.toggle(initial=True)

    def toggle(self, initial=False):
        if not initial:
            self.sw ^= 1
        self.gen += 1
        mode = "cheri" if self.sw else "rv32"
        self.hub.board("loading", mode, self.sw, "simulation")
        threading.Thread(target=self._run, args=(self.gen, mode), daemon=True).start()

    def send(self, payload):
        self.packets.put(payload)

    def _run(self, gen, mode):
        alive = lambda: gen == self.gen
        emit = lambda s: alive() and self.hub.line(s)

        def sleep(t):
            time.sleep(t)
            return alive()

        if not sleep(1.0):
            return
        while not self.packets.empty():
            self.packets.get_nowait()
        self.hub.board("running", mode, self.sw)
        a, cheri = self.ADDR[mode], mode == "cheri"
        emit(f"CHERIoT {'on' if cheri else 'off'}")
        while alive():
            emit("main: app1_init()")
            emit(f"app1: good() @ 0x{a['good']:08x}")
            emit(f"app1: bad()  @ 0x{a['bad']:08x}")
            emit(f"app1: ptr    @ 0x{a['ptr']:08x} = 0x{a['good']:08x}")
            for s in self.CAP if cheri else ():
                emit("app1: ptr." + s)
            sleep(0.4)
            emit("main: app2_init()")
            emit(f"app2: rec_buf @ 0x{a['buf']:08x}, 32 bytes")
            sleep(0.4)
            emit("main: app2_packet()")
            pkt = None
            while alive() and pkt is None:
                try:
                    pkt = self.packets.get(timeout=0.2)
                except queue.Empty:
                    pass
            if not alive():
                return
            emit(f"app2: rx {len(pkt)} bytes")
            ptr = bytearray(a["good"].to_bytes(4, "little"))
            for i, b in enumerate(pkt):
                if cheri and i >= 32:
                    emit("app2: CHERI BoundsViolation")
                    emit(f"app2: cap.addr = 0x{a['buf'] + i:08x}")
                    emit(f"app2: cap.base = 0x{a['buf']:08x}")
                    emit("app2: cap.len  = 0x00000020")
                    break
                if 32 <= i < 36:
                    ptr[i - 32] = b
                emit(f"app2: rec_buf[{i}] = 0x{b:02x}")
                if not sleep(0.15):
                    return
            sleep(0.4)
            emit("main: app1_run()")
            target = int.from_bytes(ptr, "little")
            emit(f"app1: ptr() -> 0x{target:08x}")
            if target == a["good"]:
                emit("app1: good()")
                for s in CAT_ART:
                    emit(s)
            elif target == a["bad"]:
                emit("app1: bad()")
                for s in SKULL_ART:
                    emit(s)
            else:
                while sleep(0.5):  # jumped into garbage: the real board hangs until reset
                    pass
                return
            sleep(1.5)


def make_handler(hub, device):
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt, *args):  # keep the terminal quiet
            pass

        def _reply(self, code, ctype, body):
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path in ("/", "/index.html"):
                self._reply(200, "text/html; charset=utf-8", INDEX_HTML.read_bytes())
            elif self.path == "/events":
                self._events()
            else:
                self._reply(404, "text/plain", b"not found")

        def _events(self):
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Connection", "keep-alive")
            self.end_headers()
            q, backlog = hub.subscribe()
            try:
                self._sse({"type": "hello", "sim": isinstance(device, SimDevice)})
                for event in backlog:
                    self._sse(event)
                self._sse({"type": "live"})
                while True:
                    try:
                        self._sse(q.get(timeout=5))
                    except queue.Empty:
                        self._sse({"type": "ping"})
            except (BrokenPipeError, ConnectionResetError):
                pass
            finally:
                hub.unsubscribe(q)

        def _sse(self, event):
            self.wfile.write(b"data: " + json.dumps(event).encode() + b"\n\n")
            self.wfile.flush()

        def do_POST(self):
            length = int(self.headers.get("Content-Length", 0))
            body = self.rfile.read(length) if length else b""
            if self.path == "/switch" and isinstance(device, SimDevice):
                device.toggle()
                return self._reply(200, "application/json", b'{"ok":true}')
            if self.path != "/send":
                return self._reply(404, "text/plain", b"not found")
            try:
                payload = bytes.fromhex(json.loads(body)["payload_hex"])
            except (ValueError, KeyError, TypeError):
                return self._error("invalid request")
            if not 0 < len(payload) <= MAX_PKT:
                return self._error(f"1 to {MAX_PKT} bytes")
            err = hub.try_send()
            if err:
                return self._error(err)
            hub.publish({"type": "tx", "hex": payload.hex()})
            device.send(payload)
            self._reply(200, "application/json", b'{"ok":true}')

        def _error(self, msg):
            self._reply(400, "application/json", json.dumps({"ok": False, "error": msg}).encode())

    return Handler


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--port", default="/dev/ttyUSB0", help="UART of the board (default /dev/ttyUSB0)")
    p.add_argument("--baud", type=int, default=625000)
    p.add_argument("--char-delay", type=float, default=0.03, help="pause between sent bytes in seconds")
    p.add_argument("--openocd", default="openocd", help="OpenOCD binary")
    p.add_argument("--openocd-cfg", help="openocd.genesys2.tcl; with --cheri/--rv32 this script runs OpenOCD")
    p.add_argument("--tcl-port", type=int, default=6666)
    p.add_argument("--cheri", help="ihex for SW0 up (switch_demo.ihex)")
    p.add_argument("--rv32", help="ihex for SW0 down (switch_demo_rv32.ihex)")
    p.add_argument("--http-port", type=int, default=8000)
    p.add_argument("--host", default="127.0.0.1", help="0.0.0.0 makes the dashboard reachable in the LAN")
    p.add_argument("--sim", action="store_true", help="no board: emulate the firmware")
    args = p.parse_args()

    managed = not args.sim and bool(args.openocd_cfg)
    if managed and not (args.cheri and args.rv32):
        p.error("--openocd-cfg needs --cheri and --rv32")
    for f in (args.openocd_cfg, args.cheri, args.rv32) if managed else ():
        if not Path(f).expanduser().is_file():
            p.error(f"not found: {f}")

    hub = Hub(managed or args.sim)
    board = None
    if args.sim:
        device = SimDevice(hub)
    else:
        device = SerialDevice(hub, args.port, args.baud, args.char_delay)
        if managed:
            board = Board(hub, args.openocd, args.openocd_cfg,
                          {"cheri": args.cheri, "rv32": args.rv32}, args.tcl_port)
    server = ThreadingHTTPServer((args.host, args.http_port), make_handler(hub, device))
    server.daemon_threads = True
    print(f"Dashboard: http://localhost:{args.http_port}  (Ctrl+C to quit)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        if board:
            board.close()


if __name__ == "__main__":
    main()
