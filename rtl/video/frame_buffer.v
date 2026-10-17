// ==============================================================================
// AutoVision-RISC-V: True Dual-Port Asynchronous Video Frame Buffer (19.2 KB)
// Module: frame_buffer.v
// Work Package: [WP-10][VIDEO] (Issue #10)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// High-throughput, true dual-port asynchronous video frame store decoupling
// the 50 MHz processor / UART host stream domain from the 25 MHz VGA raster scan
// domain. Stores 160x120 8-bit grayscale pixels (19,200 Bytes = 19.2 KB).
//
// Microarchitectural Specifications:
//   - Storage Capacity: 19,200 bytes (addresses 0x0000 to 0x4AFF)
//   - Port A (Write Domain - 50 MHz):
//       * clk_write: Synchronous write clock
//       * we: Byte write enable strobe
//       * waddr: 15-bit byte address [0 .. 19199]
//       * wdata: 8-bit grayscale pixel input
//   - Port B (Read Domain - 25 MHz):
//       * clk_read: Synchronous VGA pixel clock
//       * raddr: 15-bit byte address [0 .. 19199]
//       * rdata: Registered 8-bit grayscale pixel readout
//   - Physical Inference:
//       * Uses Vivado synthesis attribute (* ram_style = "block" *) to target
//         true dual-port RAMB36E1 primitives (~5.3 blocks, 4.5% of device capacity).
// ==============================================================================

`timescale 1ns / 1ps

module frame_buffer #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120,
    parameter FRAME_SIZE   = FRAME_WIDTH * FRAME_HEIGHT, // 19,200 Bytes
    parameter ADDR_WIDTH   = 15,
    parameter DATA_WIDTH   = 8
)(
    // -------------------------------------------------------------------------
    // Port A: 50 MHz Processor / UART Write Clock Domain
    // -------------------------------------------------------------------------
    input  wire                  clk_write,
    input  wire                  we,
    input  wire [ADDR_WIDTH-1:0] waddr,
    input  wire [DATA_WIDTH-1:0] wdata,

    // -------------------------------------------------------------------------
    // Port B: 25 MHz VGA Raster Display Read Clock Domain
    // -------------------------------------------------------------------------
    input  wire                  clk_read,
    input  wire [ADDR_WIDTH-1:0] raddr,
    output reg  [DATA_WIDTH-1:0] rdata
);

    // -------------------------------------------------------------------------
    // Dedicated Block RAM Storage Primitive Inference
    // -------------------------------------------------------------------------
    (* ram_style = "block" *)
    reg [DATA_WIDTH-1:0] mem [0:FRAME_SIZE-1];

    // Optional simulation initialization
    integer i;
    initial begin
        for (i = 0; i < FRAME_SIZE; i = i + 1) begin
            mem[i] = 8'h00;
        end
        rdata = 8'h00;
    end

    // -------------------------------------------------------------------------
    // Port A: Synchronous Write Process (50 MHz Domain)
    // -------------------------------------------------------------------------
    always @(posedge clk_write) begin
        if (we) begin
            if (waddr < FRAME_SIZE) begin
                mem[waddr] <= wdata;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Port B: Synchronous Read Process (25 MHz Domain)
    // -------------------------------------------------------------------------
    always @(posedge clk_read) begin
        if (raddr < FRAME_SIZE) begin
            rdata <= mem[raddr];
        end else begin
            rdata <= 8'h00;
        end
    end

    // -------------------------------------------------------------------------
    // Formal Verification & Assertion Monitors
    // -------------------------------------------------------------------------
    `include "frame_buffer_assert.vh"

endmodule
