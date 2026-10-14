// ==============================================================================
// AutoVision-RISC-V: Standalone Self-Checking Divider Coprocessor Testbench
// Module: tb_divider.v
// Work Package: [WP-06][VERIF] (Issue #6)
// Assignee: AutoVision Verification Team
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Comprehensive, self-checking automated verification suite for divider.v:
//   1. Full RISC-V M-Extension spec compliance for DIV, DIVU, REM, REMU
//   2. Instant 1-cycle bypass verification for Division by Zero & Overflow
//   3. Signed vs. unsigned remainder sign consistency (sign strictly matches dividend)
//   4. Latency measurement asserting <= 34 cycles for normal iterative convergence
//   5. 2,000 randomized stress test vectors verified against golden reference
// ==============================================================================

`timescale 1ns / 1ps
`include "opcodes.vh"

module tb_divider;

    // -------------------------------------------------------------------------
    // Device Under Test (DUT) Interface Signals
    // -------------------------------------------------------------------------
    reg         clk;
    reg         reset_n;
    reg         start;
    reg  [2:0]  funct3;
    reg  [31:0] dividend_in;
    reg  [31:0] divisor_in;
    wire [31:0] result;
    wire        busy;
    wire        done;

    // -------------------------------------------------------------------------
    // Testbench Bookkeeping
    // -------------------------------------------------------------------------
    integer error_count;
    integer test_count;
    integer start_cycle;
    integer latency_cycles;
    integer i;

    // Golden model registers
    reg signed [31:0] s_div_a, s_div_b;
    reg        [31:0] u_div_a, u_div_b;
    reg        [31:0] expected_result;
    reg [255:0]       test_name;

    // -------------------------------------------------------------------------
    // Instantiate DUT
    // -------------------------------------------------------------------------
    divider dut (
        .clk         (clk),
        .reset_n     (reset_n),
        .start       (start),
        .funct3      (funct3),
        .dividend_in (dividend_in),
        .divisor_in  (divisor_in),
        .result      (result),
        .busy        (busy),
        .done        (done)
    );

    // -------------------------------------------------------------------------
    // 50 MHz Master Clock Generation (20 ns Period)
    // -------------------------------------------------------------------------
    initial clk = 1'b0;
    always #10 clk = ~clk;

    // -------------------------------------------------------------------------
    // Unified Verification Task
    // -------------------------------------------------------------------------
    task run_test(
        input [255:0]  name,
        input [31:0]   a,
        input [31:0]   b,
        input [2:0]    f3,
        input [31:0]   expected,
        input integer  max_cycles
    );
        integer wait_cycles;
        begin
            @(posedge clk);
            start       <= 1'b1;
            funct3      <= f3;
            dividend_in <= a;
            divisor_in  <= b;
            test_count  = test_count + 1;

            @(posedge clk);
            start <= 1'b0;

            wait_cycles = 0;
            while (!done && wait_cycles < 60) begin
                @(posedge clk);
                wait_cycles = wait_cycles + 1;
            end

            // Assert completion within latency bounds
            if (!done && wait_cycles >= 60) begin
                $display("[ERROR][TIMEOUT] %0s: Did not assert done within %0d cycles (a=0x%08h, b=0x%08h)", 
                         name, wait_cycles, a, b);
                error_count = error_count + 1;
            end else if (wait_cycles > max_cycles) begin
                $display("[ERROR][LATENCY] %0s: Latency %0d cycles exceeded maximum limit of %0d cycles",
                         name, wait_cycles, max_cycles);
                error_count = error_count + 1;
            end

            // Assert arithmetic result equality
            if (result !== expected) begin
                $display("[ERROR][VALUE] %0s: Mismatch! a=0x%08h, b=0x%08h, funct3=%03b | Expected: 0x%08h, Got: 0x%08h",
                         name, a, b, f3, expected, result);
                error_count = error_count + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Main Verification Procedure
    // -------------------------------------------------------------------------
    initial begin
        $dumpfile("tb_divider.vcd");
        $dumpvars(0, tb_divider);

        error_count = 0;
        test_count  = 0;
        start       = 1'b0;
        funct3      = 3'b000;
        dividend_in = 32'd0;
        divisor_in  = 32'd0;

        // Apply reset
        reset_n = 1'b0;
        #40;
        @(posedge clk);
        reset_n = 1'b1;
        #20;

        $display("==================================================================");
        $display(" AutoVision-RISC-V: Divider Coprocessor Self-Checking Testbench");
        $display("==================================================================");

        // ---------------------------------------------------------------------
        // TEST SUITE 1: Division by Zero Corner Cases (Bypass Verification)
        // Expected Latency: <= 1 cycle
        // ---------------------------------------------------------------------
        $display("[TEST SUITE 1] Verifying Divide-by-Zero Corner Bypass...");
        run_test("DIV(100, 0)",        32'd100,         32'd0, `FUNCT3_DIV,  32'hFFFF_FFFF, 2);
        run_test("DIV(-100, 0)",       -32'd100,        32'd0, `FUNCT3_DIV,  32'hFFFF_FFFF, 2);
        run_test("DIVU(500, 0)",       32'd500,         32'd0, `FUNCT3_DIVU, 32'hFFFF_FFFF, 2);
        run_test("REM(12345, 0)",      32'd12345,       32'd0, `FUNCT3_REM,  32'd12345,     2);
        run_test("REM(-12345, 0)",     -32'd12345,      32'd0, `FUNCT3_REM,  -32'd12345,    2);
        run_test("REMU(32'hA5A5, 0)",  32'hA5A5_A5A5,   32'd0, `FUNCT3_REMU, 32'hA5A5_A5A5, 2);

        // ---------------------------------------------------------------------
        // TEST SUITE 2: Signed Overflow Corner Cases (-2^31 / -1)
        // Expected Latency: <= 1 cycle
        // ---------------------------------------------------------------------
        $display("[TEST SUITE 2] Verifying Signed Overflow Corner Cases...");
        run_test("DIV(-2^31, -1)",     32'h8000_0000, 32'hFFFF_FFFF, `FUNCT3_DIV, 32'h8000_0000, 2);
        run_test("REM(-2^31, -1)",     32'h8000_0000, 32'hFFFF_FFFF, `FUNCT3_REM, 32'h0000_0000, 2);

        // ---------------------------------------------------------------------
        // TEST SUITE 3: Standard Arithmetic & Exact Boundary Checks
        // Expected Latency: <= 34 cycles
        // ---------------------------------------------------------------------
        $display("[TEST SUITE 3] Verifying Standard Signed and Unsigned Divisions...");
        // Exact divisions
        run_test("DIV(200, 10)",       32'd200,   32'd10,  `FUNCT3_DIV,  32'd20,  34);
        run_test("REM(200, 10)",       32'd200,   32'd10,  `FUNCT3_REM,  32'd0,   34);
        run_test("DIV(-200, 10)",      -32'd200,  32'd10,  `FUNCT3_DIV,  -32'd20, 34);
        run_test("DIV(200, -10)",      32'd200,   -32'd10, `FUNCT3_DIV,  -32'd20, 34);
        run_test("DIV(-200, -10)",     -32'd200,  -32'd10, `FUNCT3_DIV,  32'd20,  34);

        // Inexact divisions & remainder sign adherence (sign must match dividend)
        run_test("DIV(14, 3)",         32'd14,    32'd3,   `FUNCT3_DIV,  32'd4,   34);
        run_test("REM(14, 3)",         32'd14,    32'd3,   `FUNCT3_REM,  32'd2,   34);
        run_test("DIV(-14, 3)",        -32'd14,   32'd3,   `FUNCT3_DIV,  -32'd4,  34);
        run_test("REM(-14, 3)",        -32'd14,   32'd3,   `FUNCT3_REM,  -32'd2,  34);
        run_test("DIV(14, -3)",        32'd14,    -32'd3,  `FUNCT3_DIV,  -32'd4,  34);
        run_test("REM(14, -3)",        32'd14,    -32'd3,  `FUNCT3_REM,  32'd2,   34);
        run_test("DIV(-14, -3)",       -32'd14,   -32'd3,  `FUNCT3_DIV,  32'd4,   34);
        run_test("REM(-14, -3)",       -32'd14,   -32'd3,  `FUNCT3_REM,  -32'd2,  34);

        // Unsigned operations with MSB set
        run_test("DIVU(0xF000_0000, 16)", 32'hF000_0000, 32'd16, `FUNCT3_DIVU, 32'h0F00_0000, 34);
        run_test("REMU(0xF000_0005, 16)", 32'hF000_0005, 32'd16, `FUNCT3_REMU, 32'd5,         34);

        // Identity and zero dividends
        run_test("DIV(0, 42)",         32'd0,     32'd42,  `FUNCT3_DIV,  32'd0,   34);
        run_test("REM(0, 42)",         32'd0,     32'd42,  `FUNCT3_REM,  32'd0,   34);
        run_test("DIV(42, 1)",         32'd42,    32'd1,   `FUNCT3_DIV,  32'd42,  34);
        run_test("REM(42, 1)",         32'd42,    32'd1,   `FUNCT3_REM,  32'd0,   34);
        run_test("DIV(42, 42)",        32'd42,    32'd42,  `FUNCT3_DIV,  32'd1,   34);
        run_test("REM(42, 42)",        32'd42,    32'd42,  `FUNCT3_REM,  32'd0,   34);

        // ---------------------------------------------------------------------
        // TEST SUITE 4: 2,000 Pseudo-Random Stress Vectors
        // ---------------------------------------------------------------------
        $display("[TEST SUITE 4] Running 2,000 Randomized Test Vectors...");
        for (i = 0; i < 2000; i = i + 1) begin
            u_div_a = $urandom();
            u_div_b = $urandom();
            s_div_a = u_div_a;
            s_div_b = u_div_b;

            // Test random instruction type (DIV, DIVU, REM, or REMU)
            case (i % 4)
                0: begin // DIV
                    if (s_div_b == 0) expected_result = 32'hFFFF_FFFF;
                    else if (s_div_a == 32'h8000_0000 && s_div_b == 32'hFFFF_FFFF) expected_result = 32'h8000_0000;
                    else expected_result = s_div_a / s_div_b;
                    run_test("Random DIV", u_div_a, u_div_b, `FUNCT3_DIV, expected_result, 34);
                end
                1: begin // DIVU
                    if (u_div_b == 0) expected_result = 32'hFFFF_FFFF;
                    else expected_result = u_div_a / u_div_b;
                    run_test("Random DIVU", u_div_a, u_div_b, `FUNCT3_DIVU, expected_result, 34);
                end
                2: begin // REM
                    if (s_div_b == 0) expected_result = s_div_a;
                    else if (s_div_a == 32'h8000_0000 && s_div_b == 32'hFFFF_FFFF) expected_result = 32'd0;
                    else expected_result = s_div_a % s_div_b;
                    run_test("Random REM", u_div_a, u_div_b, `FUNCT3_REM, expected_result, 34);
                end
                3: begin // REMU
                    if (u_div_b == 0) expected_result = u_div_a;
                    else expected_result = u_div_a % u_div_b;
                    run_test("Random REMU", u_div_a, u_div_b, `FUNCT3_REMU, expected_result, 34);
                end
            endcase
        end

        // ---------------------------------------------------------------------
        // Testbench Summary & Sign-off
        // ---------------------------------------------------------------------
        $display("==================================================================");
        if (error_count == 0) begin
            $display("[DIVIDER TEST] PASSED: All corner cases and random tests completed with 0 errors (%0d tests)", test_count);
        end else begin
            $display("[DIVIDER TEST] FAILED: Encountered %0d errors across %0d tests", error_count, test_count);
        end
        $display("==================================================================");

        $finish;
    end

endmodule
