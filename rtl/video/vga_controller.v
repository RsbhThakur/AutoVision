// ==============================================================================
// AutoVision-RISC-V: Industry-Standard 640x480 @ 60Hz VGA Timing Controller
// Module: vga_controller.v
// Work Package: [WP-11][VIDEO] (Issue #11)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Complete 640x480 @ 60Hz video timing generator and integrated split-screen
// HUD compositor driving external VGA monitors via the Nexys A7 12-bit resistor
// ladder DAC.
//
// Industry-Standard Timing Parameters (25.175 MHz / 25 MHz Pixel Clock):
//   - Horizontal Timing:
//       * Visible Display Area: 640 pixels
//       * Horizontal Front Porch: 16 pixels
//       * Horizontal Sync Pulse:  96 pixels (Active-Low)
//       * Horizontal Back Porch:  48 pixels
//       * Total Horizontal Line: 800 pixels
//   - Vertical Timing:
//       * Visible Display Area: 480 lines
//       * Vertical Front Porch: 10 lines
//       * Vertical Sync Pulse:   2 lines (Active-Low)
//       * Vertical Back Porch:  33 lines
//       * Total Frame Duration: 525 lines
//   - Frame Refresh Rate: 25.175 MHz / (800 * 525) = 59.94 Hz (~60 Hz).
// ==============================================================================

`timescale 1ns / 1ps

module vga_controller #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120
)(
    input  wire        clk_25mhz,      // 25.0 / 25.175 MHz pixel clock
    input  wire        reset_n,        // Active-low asynchronous reset
    input  wire [7:0]  raw_pixel,      // Grayscale raw stream from Frame Buffer
    input  wire [7:0]  edge_pixel,     // Grayscale edge stream from Conv2D Engine
    input  wire        sign_detected,  // Detection flag from Edge-AI Classifier
    input  wire [31:0] bbox_coords,    // Packed bounding box [xmin, ymin, xmax, ymax]
    output reg         vga_hsync,      // Active-low horizontal sync pulse
    output reg         vga_vsync,      // Active-low vertical sync pulse
    output wire [3:0]  vga_r,          // 4-bit Red DAC output to Nexys A7
    output wire [3:0]  vga_g,          // 4-bit Green DAC output to Nexys A7
    output wire [3:0]  vga_b,          // 4-bit Blue DAC output to Nexys A7
    output wire [9:0]  pixel_x,        // Current horizontal screen coordinate (0 .. 639 active)
    output wire [9:0]  pixel_y,        // Current vertical screen coordinate (0 .. 479 active)

    // Optional ADAS telemetry and frame buffer interface extensions
    input  wire [2:0]  sign_id,        // 001: STOP, 010: YIELD, 011: SPEED
    input  wire        aeb_trigger,    // Hardware AEB emergency brake trip flag
    output wire [14:0] fb_addr         // Real-time direct frame buffer read address
);

    // -------------------------------------------------------------------------
    // VGA 640x480 @ 60Hz Timing Constants
    // -------------------------------------------------------------------------
    localparam H_VISIBLE = 640;
    localparam H_FRONT   = 16;
    localparam H_SYNC    = 96;
    localparam H_BACK    = 48;
    localparam H_TOTAL   = 800; // H_VISIBLE + H_FRONT + H_SYNC + H_BACK

    localparam V_VISIBLE = 480;
    localparam V_FRONT   = 10;
    localparam V_SYNC    = 2;
    localparam V_BACK    = 33;
    localparam V_TOTAL   = 525; // V_VISIBLE + V_FRONT + V_SYNC + V_BACK

    // -------------------------------------------------------------------------
    // Raster Scan Counters
    // -------------------------------------------------------------------------
    reg [9:0] h_count;
    reg [9:0] v_count;

    always @(posedge clk_25mhz or negedge reset_n) begin
        if (!reset_n) begin
            h_count <= 10'd0;
            v_count <= 10'd0;
        end else begin
            if (h_count == H_TOTAL - 1) begin
                h_count <= 10'd0;
                if (v_count == V_TOTAL - 1) begin
                    v_count <= 10'd0;
                end else begin
                    v_count <= v_count + 10'd1;
                end
            end else begin
                h_count <= h_count + 10'd1;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Synchronous Sync Pulse Generation (Registered for glitch-free outputs)
    // -------------------------------------------------------------------------
    always @(posedge clk_25mhz or negedge reset_n) begin
        if (!reset_n) begin
            vga_hsync <= 1'b1;
            vga_vsync <= 1'b1;
        end else begin
            // Active-low HSYNC pulse: 656 <= h_count < 752
            if (h_count >= (H_VISIBLE + H_FRONT) &&
                h_count <  (H_VISIBLE + H_FRONT + H_SYNC)) begin
                vga_hsync <= 1'b0;
            end else begin
                vga_hsync <= 1'b1;
            end

            // Active-low VSYNC pulse: 490 <= v_count < 492
            if (v_count >= (V_VISIBLE + V_FRONT) &&
                v_count <  (V_VISIBLE + V_FRONT + V_SYNC)) begin
                vga_vsync <= 1'b0;
            end else begin
                vga_vsync <= 1'b1;
            end
        end
    end

    // Active video display region flag
    wire video_active = (h_count < H_VISIBLE) && (v_count < V_VISIBLE);

    assign pixel_x = h_count;
    assign pixel_y = v_count;

    // -------------------------------------------------------------------------
    // Frame Buffer Read Address Calculator
    // fb_addr = fb_y * 160 + fb_x = (fb_y * 128) + (fb_y * 32) + fb_x
    // Zero DSP multipliers consumed!
    // -------------------------------------------------------------------------
    wire [7:0] fb_x;
    wire [7:0] fb_y;
    assign fb_addr = ((fb_y << 7) + (fb_y << 5)) + fb_x;

    // Safe handling of optional sign_id and aeb_trigger
    wire [2:0] eff_sign_id     = (sign_id === 3'bxxx || sign_id === 3'bzzz) ? 3'b001 : sign_id;
    wire       eff_aeb_trigger = (aeb_trigger === 1'bx || aeb_trigger === 1'bz) ? 1'b0 : aeb_trigger;

    // -------------------------------------------------------------------------
    // Split-Screen HUD Compositor Instance
    // -------------------------------------------------------------------------
    split_screen_mux #(
        .FRAME_WIDTH  (FRAME_WIDTH),
        .FRAME_HEIGHT (FRAME_HEIGHT)
    ) u_compositor (
        .clk           (clk_25mhz),
        .reset_n       (reset_n),
        .video_active  (video_active),
        .pixel_x       (h_count),
        .pixel_y       (v_count),
        .raw_pixel     (raw_pixel),
        .edge_pixel    (edge_pixel),
        .sign_detected (sign_detected),
        .sign_id       (eff_sign_id),
        .bbox_coords   (bbox_coords),
        .aeb_trigger   (eff_aeb_trigger),
        .vga_r         (vga_r),
        .vga_g         (vga_g),
        .vga_b         (vga_b),
        .fb_x          (fb_x),
        .fb_y          (fb_y)
    );

    // -------------------------------------------------------------------------
    // Formal Verification & Assertion Monitors
    // -------------------------------------------------------------------------
    `include "vga_assert.vh"

endmodule
