#!/usr/bin/env python3
"""Live dashboard for the CHERIoT stack-overflow attack demo.

Reads the demo's @@ lines from the FPGA UART, serves a dashboard on
http://localhost:8000 and forwards packets typed in the browser to the FPGA.

    python3 attack_dashboard.py                    # board on /dev/ttyUSB0, 625000 baud
    python3 attack_dashboard.py --port /dev/ttyUSB1
    python3 attack_dashboard.py --sim              # no board: emulated firmware
    python3 attack_dashboard.py --sim --no-cheri   # emulated: same attack without CHERI

Packets go to the board as hex text plus newline.

Lines understood (net.cc):
    @@RX <len>                      packet received, <len> bytes
    @@STEP <hex> <tag> <addr>       stack from s.buf[0] up to and including saved ra, tag of s.ptr, address of s.buf
    @@TRAP <code> <pcc> [<cap>]     CHERI exception caught by the error handler

Close picocom first: only one program can own the serial port.
"""

import argparse
import collections
import json
import queue
import random
import re
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ANSI = re.compile(r"\x1b\[[0-9;]*m")
TAG = re.compile(r"@@(\w+)\s*(.*)$")
# CHERIoT debug.cc prints a capability as: 0xADDR (v:1 0xBASE-0xTOP l:0xLEN o:0xTYPE p: PERMS)
CAP = re.compile(
    r"(0x[0-9a-f]+) \(v:(\d) (0x[0-9a-f]+)-(0x[0-9a-f]+) l:(0x[0-9a-f]+) o:(0x[0-9a-f]+) p: ([^)]*)\)",
    re.I,
)
MAX_LENGTH = 256  # net.cc MAX_LENGTH: hex characters including the terminating newline
INDEX_HTML = Path(__file__).with_name("index.html")


def parse_cap(match):
    addr, valid, base, top, length, otype, perms = match
    return {
        "addr": int(addr, 16),
        "valid": valid == "1",
        "base": int(base, 16),
        "top": int(top, 16),
        "length": int(length, 16),
        "otype": int(otype, 16),
        "perms": perms.strip(),
    }


def parse_line(raw):
    """Turn one UART line into dashboard events (always a log event, plus the @@ meaning)."""
    text = ANSI.sub("", raw).rstrip("\r\n")
    events = [{"type": "log", "text": text}]
    m = TAG.search(text)
    if not m:
        return events
    tag, arg = m.group(1).upper(), m.group(2).strip()
    if tag == "STEP":
        parts = arg.split()
        hexstr = parts[0] if parts else ""
        if hexstr and len(hexstr) % 2 == 0 and re.fullmatch(r"[0-9a-fA-F]+", hexstr):
            tag = int(parts[1], 0) if len(parts) > 1 else 1
            base = int(parts[2], 0) if len(parts) > 2 else None
            events.append({"type": "step", "hex": hexstr.lower(), "tag": tag, "base": base})
    elif tag == "RX":
        try:
            events.append({"type": "rx", "len": int(arg.split()[0], 0)})
        except (ValueError, IndexError):
            pass
    elif tag == "TRAP":
        caps = [parse_cap(c) for c in CAP.findall(arg)]
        events.append({
            "type": "trap",
            "text": text,  # the UART line as printed, shown verbatim on the page
            "code": arg.split()[0] if arg else "?",
            "pcc": caps[0] if caps else None,
            "cap": caps[1] if len(caps) > 1 else None,
        })
    return events


class Hub:
    """Fans events out to every open browser tab and keeps a history for late joiners."""

    def __init__(self):
        self.lock = threading.Lock()
        self.clients = set()
        self.history = collections.deque(maxlen=3000)
        self.status = {"type": "status", "connected": False, "source": "starting..."}
        # Packet currently being sent/processed by the board. net.cc does not read
        # the UART while it copies a packet, so a second packet would be lost.
        self.inflight = None

    def try_begin(self, packet_len, send_time):
        """Reserve the board for one packet; False while another one is still running."""
        with self.lock:
            now = time.time()
            if self.inflight and now < self.inflight["deadline"]:
                return False
            self.inflight = {"len": packet_len, "steps": 0, "deadline": now + send_time + 3.0}
            return True

    def _track(self, event):
        f = self.inflight
        if not f:
            return
        if event["type"] == "rx":
            f["len"] = event["len"]
        elif event["type"] == "step":
            f["steps"] += 1
        elif event["type"] != "trap":
            return
        if event["type"] == "trap" or f["steps"] >= f["len"]:
            self.inflight = None
        else:
            f["deadline"] = time.time() + 3.0

    def publish(self, event):
        event = {**event, "ts": time.time()}
        with self.lock:
            self.history.append(event)
            self._track(event)
            clients = list(self.clients)
        for q in clients:
            q.put(event)

    def line(self, raw):
        for event in parse_line(raw):
            self.publish(event)

    def set_status(self, connected, source):
        status = {"type": "status", "connected": connected, "source": source}
        with self.lock:
            changed = status != self.status
            self.status = status
            clients = list(self.clients)
        if changed:
            for q in clients:
                q.put(status)

    def subscribe(self):
        q = queue.Queue()
        with self.lock:
            self.clients.add(q)
            return q, [self.status, *self.history]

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
            # net.cc polls the UART with thread_millisecond_wait(10), which at the
            # 100 Hz RTOS tick can take up to ~20 ms. Faster bytes get dropped, and a
            # dropped newline merges this packet with the next one.
            for b in packet:
                ser.write(bytes([b]))
                ser.flush()
                time.sleep(self.char_delay)


class SimDevice:
    """Emulates net.cc without hardware (same output format, same timing)."""

    BUF_LEN, OBJ_LEN = 32, 40
    PTR = bytes.fromhex("287900802861027c")  # made-up s.ptr = out: 0x80007928, length 8
    RA = bytes.fromhex("22650080700c4f57")  # saved return capability seen on the board
    S_BASE = 0x80007900
    PCC = "0x8000659a (v:1 0x80004000-0x80006a00 l:0x2a00 o:0x0 p: G R-cgm- X- ---)"

    char_delay = 0.0

    def __init__(self, hub, cheri):
        self.hub, self.cheri = hub, cheri
        self.lock = threading.Lock()
        rng = random.Random(7)
        rnd = lambda n: bytes(rng.randrange(256) for _ in range(n))
        self.initial = rnd(self.BUF_LEN) + self.PTR + rnd(8) + rnd(16) + self.RA  # s, out, saved, ra
        self.hub.set_status(True, "simulation" + ("" if cheri else " (no CHERI)"))
        threading.Thread(target=self._emit, args=("main", "Starting Demo!!"), daemon=True).start()

    def _emit(self, ctx, msg):
        self.hub.line(f"\x1b[35m{ctx}\x1b[0m: {msg}")

    def send(self, packet):
        threading.Thread(target=self._handle, args=(packet,), daemon=True).start()

    def _handle(self, packet):
        with self.lock:
            self._emit("net", f"@@RX {len(packet)}")
            stack = bytearray(self.initial)
            tag = 1
            for i, b in enumerate(packet):
                if self.cheri and i >= self.OBJ_LEN:
                    addr, top = self.S_BASE + i, self.S_BASE + self.OBJ_LEN
                    cap = (f"0x{addr:08x} (v:1 0x{self.S_BASE:08x}-0x{top:08x} "
                           f"l:0x{self.OBJ_LEN:x} o:0x0 p: - RWcgml -- ---)")
                    self._emit("net", f"@@TRAP BoundsViolation {self.PCC} {cap}")
                    return
                if i < len(stack):
                    stack[i] = b
                if self.cheri and self.BUF_LEN <= i < self.OBJ_LEN:
                    tag = 0
                time.sleep(0.15)
                self._emit("net", f"@@STEP {stack.hex()} {tag} 0x{self.S_BASE:08x}")
            # second loop in net.cc: the packet is written again through s.ptr (-> out[8])
            out = self.S_BASE + self.OBJ_LEN
            if not tag:
                self._emit("net", f"@@TRAP TagViolation {self.PCC} {self._ptr(stack)}")
            elif self.cheri and len(packet) > 8:
                cap = f"0x{out + 8:08x} (v:1 0x{out:08x}-0x{out + 8:08x} l:0x8 o:0x0 p: - RWcgml -- ---)"
                self._emit("net", f"@@TRAP BoundsViolation {self.PCC} {cap}")
            elif not self.cheri:
                off = int.from_bytes(stack[self.BUF_LEN:self.BUF_LEN + 4], "little") - self.S_BASE
                for j, b in enumerate(packet):
                    if 0 <= off + j < len(stack):
                        stack[off + j] = b
                self._emit("net", f"@@STEP {stack.hex()} {tag} 0x{self.S_BASE:08x}")

    def _ptr(self, stack):
        """s.ptr as debug.cc prints it, decoded for exponent 0 only."""
        addr = int.from_bytes(stack[self.BUF_LEN:self.BUF_LEN + 4], "little")
        meta = int.from_bytes(stack[self.BUF_LEN + 4:self.OBJ_LEN], "little")
        b, t = meta & 0x1FF, meta >> 9 & 0x1FF
        base = (addr & ~0x1FF) | b
        top = (addr & ~0x1FF) + t + (0x200 if t < b else 0)
        return f"0x{addr:08x} (v:0 0x{base:08x}-0x{top:08x} l:0x{top - base:x} o:0x0 p: - RWcgml -- ---)"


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
                self._sse({"type": "hello"})
                for event in backlog:
                    self._sse(event)
                self._sse({"type": "live"})  # page animates only events after this
                while True:
                    try:
                        self._sse(q.get(timeout=5))
                    except queue.Empty:
                        self._sse({"type": "ping"})  # lets the page notice a dead stream
            except (BrokenPipeError, ConnectionResetError):
                pass
            finally:
                hub.unsubscribe(q)

        def _sse(self, event):
            self.wfile.write(b"data: " + json.dumps(event).encode() + b"\n\n")
            self.wfile.flush()

        def do_POST(self):
            if self.path != "/send":
                return self._reply(404, "text/plain", b"not found")
            try:
                body = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
                payload = bytes.fromhex(body["payload_hex"])
            except (ValueError, KeyError, TypeError):
                return self._error("invalid request")
            chars = 2 * len(payload) + 1
            if chars > MAX_LENGTH:
                return self._error(f"max {(MAX_LENGTH - 1) // 2} bytes, net.cc reads only {MAX_LENGTH} hex chars")
            if not hub.try_begin(len(payload), chars * device.char_delay):
                return self._error("board is still busy with the last packet")
            hub.publish({"type": "tx", "hex": payload.hex()})
            device.send(payload)
            self._reply(200, "application/json", b'{"ok":true}')

        def _error(self, msg):
            self._reply(400, "application/json", json.dumps({"ok": False, "error": msg}).encode())

    return Handler


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--port", default="/dev/ttyUSB0", help="UART des Boards (Standard: /dev/ttyUSB0)")
    p.add_argument("--baud", type=int, default=625000, help="Baudrate (platform-uart.hh: 625000)")
    p.add_argument("--char-delay", type=float, default=0.03,
                   help="Pause zwischen gesendeten Bytes in Sekunden (Standard 0.03)")
    p.add_argument("--http-port", type=int, default=8000)
    p.add_argument("--host", default="127.0.0.1", help="0.0.0.0 macht das Dashboard im LAN erreichbar")
    p.add_argument("--sim", action="store_true", help="ohne Board: Firmware emulieren")
    p.add_argument("--no-cheri", action="store_true", help="mit --sim: Angriff ohne CHERI zeigen")
    args = p.parse_args()

    hub = Hub()
    device = (SimDevice(hub, cheri=not args.no_cheri) if args.sim
              else SerialDevice(hub, args.port, args.baud, args.char_delay))
    server = ThreadingHTTPServer((args.host, args.http_port), make_handler(hub, device))
    server.daemon_threads = True
    print(f"Dashboard: http://localhost:{args.http_port}  (Ctrl+C to quit)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
