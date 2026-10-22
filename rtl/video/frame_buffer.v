// ==============================================================================
// AutoVision-RISC-V: True Dual-Port Asynchronous Video Frame Buffer (19.2 KB)
// Module: frame_buffer.v
// Work Package: [WP-10][VIDEO] (Issue #10), [WP-15][SOC]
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
//   - Port A (Write & Read Domain - 50 MHz Master Clock):
//       * clk_a: Synchronous system clock (50 MHz)
//       * we_a: Byte write enable strobe
//       * addr_a: 15-bit byte address [0 .. 19199]
//       * din_a: 8-bit grayscale pixel write input
//       * dout_a: 8-bit grayscale pixel MMIO readback
//   - Port B (Read Domain - 25 MHz VGA Display Clock):
//       * clk_b: Synchronous VGA pixel clock (25.175 MHz / 25 MHz)
//       * addr_b: 15-bit byte address [0 .. 19199]
//       * dout_b: Registered 8-bit grayscale pixel readout feeding compositor
//   - Physical Inference:
//       * Uses Vivado synthesis attribute (* ram_style = "block" *) to target
//         true dual-port RAMB36E1 primitives (~5.3 blocks, 4.5% of device capacity).
// ==============================================================================

`timescale 1ns / 1ps

module frame_buffer #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120,
    parameter TOTAL_PIXELS = FRAME_WIDTH * FRAME_HEIGHT, // 19,200 Bytes
    parameter FRAME_SIZE   = TOTAL_PIXELS,
    parameter ADDR_WIDTH   = 15,
    parameter DATA_WIDTH   = 8
)(
    // -------------------------------------------------------------------------
    // Port A: 50 MHz Processor / UART Write & MMIO Readback Domain
    // -------------------------------------------------------------------------
    input  wire                  clk_a,
    input  wire                  we_a,
    input  wire [ADDR_WIDTH-1:0] addr_a,
    input  wire [DATA_WIDTH-1:0] din_a,
    output reg  [DATA_WIDTH-1:0] dout_a,

    // -------------------------------------------------------------------------
    // Port B: 25 MHz VGA Display Raster Read Clock Domain
    // -------------------------------------------------------------------------
    input  wire                  clk_b,
    input  wire [ADDR_WIDTH-1:0] addr_b,
    output reg  [DATA_WIDTH-1:0] dout_b
);

    // -------------------------------------------------------------------------
    // Dedicated Block RAM Storage Primitive Inference
    // -------------------------------------------------------------------------
    (* ram_style = "block" *)
    reg [DATA_WIDTH-1:0] ram [0:FRAME_SIZE-1];

    // Simulation initialization
    integer i;
    initial begin
        for (i = 0; i < FRAME_SIZE; i = i + 1) begin
            ram[i] = {DATA_WIDTH{1'b0}};
        end
        dout_a = {DATA_WIDTH{1'b0}};
        dout_b = {DATA_WIDTH{1'b0}};
    end

    // -------------------------------------------------------------------------
    // Port A: Synchronous Write & Readback Process (50 MHz Domain)
    // -------------------------------------------------------------------------
    always @(posedge clk_a) begin
        if (we_a) begin
            if (addr_a < FRAME_SIZE) begin
                ram[addr_a] <= din_a;
            end
        end
        if (addr_a < FRAME_SIZE) begin
            dout_a <= ram[addr_a];
        end else begin
            dout_a <= {DATA_WIDTH{1'b0}};
        end
    end

    // -------------------------------------------------------------------------
    // Port B: Synchronous Raster Read Process (25 MHz VGA Domain)
    // -------------------------------------------------------------------------
    always @(posedge clk_b) begin
        if (addr_b < FRAME_SIZE) begin
            dout_b <= ram[addr_b];
        end else begin
            dout_b <= {DATA_WIDTH{1'b0}};
        end
    end

    // -------------------------------------------------------------------------
    // Aliases & Wire Probes for Formal Assertion Monitors
    // -------------------------------------------------------------------------
    wire                  clk_write = clk_a;
    wire                  we        = we_a;
    wire [ADDR_WIDTH-1:0] waddr     = addr_a;
    wire [DATA_WIDTH-1:0] wdata     = din_a;
    wire                  clk_read  = clk_b;
    wire [ADDR_WIDTH-1:0] raddr     = addr_b;
    wire [DATA_WIDTH-1:0] rdata     = dout_b;

    // -------------------------------------------------------------------------
    // Formal Verification & Assertion Monitors
    // -------------------------------------------------------------------------
    `include "frame_buffer_assert.vh"

endmodule
