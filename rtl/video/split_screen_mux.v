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
    // For Split Screen:
    // Left half (0..319) maps to all 160 horizontal pixels via (pixel_x >> 1)
    // Right half (320..639) maps to all 160 horizontal pixels via ((pixel_x - 320) >> 1)
    // Vertical coordinate maps via (pixel_y >> 2) (120 lines * 4 = 480 lines)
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

    // AEB Warning Banner check (top/bottom 4 pixel red border when tripped)
    wire on_aeb_banner = aeb_trigger && (pixel_y < 10'd6 || pixel_y >= 10'd474);

    // -------------------------------------------------------------------------
    // Synchronous Pipelined Pixel Compositor
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            vga_r <= 4'b0000;
            vga_g <= 4'b0000;
            vga_b <= 4'b0000;
        end else begin
            if (!video_active) begin
                // Strict zero-light emission during blanking periods
                vga_r <= 4'b0000;
                vga_g <= 4'b0000;
                vga_b <= 4'b0000;
            end else if (on_aeb_banner) begin
                // Flashing red emergency brake alert banner
                vga_r <= 4'hF;
                vga_g <= 4'h0;
                vga_b <= 4'h0;
            end else if (on_divider) begin
                // High-visibility green split-screen divider line
                vga_r <= 4'h0;
                vga_g <= 4'hF;
                vga_b <= 4'h0;
            end else if (on_bbox) begin
                // Bounding box HUD colors based on sign type
                case (sign_id)
                    3'b001: begin // STOP Sign: Bright Red
                        vga_r <= 4'hF;
                        vga_g <= 4'h0;
                        vga_b <= 4'h0;
                    end
                    3'b010: begin // YIELD Sign: Amber / Yellow
                        vga_r <= 4'hF;
                        vga_g <= 4'hD;
                        vga_b <= 4'h0;
                    end
                    3'b011: begin // SPEED LIMIT Sign: Cyan
                        vga_r <= 4'h0;
                        vga_g <= 4'hE;
                        vga_b <= 4'hF;
                    end
                    default: begin // Generic Obstacle: Magenta
                        vga_r <= 4'hF;
                        vga_g <= 4'h0;
                        vga_b <= 4'hF;
                    end
                endcase
            end else if (pixel_x < 10'd320) begin
                // Left Half: Raw Grayscale Video Stream
                vga_r <= raw_pixel[7:4];
                vga_g <= raw_pixel[7:4];
                vga_b <= raw_pixel[7:4];
            end else begin
                // Right Half: Real-time Sobel Edge Detection Stream
                // Display edges in high-contrast cyan/green or white
                if (edge_pixel > 8'd0) begin
                    vga_r <= 4'h0;
                    vga_g <= edge_pixel[7:4];
                    vga_b <= edge_pixel[7:4];
                end else begin
                    vga_r <= 4'h0;
                    vga_g <= 4'h0;
                    vga_b <= 4'h0;
                end
            end
        end
    end

endmodule
