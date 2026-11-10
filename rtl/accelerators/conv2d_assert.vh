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
