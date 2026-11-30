# Copyright (c) 2024 ETH Zurich and University of Bologna.
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0
#
# This script was generated automatically by bender.
set ROOT "../../.."

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/tech_cells_generic/fpga/pad_functional_xilinx.sv \
    $ROOT/rtl/tech_cells_generic/fpga/tc_clk_xilinx.sv \
    $ROOT/rtl/tech_cells_generic/fpga/tc_sram_xilinx.sv \
    $ROOT/rtl/tech_cells_generic/tc_sram_impl.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/common_cells/binary_to_gray.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/common_cells/cb_filter_pkg.sv \
    $ROOT/rtl/common_cells/cc_onehot.sv \
    $ROOT/rtl/common_cells/cdc_reset_ctrlr_pkg.sv \
    $ROOT/rtl/common_cells/cf_math_pkg.sv \
    $ROOT/rtl/common_cells/clk_int_div.sv \
    $ROOT/rtl/common_cells/credit_counter.sv \
    $ROOT/rtl/common_cells/delta_counter.sv \
    $ROOT/rtl/common_cells/ecc_pkg.sv \
    $ROOT/rtl/common_cells/edge_propagator_tx.sv \
    $ROOT/rtl/common_cells/exp_backoff.sv \
    $ROOT/rtl/common_cells/fifo_v3.sv \
    $ROOT/rtl/common_cells/gray_to_binary.sv \
    $ROOT/rtl/common_cells/heaviside.sv \
    $ROOT/rtl/common_cells/isochronous_4phase_handshake.sv \
    $ROOT/rtl/common_cells/isochronous_spill_register.sv \
    $ROOT/rtl/common_cells/lfsr.sv \
    $ROOT/rtl/common_cells/lfsr_16bit.sv \
    $ROOT/rtl/common_cells/lfsr_8bit.sv \
    $ROOT/rtl/common_cells/lossy_valid_to_stream.sv \
    $ROOT/rtl/common_cells/mv_filter.sv \
    $ROOT/rtl/common_cells/onehot_to_bin.sv \
    $ROOT/rtl/common_cells/plru_tree.sv \
    $ROOT/rtl/common_cells/passthrough_stream_fifo.sv \
    $ROOT/rtl/common_cells/popcount.sv \
    $ROOT/rtl/common_cells/ring_buffer.sv \
    $ROOT/rtl/common_cells/rr_arb_tree.sv \
    $ROOT/rtl/common_cells/rstgen_bypass.sv \
    $ROOT/rtl/common_cells/serial_deglitch.sv \
    $ROOT/rtl/common_cells/shift_reg.sv \
    $ROOT/rtl/common_cells/shift_reg_gated.sv \
    $ROOT/rtl/common_cells/spill_register_flushable.sv \
    $ROOT/rtl/common_cells/stream_demux.sv \
    $ROOT/rtl/common_cells/stream_filter.sv \
    $ROOT/rtl/common_cells/stream_fork.sv \
    $ROOT/rtl/common_cells/stream_intf.sv \
    $ROOT/rtl/common_cells/stream_join_dynamic.sv \
    $ROOT/rtl/common_cells/stream_mux.sv \
    $ROOT/rtl/common_cells/stream_throttle.sv \
    $ROOT/rtl/common_cells/sub_per_hash.sv \
    $ROOT/rtl/common_cells/sync.sv \
    $ROOT/rtl/common_cells/sync_wedge.sv \
    $ROOT/rtl/common_cells/unread.sv \
    $ROOT/rtl/common_cells/read.sv \
    $ROOT/rtl/common_cells/addr_decode_dync.sv \
    $ROOT/rtl/common_cells/boxcar.sv \
    $ROOT/rtl/common_cells/cdc_2phase.sv \
    $ROOT/rtl/common_cells/cdc_4phase.sv \
    $ROOT/rtl/common_cells/clk_int_div_static.sv \
    $ROOT/rtl/common_cells/trip_counter.sv \
    $ROOT/rtl/common_cells/addr_decode.sv \
    $ROOT/rtl/common_cells/addr_decode_napot.sv \
    $ROOT/rtl/common_cells/multiaddr_decode.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/common_cells/cb_filter.sv \
    $ROOT/rtl/common_cells/cdc_fifo_2phase.sv \
    $ROOT/rtl/common_cells/clk_mux_glitch_free.sv \
    $ROOT/rtl/common_cells/counter.sv \
    $ROOT/rtl/common_cells/ecc_decode.sv \
    $ROOT/rtl/common_cells/ecc_encode.sv \
    $ROOT/rtl/common_cells/edge_detect.sv \
    $ROOT/rtl/common_cells/lzc.sv \
    $ROOT/rtl/common_cells/max_counter.sv \
    $ROOT/rtl/common_cells/rstgen.sv \
    $ROOT/rtl/common_cells/spill_register.sv \
    $ROOT/rtl/common_cells/stream_delay.sv \
    $ROOT/rtl/common_cells/stream_fifo.sv \
    $ROOT/rtl/common_cells/stream_fork_dynamic.sv \
    $ROOT/rtl/common_cells/stream_join.sv \
    $ROOT/rtl/common_cells/cdc_reset_ctrlr.sv \
    $ROOT/rtl/common_cells/cdc_fifo_gray.sv \
    $ROOT/rtl/common_cells/fall_through_register.sv \
    $ROOT/rtl/common_cells/id_queue.sv \
    $ROOT/rtl/common_cells/stream_to_mem.sv \
    $ROOT/rtl/common_cells/stream_arbiter_flushable.sv \
    $ROOT/rtl/common_cells/stream_fifo_optimal_wrap.sv \
    $ROOT/rtl/common_cells/stream_register.sv \
    $ROOT/rtl/common_cells/stream_xbar.sv \
    $ROOT/rtl/common_cells/cdc_fifo_gray_clearable.sv \
    $ROOT/rtl/common_cells/cdc_2phase_clearable.sv \
    $ROOT/rtl/common_cells/mem_to_banks_detailed.sv \
    $ROOT/rtl/common_cells/stream_arbiter.sv \
    $ROOT/rtl/common_cells/stream_omega_net.sv \
    $ROOT/rtl/common_cells/mem_to_banks.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/apb/apb_pkg.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_pkg.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_intf.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_atop_filter.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_burst_splitter.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_bus_compare.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_cdc_dst.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_cdc_src.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_cut.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_delayer.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_demux_simple.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_dw_downsizer.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_dw_upsizer.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_fifo.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_id_remap.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_id_prepend.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_isolate.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_join.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_demux.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_dw_converter.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_from_mem.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_join.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_lfsr.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_mailbox.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_mux.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_regs.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_to_apb.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_to_axi.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_modify_address.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_mux.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_rw_join.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_rw_split.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_serializer.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_slave_compare.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_throttle.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_to_detailed_mem.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_cdc.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_demux.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_err_slv.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_dw_converter.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_from_mem.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_id_serialize.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lfsr.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_multicut.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_to_axi_lite.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_to_mem.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_iw_converter.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_lite_xbar.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_xbar.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_to_mem_banked.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_to_mem_interleaved.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_to_mem_split.sv \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/src/axi_xp.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/obi/obi_pkg.sv \
    $ROOT/rtl/obi/obi_intf.sv \
    $ROOT/rtl/obi/obi_rready_converter.sv \
    $ROOT/rtl/obi/apb_to_obi.sv \
    $ROOT/rtl/obi/obi_to_apb.sv \
    $ROOT/rtl/obi/obi_atop_resolver.sv \
    $ROOT/rtl/obi/obi_cut.sv \
    $ROOT/rtl/obi/obi_demux.sv \
    $ROOT/rtl/obi/obi_err_sbr.sv \
    $ROOT/rtl/obi/obi_mux.sv \
    $ROOT/rtl/obi/obi_sram_shim.sv \
    $ROOT/rtl/obi/obi_xbar.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_intf.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/vendor/lowrisc_opentitan/src/prim_subreg_arb.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/vendor/lowrisc_opentitan/src/prim_subreg_ext.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/apb_to_reg.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/axi_to_reg.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/periph_to_reg.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_cdc.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_demux.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_err_slv.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_mux.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_to_apb.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_to_mem.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_uniform.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/reg_to_tlul.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/vendor/lowrisc_opentitan/src/prim_subreg_shadow.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/vendor/lowrisc_opentitan/src/prim_subreg.sv \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/src/axi_lite_to_reg.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/vendor/hyperbus/target/xilinx/hyperbus_clk_delay.sv \
    $ROOT/rtl/vendor/hyperbus/target/xilinx/hyperbus_rwds_delay.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/vendor/hyperbus/src/regs/hyperbus_cfg_regblock_pkg.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_pkg.sv \
    $ROOT/rtl/vendor/hyperbus/src/backend/hyperbus_tx_clk_delay.sv \
    $ROOT/rtl/vendor/hyperbus/src/backend/hyperbus_clock_diff_out.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_write_adapter.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_read_adapter.sv \
    $ROOT/rtl/vendor/hyperbus/src/backend/hyperbus_ddr_out.sv \
    $ROOT/rtl/vendor/hyperbus/src/backend/hyperbus_trx.sv \
    $ROOT/rtl/vendor/hyperbus/src/regs/hyperbus_cfg_regblock.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_cfg_regs.sv \
    $ROOT/rtl/vendor/hyperbus/src/backend/hyperbus_phy.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_axi_frontend.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_obi_frontend.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_atomic_handler.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_midend.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_cfg_frontend.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_async_bridge.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_iso_bridge.sv \
    $ROOT/rtl/vendor/hyperbus/src/backend/hyperbus_backend.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_synchronous.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_asynchronous.sv \
    $ROOT/rtl/vendor/hyperbus/src/hyperbus_isochronous.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_ram_1p_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_util_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_mubi_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_cipher_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_count_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_pkg.sv \
    $ROOT/ibex/rtl/ibex_pkg.sv \
    $ROOT/ibex/rtl/ibex_cheriot_pkg.sv \
    $ROOT/ibex/rtl/ibex_mem_ecc_pkg.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_and2.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_buf.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_clock_gating.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_clock_mux2.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_flop.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim_generic/rtl/prim_ram_1p.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_28_22_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_28_22_dec.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_39_32_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_39_32_dec.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_64_57_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_64_57_dec.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_22_16_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_22_16_dec.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_hamming_22_16_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_hamming_22_16_dec.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_hamming_39_32_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_secded_inv_hamming_39_32_dec.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_count.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_lfsr.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_onehot_enc.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_onehot_mux.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_fifo_sync_cnt.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_fifo_sync.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_subst_perm.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_prince.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_ram_1p_adv.sv \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl/prim_ram_1p_scr.sv \
    $ROOT/ibex/rtl/ibex_icache.sv \
    $ROOT/ibex/rtl/ibex_cheriot_ex.sv \
    $ROOT/ibex/rtl/ibex_alu.sv \
    $ROOT/ibex/rtl/ibex_branch_predict.sv \
    $ROOT/ibex/rtl/ibex_compressed_decoder.sv \
    $ROOT/ibex/rtl/ibex_controller.sv \
    $ROOT/ibex/rtl/ibex_cs_registers.sv \
    $ROOT/ibex/rtl/ibex_csr.sv \
    $ROOT/ibex/rtl/ibex_counter.sv \
    $ROOT/ibex/rtl/ibex_decoder.sv \
    $ROOT/ibex/rtl/ibex_ex_block.sv \
    $ROOT/ibex/rtl/ibex_fetch_fifo.sv \
    $ROOT/ibex/rtl/ibex_id_stage.sv \
    $ROOT/ibex/rtl/ibex_if_stage.sv \
    $ROOT/ibex/rtl/ibex_load_store_unit.sv \
    $ROOT/ibex/rtl/ibex_multdiv_fast.sv \
    $ROOT/ibex/rtl/ibex_multdiv_slow.sv \
    $ROOT/ibex/rtl/ibex_prefetch_buffer.sv \
    $ROOT/ibex/rtl/ibex_pmp.sv \
    $ROOT/ibex/rtl/ibex_wb_stage.sv \
    $ROOT/ibex/rtl/ibex_dummy_instr.sv \
    $ROOT/ibex/rtl/ibex_core.sv \
    $ROOT/ibex/rtl/ibex_register_file_ff.sv \
    $ROOT/ibex/rtl/ibex_register_file_fpga.sv \
    $ROOT/ibex/rtl/ibex_register_file_latch.sv \
    $ROOT/ibex/rtl/ibex_trvk.sv \
    $ROOT/ibex/rtl/ibex_lockstep.sv \
    $ROOT/ibex/rtl/ibex_top.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/idma/idma_pkg.sv \
    $ROOT/rtl/idma/idma_channel_coupler.sv \
    $ROOT/rtl/idma/idma_dataflow_element.sv \
    $ROOT/rtl/idma/idma_obi_read.sv \
    $ROOT/rtl/idma/idma_obi_write.sv \
    $ROOT/rtl/idma/idma_nd_midend.sv \
    $ROOT/rtl/idma/idma_transfer_id_gen.sv \
    $ROOT/rtl/idma/idma_legalizer_page_splitter.sv \
    $ROOT/rtl/idma/idma_transport_layer_rw_obi.sv \
    $ROOT/rtl/idma/idma_legalizer_rw_obi.sv \
    $ROOT/rtl/idma/idma_backend_rw_obi.sv \
    $ROOT/rtl/idma/croc_idma.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/obi_uart/obi_uart_pkg.sv \
    $ROOT/rtl/obi_uart/obi_uart_baudgen.sv \
    $ROOT/rtl/obi_uart/obi_uart_interrupts.sv \
    $ROOT/rtl/obi_uart/obi_uart_modem.sv \
    $ROOT/rtl/obi_uart/obi_uart_rx.sv \
    $ROOT/rtl/obi_uart/obi_uart_tx.sv \
    $ROOT/rtl/obi_uart/obi_uart_register.sv \
    $ROOT/rtl/obi_uart/obi_uart.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/riscv-dbg/dm_pkg.sv \
    $ROOT/rtl/riscv-dbg/debug_rom/debug_rom.sv \
    $ROOT/rtl/riscv-dbg/debug_rom/debug_rom_one_scratch.sv \
    $ROOT/rtl/riscv-dbg/dm_csrs.sv \
    $ROOT/rtl/riscv-dbg/dm_mem.sv \
    $ROOT/rtl/riscv-dbg/dmi_cdc.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/riscv-dbg/dmi_jtag_tap.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/riscv-dbg/dm_sba.sv \
    $ROOT/rtl/riscv-dbg/dm_top.sv \
    $ROOT/rtl/riscv-dbg/dmi_jtag.sv \
    $ROOT/rtl/riscv-dbg/dm_obi_top.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/croc_pkg.sv \
    $ROOT/rtl/cache/cache_pkg.sv \
    $ROOT/rtl/user_pkg.sv \
    $ROOT/rtl/soc_ctrl/soc_ctrl_regs_pkg.sv \
    $ROOT/rtl/gpio/gpio_reg_pkg.sv \
    $ROOT/rtl/clint/clint_reg_pkg.sv \
    $ROOT/rtl/obi_timer/obi_timer_reg_pkg.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/rtl/core_wrap.sv \
    $ROOT/rtl/bootrom/bootrom.sv \
    $ROOT/rtl/soc_ctrl/soc_ctrl_regs.sv \
    $ROOT/rtl/gpio/gpio_reg_top.sv \
    $ROOT/rtl/gpio/gpio.sv \
    $ROOT/rtl/clint/clint.sv \
    $ROOT/rtl/obi_timer/obi_timer.sv \
    $ROOT/rtl/cheriot/tag_memory.sv \
    $ROOT/rtl/cheriot/tag_sram_crtl.sv \
    $ROOT/rtl/cheriot/revc_bitmap_memory.sv \
    $ROOT/rtl/obi/obi_to_reg.sv \
    $ROOT/rtl/cache/data_cache.sv \
    $ROOT/rtl/cache/instruction_cache.sv \
    $ROOT/rtl/cache/cache_mem_arbiter.sv \
    $ROOT/rtl/cache/jtag_hyperram_adapter.sv \
    $ROOT/rtl/cache/hyperram_init.sv \
    $ROOT/rtl/croc_domain.sv \
    $ROOT/rtl/user_domain.sv \
    $ROOT/rtl/croc_soc.sv \
]

add_files -norecurse -fileset [current_fileset] [list \
    $ROOT/xilinx/hw/croc_xilinx.sv \
    $ROOT/xilinx/hw/fan_ctrl.sv \
]

set_property include_dirs [list \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/include \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/include \
    $ROOT/ibex/rtl \
    $ROOT/ibex/vendor/lowrisc_ip/dv/sv/dv_utils \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl \
    $ROOT/rtl/apb/include \
    $ROOT/rtl/cache \
    $ROOT/rtl/common_cells/include \
    $ROOT/rtl/idma/include \
    $ROOT/rtl/obi/include \
    $ROOT/rtl/vendor/hyperbus/include \
] [current_fileset]

set_property include_dirs [list \
    $ROOT/.bender/git/checkouts/axi-4ecab47b5e77b28c/include \
    $ROOT/.bender/git/checkouts/register_interface-8146d26ca39e5d02/include \
    $ROOT/ibex/rtl \
    $ROOT/ibex/vendor/lowrisc_ip/dv/sv/dv_utils \
    $ROOT/ibex/vendor/lowrisc_ip/ip/prim/rtl \
    $ROOT/rtl/apb/include \
    $ROOT/rtl/cache \
    $ROOT/rtl/common_cells/include \
    $ROOT/rtl/idma/include \
    $ROOT/rtl/obi/include \
    $ROOT/rtl/vendor/hyperbus/include \
] [current_fileset -simset]

set_property verilog_define [list \
    TARGET_FPGA \
    TARGET_GENESYS2 \
    TARGET_HYPERBUS_DLINE \
    TARGET_SYNTHESIS \
    TARGET_VIVADO \
    TARGET_XILINX \
    FPGA_EMUL \
    COMMON_CELLS_ASSERTS_OFF=1 \
] [current_fileset]

set_property verilog_define [list \
    TARGET_FPGA \
    TARGET_GENESYS2 \
    TARGET_HYPERBUS_DLINE \
    TARGET_SYNTHESIS \
    TARGET_VIVADO \
    TARGET_XILINX \
    FPGA_EMUL \
    COMMON_CELLS_ASSERTS_OFF=1 \
] [current_fileset -simset]

