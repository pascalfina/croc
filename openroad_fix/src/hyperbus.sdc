# Copyright 2026 ETH Zurich and University of Bologna.
# Solderpad Hardware License, Version 0.51, see LICENSE for details.
# SPDX-License-Identifier: SHL-0.51

# HyperBus constraints, adapted from Basilisk (pulp-platform/cheshire-ihp130-o,
# target/ihp13/openroad/src/basilisk.sdc) to the two PHYs, the sg13cmos5l pads and the
# configurable_delay delay lines. Sourced from constraints.sdc once the clocks exist.

source src/hyperbus.tcl

puts "HyperBus..."

set HYP_MAX_SLEW  0.55
set HYP_TGT_DLY   [expr $TCK_SYS / 4]

# HyperRAM AC characteristics, Infineon S27KL0642/S27KS0642 data sheet Rev. *I, Table 29, worst of
# the 200 MHz and 166 MHz grades at 1.8 V and 3.0 V: DQ moves at most tDSS/tDSH around the RWDS
# edges on reads and needs tIS/tIH around the CK edges on writes. Basilisk instead maximizes both
# windows to a quarter period, which leaves only 1.1 ns of valid data per beat.
set HYP_DSS 0.45
set HYP_IS  0.6
set HYP_IH  0.6

# Model incoming RWDS as the system clock leaving via the CK pad, going through the HyperRAM
# and back to the RWDS pad (Basilisk estimate): clock pad input delay, quarter-period delay
# line, CK pad output delay, HyperRAM read CK -> RWDS flank delay, round-trip PCB wiring.
# Taken modulo half a period so both edges stay within the period; the input delays below are
# the same for both RWDS edges.
set HYP_ASM_RTT    [expr fmod(0.9 + $HYP_TGT_DLY + 3.2 + 5.75 + 1.04, $TCK_SYS / 2)]
set HYP_RWDSI_FORM [list $HYP_ASM_RTT [expr $HYP_ASM_RTT + $TCK_SYS / 2]]

# S*KL* HyperRAM data sheet + PCB traces (Basilisk)
set_load -min 4  [get_ports hyper_*]
set_load -max 16 [get_ports hyper_*]

# The HyperRAM drives DQ and RWDS with matched edges; the IO pad model of the other inputs makes
# the falling edge at the pad 2 ns slower than the rising one, more than the whole DDR window
set_input_transition $HYP_MAX_SLEW [get_ports {hyper_dq_io_* hyper_rwds_io_*}]

for {set p 0} {$p < [hyperNumPhys]} {incr p} {
    set pads [hyperPads $p]
    set trx  [hyperTrx $p]
    set rwds [get_ports hyper_rwds_io_${p}_]
    set dq   [get_ports [lmap i {0 1 2 3 4 5 6 7} {format hyper_dq_io_%d_ [expr 8 * $p + $i]}]]
    set io   [concat $dq $rwds]

    # RWDS input clock on the port, so it passes the pad like the data; unlike Basilisk
    # asynchronous to clk_sys (see clock groups), read data only reaches the system clock through
    # the CDC FIFO of the PHY
    create_clock -name clk_hyp_rwdsi$p -period $TCK_SYS -waveform $HYP_RWDSI_FORM $rwds

    # Delay lines at the configured tap: mux n of the tree is selected by delay bit 4 - depth(n)
    foreach dline [hyperDelayLines $p] {
        for {set n 0} {$n < 31} {incr n} {
            set depth 0
            while {(2 << $depth) <= $n + 1} { incr depth }
            set_case_analysis [expr {($HYP_DLINE_TAP >> (4 - $depth)) & 1}] \
                [hyperPins [format {%s/i_delay.gen_mux_tree\[%d\].i_mux/i_mux/S0} $dline $n]]
        }
    }

    # Functional RX clock, test mode would mux in the PHY clock
    set_case_analysis 0 [hyperPins $trx.i_rx_rwds_clk_mux/i_mux/S0]

    # DDR input: transitions happen within tDSS/tDSH around the edge-aligned RWDS edges
    set_input_delay -min -add_delay             -clock clk_hyp_rwdsi$p -network_latency_included -$HYP_DSS $dq
    set_input_delay -min -add_delay -clock_fall -clock clk_hyp_rwdsi$p -network_latency_included -$HYP_DSS $dq
    set_input_delay -max -add_delay             -clock clk_hyp_rwdsi$p -network_latency_included  $HYP_DSS $dq
    set_input_delay -max -add_delay -clock_fall -clock clk_hyp_rwdsi$p -network_latency_included  $HYP_DSS $dq

    # DDR output at the pad inputs, center-aligned to the CK pad. The output enable is not DDR
    # timed, it controls two data beats: on tIS before the first, off tIH after the falling-edge
    # beat of the previous cycle (Basilisk).
    set cout [hyperPins $pads.pad_ck_o/c2p]
    set dout {}
    set doen {}
    foreach pad [hyperIoPads $p] {
        lappend dout {*}[hyperPins $pad/c2p]
        lappend doen {*}[hyperPins $pad/c2p_en]
    }
    set_output_delay -min -add_delay             -clock clk_sys -reference_pin $cout -$HYP_IH $dout
    set_output_delay -min -add_delay -clock_fall -clock clk_sys -reference_pin $cout -$HYP_IH $dout
    set_output_delay -max -add_delay             -clock clk_sys -reference_pin $cout  $HYP_IS $dout
    set_output_delay -max -add_delay -clock_fall -clock clk_sys -reference_pin $cout  $HYP_IS $dout
    set_output_delay -min -add_delay -clock clk_sys -reference_pin $cout [expr -$TCK_SYS / 2 - $HYP_IH] $doen
    set_output_delay -max -add_delay -clock clk_sys -reference_pin $cout $HYP_IS $doen

    # CS is edge-aligned with the output clock at the pad, not DDR; the reset passthrough is
    # multicycled in hyperExceptions (Basilisk)
    set ck  [get_ports hyper_ck_o_${p}_]
    set cs  [get_ports hyper_cs_no_${p}_]
    set rst [get_ports hyper_reset_no_${p}_]
    set_output_delay -min -add_delay -clock clk_sys -reference_pin $ck $HYP_MAX_SLEW $cs
    set_output_delay -max -add_delay -clock clk_sys -reference_pin $ck [expr $TCK_SYS / 2 - $HYP_MAX_SLEW] $cs
    set_output_delay -min -add_delay -clock clk_sys -reference_pin $ck [expr $TCK_SYS * 2 * 0.10] $rst
    set_output_delay -max -add_delay -clock clk_sys -reference_pin $ck [expr $TCK_SYS * 2 * 0.35] $rst

    # No arcs from TX back to the RX clock or from the RX clock to its TX-timed IO (Basilisk)
    set_false_path -from $rwds -through [hyperPins $pads.pad_rwds_io/pad]
    set_false_path -from [get_clocks clk_hyp_rwdsi$p] -to $rwds

    # Like the GPIO, the bidirectional ports need an output delay to end paths there; otherwise
    # paths continue into the external driver model with the slew of our pad. The output timing
    # itself is checked at the pad inputs above.
    set_output_delay 0 -clock clk_sys $io
    set_false_path -to $io

    # DDR edge pairs, reset, pad loops and clock gate (src/hyperbus.tcl)
    hyperExceptions $p

    # The PHY clock selects the DDR output muxes and must not leak into the data as a clock
    # (Basilisk)
    foreach mux [hyperDdrMuxes $p] {
        set_sense -type clock -stop_propagation [hyperPins $mux/S0]
    }

    # With ideal clocks the DDR mux data paths and the output checks against the CK pad mislead
    # repair_timing before CTS; 03_cts.tcl removes these false paths again (Basilisk)
    foreach path [hyperPreCtsPaths $p] {
        set_false_path {*}$path
    }

    group_path -name Hyper90degClkGate$p \
        -to [hyperPins $trx.i_clock_diff_out/i_hyper_ck_gating/gen_clkgate.i_clkgate/E]
}
