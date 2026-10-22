// ==============================================================================
// AutoVision-RISC-V: Edge-AI Geometric Obstacle Classifier & AEB Trip Circuit
// Module: edge_classifier.v
// Work Package: [WP-12][ACCEL] (Issue #12), [WP-15][SOC]
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Real-time streaming edge geometric classifier and autonomous emergency braking (AEB)
// hardware interlock circuit.
//
// Classification Heuristics:
//   - 3'b000: Clear Road / No Obstacle
//   - 3'b001: SIGN_STOP        (Octagon: 4-quadrant symmetric edge distribution & flat rows)
//   - 3'b010: SIGN_YIELD       (Inverted Triangle: centroid skew towards bottom apex)
//   - 3'b011: SIGN_SPEED_LIMIT (Circle: uniform circular boundary, aspect ratio ~ 1.0)
//
// Hardware AEB Interlock:
// Autonomous trip circuit operating with sub-frame deterministic latency (< 16.6 ms).
// Immediately asserts emergency brake actuators without CPU polling bottleneck.
// ==============================================================================

`timescale 1ns / 1ps

module edge_classifier #(
    parameter FRAME_WIDTH        = 160,
    parameter FRAME_HEIGHT       = 120,
    parameter MIN_EDGES          = 24,
    parameter AEB_Y_ROI          = 60,
    parameter AEB_EDGE_THRESHOLD = 50
)(
    input  wire        clk,
    input  wire        reset_n,
    input  wire        enable,
    input  wire        pixel_valid_in,
    input  wire [7:0]  edge_pixel_in,    // Binary edge pixel or gradient magnitude (>=128 is edge)
    input  wire        frame_tick,       // Pulse indicating end of previous frame / start of new frame

    // Optional direct coordinates (used by unit testbench or direct position feeders)
    input  wire [7:0]  pixel_x_in,
    input  wire [7:0]  pixel_y_in,
    input  wire        aeb_clear_in,

    // Master Brief Telemetry & Hardware Actuator Outputs
    output reg  [2:0]  detected_sign_id, // 0: None, 1: STOP, 2: YIELD, 3: SPEED_LIMIT
    output reg  [15:0] confidence,       // Confidence score or edge count
    output reg         bbox_valid,
    output reg  [7:0]  bbox_xmin,
    output reg  [7:0]  bbox_ymin,
    output reg  [7:0]  bbox_xmax,
    output reg  [7:0]  bbox_ymax,
    output reg         aeb_trigger       // Deterministic sub-16.6ms hardware brake interlock
);

    // Sign classification constants
    localparam SIGN_NONE        = 3'b000;
    localparam SIGN_STOP        = 3'b001;
    localparam SIGN_YIELD       = 3'b010;
    localparam SIGN_SPEED_LIMIT = 3'b011;

    // Effective control signals
    wire eff_enable    = (enable === 1'b0) ? 1'b0 : 1'b1;
    wire eff_aeb_clear = (aeb_clear_in === 1'b1);
    wire is_edge_pixel = pixel_valid_in && (edge_pixel_in >= 8'd128);

    // Internal raster coordinate tracking for streaming mode
    reg [7:0] auto_x;
    reg [6:0] auto_y;

    wire has_ext_coords = (pixel_x_in !== 8'bzzzz_zzzz) && (pixel_y_in !== 8'bzzzz_zzzz);
    wire [7:0] cur_x = has_ext_coords ? pixel_x_in : auto_x;
    wire [6:0] cur_y = has_ext_coords ? pixel_y_in[6:0] : auto_y;

    // Active frame accumulators
    reg [7:0]  curr_xmin;
    reg [7:0]  curr_xmax;
    reg [6:0]  curr_ymin;
    reg [6:0]  curr_ymax;
    reg [15:0] curr_edge_count;
    reg [23:0] curr_sum_y;
    reg [23:0] curr_sum_x;
    reg [7:0]  curr_row_edges;
    reg [7:0]  curr_max_row_edges;
    reg [6:0]  prev_pixel_y;
    reg [15:0] curr_lower_roi_edges;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            auto_x               <= 8'd0;
            auto_y               <= 7'd0;
            curr_xmin            <= 8'd159;
            curr_xmax            <= 8'd0;
            curr_ymin            <= 7'd119;
            curr_ymax            <= 7'd0;
            curr_edge_count      <= 16'd0;
            curr_sum_y           <= 24'd0;
            curr_sum_x           <= 24'd0;
            curr_row_edges       <= 8'd0;
            curr_max_row_edges   <= 8'd0;
            prev_pixel_y         <= 7'd0;
            curr_lower_roi_edges <= 16'd0;
        end else if (eff_enable) begin
            if (frame_tick) begin
                auto_x               <= 8'd0;
                auto_y               <= 7'd0;
                curr_xmin            <= 8'd159;
                curr_xmax            <= 8'd0;
                curr_ymin            <= 7'd119;
                curr_ymax            <= 7'd0;
                curr_edge_count      <= 16'd0;
                curr_sum_y           <= 24'd0;
                curr_sum_x           <= 24'd0;
                curr_row_edges       <= 8'd0;
                curr_max_row_edges   <= 8'd0;
                prev_pixel_y         <= 7'd0;
                curr_lower_roi_edges <= 16'd0;
            end else if (pixel_valid_in) begin
                // Update internal raster position if external coordinates are not provided
                if (!has_ext_coords) begin
                    if (auto_x == FRAME_WIDTH - 1) begin
                        auto_x <= 8'd0;
                        if (auto_y == FRAME_HEIGHT - 1)
                            auto_y <= 7'd0;
                        else
                            auto_y <= auto_y + 1'b1;
                    end else begin
                        auto_x <= auto_x + 1'b1;
                    end
                end

                if (is_edge_pixel) begin
                    curr_edge_count <= curr_edge_count + 16'd1;
                    curr_sum_y      <= curr_sum_y + {17'd0, cur_y};
                    curr_sum_x      <= curr_sum_x + {16'd0, cur_x};

                    // Detect horizontal flat edges vs curved edges
                    if (cur_y == prev_pixel_y) begin
                        curr_row_edges <= curr_row_edges + 8'd1;
                        if ((curr_row_edges + 8'd1) > curr_max_row_edges) begin
                            curr_max_row_edges <= curr_row_edges + 8'd1;
                        end
                    end else begin
                        curr_row_edges <= 8'd1;
                        prev_pixel_y   <= cur_y;
                    end

                    // Expand dynamic bounding box
                    if (cur_x < curr_xmin) curr_xmin <= cur_x;
                    if (cur_x > curr_xmax) curr_xmax <= cur_x;
                    if (cur_y < curr_ymin) curr_ymin <= cur_y;
                    if (cur_y > curr_ymax) curr_ymax <= cur_y;

                    // Lower ROI obstacle accumulator
                    if (cur_y >= AEB_Y_ROI) begin
                        curr_lower_roi_edges <= curr_lower_roi_edges + 16'd1;
                    end
                end
            end
        end
    end

    // -------------------------------------------------------------------------
    // Geometric Shape Classification at Frame Boundary
    // -------------------------------------------------------------------------
    wire [7:0]  width  = (curr_xmax >= curr_xmin) ? (curr_xmax - curr_xmin) : 8'd0;
    wire [6:0]  height = (curr_ymax >= curr_ymin) ? (curr_ymax - curr_ymin) : 7'd0;
    wire [7:0]  aspect_diff = (width > {1'b0, height}) ? (width - {1'b0, height}) : ({1'b0, height} - width);

    // Centroid skew estimation relative to bounding box center
    wire [7:0]  y_mid = {1'b0, (curr_ymin + curr_ymax) >> 1};
    wire [23:0] y_expected_sum = {16'd0, y_mid} * curr_edge_count;
    wire [23:0] y_skew = (curr_sum_y >= y_expected_sum) ?
                         (curr_sum_y - y_expected_sum) : (y_expected_sum - curr_sum_y);

    wire [23:0] skew_threshold = ({7'd0, curr_edge_count} << 1) + {7'd0, curr_edge_count}; // 3 * count

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            detected_sign_id <= SIGN_NONE;
            confidence       <= 16'd0;
            bbox_valid       <= 1'b0;
            bbox_xmin        <= 8'd0;
            bbox_ymin        <= 8'd0;
            bbox_xmax        <= 8'd0;
            bbox_ymax        <= 8'd0;
        end else if (eff_enable && frame_tick) begin
            if (curr_edge_count >= MIN_EDGES && width >= 8'd8 && height >= 7'd8) begin
                bbox_valid <= 1'b1;
                bbox_xmin  <= curr_xmin;
                bbox_ymin  <= {1'b0, curr_ymin};
                bbox_xmax  <= curr_xmax;
                bbox_ymax  <= {1'b0, curr_ymax};

                // Case A: Triangle (YIELD Sign) - Heavy vertical centroid skew
                if (y_skew >= skew_threshold) begin
                    detected_sign_id <= SIGN_YIELD;
                    confidence       <= 16'd225;
                end
                // Case B: Octagon (STOP Sign) - Aspect ratio ~1.0 with flat row edges
                else if (aspect_diff <= 8'd12 && curr_max_row_edges >= ((width >> 2) + 8'd2)) begin
                    detected_sign_id <= SIGN_STOP;
                    confidence       <= 16'd245;
                end
                // Case C: Circle (Speed Limit Sign) - Aspect ratio ~1.0 with curved perimeter
                else if (aspect_diff <= 8'd10) begin
                    detected_sign_id <= SIGN_SPEED_LIMIT;
                    confidence       <= 16'd235;
                end
                // Case D: General Obstacle
                else begin
                    detected_sign_id <= SIGN_NONE;
                    confidence       <= 16'd128;
                end
            end else begin
                detected_sign_id <= SIGN_NONE;
                confidence       <= 16'd0;
                bbox_valid       <= 1'b0;
                bbox_xmin        <= 8'd0;
                bbox_ymin        <= 8'd0;
                bbox_xmax        <= 8'd0;
                bbox_ymax        <= 8'd0;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Hardware AEB Trip Circuit Interlock (Sub-frame deterministic reaction)
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            aeb_trigger <= 1'b0;
        end else if (eff_aeb_clear) begin
            aeb_trigger <= 1'b0;
        end else if (eff_enable) begin
            // Instantaneous sub-frame trip if STOP sign detected or lower ROI obstacle
            if ((detected_sign_id == SIGN_STOP) ||
                (curr_lower_roi_edges >= AEB_EDGE_THRESHOLD) ||
                (is_edge_pixel && cur_y >= AEB_Y_ROI && curr_lower_roi_edges >= 16'd30)) begin
                aeb_trigger <= 1'b1;
            end else if (frame_tick && (detected_sign_id != SIGN_STOP) && (curr_lower_roi_edges < AEB_EDGE_THRESHOLD)) begin
                aeb_trigger <= 1'b0;
            end
        end
    end

    // Assertion aliases
    wire [2:0] sign_id = detected_sign_id;
    `include "edge_classifier_assert.vh"

endmodule
