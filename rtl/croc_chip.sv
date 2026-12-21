// Copyright 2024 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Authors:
// - Philippe Sauter <phsauter@iis.ee.ethz.ch>

module croc_chip import croc_pkg::*; #(
  parameter int unsigned NumPhys = 2
) (
  input  wire clk_i,
  input  wire rst_ni,
  input  wire ref_clk_i,

  input  wire jtag_tck_i,
  input  wire jtag_trst_ni,
  input  wire jtag_tms_i,
  input  wire jtag_tdi_i,
  output wire jtag_tdo_o,

  input  wire uart_rx_i,
  output wire uart_tx_o,

  input  wire testmode_i,
  output wire status_o,

  inout  wire gpio0_io,
  inout  wire gpio1_io,
  inout  wire gpio2_io,
  inout  wire gpio3_io,
  inout  wire gpio4_io,
  inout  wire gpio5_io,
  inout  wire gpio6_io,
  inout  wire gpio7_io,
  inout  wire gpio8_io,
  inout  wire gpio9_io,

  output wire [NumPhys-1:0] hyper_cs_no,
  output wire [NumPhys-1:0] hyper_ck_o,
  output wire [NumPhys-1:0] hyper_ck_no,
  output wire [NumPhys-1:0] hyper_reset_no,
  inout  wire [NumPhys-1:0] hyper_rwds_io,
  inout  wire [NumPhys-1:0][7:0] hyper_dq_io,

  inout wire VDD,
  inout wire VSS,
  inout wire VDDIO,
  inout wire VSSIO
);
    logic soc_clk_i;
    logic soc_rst_ni;
    logic soc_ref_clk_i;
    logic soc_testmode_i;

    logic soc_jtag_tck_i;
    logic soc_jtag_trst_ni;
    logic soc_jtag_tms_i;
    logic soc_jtag_tdi_i;
    logic soc_jtag_tdo_o;

    logic soc_status_o;

    localparam int unsigned GpioCount = 10;

    logic [GpioCount-1:0] soc_gpio_i;
    logic [GpioCount-1:0] soc_gpio_o;
    logic [GpioCount-1:0] soc_gpio_out_en_o; // Output enable signal; 0 -> input, 1 -> output

    logic [NumPhys-1:0][hyperbus_pkg::HyperNumChips-1:0] soc_hyper_cs_no;
    logic [NumPhys-1:0] soc_hyper_ck_o;
    logic [NumPhys-1:0] soc_hyper_ck_no;
    logic [NumPhys-1:0] soc_hyper_reset_no;
    logic [NumPhys-1:0] soc_hyper_rwds_i;
    logic [NumPhys-1:0] soc_hyper_rwds_o;
    logic [NumPhys-1:0] soc_hyper_rwds_oe_o;
    logic [NumPhys-1:0][7:0] soc_hyper_dq_i;
    logic [NumPhys-1:0][7:0] soc_hyper_dq_o;
    logic [NumPhys-1:0] soc_hyper_dq_oe_o;

    sg13cmos5l_IOPadIn           pad_clk_i        (.pad(clk_i),        .p2c(soc_clk_i));
    sg13cmos5l_IOPadIn           pad_rst_ni       (.pad(rst_ni),       .p2c(soc_rst_ni));
    sg13cmos5l_IOPadIn           pad_ref_clk_i    (.pad(ref_clk_i),    .p2c(soc_ref_clk_i));
    sg13cmos5l_IOPadIn           pad_jtag_tck_i   (.pad(jtag_tck_i),   .p2c(soc_jtag_tck_i));
    sg13cmos5l_IOPadIn           pad_jtag_trst_ni (.pad(jtag_trst_ni), .p2c(soc_jtag_trst_ni));
    sg13cmos5l_IOPadIn           pad_jtag_tms_i   (.pad(jtag_tms_i),   .p2c(soc_jtag_tms_i));
    sg13cmos5l_IOPadIn           pad_jtag_tdi_i   (.pad(jtag_tdi_i),   .p2c(soc_jtag_tdi_i));
    sg13cmos5l_IOPadOut16mA      pad_jtag_tdo_o   (.pad(jtag_tdo_o),   .c2p(soc_jtag_tdo_o));

    sg13cmos5l_IOPadIn           pad_uart_rx_i    (.pad(uart_rx_i),  .p2c(soc_uart_rx_i));
    sg13cmos5l_IOPadOut16mA      pad_uart_tx_o    (.pad(uart_tx_o),  .c2p(soc_uart_tx_o));

    sg13cmos5l_IOPadIn           pad_testmode_i   (.pad(testmode_i), .p2c(soc_testmode_i));
    sg13cmos5l_IOPadOut16mA      pad_status_o     (.pad(status_o),   .c2p(soc_status_o));

    sg13cmos5l_IOPadInOut30mA    pad_gpio0_io     (.pad(gpio0_io),  .c2p(soc_gpio_o[0]),  .p2c(soc_gpio_i[0]),  .c2p_en(soc_gpio_out_en_o[0]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio1_io     (.pad(gpio1_io),  .c2p(soc_gpio_o[1]),  .p2c(soc_gpio_i[1]),  .c2p_en(soc_gpio_out_en_o[1]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio2_io     (.pad(gpio2_io),  .c2p(soc_gpio_o[2]),  .p2c(soc_gpio_i[2]),  .c2p_en(soc_gpio_out_en_o[2]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio3_io     (.pad(gpio3_io),  .c2p(soc_gpio_o[3]),  .p2c(soc_gpio_i[3]),  .c2p_en(soc_gpio_out_en_o[3]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio4_io     (.pad(gpio4_io),  .c2p(soc_gpio_o[4]),  .p2c(soc_gpio_i[4]),  .c2p_en(soc_gpio_out_en_o[4]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio5_io     (.pad(gpio5_io),  .c2p(soc_gpio_o[5]),  .p2c(soc_gpio_i[5]),  .c2p_en(soc_gpio_out_en_o[5]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio6_io     (.pad(gpio6_io),  .c2p(soc_gpio_o[6]),  .p2c(soc_gpio_i[6]),  .c2p_en(soc_gpio_out_en_o[6]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio7_io     (.pad(gpio7_io),  .c2p(soc_gpio_o[7]),  .p2c(soc_gpio_i[7]),  .c2p_en(soc_gpio_out_en_o[7]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio8_io     (.pad(gpio8_io),  .c2p(soc_gpio_o[8]),  .p2c(soc_gpio_i[8]),  .c2p_en(soc_gpio_out_en_o[8]));
    sg13cmos5l_IOPadInOut30mA    pad_gpio9_io     (.pad(gpio9_io),  .c2p(soc_gpio_o[9]),  .p2c(soc_gpio_i[9]),  .c2p_en(soc_gpio_out_en_o[9]));

    for (genvar phy = 0; phy < NumPhys; phy++) begin : gen_hyper_pads
      sg13cmos5l_IOPadOut16mA pad_cs_no (
        .pad ( hyper_cs_no[phy]        ),
        .c2p ( soc_hyper_cs_no[phy][0] )
      );

      sg13cmos5l_IOPadOut16mA pad_ck_o (
        .pad ( hyper_ck_o[phy]     ),
        .c2p ( soc_hyper_ck_o[phy] )
      );
      sg13cmos5l_IOPadOut16mA pad_ck_no (
        .pad ( hyper_ck_no[phy]     ),
        .c2p ( soc_hyper_ck_no[phy] )
      );
      sg13cmos5l_IOPadOut16mA pad_reset_no (
        .pad ( hyper_reset_no[phy]     ),
        .c2p ( soc_hyper_reset_no[phy] )
      );
      sg13cmos5l_IOPadInOut30mA pad_rwds_io (
        .pad    ( hyper_rwds_io[phy]       ),
        .c2p    ( soc_hyper_rwds_o[phy]    ),
        .p2c    ( soc_hyper_rwds_i[phy]    ),
        .c2p_en ( soc_hyper_rwds_oe_o[phy] )
      );

      for (genvar bit_idx = 0; bit_idx < 8; bit_idx++) begin : gen_dq
        sg13cmos5l_IOPadInOut30mA pad_dq_io (
          .pad    ( hyper_dq_io[phy][bit_idx]    ),
          .c2p    ( soc_hyper_dq_o[phy][bit_idx] ),
          .p2c    ( soc_hyper_dq_i[phy][bit_idx] ),
          .c2p_en ( soc_hyper_dq_oe_o[phy]       )
        );
      end
    end

    (* dont_touch = "true" *) sg13cmos5l_IOPadVdd          pad_vdd0();
    (* dont_touch = "true" *) sg13cmos5l_IOPadVdd          pad_vdd1();
    (* dont_touch = "true" *) sg13cmos5l_IOPadVdd          pad_vdd2();
    (* dont_touch = "true" *) sg13cmos5l_IOPadVdd          pad_vdd3();

    (* dont_touch = "true" *) sg13cmos5l_IOPadVss          pad_vss0();
    (* dont_touch = "true" *) sg13cmos5l_IOPadVss          pad_vss1();
    (* dont_touch = "true" *) sg13cmos5l_IOPadVss          pad_vss2();
    (* dont_touch = "true" *) sg13cmos5l_IOPadVss          pad_vss3();

    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVdd        pad_vddio0();
    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVdd        pad_vddio1();
    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVdd        pad_vddio2();
    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVdd        pad_vddio3();

    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVss        pad_vssio0();
    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVss        pad_vssio1();
    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVss        pad_vssio2();
    (* dont_touch = "true" *) sg13cmos5l_IOPadIOVss        pad_vssio3();

  croc_soc #(
    .GpioCount( GpioCount ),
    .NumPhys  ( NumPhys   )
  )
  i_croc_soc (
    .clk_i          ( soc_clk_i      ),
    .rst_ni         ( soc_rst_ni     ),
    .ref_clk_i      ( soc_ref_clk_i  ),
    .testmode_i     ( soc_testmode_i ),
    .status_o       ( soc_status_o   ),

    .jtag_tck_i     ( soc_jtag_tck_i   ),
    .jtag_tdi_i     ( soc_jtag_tdi_i   ),
    .jtag_tdo_o     ( soc_jtag_tdo_o   ),
    .jtag_tms_i     ( soc_jtag_tms_i   ),
    .jtag_trst_ni   ( soc_jtag_trst_ni ),

    .uart_rx_i      ( soc_uart_rx_i ),
    .uart_tx_o      ( soc_uart_tx_o ),

    .gpio_i         ( soc_gpio_i        ),
    .gpio_o         ( soc_gpio_o        ),
    .gpio_out_en_o  ( soc_gpio_out_en_o ),

    .hyper_cs_no      ( soc_hyper_cs_no     ),
    .hyper_ck_o       ( soc_hyper_ck_o      ),
    .hyper_ck_no      ( soc_hyper_ck_no     ),
    .hyper_rwds_o     ( soc_hyper_rwds_o    ),
    .hyper_rwds_i     ( soc_hyper_rwds_i    ),
    .hyper_rwds_oe_o  ( soc_hyper_rwds_oe_o ),
    .hyper_dq_i       ( soc_hyper_dq_i      ),
    .hyper_dq_o       ( soc_hyper_dq_o      ),
    .hyper_dq_oe_o    ( soc_hyper_dq_oe_o   ),
    .hyper_reset_no   ( soc_hyper_reset_no  )
  );

endmodule

