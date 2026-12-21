module revc_bitmap_memory #(
    parameter logic [31:0] BitmapBase = 32'h1000_1000,
    parameter int BitmapNumbWords = 1'd1
) (
    input logic clk_i,
    input logic rst_ni,
    input logic data_req_i,
    input logic data_we_i,
    input logic [31:0] data_addr_i,
    input logic [31:0] data_wdata_i,
    input logic [3:0] data_be_i,
    output logic data_rvalid_o,
    output logic [31:0] data_rdata_o,
    output logic [6:0] data_rdata_intg_o,
    output logic data_gnt_o,

    input logic trvk_revbm_req_i,
    input logic [31:0] trvk_revbm_addr_i,

    output logic trvk_revbm_gnt_o,
    output logic trvk_revbm_rvalid_o,
    output logic [31:0] trvk_revbm_rdata_o,
    output logic [6:0] trvk_revbm_rdata_intg_o,
    output logic trvk_revbm_err_o

);

  localparam int unsigned AddrWidth = $clog2(BitmapNumbWords);

  logic [AddrWidth:0] init_q;
  logic init, rvalid_q, trvk_rvalid_q;
  logic [31:0] rdata;
  logic [39:0] encoded_response;

  assign init = !init_q[AddrWidth];
  assign data_gnt_o = !init;
  assign trvk_revbm_gnt_o = !init && !data_req_i;

  assign encoded_response = ibex_mem_ecc_pkg::mem_ecc_encode(rdata, 1'b0);

  assign data_rvalid_o = rvalid_q;
  assign data_rdata_o = rdata;
  assign data_rdata_intg_o = encoded_response[39:33];
  assign trvk_revbm_rvalid_o = trvk_rvalid_q;
  assign trvk_revbm_rdata_o = rdata;
  assign trvk_revbm_rdata_intg_o = encoded_response[39:33];
  assign trvk_revbm_err_o = 1'b0;

  tc_sram_impl #(
    .NumWords(BitmapNumbWords),
    .DataWidth(32),
    .ByteWidth(8),
    .NumPorts(1),
    .Latency(1)
  ) i_bitmap_sram (
    .clk_i(clk_i),
    .rst_ni(rst_ni),
    .impl_i('0),
    .impl_o(),
    .req_i(init || data_req_i || trvk_revbm_req_i),
    .we_i(init || (data_req_i && data_we_i)),
    .addr_i(init ? init_q[AddrWidth-1:0] :
            AddrWidth'(((data_req_i ? data_addr_i : trvk_revbm_addr_i) - BitmapBase) >> 2)),
    .wdata_i(init ? 32'b0 : data_wdata_i),
    .be_i(init ? 4'hf : data_be_i),
    .rdata_o(rdata)
  );

  always_ff @(posedge clk_i or negedge rst_ni) begin
    if (!rst_ni) begin
      init_q <= '0;
      rvalid_q <= 1'b0;
      trvk_rvalid_q <= 1'b0;
    end else begin
      init_q <= init_q + init;
      rvalid_q <= data_req_i && data_gnt_o;
      trvk_rvalid_q <= trvk_revbm_req_i && trvk_revbm_gnt_o;
    end
  end

endmodule
