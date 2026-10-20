// ==============================================================================
// AutoVision-RISC-V: Dual-Port Video Frame Buffer Block RAM (19.2 KB)
// Module: frame_buffer.v
// Work Package: [WP-10][VIDEO], [WP-15][SOC]
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// High-bandwidth dual-port on-chip video memory storing a 160x120 8-bit grayscale
// image frame (19,200 bytes total).
//
// Dual-Port Asynchronous Clock Domains:
//   - Port A (50 MHz Master Clock):
//     Synchronous read/write interface for RV32IM core MMIO and streaming UART.
//   - Port B (25.175 MHz VGA Clock):
//     Continuous read-only rasterization port feeding 60Hz VGA display compositor.
// ==============================================================================

`timescale 1ns / 1ps

module frame_buffer #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120,
    parameter TOTAL_PIXELS = FRAME_WIDTH * FRAME_HEIGHT // 19,200 Bytes
)(
    // Port A: 50 MHz CPU / Accelerator Interface
    input  wire        clk_a,
    input  wire        we_a,
    input  wire [14:0] addr_a,
    input  wire [7:0]  din_a,
    output reg  [7:0]  dout_a,

    // Port B: 25 MHz VGA Display Controller Read Interface
    input  wire        clk_b,
    input  wire [14:0] addr_b,
    output reg  [7:0]  dout_b
);

    // Synthesis attribute directing Vivado to infer high-density Block RAM
    (* ram_style = "block" *) reg [7:0] ram [0:TOTAL_PIXELS-1];

    // Initialize with clear dark canvas
    integer i;
    initial begin
        for (i = 0; i < TOTAL_PIXELS; i = i + 1) begin
            ram[i] = 8'h00;
        end
    end

    // -------------------------------------------------------------------------
    // Port A: 50 MHz Write / Read Access (CPU / Host UART)
    // -------------------------------------------------------------------------
    always @(posedge clk_a) begin
        if (we_a) begin
            if (addr_a < TOTAL_PIXELS) begin
                ram[addr_a] <= din_a;
            end
        end
        if (addr_a < TOTAL_PIXELS) begin
            dout_a <= ram[addr_a];
        end else begin
            dout_a <= 8'h00;
        end
    end

    // -------------------------------------------------------------------------
    // Port B: 25 MHz Display Raster Read Access (VGA Controller)
    // -------------------------------------------------------------------------
    always @(posedge clk_b) begin
        if (addr_b < TOTAL_PIXELS) begin
            dout_b <= ram[addr_b];
        end else begin
            dout_b <= 8'h00;
        end
    end

endmodule
