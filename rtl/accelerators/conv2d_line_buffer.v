// ==============================================================================
// AutoVision-RISC-V: Dual Circular Line Buffer Streaming FIFO (320 Bytes)
// Module: conv2d_line_buffer.v
// Work Package: [WP-07][ACCEL] (Issue #7)
// Assignee: Rishabh Thakur (RsbhThakur)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Circular dual-line FIFO memory buffer for 2D spatial convolution accelerators.
// Stores two full horizontal video scanlines of 160 pixels each (320 bytes total):
//   - Line Buffer 0: Stores scanline N-2 (lag: 320 clock cycles)
//   - Line Buffer 1: Stores scanline N-1 (lag: 160 clock cycles)
//   - Unregistered/Direct: Current incoming scanline N
//
// Concurrent Output:
// In every clock cycle where pixel_valid_in is asserted, simultaneously presents
// a 3-pixel vertical column (row0_pixel, row1_pixel, row2_pixel) to the 3x3
// convolution sliding window register matrix with zero pipeline bubbles.
//
// FPGA Memory Optimization:
// Infers distributed RAM or 0.08 Block RAM on AMD Artix-7 XC7A100T.
// ==============================================================================

`timescale 1ns / 1ps

module conv2d_line_buffer #(
    parameter LINE_WIDTH = 160
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        pixel_valid_in,
    input  wire [7:0]  pixel_in,
    output reg  [7:0]  row0_pixel,       // Pixel from row N-2 (delayed 2*LINE_WIDTH)
    output reg  [7:0]  row1_pixel,       // Pixel from row N-1 (delayed LINE_WIDTH)
    output reg  [7:0]  row2_pixel        // Pixel from current row N (incoming)
);

    // -------------------------------------------------------------------------
    // Dual Memory Arrays (Circular Scanline Buffers)
    // -------------------------------------------------------------------------
    reg [7:0] line_buf_0 [0:LINE_WIDTH-1]; // Holds Row N-2
    reg [7:0] line_buf_1 [0:LINE_WIDTH-1]; // Holds Row N-1

    // -------------------------------------------------------------------------
    // Circular Pointer & Read-Before-Write Logic
    // -------------------------------------------------------------------------
    reg [7:0] ptr;
    integer i;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            ptr        <= 8'd0;
            row0_pixel <= 8'd0;
            row1_pixel <= 8'd0;
            row2_pixel <= 8'd0;
            // Initialize memory arrays to clean zero
            for (i = 0; i < LINE_WIDTH; i = i + 1) begin
                line_buf_0[i] <= 8'd0;
                line_buf_1[i] <= 8'd0;
            end
        end else if (pixel_valid_in) begin
            // 1. Read existing pixels from line buffers (read-before-write)
            row0_pixel <= line_buf_0[ptr];
            row1_pixel <= line_buf_1[ptr];
            row2_pixel <= pixel_in;

            // 2. Cascade incoming pixel into Buffer 1 and Buffer 1's pixel into Buffer 0
            line_buf_0[ptr] <= line_buf_1[ptr];
            line_buf_1[ptr] <= pixel_in;

            // 3. Increment circular pointer with wrap-around at LINE_WIDTH - 1
            if (ptr == LINE_WIDTH - 1) begin
                ptr <= 8'd0;
            end else begin
                ptr <= ptr + 8'd1;
            end
        end
    end

endmodule
