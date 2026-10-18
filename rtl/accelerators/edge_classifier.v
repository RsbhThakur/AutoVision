// ==============================================================================
// AutoVision-RISC-V: Edge-AI Geometric Traffic Sign & Obstacle Classifier
// Module: edge_classifier.v
// Work Package: [WP-12][ACCEL] (Issue #12)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Real-time spatial feature extractor and geometric shape classifier for
// autonomous vehicle perception (ADAS). Analyzes edge pixel streams from Conv2D:
//   1. Dynamic Bounding Box & Region of Interest (ROI) Tracker
//   2. 4-Quadrant Spatial Edge Density Accumulator (Q1, Q2, Q3, Q4)
//   3. Geometric Shape Classifier:
//        - Octagon (STOP Sign):      sign_id = 3'b001
//        - Triangle (YIELD Sign):    sign_id = 3'b010
//        - Circle (Speed Limit):     sign_id = 3'b011
//   4. Direct Hardware Autonomous Emergency Braking (AEB) Trip Circuit:
//        - Sub-frame reaction time (<16.6 ms) for immediate brake actuation.
// ==============================================================================

`timescale 1ns / 1ps

module edge_classifier #(
    parameter FRAME_WIDTH  = 160,
    parameter FRAME_HEIGHT = 120,
    parameter MIN_EDGES    = 24,       // Minimum active edges to declare a valid sign
    parameter AEB_Y_ROI    = 60        // Lower half boundary for forward path collision
)(
    input  wire        clk,            // 25.0 MHz video processing clock
    input  wire        reset_n,        // Active-low asynchronous reset
    input  wire        pixel_valid,    // Valid pixel strobe from Conv2D pipeline
    input  wire        pixel_is_edge,  // Binary edge pixel flag (|G| >= threshold)
    input  wire [7:0]  pixel_x,        // Coordinate X [0 .. 159]
    input  wire [7:0]  pixel_y,        // Coordinate Y [0 .. 119]
    input  wire        frame_start,    // Pulse indicating beginning of a new frame
    input  wire        aeb_clear,      // Optional synchronous software AEB clear strobe
    output reg  [2:0]  sign_id,        // 000: None, 001: STOP, 010: YIELD, 011: SPEED
    output reg  [7:0]  confidence,     // 0 .. 255 detection confidence score
    output reg         bbox_valid,     // High when valid bounding box is calculated
    output reg  [31:0] bbox_coords,    // [xmin(8b), ymin(8b), xmax(8b), ymax(8b)]
    output reg         aeb_trigger,    // Direct hardware autonomous emergency brake interlock
    output reg  [19:0] aeb_latency_cycles // Real-time hardware trip cycle counter (<415,000 cycles)
);

    // -------------------------------------------------------------------------
    // Active Frame Accumulators & Tracking Registers
    // -------------------------------------------------------------------------
    reg [7:0]  curr_xmin;
    reg [7:0]  curr_xmax;
    reg [7:0]  curr_ymin;
    reg [7:0]  curr_ymax;
    reg [15:0] curr_edge_count;
    reg [15:0] curr_q1;
    reg [15:0] curr_q2;
    reg [15:0] curr_q3;
    reg [15:0] curr_q4;
    reg [15:0] curr_lower_roi_edges;
    reg [15:0] curr_chamfer_edges;

    // Running frame midpoints
    wire [7:0] x_mid = (curr_xmin + curr_xmax) >> 1;
    wire [7:0] y_mid = (curr_ymin + curr_ymax) >> 1;

    // -------------------------------------------------------------------------
    // Frame Streaming Feature Extraction Process
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            curr_xmin            <= 8'd159;
            curr_xmax            <= 8'd0;
            curr_ymin            <= 8'd119;
            curr_ymax            <= 8'd0;
            curr_edge_count      <= 16'd0;
            curr_q1              <= 16'd0;
            curr_q2              <= 16'd0;
            curr_q3              <= 16'd0;
            curr_q4              <= 16'd0;
            curr_lower_roi_edges <= 16'd0;
            curr_chamfer_edges   <= 16'd0;
        end else begin
            if (frame_start) begin
                // Reset accumulators for next frame
                curr_xmin            <= 8'd159;
                curr_xmax            <= 8'd0;
                curr_ymin            <= 8'd119;
                curr_ymax            <= 8'd0;
                curr_edge_count      <= 16'd0;
                curr_q1              <= 16'd0;
                curr_q2              <= 16'd0;
                curr_q3              <= 16'd0;
                curr_q4              <= 16'd0;
                curr_lower_roi_edges <= 16'd0;
                curr_chamfer_edges   <= 16'd0;
            end else if (pixel_valid && pixel_is_edge) begin
                curr_edge_count <= curr_edge_count + 16'd1;

                // Expand Bounding Box
                if (pixel_x < curr_xmin) curr_xmin <= pixel_x;
                if (pixel_x > curr_xmax) curr_xmax <= pixel_x;
                if (pixel_y < curr_ymin) curr_ymin <= pixel_y;
                if (pixel_y > curr_ymax) curr_ymax <= pixel_y;

                // Partition into 4 Quadrants
                if (pixel_x < 8'd80 && pixel_y < 8'd60) begin
                    curr_q1 <= curr_q1 + 16'd1;
                end else if (pixel_x >= 8'd80 && pixel_y < 8'd60) begin
                    curr_q2 <= curr_q2 + 16'd1;
                end else if (pixel_x < 8'd80 && pixel_y >= 8'd60) begin
                    curr_q3 <= curr_q3 + 16'd1;
                end else begin
                    curr_q4 <= curr_q4 + 16'd1;
                end

                // Track forward collision risk in lower ROI (Y >= 60)
                if (pixel_y >= AEB_Y_ROI) begin
                    curr_lower_roi_edges <= curr_lower_roi_edges + 16'd1;
                end

                // Track corner chamfers (diagonal cuts typical of octagons)
                // Diagonal check: |(X - 80)| + |(Y - 60)|
                if ((pixel_x < 8'd65 || pixel_x > 8'd95) &&
                    (pixel_y < 8'd45 || pixel_y > 8'd75)) begin
                    curr_chamfer_edges <= curr_chamfer_edges + 16'd1;
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // Geometric Shape Classification & Decision Logic (Evaluated on Frame End)
    // -------------------------------------------------------------------------
    wire [7:0] width  = (curr_xmax >= curr_xmin) ? (curr_xmax - curr_xmin) : 8'd0;
    wire [7:0] height = (curr_ymax >= curr_ymin) ? (curr_ymax - curr_ymin) : 8'd0;
    wire [7:0] aspect_diff = (width > height) ? (width - height) : (height - width);

    // Quadrant sums
    wire [15:0] top_half = curr_q1 + curr_q2;
    wire [15:0] bot_half = curr_q3 + curr_q4;
    wire [15:0] lft_half = curr_q1 + curr_q3;
    wire [15:0] rgt_half = curr_q2 + curr_q4;

    wire [15:0] tb_diff = (top_half > bot_half) ? (top_half - bot_half) : (bot_half - top_half);
    wire [15:0] lr_diff = (lft_half > rgt_half) ? (lft_half - rgt_half) : (rgt_half - lft_half);

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sign_id     <= 3'b000;
            confidence  <= 8'h00;
            bbox_valid  <= 1'b0;
            bbox_coords <= 32'h00000000;
        end else if (frame_start) begin
            if (curr_edge_count >= MIN_EDGES && width >= 8'd8 && height >= 8'd8) begin
                bbox_valid  <= 1'b1;
                bbox_coords <= {curr_xmin, curr_ymin, curr_xmax, curr_ymax};

                // Shape Classification:
                // Case A: Triangle (YIELD Sign - Heavy bottom base or apex at top)
                if (bot_half >= (top_half + (top_half >> 1)) ||
                    top_half >= (bot_half + (bot_half >> 1))) begin
                    sign_id    <= 3'b010; // SIGN_YIELD
                    confidence <= 8'd220;
                end
                // Case B: Octagon (STOP Sign - Chamfered corners with 4-quadrant balance)
                else if (aspect_diff <= 8'd12 && curr_chamfer_edges >= 16'd12 &&
                         tb_diff <= (curr_edge_count >> 2) && lr_diff <= (curr_edge_count >> 2)) begin
                    sign_id    <= 3'b001; // SIGN_STOP
                    confidence <= 8'd245;
                end
                // Case C: Circle (Speed Limit Sign - Uniform radial balance, low aspect diff)
                else if (aspect_diff <= 8'd10 &&
                         tb_diff <= (curr_edge_count >> 2) && lr_diff <= (curr_edge_count >> 2)) begin
                    sign_id    <= 3'b011; // SIGN_SPEED_LIMIT
                    confidence <= 8'd230;
                end
                // Case D: Generic Road Obstacle
                else begin
                    sign_id    <= 3'b000;
                    confidence <= 8'd128;
                end
            end else begin
                // No sign or insufficient edges (clean roadway)
                sign_id     <= 3'b000;
                confidence  <= 8'h00;
                bbox_valid  <= 1'b0;
                bbox_coords <= 32'h00000000;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Hardware Autonomous Emergency Braking (AEB) Trip Circuit
    // Instantaneous Sub-Frame Activation (<16.6 ms)
    // -------------------------------------------------------------------------
    reg [19:0] frame_cycle_timer;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            frame_cycle_timer  <= 20'd0;
            aeb_latency_cycles <= 20'd0;
            aeb_trigger        <= 1'b0;
        end else begin
            if (frame_start) begin
                frame_cycle_timer <= 20'd0;
            end else begin
                frame_cycle_timer <= frame_cycle_timer + 20'd1;
            end

            // Software synchronous clear
            if (aeb_clear) begin
                aeb_trigger <= 1'b0;
            end
            // 1. Direct real-time trip: if a significant obstacle cluster is
            //    detected in the lower ROI (Y >= 60) during the ongoing frame:
            else if (curr_lower_roi_edges >= 16'd60) begin
                if (!aeb_trigger) begin
                    aeb_latency_cycles <= frame_cycle_timer;
                end
                aeb_trigger <= 1'b1;
            end
            // 2. Immediate trip on classified STOP sign in vehicle forward path:
            else if (sign_id == 3'b001 && bbox_valid && curr_ymax >= AEB_Y_ROI) begin
                if (!aeb_trigger) begin
                    aeb_latency_cycles <= frame_cycle_timer;
                end
                aeb_trigger <= 1'b1;
            end
            // 3. Auto-clear when path ahead is clear and no emergency sign:
            else if (frame_start && curr_lower_roi_edges < 16'd20 && sign_id != 3'b001) begin
                aeb_trigger <= 1'b0;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Formal Verification & Assertion Monitors
    // -------------------------------------------------------------------------
    `include "edge_classifier_assert.vh"

endmodule
