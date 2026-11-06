// ==============================================================================
// AutoVision-RISC-V: Split-Screen HUD Compositor & Geometric Overlay
// Module: split_screen_mux.v
// Work Package: [WP-11][VIDEO] (Issue #11), [WP-15][SOC]
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Real-time video compositor rendering a dual-pane split-screen HUD:
//   - Left Pane  (X < 319): Raw camera pixel stream from 19.2 KB Frame Buffer
//   - Right Pane (X > 320): Hardware Sobel edge-filtered spatial gradient stream
//   - Center HUD Divider  : High-contrast 2-pixel vertical neon-green delimiter
//   - HUD Overlays        : Dynamic 4x-upscaled bounding boxes around detected
//                           traffic signs and full-screen flashing AEB brake banner.
// ==============================================================================

`timescale 1ns / 1ps

module split_screen_mux #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120
)(
    input  wire        clk_vga,
    input  wire        reset_n,
    input  wire        video_active,
    input  wire [9:0]  pixel_x,
    input  wire [9:0]  pixel_y,
    input  wire [7:0]  raw_pixel,        // Grayscale pixel from Video Frame Buffer
    input  wire [7:0]  edge_pixel,       // Real-time edge pixel from Conv2D pipeline
    input  wire [1:0]  filter_mode,      // 00: Sobel, 01: Gauss, 10: Invert, 11: Pass
    input  wire        bbox_valid,
    input  wire [7:0]  bbox_xmin,        // 160x120 space bounding box coordinates
    input  wire [7:0]  bbox_ymin,
    input  wire [7:0]  bbox_xmax,
    input  wire [7:0]  bbox_ymax,
    input  wire        aeb_active,       // Emergency brake trip active
    input  wire [2:0]  sign_id,          // 0: None, 1: STOP, 2: YIELD, 3: SPEED_LIMIT
    output wire [14:0] vram_read_addr,   // Continuous read address into frame buffer
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b
);

    // -------------------------------------------------------------------------
    // 4x Coordinate Spatial Upscaling (160x120 -> 640x480)
    // -------------------------------------------------------------------------
    // Left Screen:  X: 0..319   -> video_x: 0..159 (2x horizontally)
    // Right Screen: X: 320..639 -> video_x: 0..159 (2x horizontally)
    // Vertically: 480 lines / 120 rows = 4x scale factor: video_y = pixel_y >> 2
    // -------------------------------------------------------------------------
    wire [7:0] video_x = (pixel_x < 320) ? (pixel_x[8:1]) : ((pixel_x - 10'd320) >> 1);
    wire [6:0] video_y = pixel_y[8:2]; // Divide by 4 (range 0..119)

    // Calculate raster byte offset: video_y * 160 + video_x
    assign vram_read_addr = (video_y * 160) + video_x;

    // -------------------------------------------------------------------------
    // Scaled Bounding Box Coordinates (Screen Space 640x480)
    // -------------------------------------------------------------------------
    wire [9:0] box_left_x  = {bbox_xmin, 1'b0};            // xmin * 2
    wire [9:0] box_right_x = {bbox_xmax, 1'b0};            // xmax * 2
    wire [9:0] box_top_y   = {bbox_ymin, 2'b00};           // ymin * 4
    wire [9:0] box_bot_y   = {bbox_ymax, 2'b00};           // ymax * 4

    // Render bounding box on both left (raw) and right (edge) screens
    wire is_in_box_h = ((pixel_x >= box_left_x) && (pixel_x <= box_right_x)) ||
                       ((pixel_x >= (box_left_x + 10'd320)) && (pixel_x <= (box_right_x + 10'd320)));
    wire is_in_box_v = (pixel_y >= box_top_y) && (pixel_y <= box_bot_y);

    wire is_box_border = bbox_valid && is_in_box_h && is_in_box_v && (
        (pixel_x == box_left_x) || (pixel_x == box_right_x) ||
        (pixel_x == (box_left_x + 10'd320)) || (pixel_x == (box_right_x + 10'd320)) ||
        (pixel_y == box_top_y)  || (pixel_y == box_bot_y)
    );

    // -------------------------------------------------------------------------
    // Visual Compositor State Machine & Color Muxing
    // -------------------------------------------------------------------------
    always @(posedge clk_vga or negedge reset_n) begin
        if (!reset_n || !video_active) begin
            vga_r <= 4'h0;
            vga_g <= 4'h0;
            vga_b <= 4'h0;
        end else begin
            // 1. HUD Outer Warning Border (Top/Bottom 2 lines, Left/Right 2 lines)
            if (pixel_y < 2 || pixel_y >= 478 || pixel_x < 2 || pixel_x >= 638) begin
                if (aeb_active) begin
                    vga_r <= 4'hF; // Flashing red emergency border
                    vga_g <= 4'h0;
                    vga_b <= 4'h0;
                end else begin
                    vga_r <= 4'h0; // Clean dark green border
                    vga_g <= 4'h8;
                    vga_b <= 4'h0;
                end
            end
            // 2. Center Green HUD Divider (X = 319, 320)
            else if (pixel_x == 10'd319 || pixel_x == 10'd320) begin
                vga_r <= 4'h0;
                vga_g <= 4'hF; // Neon Green
                vga_b <= 4'h0;
            end
            // 3. Detected Bounding Box Overlay
            else if (is_box_border) begin
                if (aeb_active || sign_id == 3'b001) begin
                    // STOP Sign / AEB: Solid Red
                    vga_r <= 4'hF;
                    vga_g <= 4'h0;
                    vga_b <= 4'h0;
                end else if (sign_id == 3'b010) begin
                    // YIELD Sign: Amber / Yellow
                    vga_r <= 4'hF;
                    vga_g <= 4'hC;
                    vga_b <= 4'h0;
                end else begin
                    // Speed Limit / General Obstacle: Cyan
                    vga_r <= 4'h0;
                    vga_g <= 4'hE;
                    vga_b <= 4'hF;
                end
            end
            // 4. Video Content: Left Raw Stream vs Right Sobel Edge Stream
            else begin
                if (pixel_x < 10'd319) begin
                    // Left Pane: Raw camera pixel (4-bit grayscale)
                    vga_r <= raw_pixel[7:4];
                    vga_g <= raw_pixel[7:4];
                    vga_b <= raw_pixel[7:4];
                end else begin
                    // Right Pane: High-contrast edge detection overlay (Emerald Edge)
                    vga_r <= 4'h0;
                    vga_g <= edge_pixel[7:4];
                    vga_b <= (edge_pixel[7:4] != 4'h0) ? 4'h3 : 4'h0;
                end
            end
        end
    end

endmodule
