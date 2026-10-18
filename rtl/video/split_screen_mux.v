// ==============================================================================
// AutoVision-RISC-V: Split-Screen HUD Compositor Engine
// Module: split_screen_mux.v
// Work Package: [WP-11][VIDEO] (Issue #11)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Real-time split-screen video compositor and ADAS Heads-Up Display (HUD) engine:
//   1. Split Screen Multiplexing:
//        - Left Half  (X < 320):  Renders raw incoming camera grayscale stream.
//        - Right Half (X >= 320): Renders real-time Sobel edge-detected stream.
//        - Center Boundary (X == 319 or 320): High-visibility green vertical divider.
//   2. 4x4 Coordinate Upscaling:
//        - Converts VGA raster coordinates (640x480) to frame buffer coordinates (160x120).
//   3. Bounding Box HUD Overlay:
//        - Highlights detected traffic obstacles/signs with color-coded bounding boxes.
//   4. Video Blanking Enforcement:
//        - Forces strictly 12'h000 during horizontal and vertical blanking.
// ==============================================================================

`timescale 1ns / 1ps

module split_screen_mux #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        video_active,
    input  wire [9:0]  pixel_x,        // 0 .. 639 active
    input  wire [9:0]  pixel_y,        // 0 .. 479 active
    input  wire [7:0]  raw_pixel,      // 8-bit raw grayscale pixel
    input  wire [7:0]  edge_pixel,     // 8-bit edge-detected pixel
    input  wire        sign_detected,
    input  wire [2:0]  sign_id,        // 001: STOP, 010: YIELD, 011: SPEED
    input  wire [31:0] bbox_coords,    // [xmin(8b), ymin(8b), xmax(8b), ymax(8b)]
    input  wire        aeb_trigger,    // High when AEB emergency brake tripped
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b,
    output wire [7:0]  fb_x,
    output wire [7:0]  fb_y
);

    // -------------------------------------------------------------------------
    // Coordinate Upscaling & Mapping Logic (160x120 -> 640x480)
    // -------------------------------------------------------------------------
    assign fb_x = (pixel_x < 10'd320) ? pixel_x[8:1] : (pixel_x - 10'd320) >> 1;
    assign fb_y = pixel_y[9:2];

    // Unpack bounding box coordinates in 160x120 space
    wire [7:0] bbox_xmin = bbox_coords[31:24];
    wire [7:0] bbox_ymin = bbox_coords[23:16];
    wire [7:0] bbox_xmax = bbox_coords[15:8];
    wire [7:0] bbox_ymax = bbox_coords[7:0];

    // Check if current coordinate is on bounding box perimeter (thickness 2 in frame space)
    wire is_bbox_h = (fb_x >= bbox_xmin && fb_x <= bbox_xmax) &&
                     ((fb_y == bbox_ymin) || (fb_y == bbox_ymin + 1) ||
                      (fb_y == bbox_ymax) || (fb_y == bbox_ymax - 1));

    wire is_bbox_v = (fb_y >= bbox_ymin && fb_y <= bbox_ymax) &&
                     ((fb_x == bbox_xmin) || (fb_x == bbox_xmin + 1) ||
                      (fb_x == bbox_xmax) || (fb_x == bbox_xmax - 1));

    wire on_bbox = sign_detected && (is_bbox_h || is_bbox_v);

    // Center divider line check (width 2 pixels at X = 319 and 320)
    wire on_divider = (pixel_x == 10'd319 || pixel_x == 10'd320);

    // AEB Warning Banner check (top/bottom 6 pixel red border when tripped)
    wire on_aeb_banner = aeb_trigger && (pixel_y < 10'd6 || pixel_y >= 10'd474);

    // -------------------------------------------------------------------------
    // Combinational Pixel Color Generator
    // -------------------------------------------------------------------------
    reg [3:0] r_comb;
    reg [3:0] g_comb;
    reg [3:0] b_comb;

    always @(*) begin
        if (!video_active) begin
            r_comb = 4'b0000;
            g_comb = 4'b0000;
            b_comb = 4'b0000;
        end else if (on_aeb_banner) begin
            r_comb = 4'hF;
            g_comb = 4'h0;
            b_comb = 4'h0;
        end else if (on_divider) begin
            r_comb = 4'h0;
            g_comb = 4'hF;
            b_comb = 4'h0;
        end else if (on_bbox) begin
            case (sign_id)
                3'b001: begin // STOP Sign: Bright Red
                    r_comb = 4'hF;
                    g_comb = 4'h0;
                    b_comb = 4'h0;
                end
                3'b010: begin // YIELD Sign: Amber / Yellow
                    r_comb = 4'hF;
                    g_comb = 4'hD;
                    b_comb = 4'h0;
                end
                3'b011: begin // SPEED LIMIT Sign: Cyan
                    r_comb = 4'h0;
                    g_comb = 4'hE;
                    b_comb = 4'hF;
                end
                default: begin // Generic Obstacle: Magenta
                    r_comb = 4'hF;
                    g_comb = 4'h0;
                    b_comb = 4'hF;
                end
            endcase
        end else if (pixel_x < 10'd320) begin
            r_comb = raw_pixel[7:4];
            g_comb = raw_pixel[7:4];
            b_comb = raw_pixel[7:4];
        end else begin
            if (edge_pixel > 8'd0) begin
                r_comb = 4'h0;
                g_comb = edge_pixel[7:4];
                b_comb = edge_pixel[7:4];
            end else begin
                r_comb = 4'h0;
                g_comb = 4'h0;
                b_comb = 4'h0;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Synchronous Registered Output Pipeline
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            vga_r <= 4'b0000;
            vga_g <= 4'b0000;
            vga_b <= 4'b0000;
        end else begin
            vga_r <= r_comb;
            vga_g <= g_comb;
            vga_b <= b_comb;
        end
    end

endmodule
