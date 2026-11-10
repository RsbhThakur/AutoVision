`ifndef SYNTHESIS

    integer dbg_classified_frames;
    integer dbg_stop_count;
    integer dbg_yield_count;
    integer dbg_speed_count;
    integer dbg_aeb_trips;

    initial begin
        dbg_classified_frames = 0;
        dbg_stop_count        = 0;
        dbg_yield_count       = 0;
        dbg_speed_count       = 0;
        dbg_aeb_trips         = 0;
    end

    // -------------------------------------------------------------------------
    // Sign ID and Bounding Box Safety Invariants
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (reset_n) begin
            // Assertion 1: Valid Sign Encoding
            if (sign_id > 3'b011) begin
                $display("[ASSERTION FAIL][CLASSIFIER] Undefined sign_id encoding: %b at time %0t ps!",
                         sign_id, $time);
                $fatal(1, "Edge Classifier Undefined Sign ID");
            end

            // Assertion 2: Bounding Box Geometry Invariant
            if (bbox_valid) begin
                if (bbox_coords[31:24] > bbox_coords[15:8]) begin
                    $display("[ASSERTION FAIL][CLASSIFIER] Inverted X bounding box: Xmin=%0d > Xmax=%0d!",
                             bbox_coords[31:24], bbox_coords[15:8]);
                    $fatal(1, "Bounding Box Geometric Inversion (X)");
                end
                if (bbox_coords[23:16] > bbox_coords[7:0]) begin
                    $display("[ASSERTION FAIL][CLASSIFIER] Inverted Y bounding box: Ymin=%0d > Ymax=%0d!",
                             bbox_coords[23:16], bbox_coords[7:0]);
                    $fatal(1, "Bounding Box Geometric Inversion (Y)");
                end
            end

            // Assertion 3: Telemetry audit
            if (frame_start) begin
                dbg_classified_frames <= dbg_classified_frames + 1;
                case (sign_id)
                    3'b001: dbg_stop_count  <= dbg_stop_count + 1;
                    3'b010: dbg_yield_count <= dbg_yield_count + 1;
                    3'b011: dbg_speed_count <= dbg_speed_count + 1;
                    default: ;
                endcase
                if (aeb_trigger) begin
                    dbg_aeb_trips <= dbg_aeb_trips + 1;
                end
            end
        end
    end

`endif
