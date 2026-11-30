// Copyright 2026 ETH Zurich and University of Bologna.
// Solderpad Hardware License, Version 0.51, see LICENSE for details.
// SPDX-License-Identifier: SHL-0.51
//
// Authors:
// - Philippe Sauter <phsauter@iis.ee.ethz.ch>

`include "common_cells/registers.svh"

/// Bootrom containing WFI trampoline, register init, trap handlers, and EOC.
/// After reset the core fetches from here:
/// 1. Enables MSIE, executes WFI, waits until woken by CLINT msip
/// 2. Clears msip, disables interrupts, clears registers x1/x3-x15
/// 3. Sets mtvec to bootrom trap vector table
/// 4. Reads boot address from soc_ctrl, jumps there with jalr zero (ra = &_eoc)
/// 5. On main() return: _eoc packs retval, writes CORESTATUS, halts
/// Trap handler dispatches to HyperRAM function pointer table at 0x8000_0000.
/// Source: bootrom.S
module bootrom #(
    /// The OBI configuration for all ports.
    parameter obi_pkg::obi_cfg_t ObiCfg = obi_pkg::ObiDefaultConfig,
    /// OBI request type
    parameter type obi_req_t = logic,
    /// OBI response type
    parameter type obi_rsp_t = logic
) (
    input  logic     clk_i,
    input  logic     rst_ni,
    input  obi_req_t obi_req_i,
    output obi_rsp_t obi_rsp_o
);

    //-----------------------------------------------------------------------------------
    // Bootrom divided into blocks per contiguous label
    //-----------------------------------------------------------------------------------
    // Contiguous block starting at 0x02000000: _start
   // localparam int unsigned StartRomWords = 25;
    localparam int unsigned StartRomWords = 33;
    localparam logic [31:0] StartRom [StartRomWords] = '{
        // <_start>
        32'h30445073, // 0x02000000: csrwi mie,8
        32'h10500073, // 0x02000004: wfi
        32'h344022F3, // 0x02000008: csrr t0,mip
        32'h0082F293, // 0x0200000C: andi t0,t0,8
        32'hFE028AE3, // 0x02000010: beqz t0,2000004 <_start+0x4>
        32'h020402B7, // 0x02000014: lui t0,0x2040
        32'h0002A023, // 0x02000018: sw zero,0(t0) # 2040000 <__global_pointer$+0x3e4d0>
        32'h30405073, // 0x0200001C: csrwi mie,0
        32'h00000193, // 0x02000020: li gp,0
        32'h00000213, // 0x02000024: li tp,0
        32'h00000313, // 0x02000028: li t1,0
        32'h00000393, // 0x0200002C: li t2,0
        32'h00000413, // 0x02000030: li s0,0
        32'h00000493, // 0x02000034: li s1,0
        32'h00000513, // 0x02000038: li a0,0
        32'h00000593, // 0x0200003C: li a1,0
        32'h00000613, // 0x02000040: li a2,0
        32'h00000693, // 0x02000044: li a3,0
        32'h00000713, // 0x02000048: li a4,0
        32'h00000793, // 0x0200004C: li a5,0
        32'h00000297, // 0x02000050: auipc t0,0x0
        32'h1B028293, // 0x02000054: addi t0,t0,432 # 2000200 <_trap_vector_base>
        32'h30529073, // 0x02000058: csrw mtvec,t0
        32'h030002B7, // 0x0200005C: lui t0,0x3000
        32'h0002A283, // 0x02000060: lw t0,0(t0) # 3000000 <__global_pointer$+0xffe4d0>
        32'h00000097, // 0x02000064: auipc ra,0x0
        32'h09C08093, // 0x02000068: addi ra,ra,156 # 2000100 <_eoc>
        32'h00028067, // 0x0200006C: jr t0
        32'h00000000, // 0x02000070
        32'h00000000, // 0x02000074
        32'h00000000, // 0x02000078
        32'h00000000, // 0x0200007C
        32'hF81FF06F  // 0x02000080: jal zero, 0x02000000
    };

    // Contiguous block starting at 0x02000100: _eoc
    localparam int unsigned EocRomWords = 5;
    localparam logic [31:0] EocRom [EocRomWords] = '{
        // <_eoc>
        32'h00151293, // 0x02000100: slli t0,a0,0x1
        32'h0012E293, // 0x02000104: ori t0,t0,1
        32'h03000337, // 0x02000108: lui t1,0x3000
        32'h00532423, // 0x0200010C: sw t0,8(t1) # 3000008 <__global_pointer$+0xffe4d8>
        32'h10500073 // 0x02000110: wfi
    };

    // Contiguous block starting at 0x02000200: vectored trap entries
    localparam int unsigned TrapVectorRomWords = 64;
    localparam logic [31:0] TrapVectorRom [TrapVectorRomWords] = '{
        32'h1000006F, // 0x02000200: jal zero, _trap_handler_wrapper
        32'h0FC0006F, // 0x02000204: jal zero, _trap_handler_wrapper
        32'h0F80006F, // 0x02000208: jal zero, _trap_handler_wrapper
        32'h0F40006F, // 0x0200020c: jal zero, _trap_handler_wrapper
        32'h0F00006F, // 0x02000210: jal zero, _trap_handler_wrapper
        32'h0EC0006F, // 0x02000214: jal zero, _trap_handler_wrapper
        32'h0E80006F, // 0x02000218: jal zero, _trap_handler_wrapper
        32'h0E40006F, // 0x0200021c: jal zero, _trap_handler_wrapper
        32'h0E00006F, // 0x02000220: jal zero, _trap_handler_wrapper
        32'h0DC0006F, // 0x02000224: jal zero, _trap_handler_wrapper
        32'h0D80006F, // 0x02000228: jal zero, _trap_handler_wrapper
        32'h0D40006F, // 0x0200022c: jal zero, _trap_handler_wrapper
        32'h0D00006F, // 0x02000230: jal zero, _trap_handler_wrapper
        32'h0CC0006F, // 0x02000234: jal zero, _trap_handler_wrapper
        32'h0C80006F, // 0x02000238: jal zero, _trap_handler_wrapper
        32'h0C40006F, // 0x0200023c: jal zero, _trap_handler_wrapper
        32'h0C00006F, // 0x02000240: jal zero, _trap_handler_wrapper
        32'h0BC0006F, // 0x02000244: jal zero, _trap_handler_wrapper
        32'h0B80006F, // 0x02000248: jal zero, _trap_handler_wrapper
        32'h0B40006F, // 0x0200024c: jal zero, _trap_handler_wrapper
        32'h0B00006F, // 0x02000250: jal zero, _trap_handler_wrapper
        32'h0AC0006F, // 0x02000254: jal zero, _trap_handler_wrapper
        32'h0A80006F, // 0x02000258: jal zero, _trap_handler_wrapper
        32'h0A40006F, // 0x0200025c: jal zero, _trap_handler_wrapper
        32'h0A00006F, // 0x02000260: jal zero, _trap_handler_wrapper
        32'h09C0006F, // 0x02000264: jal zero, _trap_handler_wrapper
        32'h0980006F, // 0x02000268: jal zero, _trap_handler_wrapper
        32'h0940006F, // 0x0200026c: jal zero, _trap_handler_wrapper
        32'h0900006F, // 0x02000270: jal zero, _trap_handler_wrapper
        32'h08C0006F, // 0x02000274: jal zero, _trap_handler_wrapper
        32'h0880006F, // 0x02000278: jal zero, _trap_handler_wrapper
        32'h0840006F, // 0x0200027c: jal zero, _trap_handler_wrapper
        32'h00000000, // 0x02000280: reserved
        32'h00000000, // 0x02000284: reserved
        32'h00000000, // 0x02000288: reserved
        32'h00000000, // 0x0200028c: reserved
        32'h00000000, // 0x02000290: reserved
        32'h00000000, // 0x02000294: reserved
        32'h00000000, // 0x02000298: reserved
        32'h00000000, // 0x0200029c: reserved
        32'h00000000, // 0x020002a0: reserved
        32'h00000000, // 0x020002a4: reserved
        32'h00000000, // 0x020002a8: reserved
        32'h00000000, // 0x020002ac: reserved
        32'h00000000, // 0x020002b0: reserved
        32'h00000000, // 0x020002b4: reserved
        32'h00000000, // 0x020002b8: reserved
        32'h00000000, // 0x020002bc: reserved
        32'h00000000, // 0x020002c0: reserved
        32'h00000000, // 0x020002c4: reserved
        32'h00000000, // 0x020002c8: reserved
        32'h00000000, // 0x020002cc: reserved
        32'h00000000, // 0x020002d0: reserved
        32'h00000000, // 0x020002d4: reserved
        32'h00000000, // 0x020002d8: reserved
        32'h00000000, // 0x020002dc: reserved
        32'h00000000, // 0x020002e0: reserved
        32'h00000000, // 0x020002e4: reserved
        32'h00000000, // 0x020002e8: reserved
        32'h00000000, // 0x020002ec: reserved
        32'h00000000, // 0x020002f0: reserved
        32'h00000000, // 0x020002f4: reserved
        32'h00000000, // 0x020002f8: reserved
        32'h00000000 // 0x020002fc: reserved
    };

    // CHERIoT trap dispatch

    // Contiguous block starting at 0x02000500:
    // CHERIoT direct-mode trap entry
    localparam int unsigned CheriotTrapVectorRomWords = 1;
    localparam logic [31:0] CheriotTrapVectorRom [CheriotTrapVectorRomWords] = '{
        32'h1000006F // 0x02000500: jal zero, 0x02000600
    };


    // Contiguous block starting at 0x02000600:
    // CHERIoT trap trampoline to HyperRAM exception handler
    localparam int unsigned CheriotTrapHandlerRomWords = 7;
    localparam logic [31:0] CheriotTrapHandlerRom [CheriotTrapHandlerRomWords] = '{
        32'h03D0025B, // 0x02000600: cspecialr c4, mtdc
        32'h800002B7, // 0x02000604: lui t0, 0x80000
        32'h2052025B, // 0x02000608: csetaddr c4, c4, t0
        32'h00422303, // 0x0200060C: lw t1, 4(x4)
        32'h03C002DB, // 0x02000610: cspecialr c5, mtcc
        32'h206282DB, // 0x02000614: csetaddr c5, c5, t1
        32'h00028067  // 0x02000618: cjalr c0, c5, 0
    };

    //cheriot end

    // Contiguous block starting at 0x02000300: _trap_handler_wrapper
    localparam int unsigned TrapHandlerRomWords = 22;
    localparam logic [31:0] TrapHandlerRom [TrapHandlerRomWords] = '{
        // <_trap_handler_wrapper>
        32'hFB010113, // 0x02000300: addi sp,sp,-80
        32'h04112423, // 0x02000304: sw ra,72(sp)
        32'h04512023, // 0x02000308: sw t0,64(sp)
        32'h02612C23, // 0x0200030C: sw t1,56(sp)
        32'h02712823, // 0x02000310: sw t2,48(sp)
        32'h02A12423, // 0x02000314: sw a0,40(sp)
        32'h02B12023, // 0x02000318: sw a1,32(sp)
        32'h00C12C23, // 0x0200031C: sw a2,24(sp)
        32'h00D12823, // 0x02000320: sw a3,16(sp)
        32'h00E12423, // 0x02000324: sw a4,8(sp)
        32'h00F12023, // 0x02000328: sw a5,0(sp)
        32'h800002B7, // 0x0200032C: lui t0,0x80000
        32'h34202573, // 0x02000330: csrr a0,mcause
        32'h00054863, // 0x02000334: bltz a0,2000344 <_handle_interrupt>
        32'h0042A303, // 0x02000338: lw t1,4(t0) # 0x80000004
        32'h000300E7, // 0x0200033C: jalr t1
        32'h0C00006F, // 0x02000340: j 2000400 <_trap_exit>
        32'h00151513, // 0x02000344: slli a0,a0,0x1
        32'h00155513, // 0x02000348: srli a0,a0,0x1
        32'h0082A303, // 0x0200034C: lw t1,8(t0) # 0x80000008
        32'h000300E7, // 0x02000350: jalr t1
        32'h0AC0006F // 0x02000354: j 2000400 <_trap_exit>
    };

    // Contiguous block starting at 0x02000400: _trap_exit
    localparam int unsigned TrapExitRomWords = 12;
    localparam logic [31:0] TrapExitRom [TrapExitRomWords] = '{
        // <_trap_exit>
        32'h04812083, // 0x02000400: lw ra,72(sp)
        32'h04012283, // 0x02000404: lw t0,64(sp)
        32'h03812303, // 0x02000408: lw t1,56(sp)
        32'h03012383, // 0x0200040C: lw t2,48(sp)
        32'h02812503, // 0x02000410: lw a0,40(sp)
        32'h02012583, // 0x02000414: lw a1,32(sp)
        32'h01812603, // 0x02000418: lw a2,24(sp)
        32'h01012683, // 0x0200041C: lw a3,16(sp)
        32'h00812703, // 0x02000420: lw a4,8(sp)
        32'h00012783, // 0x02000424: lw a5,0(sp)
        32'h05010113, // 0x02000428: addi sp,sp,80
        32'h30200073 // 0x0200042C: mret
    };

    // --------------------------------------------------------------------------
    // Handle OBI requests
    // --------------------------------------------------------------------------
    localparam int unsigned WordAddressWidth = 10; // 12-bit byte address

    logic                        we_d, we_q;
    logic                        req_d, req_q;
    logic [ObiCfg.IdWidth-1:0]   id_d, id_q;
    logic [WordAddressWidth-1:0] word_addr_d, word_addr_q;

    assign req_d       = obi_req_i.req;
    assign we_d        = obi_req_i.a.we;
    assign id_d        = obi_req_i.a.aid;
    assign word_addr_d = obi_req_i.a.addr[WordAddressWidth+2-1:2];

    // Latch request for one-cycle response
    `FF(req_q, req_d, '0, clk_i, rst_ni)
    `FF(we_q, we_d, '0, clk_i, rst_ni)
    `FF(id_q, id_d, '0, clk_i, rst_ni)
    `FF(word_addr_q, word_addr_d, '0, clk_i, rst_ni)

    // --------------------------------------------------------------------------
    // Mask-based ROM decode:
    // - upper 4 bits of the *word address* select the ROM block
    // - lower 6 bits index the word within that block
    // --------------------------------------------------------------------------
    logic        rom_req;
    logic [ 3:0] rom_select;
    logic [ 5:0] rom_idx;
    logic [ 6:0] rom_size;
    logic        rom_error;
    logic [31:0] rom_rdata;
    logic [39:0] encoded_response;

    assign rom_req    = req_q && !we_q;
    assign rom_select = word_addr_q[WordAddressWidth-1 -: 4];
    assign rom_idx    = word_addr_q[5:0];

    always_comb begin
        rom_rdata = 32'h0000_0000;
        rom_error = 1'b1;

        case (rom_select)
            4'b0000: rom_size  = StartRomWords;
            4'b0001: rom_size  = EocRomWords;
            4'b0010: rom_size  = TrapVectorRomWords;
            4'b0011: rom_size  = TrapHandlerRomWords;
            4'b0100: rom_size  = TrapExitRomWords;
            4'b0101: rom_size = CheriotTrapVectorRomWords;
            4'b0110: rom_size = CheriotTrapHandlerRomWords;
            default: rom_size = 7'h00;
        endcase

        rom_error = (rom_idx >= rom_size);

        if (!rom_error && rom_req) begin
            case (rom_select)
                4'b0000: rom_rdata = StartRom[rom_idx];
                4'b0001: rom_rdata = EocRom[rom_idx];
                4'b0010: rom_rdata = TrapVectorRom[rom_idx];
                4'b0011: rom_rdata = TrapHandlerRom[rom_idx];
                4'b0100: rom_rdata = TrapExitRom[rom_idx];
                4'b0101: rom_rdata = CheriotTrapVectorRom[rom_idx];
                4'b0110: rom_rdata = CheriotTrapHandlerRom[rom_idx];
                default: rom_rdata = 32'h0000_0000;
            endcase
        end
    end

    always_comb begin
        obi_rsp_o         = '0;
        obi_rsp_o.gnt     = 1'b1; // always grant
        obi_rsp_o.rvalid  = req_q;
        obi_rsp_o.r.rid   = id_q;
        if (we_q) begin
            // write request
            obi_rsp_o.r.rdata = 32'hBADCAB1E;
            obi_rsp_o.r.err   = 1'b1;
        end else begin
            obi_rsp_o.r.rdata = rom_rdata;
            obi_rsp_o.r.err   = rom_error;
        end

        encoded_response = ibex_mem_ecc_pkg::mem_ecc_encode(obi_rsp_o.r.rdata, 1'b0);
        obi_rsp_o.r.r_optional.ecc = encoded_response[39:33];
    end

endmodule
