# Copyright 2026 ETH Zurich and University of Bologna.
# Solderpad Hardware License, Version 0.51, see LICENSE for details.
# SPDX-License-Identifier: SHL-0.51

# HyperBus instance names, DDR output paths and delay lines, shared by src/hyperbus.sdc and the
# flow scripts

set HYP_BACKEND i_croc_soc/i_croc/i_hyperbus_synchronous.i_backend

proc hyperNumPhys {} {
    return [llength [get_ports hyper_rwds_io_*]]
}

proc hyperPads {p} {
    return [format {gen_hyper_pads\[%d\]} $p]
}

proc hyperTrx {p} {
    global HYP_BACKEND
    return [format {%s.gen_dual_phy.gen_phy\[%d\].i_phy.i_trx} $HYP_BACKEND $p]
}

proc hyperTxDelay {p} {
    global HYP_BACKEND
    return [format {%s.gen_tx_clk_delay\[%d\].i_tx_clk_delay.i_delay_tx_clk_90} $HYP_BACKEND $p]
}

proc hyperDelayLines {p} {
    return [list [hyperTxDelay $p] [hyperTrx $p].i_delay_rx_rwds_90]
}

# Delay line tap used for STA, i.e. the tx_delay and rx_delay setting the timing holds for. Each tap
# adds about 0.33 ns (tt) including the clock buffers CTS inserts; 8 taps put CK about a quarter
# period behind the write data and the read capture in the middle of the data valid window.
set HYP_DLINE_TAP 8

# Delay cells of all delay lines; remove_buffers would drop them as plain buffers
proc hyperDelayCells {} {
    set cells {}
    for {set p 0} {$p < [hyperNumPhys]} {incr p} {
        foreach dline [hyperDelayLines $p] {
            for {set k 1} {$k < 32} {incr k} {
                set name [format {%s/i_delay.gen_delay_chain\[%d\].i_delay} $dline $k]
                set cell [get_cells -quiet $name]
                if {![llength $cell]} {
                    error "HyperBus constraints: cell $name not found"
                }
                lappend cells $cell
            }
        }
    }
    return $cells
}

# Fail loudly instead of silently dropping a constraint on a renamed instance
proc hyperPins {name} {
    set pins [get_pins -quiet $name]
    if {![llength $pins]} {
        error "HyperBus constraints: pin $name not found"
    }
    return $pins
}

# Bidirectional pads of PHY p: RWDS and the eight DQ
proc hyperIoPads {p} {
    set pads [hyperPads $p]
    set io [list $pads.pad_rwds_io]
    for {set i 0} {$i < 8} {incr i} {
        lappend io [format {%s.gen_dq\[%d\].pad_dq_io} $pads $i]
    }
    return $io
}

# DDR output muxes of PHY p, each one drives a pad
proc hyperDdrMuxes {p} {
    set trx [hyperTrx $p]
    set muxes [list $trx.i_ddr_tx_rwds.i_ddrmux/i_mux]
    for {set i 0} {$i < 8} {incr i} {
        lappend muxes [format {%s.gen_ddr_tx_data\[%d\].i_ddr_tx_data.i_ddrmux/i_mux} $trx $i]
    }
    return $muxes
}

# Exceptions that only hold before CTS: the PHY clock selecting the DDR output muxes, the output
# checks against the CK pad and the DQ input checks against the RWDS clock, which only get their
# delay lines with propagated clocks. The pad pins are no endpoints for -to.
proc hyperPreCtsPaths {p} {
    set paths {}
    foreach mux [hyperDdrMuxes $p] {
        lappend paths [list -from [get_ports clk_i] -through [hyperPins $mux/S0] -through [hyperPins $mux/Y]]
    }
    foreach pad [hyperIoPads $p] {
        lappend paths [list -through [hyperPins $pad/c2p]] [list -through [hyperPins $pad/c2p_en]]
    }
    foreach pad [lrange [hyperIoPads $p] 1 end] {
        lappend paths [list -through [hyperPins $pad/p2c]]
    }
    lappend paths [list -to [get_ports hyper_cs_no_${p}_]] [list -to [get_ports hyper_reset_no_${p}_]]
    lappend paths [list -to [hyperPins [hyperTrx $p].i_clock_diff_out/i_hyper_ck_gating/gen_clkgate.i_clkgate/E]]
    return $paths
}

# Exceptions on the pins of hyperPreCtsPaths. unset_path_exceptions removes every exception that
# touches a given pin, so scripts/03_cts.tcl applies these again after removing the false paths.
proc hyperExceptions {p} {
    set rwdsi [get_clocks clk_hyp_rwdsi$p]
    set sys   [get_clocks clk_sys]

    # The delayed RWDS edge captures the data its own edge started, the next transition at the
    # other edge is the hold limit. Without this STA checks setup against the next period and
    # hold against the same edge (Basilisk describes this in a comment).
    set dqin {}
    foreach pad [lrange [hyperIoPads $p] 1 end] {
        lappend dqin {*}[hyperPins $pad/p2c]
    }
    set_multicycle_path -setup 0 -rise_from $rwdsi -through $dqin -rise_to $rwdsi
    set_multicycle_path -setup 0 -fall_from $rwdsi -through $dqin -fall_to $rwdsi

    # Same for the outputs: the 90 degree CK captures the beat its own edge started, and the output
    # enable must switch between the beats of the previous cycle and those of its own
    set ddrout {}
    foreach mux [hyperDdrMuxes $p] {
        lappend ddrout {*}[hyperPins $mux/Y]
    }
    set_multicycle_path -setup 0 -rise_from $sys -through $ddrout -rise_to $sys
    set_multicycle_path -setup 0 -fall_from $sys -through $ddrout -fall_to $sys
    foreach pad [hyperIoPads $p] {
        set_multicycle_path -setup 0 -through [hyperPins $pad/c2p_en]
    }

    # The reset passthrough does not quite reach through the chip in one cycle (Basilisk); RESET#
    # only passes the chip reset through (hyperbus_trx) and is asynchronous at the HyperRAM
    set rst [get_ports hyper_reset_no_${p}_]
    set_multicycle_path -setup 2 -to $rst
    set_multicycle_path -hold  1 -to $rst
    set_false_path -from [get_ports {rst_ni testmode_i}] -to $rst

    # TX data must not loop back through a bidirectional pad into the RX side
    foreach pad [hyperIoPads $p] {
        set_false_path -through [hyperPins $pad/c2p]    -through [hyperPins $pad/p2c]
        set_false_path -through [hyperPins $pad/c2p_en] -through [hyperPins $pad/p2c]
    }

    # The CK clock gate enable must arrive before the 90 degree shifted clock (Basilisk)
    set gate [hyperPins [hyperTrx $p].i_clock_diff_out/i_hyper_ck_gating/gen_clkgate.i_clkgate/E]
    set_multicycle_path -setup 0 -to $gate
    set_multicycle_path -hold  0 -to $gate
}
