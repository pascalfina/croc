# Copyright 2024 ETH Zurich and University of Bologna.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# OpenOCD script for Cheshire on Genesys2.

adapter speed 2000
adapter driver ftdi
ftdi vid_pid 0x0403 0x6010
ftdi layout_init 0x00e8 0x60eb
ftdi channel 0
set irlen 5

transport select jtag
reset_config none

set _CHIPNAME riscv
jtag newtap $_CHIPNAME cpu -irlen ${irlen} -expected-id 0x1c0c5db3

set _TARGETNAME $_CHIPNAME.cpu
target create $_TARGETNAME riscv -chain-position $_TARGETNAME -coreid 0

gdb_report_data_abort enable
gdb_report_register_access_error enable

riscv set_reset_timeout_sec 120
riscv set_command_timeout_sec 120

riscv set_mem_access sysbus
riscv set_enable_virt2phys off

init

proc hyperbus_init {} {
    mww 0x0300C010 0x1
    mww 0x0300C100 0x1
    for {set chip 1} {$chip < 8} {incr chip} {
        mww [expr {0x0300C408 + $chip * 0x40}] 0x0
    }
    mww 0x0300C400 0x80000000
    mww 0x0300C404 0x80800000
    mww 0x0300C408 0x00011800
    mww 0x0300C40C 0x00000007
    mww 0x0300C00C 0x2
    set status 0
    while {($status & 0x6) == 0} {
        set status [lindex [read_memory 0x03000028 32 1] 0]
    }
    echo "HyperRAM init status: $status"
}

proc croc_run {ihex} {
    load_image $ihex 0x0 ihex
    mww 0x02040000 0x1
}

hyperbus_init
echo "Ready for Remote Connections"
