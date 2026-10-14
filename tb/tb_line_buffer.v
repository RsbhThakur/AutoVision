// ==============================================================================
// AutoVision-RISC-V: Line Buffer Unit Self-Checking Testbench
// Module: tb_line_buffer.v
// Work Package: [WP-07][ACCEL] (Issue #7)
// Assignee: Rishabh Thakur (RsbhThakur)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Validates:
//   1. Exactly 160-cycle latency between pixel_in and row1_pixel
//   2. Exactly 320-cycle latency between pixel_in and row0_pixel
//   3. Circular pointer wrap-around without data loss or phase displacement
//   4. Continuous bubble-free streaming under sustained pixel_valid_in
// ==============================================================================

`timescale 1ns / 1ps

module tb_line_buffer;

    parameter LINE_WIDTH = 160;

    reg        clk;
    reg        reset_n;
    reg        pixel_valid_in;
    reg  [7:0] pixel_in;
    wire [7:0] row0_pixel;
    wire [7:0] row1_pixel;
    wire [7:0] row2_pixel;

    integer error_count;
    integer i;
    reg [7:0] shadow_stream [0:999];

    // Instantiate Line Buffer DUT
    conv2d_line_buffer #(
        .LINE_WIDTH(LINE_WIDTH)
    ) dut (
        .clk            (clk),
        .reset_n        (reset_n),
        .pixel_valid_in (pixel_valid_in),
        .pixel_in       (pixel_in),
        .row0_pixel     (row0_pixel),
        .row1_pixel     (row1_pixel),
        .row2_pixel     (row2_pixel)
    );

    // 25 MHz Video Clock Generation (40 ns Period)
    initial clk = 1'b0;
    always #20 clk = ~clk;

    initial begin
        $dumpfile("tb_line_buffer.vcd");
        $dumpvars(0, tb_line_buffer);

        error_count    = 0;
        pixel_valid_in = 1'b0;
        pixel_in       = 8'd0;

        // Reset sequence
        reset_n = 1'b0;
        #80;
        @(posedge clk);
        reset_n = 1'b1;
        #40;

        $display("==================================================================");
        $display(" AutoVision-RISC-V: Dual Circular Line Buffer Unit Testbench");
        $display("==================================================================");

        // Stream 600 sequential unique pixels (3.75 full video scanlines)
        for (i = 0; i < 600; i = i + 1) begin
            @(posedge clk);
            pixel_valid_in = 1'b1;
            pixel_in       = i[7:0];
            shadow_stream[i] = i[7:0];

            // Direct row2_pixel check (registered in line_buffer)
            #1;
            if (i >= 1) begin
                if (row2_pixel !== shadow_stream[i-1]) begin
                    $display("[ERROR] Cycle %0d: row2_pixel mismatch! Expected: 0x%02h, Got: 0x%02h", 
                             i, shadow_stream[i-1], row2_pixel);
                    error_count = error_count + 1;
                end
            end

            // Check row1_pixel (delayed by exactly LINE_WIDTH cycles + 1)
            if (i >= LINE_WIDTH + 1) begin
                if (row1_pixel !== shadow_stream[i - LINE_WIDTH - 1]) begin
                    $display("[ERROR] Cycle %0d: row1_pixel mismatch! Expected: 0x%02h, Got: 0x%02h", 
                             i, shadow_stream[i - LINE_WIDTH - 1], row1_pixel);
                    error_count = error_count + 1;
                end
            end

            // Check row0_pixel (delayed by exactly 2*LINE_WIDTH cycles + 1)
            if (i >= (2 * LINE_WIDTH) + 1) begin
                if (row0_pixel !== shadow_stream[i - (2 * LINE_WIDTH) - 1]) begin
                    $display("[ERROR] Cycle %0d: row0_pixel mismatch! Expected: 0x%02h, Got: 0x%02h", 
                             i, shadow_stream[i - (2 * LINE_WIDTH) - 1], row0_pixel);
                    error_count = error_count + 1;
                end
            end
        end

        @(posedge clk);
        pixel_valid_in = 1'b0;
        #100;

        $display("==================================================================");
        if (error_count == 0) begin
            $display("[LINE BUFFER TEST] PASSED: All 600 pixel stream cycles verified with 0 errors");
        end else begin
            $display("[LINE BUFFER TEST] FAILED: Encountered %0d errors", error_count);
        end
        $display("==================================================================");

        $finish;
    end

endmodule
