// ==============================================================================
// AutoVision-RISC-V: Real-Time 2D Spatial Convolution Accelerator Engine
// Module: conv2d_engine.v
// Work Package: [WP-08][ACCEL] (Issue #8)
// Assignee: Rishabh Thakur (RsbhThakur)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// High-throughput 2D spatial convolution accelerator with 9-MAC parallel arithmetic
// datapath operating on a 3x3 sliding spatial window.
//
// Operating Modes (filter_mode[1:0]):
//   - 2'b00: Sobel Spatial Edge Gradient Extraction (|Gx| + |Gy| >= threshold)
//   - 2'b01: Gaussian Noise Smoothing (5-bit weighted low-pass filter / 16)
//   - 2'b10: Dynamic Image Inversion (255 - p11)
//   - 2'b11: Pass-Through (Raw center pixel p11)
//
// Sustained Performance:
// Computes 1 output pixel per clock cycle at 25 MHz (60 FPS for 160x120 frames).
// ==============================================================================

`timescale 1ns / 1ps

module conv2d_engine #(
    parameter LINE_WIDTH   = 160,
    parameter FRAME_HEIGHT = 120
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        enable,
    input  wire [1:0]  filter_mode,     // 00: Sobel, 01: Gaussian, 10: Invert, 11: Pass
    input  wire [7:0]  edge_threshold,  // Binary edge threshold (e.g. 8'd60)
    input  wire        pixel_valid_in,
    input  wire [7:0]  pixel_in,
    output reg         pixel_valid_out,
    output reg  [7:0]  pixel_out,
    output wire [7:0]  raw_center_pixel
);

    // -------------------------------------------------------------------------
    // Dual Circular Line Buffer Instance (320 Bytes)
    // -------------------------------------------------------------------------
    wire [7:0] row0_in; // Row N-2
    wire [7:0] row1_in; // Row N-1
    wire [7:0] row2_in; // Row N

    conv2d_line_buffer #(
        .LINE_WIDTH(LINE_WIDTH)
    ) u_line_buf (
        .clk            (clk),
        .reset_n        (reset_n),
        .pixel_valid_in (pixel_valid_in && enable),
        .pixel_in       (pixel_in),
        .row0_pixel     (row0_in),
        .row1_pixel     (row1_in),
        .row2_pixel     (row2_in)
    );

    // -------------------------------------------------------------------------
    // 3x3 Sliding Spatial Window Registers
    // [p00  p01  p02]   (Row 0 - Row N-2)
    // [p10  p11  p12]   (Row 1 - Row N-1, center p11)
    // [p20  p21  p22]   (Row 2 - Row N)
    // -------------------------------------------------------------------------
    reg [7:0] p00, p01, p02;
    reg [7:0] p10, p11, p12;
    reg [7:0] p20, p21, p22;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            p00 <= 8'd0; p01 <= 8'd0; p02 <= 8'd0;
            p10 <= 8'd0; p11 <= 8'd0; p12 <= 8'd0;
            p20 <= 8'd0; p21 <= 8'd0; p22 <= 8'd0;
        end else if (pixel_valid_in && enable) begin
            p00 <= p01; p01 <= p02; p02 <= row0_in;
            p10 <= p11; p11 <= p12; p12 <= row1_in;
            p20 <= p21; p21 <= p22; p22 <= row2_in;
        end
    end

    assign raw_center_pixel = p11;

    // -------------------------------------------------------------------------
    // Spatial Coordinate Tracking & Boundary Valid Interlock
    // -------------------------------------------------------------------------
    reg [7:0] col_count;
    reg [6:0] row_count;
    reg       window_valid;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            col_count    <= 8'd0;
            row_count    <= 7'd0;
            window_valid <= 1'b0;
        end else if (pixel_valid_in && enable) begin
            // Track Column
            if (col_count == LINE_WIDTH - 1) begin
                col_count <= 8'd0;
                // Track Row
                if (row_count == FRAME_HEIGHT - 1) begin
                    row_count <= 7'd0;
                end else begin
                    row_count <= row_count + 7'd1;
                end
            end else begin
                col_count <= col_count + 8'd1;
            end

            // Window is valid once 2 full lines + 2 pixels are buffered
            window_valid <= (row_count >= 7'd2) && (col_count >= 8'd2);
        end else if (!enable) begin
            window_valid <= 1'b0;
        end
    end

    // -------------------------------------------------------------------------
    // Arithmetic Datapath: Mode 0 - Sobel Edge Detection
    // Gx Kernel: [-1  0  +1]       Gy Kernel: [-1 -2 -1]
    //            [-2  0  +2]                  [ 0  0  0]
    //            [-1  0  +1]                  [+1 +2 +1]
    // -------------------------------------------------------------------------
    wire [10:0] gx_pos = p02 + (p12 << 1) + p22;
    wire [10:0] gx_neg = p00 + (p10 << 1) + p20;
    wire signed [11:0] gx_diff = $signed({1'b0, gx_pos}) - $signed({1'b0, gx_neg});
    wire [10:0] abs_gx = (gx_diff < 0) ? (-gx_diff) : gx_diff;

    wire [10:0] gy_pos = p20 + (p21 << 1) + p22;
    wire [10:0] gy_neg = p00 + (p01 << 1) + p02;
    wire signed [11:0] gy_diff = $signed({1'b0, gy_pos}) - $signed({1'b0, gy_neg});
    wire [10:0] abs_gy = (gy_diff < 0) ? (-gy_diff) : gy_diff;

    wire [11:0] sobel_gradient = abs_gx + abs_gy;
    wire [7:0]  sobel_pixel    = (sobel_gradient >= {4'd0, edge_threshold}) ? 8'hFF : 8'h00;

    // -------------------------------------------------------------------------
    // Arithmetic Datapath: Mode 1 - Gaussian Noise Smoothing (Low-Pass Filter)
    // Kernel: 1/16 * [1  2  1]
    //                [2  4  2]
    //                [1  2  1]
    // -------------------------------------------------------------------------
    wire [11:0] gauss_sum = p00 + (p01 << 1) + p02 +
                            (p10 << 1) + (p11 << 2) + (p12 << 1) +
                            p20 + (p21 << 1) + p22;
    wire [7:0]  gauss_pixel = gauss_sum[11:4]; // Division by 16 via shift

    // -------------------------------------------------------------------------
    // Arithmetic Datapath: Mode 2 - Dynamic Inversion (255 - p11)
    // -------------------------------------------------------------------------
    wire [7:0] invert_pixel = 8'd255 - p11;

    // -------------------------------------------------------------------------
    // Arithmetic Datapath: Mode 3 - Pass-Through (Center Pixel p11)
    // -------------------------------------------------------------------------
    wire [7:0] pass_pixel = p11;

    // -------------------------------------------------------------------------
    // Pipelined Output Stage (1 Clock Cycle Latency)
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            pixel_valid_out <= 1'b0;
            pixel_out       <= 8'd0;
        end else if (enable) begin
            pixel_valid_out <= window_valid && pixel_valid_in;

            case (filter_mode)
                2'b00:   pixel_out <= sobel_pixel;
                2'b01:   pixel_out <= gauss_pixel;
                2'b10:   pixel_out <= invert_pixel;
                2'b11:   pixel_out <= pass_pixel;
                default: pixel_out <= sobel_pixel;
            endcase
        end else begin
            pixel_valid_out <= 1'b0;
            pixel_out       <= 8'd0;
        end
    end

    // -------------------------------------------------------------------------
    // Streaming Protocol & Datapath Verification Assertions
    // -------------------------------------------------------------------------
    `include "conv2d_assert.vh"

endmodule
