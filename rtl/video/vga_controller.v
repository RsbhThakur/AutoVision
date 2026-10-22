// ==============================================================================
// AutoVision-RISC-V: 640x480 @ 60Hz VGA Timing Controller
// Module: vga_controller.v
// Work Package: [WP-11][VIDEO] (Issue #11), [WP-15][SOC]
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Industry-standard VESA 640x480 @ 60Hz timing generator producing horizontal
// and vertical synchronization pulses, blanking periods, and raster coordinates.
//
// Timing Specifications (25.175 MHz / 25.0 MHz Pixel Clock):
//   - Horizontal: 640 active + 16 front porch + 96 sync + 48 back porch = 800 clocks
//   - Vertical  : 480 active + 10 front porch + 2 sync + 33 back porch = 525 lines
//   - Sync polarities: Active-low HSYNC, Active-low VSYNC
// ==============================================================================

`timescale 1ns / 1ps

module vga_controller (
    input  wire        clk_vga,      // 25.0 MHz / 25.175 MHz pixel clock
    input  wire        reset_n,      // Active-low synchronous reset
    output reg         hsync,        // Active-low horizontal sync
    output reg         vsync,        // Active-low vertical sync
    output reg         video_active, // Active video display enable
    output reg  [9:0]  pixel_x,      // Screen X coordinate [0..639]
    output reg  [9:0]  pixel_y,      // Screen Y coordinate [0..479]
    output reg         frame_tick    // Single-cycle strobe at start of each frame
);

    // -------------------------------------------------------------------------
    // VESA 640x480 @ 60Hz Timing Constants
    // -------------------------------------------------------------------------
    localparam H_ACTIVE      = 640;
    localparam H_FRONT_PORCH = 16;
    localparam H_SYNC        = 96;
    localparam H_BACK_PORCH  = 48;
    localparam H_TOTAL       = H_ACTIVE + H_FRONT_PORCH + H_SYNC + H_BACK_PORCH; // 800

    localparam V_ACTIVE      = 480;
    localparam V_FRONT_PORCH = 10;
    localparam V_SYNC        = 2;
    localparam V_BACK_PORCH  = 33;
    localparam V_TOTAL       = V_ACTIVE + V_FRONT_PORCH + V_SYNC + V_BACK_PORCH; // 525

    // -------------------------------------------------------------------------
    // Raster Scan Counters
    // -------------------------------------------------------------------------
    reg [9:0] h_count;
    reg [9:0] v_count;

    always @(posedge clk_vga or negedge reset_n) begin
        if (!reset_n) begin
            h_count      <= 10'd0;
            v_count      <= 10'd0;
            hsync        <= 1'b1;
            vsync        <= 1'b1;
            video_active <= 1'b0;
            pixel_x      <= 10'd0;
            pixel_y      <= 10'd0;
            frame_tick   <= 1'b0;
        end else begin
            // Horizontal raster counter
            if (h_count == H_TOTAL - 1) begin
                h_count <= 10'd0;
                // Vertical line counter
                if (v_count == V_TOTAL - 1) begin
                    v_count    <= 10'd0;
                    frame_tick <= 1'b1; // New frame beginning
                end else begin
                    v_count    <= v_count + 1'b1;
                    frame_tick <= 1'b0;
                end
            end else begin
                h_count    <= h_count + 1'b1;
                frame_tick <= 1'b0;
            end

            // Active-low HSYNC generation: pulses low during H_SYNC region
            hsync <= ~((h_count >= (H_ACTIVE + H_FRONT_PORCH)) && 
                       (h_count <  (H_ACTIVE + H_FRONT_PORCH + H_SYNC)));

            // Active-low VSYNC generation: pulses low during V_SYNC region
            vsync <= ~((v_count >= (V_ACTIVE + V_FRONT_PORCH)) && 
                       (v_count <  (V_ACTIVE + V_FRONT_PORCH + V_SYNC)));

            // Active video display window gating
            video_active <= (h_count < H_ACTIVE) && (v_count < V_ACTIVE);

            // Output visible coordinate assignments
            pixel_x <= (h_count < H_ACTIVE) ? h_count : 10'd0;
            pixel_y <= (v_count < V_ACTIVE) ? v_count : 10'd0;
        end
    end

endmodule
