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
//   2. Translation-Invariant Centroid Skew Moment Estimator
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
    reg [23:0] curr_sum_y;
    reg [23:0] curr_sum_x;
    reg [7:0]  curr_row_edges;
    reg [7:0]  curr_max_row_edges;
    reg [7:0]  prev_pixel_y;
    reg [15:0] curr_lower_roi_edges;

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
            curr_sum_y           <= 24'd0;
            curr_sum_x           <= 24'd0;
            curr_row_edges       <= 8'd0;
            curr_max_row_edges   <= 8'd0;
            prev_pixel_y         <= 8'd0;
            curr_lower_roi_edges <= 16'd0;
        end else begin
            if (frame_start) begin
                // Reset accumulators for next frame
                curr_xmin            <= 8'd159;
                curr_xmax            <= 8'd0;
                curr_ymin            <= 8'd119;
                curr_ymax            <= 8'd0;
                curr_edge_count      <= 16'd0;
                curr_sum_y           <= 24'd0;
                curr_sum_x           <= 24'd0;
                curr_row_edges       <= 8'd0;
                curr_max_row_edges   <= 8'd0;
                prev_pixel_y         <= 8'd0;
                curr_lower_roi_edges <= 16'd0;
            end else if (pixel_valid && pixel_is_edge) begin
                curr_edge_count <= curr_edge_count + 16'd1;
                curr_sum_y      <= curr_sum_y + {16'd0, pixel_y};
                curr_sum_x      <= curr_sum_x + {16'd0, pixel_x};

                // Track row edge density (detect flat horizontal edges vs curves)
                if (pixel_y == prev_pixel_y) begin
                    curr_row_edges <= curr_row_edges + 8'd1;
                    if ((curr_row_edges + 8'd1) > curr_max_row_edges) begin
                        curr_max_row_edges <= curr_row_edges + 8'd1;
                    end
                end else begin
                    curr_row_edges <= 8'd1;
                    prev_pixel_y   <= pixel_y;
                end

                // Expand Bounding Box
                if (pixel_x < curr_xmin) curr_xmin <= pixel_x;
                if (pixel_x > curr_xmax) curr_xmax <= pixel_x;
                if (pixel_y < curr_ymin) curr_ymin <= pixel_y;
                if (pixel_y > curr_ymax) curr_ymax <= pixel_y;

                // Track forward collision risk in lower ROI (Y >= 60)
                if (pixel_y >= AEB_Y_ROI) begin
                    curr_lower_roi_edges <= curr_lower_roi_edges + 16'd1;
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // Translation-Invariant Geometric Shape Classification
    // Evaluated at Frame End Boundary
    // -------------------------------------------------------------------------
    wire [7:0]  width  = (curr_xmax >= curr_xmin) ? (curr_xmax - curr_xmin) : 8'd0;
    wire [7:0]  height = (curr_ymax >= curr_ymin) ? (curr_ymax - curr_ymin) : 8'd0;
    wire [7:0]  aspect_diff = (width > height) ? (width - height) : (height - width);

    // Centroid skew estimation relative to bounding box center
    wire [7:0]  y_mid = (curr_ymin + curr_ymax) >> 1;
    wire [23:0] y_expected_sum = {8'd0, y_mid} * {8'd0, curr_edge_count};
    wire [23:0] y_skew = (curr_sum_y >= y_expected_sum) ?
                         (curr_sum_y - y_expected_sum) : (y_expected_sum - curr_sum_y);

    // Skew threshold for triangle detection: avg skew > 3 pixels (|Y_centroid - Y_mid| >= 3)
    wire [23:0] skew_threshold = ({7'd0, curr_edge_count} << 1) + {7'd0, curr_edge_count}; // * 3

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

                // Case A: Triangle (YIELD Sign) - High vertical centroid skew
                if (y_skew >= skew_threshold) begin
                    sign_id    <= 3'b010; // SIGN_YIELD
                    confidence <= 8'd225;
                end
                // Case B: Octagon (STOP Sign) - Aspect ratio ~1.0 with flat horizontal edges
                else if (aspect_diff <= 8'd12 && curr_max_row_edges >= ((width >> 2) + 8'd2)) begin
                    sign_id    <= 3'b001; // SIGN_STOP
                    confidence <= 8'd245;
                end
                // Case C: Circle (Speed Limit Sign) - Aspect ratio ~1.0 with curved perimeter
                else if (aspect_diff <= 8'd10) begin
                    sign_id    <= 3'b011; // SIGN_SPEED_LIMIT
                    confidence <= 8'd235;
                end
                // Case D: Generic Road Obstacle
                else begin
                    sign_id    <= 3'b000;
                    confidence <= 8'd128;
                end
            end else begin
                // Clean roadway / noise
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
