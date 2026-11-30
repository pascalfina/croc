# Croc on Genesys 2

Croc runs at 20 MHz on a Digilent Genesys 2 (`xc7k325t`), with the PULP FMC
HyperRAM board (`FMC_HyperRam_4X512Mbits`, 4× S80KS5122) as main memory.

## Hardware setup

- Plug the HyperRAM board into the FMC connector. Set JP6 (VADJ) to **1.8 V**.
- Connect the **PROG** USB port, used for flashing and for JTAG through OpenOCD.
- Connect the **UART** USB port, used for the console.

## Step by step

### 1. Build the bitstream (badile25, outside the container)

```bash
cd /scratch/sem26h32/croc/xilinx
./run_xilinx.sh --all     # first time: file list, clkwiz, VIO, croc
./run_xilinx.sh --croc    # after RTL changes: croc only
```

The bitstream is written to `xilinx/out/croc.genesys2.bit` and the build takes
about 15 min. The script stops if timing is not met. To check a build, look at:

- `xilinx/croc.genesys2.log`
- `xilinx/build/genesys2.croc/croc.runs/impl_1/runme.log`
- the reports in `xilinx/build/genesys2.croc/reports.impl/`

### 2. Build the software (inside the container)

```bash
cd /fosic/designs/croc/sw
make cheriot-rtos
```

This produces `sw/bin/cheriot-rtos/<name>.ihex`, the program image for the FPGA.

### 3. Copy the files to the laptop

```bash
scp badile25.ee.ethz.ch:/scratch/sem26h32/croc/xilinx/out/croc.genesys2.bit ~/Documents/semester_project/xilinx_bitstreams/
scp badile25.ee.ethz.ch:/scratch/sem26h32/croc/sw/bin/cheriot-rtos/hello_world.ihex ~/Documents/semester_project/xilinx_bitstreams/
```

Then run `git pull` in the local repo so the OpenOCD script is up to date.

### 4. Flash the FPGA

Stop OpenOCD first if it is running.

```bash
openFPGALoader -b genesys2 ~/Documents/semester_project/xilinx_bitstreams/croc.genesys2.bit
```

The output must end with `done 1`. The bitstream lives in SRAM, so you must
flash again after every power cycle.

### 5. Open the console (terminal 1)

```bash
ls -l /dev/serial/by-id/          # the FT232R entry is the UART (ttyUSB0)
picocom -b 625000 /dev/ttyUSB0    # quit with Ctrl-A Ctrl-X
```

### 6. Start OpenOCD (terminal 2)

```bash
cd ~/Documents/semester_project/croc/xilinx/scripts
openocd -f ./openocd.genesys2.tcl
```

The output must contain these lines:

```text
Info : Examined RISC-V core; found 1 harts
HyperRAM init status: 0x2
Ready for Remote Connections
```

### 7. Load and start a program (terminal 3)

```bash
nc localhost 4444
```

Wait for the `>` prompt, then run:

```text
croc_run /home/pascal/Documents/semester_project/xilinx_bitstreams/hello_world.ihex
```

The program output appears in picocom.

## What the scripts do

- **`hyperbus_init`** runs automatically when OpenOCD starts. It applies the
  same HyperBus configuration as the testbench (`tb_croc_soc.sv`):
  - the CS0 window is `0x8000_0000`–`0x8080_0000`
  - CS1–CS7 are disabled
  - `dual_phy` is on
  - the latency is **7** (`0x0300C40C`), because the S80KS5122 needs 7 cycles
    and reads hang with the default of 6

  It then waits until the HyperRAM init has finished.
- **`croc_run <ihex>`** loads the image over the system bus and wakes the core
  by setting CLINT `msip` (`0x0204_0000`).
- OpenOCD never halts the core. All memory accesses go over the system bus
  (`riscv set_mem_access sysbus`).
- The bootrom waits in a `wfi` loop until `msip` is set. This means that
  connecting OpenOCD does not start the core.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| `Target not examined yet` | The core is not in the bootrom, for example because an old bitstream is loaded. Press **CPU RESET** or flash again, then restart OpenOCD. |
| `HyperRAM init status` is not `0x2` | Read `mdw 0x0300C010` (bit 0 = decode error, bit 1 = busy, bit 2 = dirty) and `mdw 0x03000028` (bit 0 = busy, bit 1 = done, bit 2 = err). |
| `mdw 0x80000000` hangs | The latency is wrong. It must be 7 for the S80KS5122. |
| No output in picocom | The wrong port is open (the PROG chip is ttyUSB1/2) or the baud rate is not 625000. |
| Vivado segfaults in `opt_design` | This is a Vivado 2022.1 bug in the BRAM power optimisation. `impl_sys.tcl` already sets `NoBramPowerOpt` to avoid it. |

## Open points

- `hyperram_init` writes in 1 KiB bursts. At 20 MHz this keeps CS low for about
  13 µs, which exceeds the maximum `tCSM` of about 4 µs.
