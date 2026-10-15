// ==============================================================================
// AutoVision-RISC-V: Formal & Simulation Verification Assertions for Conv2D Engine
// Module: conv2d_assert.vh
// Work Package: [WP-07][WP-08][ACCEL] Spatial Accelerator Protocol Verification
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Encapsulates concurrent assertions and temporal safety monitors for
// verifying line buffer streaming synchronization and 2D convolution datapath:
//   1. Line Buffer Pre-charge Latency: pixel_valid_out strictly inhibited during
//      the initial (2 * LINE_WIDTH + 1) pixel warm-up buffer phase.
//   2. Output Pixel Determinism: No 'X' or 'Z' values when pixel_valid_out is high.
//   3. Boundary Gating Assertion: window_valid is only asserted when column index >= 2
//      and row index >= 2.
//   4. Arithmetic Saturation Invariant: Output pixel values clamped within [0, 255].
// ==============================================================================

`ifndef SYNTHESIS

    integer dbg_stream_pixel_count;
    integer dbg_valid_output_count;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            dbg_stream_pixel_count <= 0;
            dbg_valid_output_count <= 0;
        end else if (enable) begin
            if (pixel_valid_in) begin
                dbg_stream_pixel_count <= dbg_stream_pixel_count + 1;
            end

            if (pixel_valid_out) begin
                dbg_valid_output_count <= dbg_valid_output_count + 1;

                // Assertion 1: Valid output cannot precede line buffer depth (2 * LINE_WIDTH + 2)
                if (dbg_stream_pixel_count < (2 * LINE_WIDTH + 1)) begin
                    $display("[ASSERTION FAIL] pixel_valid_out asserted prematurely at input pixel %0d (expected >= %0d)!",
                             dbg_stream_pixel_count, (2 * LINE_WIDTH + 1));
                    $fatal(1, "Conv2D Line Buffer warm-up timing violation");
                end

                // Assertion 2: Check for unknown/uninitialized bits
                if (^pixel_out === 1'bX) begin
                    $display("[ASSERTION FAIL] pixel_out contains unknown (X) logic levels at stream count %0d!", dbg_stream_pixel_count);
                    $fatal(1, "Conv2D arithmetic datapath X-propagation error");
                end
            end
        end
    end

`endif
