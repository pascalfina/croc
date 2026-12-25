// Copyright 2024 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Authors:
// - Philippe Sauter <phsauter@iis.ee.ethz.ch>

`include "register_interface/typedef.svh"
`include "cache_typedef.svh"
`include "hyperbus/typedef.svh"

module croc_domain import croc_pkg::*; #(
  parameter int unsigned GpioCount = 16,
  parameter int unsigned NumExternalIrqs = 4,
  parameter int unsigned NumPhys   = 2,
  // Logical HyperRAM bytes zeroed (with valid ECC and clear tags) after reset.
  // Simulations may use less to shorten start-up.
  parameter int unsigned HyperramInitBytes = 4 * 1024 * 1024,
  parameter int unsigned DCacheWays      = 2,
  parameter int unsigned DCacheSets      = 16,
  parameter int unsigned DCacheLineBytes = 64,
  parameter int unsigned ICacheWays      = 2,
  parameter int unsigned ICacheSets      = 64,
  parameter int unsigned ICacheLineBytes = 64
) (
  input  logic      clk_i,
  input  logic      rst_ni,
  input  logic      ref_clk_i,
  input  logic      testmode_i,

  input  logic      jtag_tck_i,
  input  logic      jtag_tdi_i,
  output logic      jtag_tdo_o,
  input  logic      jtag_tms_i,
  input  logic      jtag_trst_ni,

  input  logic      uart_rx_i,
  output logic      uart_tx_o,

  input  logic [GpioCount-1:0] gpio_i,        // Input from GPIO pins
  output logic [GpioCount-1:0] gpio_o,        // Output to GPIO pins
  output logic [GpioCount-1:0] gpio_out_en_o, // Output enable signal; 0 -> input, 1 -> output

  output logic [GpioCount-1:0] gpio_in_sync_o, // synchronized GPIO inputs

  /// User OBI interface
  /// User as subordinate (from core to user module)
  /// Address space 0x2000_0000 - 0x8000_0000
  output sbr_obi_req_t user_sbr_obi_req_o,
  input  sbr_obi_rsp_t user_sbr_obi_rsp_i,

  /// User as manager (from user module to SRAM/peripherals)
  input  mgr_obi_req_t user_mgr_obi_req_i,
  output mgr_obi_rsp_t user_mgr_obi_rsp_o,

  input  logic [NumExternalIrqs-1:0] interrupts_i,
  output logic core_busy_o, 

  output logic [NumPhys-1:0][hyperbus_pkg::HyperNumChips-1:0] hyper_cs_no,
  output logic [NumPhys-1:0]               hyper_ck_o,
  output logic [NumPhys-1:0]               hyper_ck_no,
  output logic [NumPhys-1:0]               hyper_rwds_o,
  input  logic [NumPhys-1:0]               hyper_rwds_i,
  output logic [NumPhys-1:0]               hyper_rwds_oe_o,
  input  logic [NumPhys-1:0][7:0]          hyper_dq_i,
  output logic [NumPhys-1:0][7:0]          hyper_dq_o,
  output logic [NumPhys-1:0]               hyper_dq_oe_o,
  output logic [NumPhys-1:0]               hyper_reset_no
);

  // -----------------
  // Control Signals
  // -----------------
  logic sram_impl; // soc_ctrl -> SRAM config signals
  logic debug_req;
  logic fetch_enable;
  logic cheriot_enable;

  // interrupts (irqs)
  logic clint_timer_irq;
  logic clint_software_irq;
  logic obi_timer_irq;
  logic uart_irq;
  logic gpio_irq;
  logic idma_irq;
  logic [15:0] interrupts;
  always_comb begin
    interrupts    = '0;
    interrupts[0] = obi_timer_irq;
    interrupts[1] = uart_irq;
    interrupts[2] = gpio_irq;
    interrupts[3] = idma_irq;
    interrupts[4+:NumExternalIrqs] = interrupts_i;
  end

  //cheriot 

  logic data_tag_out;

  // ----------------------------
  // Manager buses into crossbar
  // ----------------------------

  // Core instr bus
  mgr_obi_req_t core_instr_obi_req;
  mgr_obi_rsp_t core_instr_obi_rsp;
  assign core_instr_obi_req.a.aid = '0;
  assign core_instr_obi_req.a.we = '0;
  assign core_instr_obi_req.a.be = '1;
  assign core_instr_obi_req.a.wdata = '0;
  assign core_instr_obi_req.a.a_optional = '0;

  // Core data bus
  mgr_obi_req_t core_data_obi_req;
  mgr_obi_rsp_t core_data_obi_rsp;
  assign core_data_obi_req.a.aid = '0;
  assign core_data_obi_req.a.a_optional.cap_tag = data_tag_out;

  // dbg req bus
  mgr_obi_req_t dbg_req_obi_req;
  mgr_obi_rsp_t dbg_req_obi_rsp;
  assign dbg_req_obi_req.a.aid = '0;
  assign dbg_req_obi_req.a.a_optional = '0;

  mgr_obi_req_t idma_obi_read_req;
  mgr_obi_rsp_t idma_obi_read_rsp;
  mgr_obi_req_t idma_obi_write_req;
  mgr_obi_rsp_t idma_obi_write_rsp;

  // xbar manager buses
  mgr_obi_req_t [NumXbarManagers-1:0] xbar_mgr_obi_req;
  mgr_obi_rsp_t [NumXbarManagers-1:0] xbar_mgr_obi_rsp;

  // split out to individual manager buses
  assign xbar_mgr_obi_req[0] = user_mgr_obi_req_i;
  assign user_mgr_obi_rsp_o  = xbar_mgr_obi_rsp[0];

  assign xbar_mgr_obi_req[1] = dbg_req_obi_req;
  assign dbg_req_obi_rsp     = xbar_mgr_obi_rsp[1];

  assign xbar_mgr_obi_req[2] = core_data_obi_req;
  assign core_data_obi_rsp   = xbar_mgr_obi_rsp[2];

  obi_cut #(
    .ObiCfg       ( MgrObiCfg        ),
    .obi_a_chan_t ( mgr_obi_a_chan_t ),
    .obi_r_chan_t ( mgr_obi_r_chan_t ),
    .obi_req_t    ( mgr_obi_req_t    ),
    .obi_rsp_t    ( mgr_obi_rsp_t    ),
    .BypassReq    ( 1'b0             ),
    .BypassRsp    ( 1'b1             )
  ) i_core_instr_cut (
    .clk_i,
    .rst_ni,
    .sbr_port_req_i ( core_instr_obi_req  ),
    .sbr_port_rsp_o ( core_instr_obi_rsp  ),
    .mgr_port_req_o ( xbar_mgr_obi_req[3] ),
    .mgr_port_rsp_i ( xbar_mgr_obi_rsp[3] )
  );

  // ----------------------------------
  // Subordinate buses out of crossbar
  // ----------------------------------
  // Main xbar subordinate buses, must align with addr map indices!
  sbr_obi_req_t [NumXbarSubordinates-1:0] all_sbr_obi_req;
  sbr_obi_rsp_t [NumXbarSubordinates-1:0] all_sbr_obi_rsp;

  // user bus defined in module port

  // mem bank buses
  // sbr_obi_req_t [NumSramBanks-1:0] xbar_mem_bank_obi_req;
  // sbr_obi_rsp_t [NumSramBanks-1:0] xbar_mem_bank_obi_rsp;

  // periph bus
  sbr_obi_req_t xbar_periph_obi_req;
  sbr_obi_rsp_t xbar_periph_obi_rsp;

  // error (connected to bus error slave)
  sbr_obi_req_t xbar_error_obi_req;
  sbr_obi_rsp_t xbar_error_obi_rsp;

  assign xbar_error_obi_req          = all_sbr_obi_req[XbarError];
  assign all_sbr_obi_rsp[XbarError]  = mmio_rsp_with_ecc(xbar_error_obi_rsp);

  assign xbar_periph_obi_req         = all_sbr_obi_req[XbarPeriph];
  assign all_sbr_obi_rsp[XbarPeriph] = xbar_periph_obi_rsp;

  // for (genvar i = 0; i < NumSramBanks; i++) begin : gen_xbar_sbr_connect
  //   assign xbar_mem_bank_obi_req[i]     = all_sbr_obi_req[XbarBank0+i];
  //   assign all_sbr_obi_rsp[XbarBank0+i] = xbar_mem_bank_obi_rsp[i];
  // end

  assign user_sbr_obi_req_o          = all_sbr_obi_req[XbarUser];
  assign all_sbr_obi_rsp[XbarUser]   = user_sbr_obi_rsp_i;


  // -----------------
  // Peripheral buses
  // -----------------
  // array of subordinate buses from peripheral demultiplexer
  sbr_obi_req_t [NumPeriphs-1:0] all_periph_obi_req;
  sbr_obi_rsp_t [NumPeriphs-1:0] all_periph_obi_rsp;

  // Error bus
  sbr_obi_req_t error_obi_req;
  sbr_obi_rsp_t error_obi_rsp;

  // Debug mem bus
  sbr_obi_req_t dbg_mem_obi_req;
  sbr_obi_rsp_t dbg_mem_obi_rsp;

  // SoC control bus
  sbr_obi_req_t soc_ctrl_obi_req;
  sbr_obi_rsp_t soc_ctrl_obi_rsp;

  // UART periph bus
  sbr_obi_req_t uart_obi_req;
  sbr_obi_rsp_t uart_obi_rsp;

  // GPIO periph bus
  sbr_obi_req_t gpio_obi_req;
  sbr_obi_rsp_t gpio_obi_rsp;

  // Timer periph bus
  sbr_obi_req_t timer_obi_req;
  sbr_obi_rsp_t timer_obi_rsp;

  // iDMA periph bus
  sbr_obi_req_t idma_obi_cfg_req;
  sbr_obi_rsp_t idma_obi_cfg_rsp;

  // CLINT bus
  sbr_obi_req_t clint_obi_req;
  sbr_obi_rsp_t clint_obi_rsp;

  // Bootrom bus
  sbr_obi_req_t bootrom_obi_req;
  sbr_obi_rsp_t bootrom_obi_rsp;

  // Fanout to individual peripherals
  assign error_obi_req                     = all_periph_obi_req[PeriphError];
  assign all_periph_obi_rsp[PeriphError]   = mmio_rsp_with_ecc(error_obi_rsp);
  assign dbg_mem_obi_req                   = all_periph_obi_req[PeriphDebug];
  assign all_periph_obi_rsp[PeriphDebug]   = mmio_rsp_with_ecc(dbg_mem_obi_rsp);
  assign soc_ctrl_obi_req                  = all_periph_obi_req[PeriphSocCtrl];
  assign all_periph_obi_rsp[PeriphSocCtrl] = mmio_rsp_with_ecc(soc_ctrl_obi_rsp);
  assign uart_obi_req                      = all_periph_obi_req[PeriphUart];
  assign all_periph_obi_rsp[PeriphUart]    = mmio_rsp_with_ecc(uart_obi_rsp);
  assign gpio_obi_req                      = all_periph_obi_req[PeriphGpio];
  assign all_periph_obi_rsp[PeriphGpio]    = mmio_rsp_with_ecc(gpio_obi_rsp);
  assign timer_obi_req                     = all_periph_obi_req[PeriphTimer];
  assign all_periph_obi_rsp[PeriphTimer]   = mmio_rsp_with_ecc(timer_obi_rsp);
  assign idma_obi_cfg_req                  = all_periph_obi_req[PeriphiDMA];
  assign all_periph_obi_rsp[PeriphiDMA]    = mmio_rsp_with_ecc(idma_obi_cfg_rsp);
  assign clint_obi_req                     = all_periph_obi_req[PeriphClint];
  assign all_periph_obi_rsp[PeriphClint]   = mmio_rsp_with_ecc(clint_obi_rsp);
  assign bootrom_obi_req                   = all_periph_obi_req[PeriphBootrom];
  assign all_periph_obi_rsp[PeriphBootrom] = bootrom_obi_rsp;


  // -----------------
  // Core
  // -----------------


  core_wrap #(
  ) i_core_wrap (
    .clk_i,
    .rst_ni,
    .test_enable_i  ( testmode_i  ),

    .irqs_i         ( interrupts         ),
    .timer_irq_i    ( clint_timer_irq    ),
    .software_irq_i ( clint_software_irq ),

    .boot_addr_i    ( BootromAddr ),

    .instr_req_o    ( core_instr_obi_req.req     ),
    .instr_gnt_i    ( core_instr_obi_rsp.gnt     ),
    .instr_rvalid_i ( core_instr_obi_rsp.rvalid  ),
    .instr_addr_o   ( core_instr_obi_req.a.addr  ),
    .instr_rdata_i  ( core_instr_obi_rsp.r.rdata ),
    .instr_rdata_intg_i(core_instr_obi_rsp.r.r_optional.ecc),
    .instr_err_i    ( core_instr_obi_rsp.r.err   ),

    .data_req_o     ( core_data_obi_req.req      ),
    .data_gnt_i     ( core_data_obi_rsp.gnt      ),
    .data_rvalid_i  ( core_data_obi_rsp.rvalid   ),
    .data_we_o      ( core_data_obi_req.a.we     ),
    .data_is_cap_access_o(core_data_obi_req.a.a_optional.is_cap_access),
    .data_be_o      ( core_data_obi_req.a.be     ),
    .data_addr_o    ( core_data_obi_req.a.addr   ),
    .data_wdata_o   ( core_data_obi_req.a.wdata  ),
    .data_wdata_intg_o(core_data_obi_req.a.a_optional.ecc),
    .data_rdata_i   ( core_data_obi_rsp.r.rdata  ),
    .data_rdata_intg_i(core_data_obi_rsp.r.r_optional.ecc),
    .data_err_i     ( core_data_obi_rsp.r.err    ),

    .debug_req_i    ( debug_req    ),
    .fetch_enable_i  ( fetch_enable  ),
    .cheriot_enable_i( cheriot_enable ),
    .core_busy_o     ( core_busy_o   ),
    .data_tag_o       (data_tag_out),
    .data_tag_i       (core_data_obi_rsp.r.r_optional.cap_tag),
    // .data_tag_i       (1'b0)

    .trvk_revbm_req_o(trvk_req),
    .trvk_revbm_gnt_i(trvk_gnt),
    .trvk_revbm_rvalid_i(trvk_rvalid),
    .trvk_revbm_addr_o(trvk_addr),
    .trvk_revbm_rdata_i(trvk_rdata),
    .trvk_revbm_rdata_intg_i(trvk_rdata_intg),
    .trvk_revbm_err_i(trvk_err)

  );

  // -----------------
  // iDMA
  // -----------------
  if (iDMAEnable) begin : gen_dma

    logic [39:0] encoded_write_word;

    // iDMA
    croc_idma #(
      .ObiMrgCfg        ( MgrObiCfg           ),
      .ObiSbrCfg        ( SbrObiCfg           ),
      .TFLenWidth       ( MgrObiCfg.AddrWidth ),
      .obi_mrg_a_chan_t ( mgr_obi_a_chan_t    ),
      .obi_mrg_r_chan_t ( mgr_obi_r_chan_t    ),
      .obi_mrg_req_t    ( mgr_obi_req_t       ),
      .obi_mrg_rsp_t    ( mgr_obi_rsp_t       ),
      .obi_sbr_req_t    ( sbr_obi_req_t       ),
      .obi_sbr_rsp_t    ( sbr_obi_rsp_t       )
    ) i_croc_idma (
      .clk_i,
      .rst_ni,
      .obi_cfg_req_i    ( idma_obi_cfg_req    ),
      .obi_cfg_rsp_o    ( idma_obi_cfg_rsp    ),
      .obi_read_req_o   ( idma_obi_read_req   ),
      .obi_read_rsp_i   ( idma_obi_read_rsp   ),
      .obi_write_req_o  ( idma_obi_write_req  ),
      .obi_write_rsp_i  ( idma_obi_write_rsp  ),
      .irq_o            ( idma_irq            ),
      .busy_o           ()
    );

    // IDMA managers going into crossbar
    assign encoded_write_word = ibex_mem_ecc_pkg::mem_ecc_encode(
        idma_obi_write_req.a.wdata, 1'b0);

    always_comb begin
      xbar_mgr_obi_req[4] = idma_obi_write_req;
      xbar_mgr_obi_req[4].a.a_optional.is_cap_access = 1'b0;
      xbar_mgr_obi_req[4].a.a_optional.cap_tag = 1'b0;
      xbar_mgr_obi_req[4].a.a_optional.ecc = encoded_write_word[39:33];
    end
    assign idma_obi_write_rsp  = xbar_mgr_obi_rsp[4];

    assign xbar_mgr_obi_req[5] = idma_obi_read_req;
    assign idma_obi_read_rsp   = xbar_mgr_obi_rsp[5];

  end else begin : gen_no_dma

    // tie-off unused signals
    assign idma_irq = 1'b0;

    // error for config
    obi_err_sbr #(
      .ObiCfg      ( SbrObiCfg     ),
      .obi_req_t   ( sbr_obi_req_t ),
      .obi_rsp_t   ( sbr_obi_rsp_t ),
      .NumMaxTrans ( 1             ),
      .RspData     ( 32'hBADCAB1E  )
    ) i_obi_err_sbr_idma_cfg (
      .clk_i,
      .rst_ni,
      .testmode_i,
      .obi_req_i  ( idma_obi_cfg_req ),
      .obi_rsp_o  ( idma_obi_cfg_rsp )
    );
  end


  // -----------------
  // Debug Module
  // -----------------

  localparam dm::hartinfo_t HARTINFO = '{
    zero1: '0,
    nscratch: 2,
    zero0: '0,
    dataaccess: 1'b1,
    datasize: dm::DataCount,
    dataaddr: dm::DataAddr
  };
  dm::hartinfo_t [0:0] hartinfo;
  assign hartinfo[0] = HARTINFO;

  logic dmi_rst_n, dmi_req_valid, dmi_req_ready, dmi_resp_valid, dmi_resp_ready;
  dm::dmi_req_t dmi_req;
  dm::dmi_resp_t dmi_resp;

  dmi_jtag #(
    .IdcodeValue ( PulpJtagIdCode )
  ) i_dmi_jtag (
    .clk_i,
    .rst_ni,
    .testmode_i,

    .dmi_rst_no       ( dmi_rst_n      ),
    .dmi_req_o        ( dmi_req        ),
    .dmi_req_valid_o  ( dmi_req_valid  ),
    .dmi_req_ready_i  ( dmi_req_ready  ),

    .dmi_resp_i       ( dmi_resp       ),
    .dmi_resp_ready_o ( dmi_resp_ready ),
    .dmi_resp_valid_i ( dmi_resp_valid ),

    .tck_i            ( jtag_tck_i     ),
    .tms_i            ( jtag_tms_i     ),
    .trst_ni          ( jtag_trst_ni   ),
    .td_i             ( jtag_tdi_i     ),
    .td_o             ( jtag_tdo_o     ),
    .tdo_oe_o         ()
  );

  dm_obi_top #(
    .BusWidth   ( SbrObiCfg.DataWidth ),
    .IdWidth    ( SbrObiCfg.IdWidth   )
  ) i_dm_top (
    .clk_i,
    .rst_ni,
    .testmode_i,
    .ndmreset_o         (),
    .dmactive_o         (),
    .debug_req_o        ( debug_req  ),
    .unavailable_i      ( 1'b0       ),
    .hartinfo_i         ( hartinfo   ),

    .slave_req_i        ( dbg_mem_obi_req.req     ),
    .slave_we_i         ( dbg_mem_obi_req.a.we    ),
    .slave_addr_i       ( dbg_mem_obi_req.a.addr  ),
    .slave_be_i         ( dbg_mem_obi_req.a.be    ),
    .slave_wdata_i      ( dbg_mem_obi_req.a.wdata ),
    .slave_aid_i        ( dbg_mem_obi_req.a.aid   ),
    .slave_gnt_o        ( dbg_mem_obi_rsp.gnt     ),
    .slave_rvalid_o     ( dbg_mem_obi_rsp.rvalid  ),
    .slave_rdata_o      ( dbg_mem_obi_rsp.r.rdata ),
    .slave_rid_o        ( dbg_mem_obi_rsp.r.rid   ),

    .master_req_o       ( dbg_req_obi_req.req     ),
    .master_addr_o      ( dbg_req_obi_req.a.addr  ),
    .master_we_o        ( dbg_req_obi_req.a.we    ),
    .master_wdata_o     ( dbg_req_obi_req.a.wdata ),
    .master_be_o        ( dbg_req_obi_req.a.be    ),
    .master_gnt_i       ( dbg_req_obi_rsp.gnt     ),
    .master_rvalid_i    ( dbg_req_obi_rsp.rvalid  ),
    .master_rdata_i     ( dbg_req_obi_rsp.r.rdata ),
    .master_err_i       ( dbg_req_obi_rsp.r.err   ),
    .master_other_err_i ( 1'b0                    ),

    .dmi_rst_ni         ( dmi_rst_n      ),
    .dmi_req_valid_i    ( dmi_req_valid  ),
    .dmi_req_ready_o    ( dmi_req_ready  ),
    .dmi_req_i          ( dmi_req        ),

    .dmi_resp_valid_o   ( dmi_resp_valid ),
    .dmi_resp_ready_i   ( dmi_resp_ready ),
    .dmi_resp_o         ( dmi_resp       )
  );
  // unused
  assign dbg_mem_obi_rsp.r.r_optional = 1'b0;
  assign dbg_mem_obi_rsp.r.err        = 1'b0;

  // -----------------
  // Main Interconnect
  // -----------------

  obi_xbar #(
    .SbrPortObiCfg      ( MgrObiCfg            ),
    .MgrPortObiCfg      ( SbrObiCfg            ),
    .sbr_port_obi_req_t ( mgr_obi_req_t        ),
    .sbr_port_a_chan_t  ( mgr_obi_a_chan_t     ),
    .sbr_port_obi_rsp_t ( mgr_obi_rsp_t        ),
    .sbr_port_r_chan_t  ( mgr_obi_r_chan_t     ),
    .mgr_port_obi_req_t ( sbr_obi_req_t        ),
    .mgr_port_obi_rsp_t ( sbr_obi_rsp_t        ),
    .NumSbrPorts        ( NumXbarManagers      ),
    .NumMgrPorts        ( NumXbarSubordinates  ),
    .RemapEnable        ( 1'b1        ),
    .RemapInputPort     ( 3           ),
    .RemapFrom          ( XbarHyperbus ),
    .RemapTo            ( XbarICache   ),
    .Remap2Enable       ( 1'b1        ),
    .Remap2InputPort    ( 1           ),
    .Remap2From         ( XbarHyperbus ),
    .Remap2To           ( XbarJtagHyperram ),
    .NumMaxTrans        ( 2                    ),
    .NumAddrRules       ( $size(CrocAddrMap)   ),
    .addr_map_rule_t    ( addr_map_rule_t      ),
    .UseIdForRouting    ( 1'b0                 ),
    .Connectivity       ( XbarConnectivity     )
  ) i_main_xbar (
    .clk_i,
    .rst_ni,
    .testmode_i,

    // connections between managers and crossbar
    .sbr_ports_req_i  ( xbar_mgr_obi_req ),
    .sbr_ports_rsp_o  ( xbar_mgr_obi_rsp ),
    // connections between crossbar and subordinates
    .mgr_ports_req_o  ( all_sbr_obi_req ),
    .mgr_ports_rsp_i  ( all_sbr_obi_rsp ),

    .addr_map_i       ( CrocAddrMap ),
    .en_default_idx_i ( '1 ),
    .default_idx_i    ( '0 )
  );

  // cheriot revocation bit map 

  assign all_sbr_obi_rsp[XbarRevBitmap].r.err = 1'b0;
  assign all_sbr_obi_rsp[XbarRevBitmap].r.rid = '0;
  assign all_sbr_obi_rsp[XbarRevBitmap].r.r_optional.cap_tag = 1'b0;

  logic        trvk_req;
  logic        trvk_gnt;
  logic        trvk_rvalid;
  logic [31:0] trvk_addr;
  logic [31:0] trvk_rdata;
  logic [6:0]  trvk_rdata_intg;
  logic        trvk_err;


  revc_bitmap_memory #(
    .BitmapBase(32'h1002_0000),
    .BitmapNumbWords(256)
  ) i_revoc_map_mem (
    .clk_i(clk_i),
    .rst_ni(rst_ni),
    .data_req_i(all_sbr_obi_req[XbarRevBitmap].req),
    .data_we_i(all_sbr_obi_req[XbarRevBitmap].a.we),
    .data_addr_i(all_sbr_obi_req[XbarRevBitmap].a.addr),
    .data_wdata_i(all_sbr_obi_req[XbarRevBitmap].a.wdata),
    .data_be_i(all_sbr_obi_req[XbarRevBitmap].a.be),
    .data_rvalid_o(all_sbr_obi_rsp[XbarRevBitmap].rvalid),
    .data_rdata_o(all_sbr_obi_rsp[XbarRevBitmap].r.rdata),
    .data_rdata_intg_o(all_sbr_obi_rsp[XbarRevBitmap].r.r_optional.ecc),
    .data_gnt_o(all_sbr_obi_rsp[XbarRevBitmap].gnt),
    .trvk_revbm_req_i(trvk_req),
    .trvk_revbm_addr_i(trvk_addr),
    .trvk_revbm_gnt_o(trvk_gnt),
    .trvk_revbm_rvalid_o(trvk_rvalid),
    .trvk_revbm_rdata_o(trvk_rdata),
    .trvk_revbm_rdata_intg_o(trvk_rdata_intg),
    .trvk_revbm_err_o(trvk_err)

  );

  // obi adapter for hyperbus controller

  `REG_BUS_TYPEDEF_ALL(
  hyperbus_reg,
  logic [31:0],
  logic [31:0],
  logic [3:0]
)

  sbr_obi_req_t hyperbus_reg_obi_req;
  sbr_obi_rsp_t hyperbus_reg_obi_rsp;

  hyperbus_reg_req_t hyperbus_reg_req;
  hyperbus_reg_rsp_t hyperbus_reg_rsp;

  
assign hyperbus_reg_obi_req = all_periph_obi_req[PeriphHyperbusCrtl];
assign all_periph_obi_rsp[PeriphHyperbusCrtl]  = mmio_rsp_with_ecc(hyperbus_reg_obi_rsp);

obi_to_reg #(
    .obi_req_t(sbr_obi_req_t),
    .obi_rsp_t(sbr_obi_rsp_t),
    .reg_req_t(hyperbus_reg_req_t),
    .reg_rsp_t(hyperbus_reg_rsp_t),
    .ObiAddrWidth(SbrObiCfg.AddrWidth),
    .ObiDataWidth(SbrObiCfg.DataWidth),
    .ObiIdWidth(SbrObiCfg.IdWidth),
    .RegBaseAddr(32'h0300_C000)
) i_obi_to_reg (
    .clk_i(clk_i),
    .rst_ni(rst_ni),
    .obi_req_i(hyperbus_reg_obi_req),
    .obi_rsp_o(hyperbus_reg_obi_rsp),

    .reg_req_o(hyperbus_reg_req),
    .reg_rsp_i(hyperbus_reg_rsp)
);

// data cache

  // Line transfers of up to 1024 logical bytes.
  `CACHE_TYPEDEF_MEM_ALL(
    mem,
    SbrObiCfg.AddrWidth,
    $clog2(1024 / cache_pkg::CacheRecordDataBytes + 1)
  )

  sbr_obi_req_t data_cache_obi_req;
  sbr_obi_rsp_t data_cache_obi_rsp;

  mem_req_t data_cache_arbiter_req;
  mem_rsp_t data_cache_arbiter_rsp;

  assign data_cache_obi_req = all_sbr_obi_req[XbarHyperbus];
  assign all_sbr_obi_rsp[XbarHyperbus] = data_cache_obi_rsp;

  assign arbiter_cache_req[0] = data_cache_arbiter_req;
  assign data_cache_arbiter_rsp = arbiter_cache_rsp[0];


  data_cache #(
    .AddrWidth(32),
    .CpuDataWidth (32),
    .CacheDataBytes(DCacheWays * DCacheSets * DCacheLineBytes),
    .LineDataBytes (DCacheLineBytes),
    .NumWays(DCacheWays),
    .WritebackFifoDepth(2),  
    .obi_req_t(sbr_obi_req_t),
    .obi_rsp_t(sbr_obi_rsp_t),
    .mem_req_t(mem_req_t),
    .mem_rsp_t(mem_rsp_t)  
  ) i_data_cache ( 

    .clk_i(clk_i),
    .rst_ni(rst_ni),

    // obi signals data cache <-> crossbar <-> ibex
    .obi_req_i(data_cache_obi_req),
    .obi_rsp_o(data_cache_obi_rsp),

    // Complete-line transfers to the shared memory arbiter.
    .mem_req_o(data_cache_arbiter_req),
    .mem_rsp_i(data_cache_arbiter_rsp)
  );

  // instruction cache
  //Todo replace hardcoded params with generic params for later param sweep

  sbr_obi_req_t instruction_cache_obi_req;
  sbr_obi_rsp_t instruction_cache_obi_rsp;

  mem_req_t instruction_cache_arbiter_req;
  mem_rsp_t instruction_cache_arbiter_rsp;

  assign instruction_cache_obi_req = all_sbr_obi_req[XbarICache];
  assign all_sbr_obi_rsp[XbarICache] = instruction_cache_obi_rsp;


  assign arbiter_cache_req[1] = instruction_cache_arbiter_req;
  assign instruction_cache_arbiter_rsp = arbiter_cache_rsp[1];


  instruction_cache #(
      .AddrWidth(32),
      .CpuDataWidth (32),
      .CacheDataBytes(ICacheWays * ICacheSets * ICacheLineBytes),
      .LineDataBytes (ICacheLineBytes),
      .NumWays(ICacheWays),
      .obi_req_t(sbr_obi_req_t),
      .obi_rsp_t(sbr_obi_rsp_t),
      .mem_req_t(mem_req_t),
      .mem_rsp_t(mem_rsp_t)  
    ) i_instruction_cache ( 

      .clk_i(clk_i),
      .rst_ni(rst_ni),

      // obi signals data cache <-> crossbar <-> ibex
      .obi_req_i(instruction_cache_obi_req),
      .obi_rsp_o(instruction_cache_obi_rsp),

      // Complete-line transfers to the shared memory arbiter.
      .mem_req_o(instruction_cache_arbiter_req),
      .mem_rsp_i(instruction_cache_arbiter_rsp)
  );

  // jtag adapter
  //Todo replace hardcoded params with generic params for later param sweep

  sbr_obi_req_t jtag_hyperram_obi_req;
  sbr_obi_rsp_t jtag_hyperram_obi_rsp;
  mem_req_t jtag_hyperram_arbiter_req;
  mem_rsp_t jtag_hyperram_arbiter_rsp;

  assign jtag_hyperram_obi_req = all_sbr_obi_req[XbarJtagHyperram];
  assign all_sbr_obi_rsp[XbarJtagHyperram] = jtag_hyperram_obi_rsp;
  assign arbiter_cache_req[2] = jtag_hyperram_arbiter_req;
  assign jtag_hyperram_arbiter_rsp = arbiter_cache_rsp[2];

  jtag_hyperram_adapter #(
    .AddrWidth(SbrObiCfg.AddrWidth),
    .ObiDataWidth(SbrObiCfg.DataWidth),
    .BlockDataBytes(16),
    .obi_req_t(sbr_obi_req_t),
    .obi_rsp_t(sbr_obi_rsp_t),
    .mem_req_t(mem_req_t),
    .mem_rsp_t(mem_rsp_t)
  ) i_jtag_hyperram_adapter (
    .clk_i(clk_i),
    .rst_ni(rst_ni),
    .obi_req_i(jtag_hyperram_obi_req),
    .obi_rsp_o(jtag_hyperram_obi_rsp),
    .mem_req_o(jtag_hyperram_arbiter_req),
    .mem_rsp_i(jtag_hyperram_arbiter_rsp)
  );

  // hyperram initalisation
  //Todo replace hardcoded params with generic params for later param sweep 

  mem_req_t init_hyperram_arbiter_req;
  mem_rsp_t init_hyperram_arbiter_rsp;

  logic hyperram_init_busy, hyperram_init_done, hyperram_init_err;

  assign arbiter_cache_req[3] = init_hyperram_arbiter_req;
  assign init_hyperram_arbiter_rsp = arbiter_cache_rsp[3]; 

  hyperram_init #(
    .AddrWidth(32),
    .LogicalBaseAddr(32'h8000_0000),
    .InitDataBytes(HyperramInitBytes),
    .InitBurstDataBytes(1024),
    .mem_req_t(mem_req_t),
    .mem_rsp_t(mem_rsp_t)

  ) i_hyperram_init (

    .clk_i(clk_i),
    .rst_ni(rst_ni),
    .cfg_ready_i(hyperbus_cfg_ready),
    .mem_req_o(init_hyperram_arbiter_req),
    .mem_rsp_i(init_hyperram_arbiter_rsp),
    .busy_o(hyperram_init_busy),
    .done_o(hyperram_init_done),
    .error_o(hyperram_init_err)
  );
  // cache mem arbiter 
  //Todo replace hardcoded params with generic params for later param sweep

  mem_req_t [3:0] arbiter_cache_req;
  mem_rsp_t [3:0] arbiter_cache_rsp;

  `HYPERBUS_TYPEDEF_HOST_ALL_CT(hyperbus_host,logic [31:0],logic [31:0],logic [3:0])

  hyperbus_host_req_t hyperbus_host_req;
  hyperbus_host_rsp_t hyperbus_host_rsp;
  logic hyperbus_drain;
  logic arbiter_idle;

  cache_mem_arbiter #(
      .NumPorts(4),
      .AddrWidth(32),
      .HostDataWidth(32),
      .WriteBufferBits(96),
      .LogicalBaseAddr(32'h8000_0000),
      .PhysicalBaseAddr(32'h8000_0000),
      .mem_req_t(mem_req_t),
      .mem_rsp_t(mem_rsp_t),
      .host_req_t(hyperbus_host_req_t),
      .host_rsp_t(hyperbus_host_rsp_t)

  ) i_cache_mem_arbiter(
      .clk_i(clk_i),
      .rst_ni(rst_ni),

      // Connections to the caches
      .cache_req_i(arbiter_cache_req),
      .cache_rsp_o(arbiter_cache_rsp),

      // Connection to the HyperBus midend
      .host_req_o(hyperbus_host_req),
      .host_rsp_i(hyperbus_host_rsp),

      // Connection to the HyperBus configuration frontend
      .drain_i(hyperbus_drain),
      .idle_o(arbiter_idle)
  );

  // hyperbus subordinate

  logic hyperbus_cfg_ready;

  hyperbus_synchronous #(
    .NumPhys(NumPhys),
    .HostAddrWidth(32),
    .HostDataWidth(32),
    .host_req_t(hyperbus_host_req_t),
    .host_rsp_t(hyperbus_host_rsp_t),
    .RegDataWidth(32),
    .RegAddrWidth(32),
    .reg_req_t(hyperbus_reg_req_t),
    .reg_rsp_t(hyperbus_reg_rsp_t),
    .rule_t(addr_map_rule_t),
    .HostWriteBufferBytes(64),
    .PhyStartupCycles(300 * 200),
    .SyncStages(2)
) i_hyperbus_synchronous(
    .clk_sys_i(clk_i),
    .rst_sys_ni(rst_ni),
`ifdef TARGET_XILINX
    .clk_ref200_i(),
`endif
    .test_mode_i(testmode_i),

    .host_req_i(hyperbus_host_req),
    .host_rsp_o(hyperbus_host_rsp),
    .drain_o(hyperbus_drain),
    .host_idle_i(arbiter_idle),
    .cfg_ready_o(hyperbus_cfg_ready),

    .reg_req_i(hyperbus_reg_req),
    .reg_rsp_o(hyperbus_reg_rsp),

    .hyper_cs_no            ( hyper_cs_no),
    .hyper_ck_o             ( hyper_ck_o),
    .hyper_ck_no            ( hyper_ck_no),
    .hyper_rwds_o           ( hyper_rwds_o),
    .hyper_rwds_i           ( hyper_rwds_i),
    .hyper_rwds_oe_o        ( hyper_rwds_oe_o),
    .hyper_dq_i             ( hyper_dq_i),
    .hyper_dq_o             ( hyper_dq_o),
    .hyper_dq_oe_o          ( hyper_dq_oe_o),
    .hyper_reset_no         ( hyper_reset_no )

);

  // Xbar space error subordinate
  obi_err_sbr #(
    .ObiCfg      ( SbrObiCfg     ),
    .obi_req_t   ( sbr_obi_req_t ),
    .obi_rsp_t   ( sbr_obi_rsp_t ),
    .NumMaxTrans ( 1             ),
    .RspData     ( 32'hBADCAB1E  )
  ) i_xbar_err (
    .clk_i,
    .rst_ni,
    .testmode_i,
    .obi_req_i  ( xbar_error_obi_req ),
    .obi_rsp_o  ( xbar_error_obi_rsp )
  );


  // -----------------
  // Peripherals
  // -----------------

  // demultiplex to peripherals according to address map
  logic [cf_math_pkg::idx_width(NumPeriphs)-1:0] periph_idx;

  addr_decode #(
    .NoIndices ( NumPeriphs                     ),
    .NoRules   ( $size(PeriphAddrMap)           ),
    .addr_t    ( logic[SbrObiCfg.DataWidth-1:0] ),
    .rule_t    ( addr_map_rule_t                ),
    .Napot     ( 1'b0                           )
  ) i_addr_decode_periphs (
    .addr_i           ( xbar_periph_obi_req.a.addr ),
    .addr_map_i       ( PeriphAddrMap              ),
    .idx_o            ( periph_idx                 ),
    .dec_valid_o      (),
    .dec_error_o      (),
    .en_default_idx_i ( 1'b1        ),
    .default_idx_i    ( PeriphError )
  );

  obi_demux #(
    .ObiCfg      ( SbrObiCfg     ),
    .obi_req_t   ( sbr_obi_req_t ),
    .obi_rsp_t   ( sbr_obi_rsp_t ),
    .NumMgrPorts ( NumPeriphs    ),
    .NumMaxTrans ( 2             )
  ) i_obi_demux (
    .clk_i,
    .rst_ni,

    .sbr_port_select_i ( periph_idx          ),
    .sbr_port_req_i    ( xbar_periph_obi_req ),
    .sbr_port_rsp_o    ( xbar_periph_obi_rsp ),

    .mgr_ports_req_o   ( all_periph_obi_req  ),
    .mgr_ports_rsp_i   ( all_periph_obi_rsp  )
  );

  // SoC Control
  soc_ctrl_regs #(
    .obi_req_t       ( sbr_obi_req_t ),
    .obi_rsp_t       ( sbr_obi_rsp_t ),
    .BootAddrDefault ( BootAddr      )
  ) i_soc_ctrl (
    .clk_i,
    .rst_ni,
    .obi_req_i  ( soc_ctrl_obi_req ),
    .obi_rsp_o  ( soc_ctrl_obi_rsp ),
    .hyperram_init_busy_i ( hyperram_init_busy ),
    .hyperram_init_done_i ( hyperram_init_done ),
    .hyperram_init_err_i  ( hyperram_init_err  ),
    .fetch_en_o       ( fetch_enable   ),
    .sram_dly_o       ( sram_impl      ),
    .cheriot_enable_o ( cheriot_enable )
  );

  // UART
  obi_uart #(
    .ObiCfg    ( SbrObiCfg     ),
    .obi_req_t ( sbr_obi_req_t ),
    .obi_rsp_t ( sbr_obi_rsp_t )
  ) i_uart (
    .clk_i,
    .rst_ni,

    .obi_req_i ( uart_obi_req ),
    .obi_rsp_o ( uart_obi_rsp ),
    .irq_o     ( uart_irq     ),
    .irq_no    (),

    .rxd_i     ( uart_rx_i ),
    .txd_o     ( uart_tx_o ),

    // Modem control pins are optional
    .cts_ni    ( 1'b1 ),
    .dsr_ni    ( 1'b1 ),
    .ri_ni     ( 1'b1 ),
    .cd_ni     ( 1'b1 ),
    .rts_no    (),
    .dtr_no    (),
    .out1_no   (),
    .out2_no   ()
);

  // GPIO
  gpio #(
    .ObiCfg    ( SbrObiCfg     ),
    .obi_req_t ( sbr_obi_req_t ),
    .obi_rsp_t ( sbr_obi_rsp_t ),
    .GpioCount ( GpioCount     )
  ) i_gpio (
    .clk_i,
    .rst_ni,
    .gpio_i,
    .gpio_o,
    .gpio_out_en_o,
    .gpio_in_sync_o,
    .interrupt_o    ( gpio_irq     ),
    .obi_req_i      ( gpio_obi_req ),
    .obi_rsp_o      ( gpio_obi_rsp )
  );

  // CLINT
  clint #(
    .obi_req_t ( sbr_obi_req_t ),
    .obi_rsp_t ( sbr_obi_rsp_t )
  ) i_clint (
    .clk_i,
    .rst_ni,
    .rtc_i          ( ref_clk_i          ),
    .software_irq_o ( clint_software_irq ),
    .timer_irq_o    ( clint_timer_irq    ),
    .obi_req_i      ( clint_obi_req      ),
    .obi_rsp_o      ( clint_obi_rsp      )
  );

  // OBI timer
  obi_timer #(
    .obi_req_t ( sbr_obi_req_t ),
    .obi_rsp_t ( sbr_obi_rsp_t )
  ) i_obi_timer (
    .clk_i,
    .rst_ni,
    .obi_req_i  ( timer_obi_req ),
    .obi_rsp_o  ( timer_obi_rsp ),
    .expired_o  ( obi_timer_irq ),
    .overflow_o ()
  );

  // Bootrom
  bootrom #(
    .ObiCfg    ( SbrObiCfg     ),
    .obi_req_t ( sbr_obi_req_t ),
    .obi_rsp_t ( sbr_obi_rsp_t )
  ) i_bootrom (
    .clk_i,
    .rst_ni,
    .obi_req_i ( bootrom_obi_req ),
    .obi_rsp_o ( bootrom_obi_rsp )
  );

  // Peripheral space error subordinate
  obi_err_sbr #(
    .ObiCfg      ( SbrObiCfg     ),
    .obi_req_t   ( sbr_obi_req_t ),
    .obi_rsp_t   ( sbr_obi_rsp_t ),
    .NumMaxTrans ( 1             ),
    .RspData     ( 32'hBADCAB1E  )
  ) i_periph_err (
    .clk_i,
    .rst_ni,
    .testmode_i,
    .obi_req_i   ( error_obi_req ),
    .obi_rsp_o   ( error_obi_rsp )
  );

endmodule
