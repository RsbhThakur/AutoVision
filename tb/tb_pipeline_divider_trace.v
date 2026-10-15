// ==============================================================================
// AutoVision-RISC-V: Exact Report Timing Diagram 40-Cycle Pipeline Trace Simulation
// Module: tb_pipeline_divider_trace.v
// Work Package: [WP-05][CORE], [WP-16][VERIF]
// Assignee: AutoVision Engineering Team
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Directly reproduces the 40-cycle execution trace from Section 2 of the final
// microarchitectural block diagram report:
//   0x00: addi x1, 10
//   0x04: addi x2, 20
//   0x08: add  x3, x1, x2  (RAW Forwarding WB -> EX, 0 penalty stalls)
//   0x0C: mul  x4, x1, x2  (1-Cycle DSP48E1 Multiplier -> x4 = 200)
//   0x10: div  x5, x4, x1  (Non-Restoring FSM <= 34 Cycle Stall)
//   0x14: addi x6, x5, 5   (Quotient Forwarded at Cycle 39 -> x6 = 25)
// ==============================================================================

`timescale 1ns / 1ps
`include "opcodes.vh"

module tb_pipeline_divider_trace;

    reg         clk;
    reg         reset_n;
    wire [31:0] imem_addr;
    reg  [31:0] imem_data;
    wire        dmem_read_req;
    wire        dmem_write_req;
    wire [3:0]  dmem_byte_enable;
    wire [31:0] dmem_addr;
    wire [31:0] dmem_wdata;
    reg  [31:0] dmem_rdata;
    reg         coproc_busy;

    // Debug signals
    wire [31:0] debug_pc;
    wire [31:0] debug_instruction;
    wire        debug_reg_write;
    wire [4:0]  debug_rd;
    wire [31:0] debug_wdata;

    integer cycle_num;
    integer errors;
    integer k;
    reg [31:0] imem [0:1023];
    reg [31:0] shadow_regs [0:31];

    // Instantiate Core DUT
    riscv_core dut (
        .clk               (clk),
        .reset_n           (reset_n),
        .imem_addr         (imem_addr),
        .imem_data         (imem_data),
        .dmem_read_req     (dmem_read_req),
        .dmem_write_req    (dmem_write_req),
        .dmem_byte_enable  (dmem_byte_enable),
        .dmem_addr         (dmem_addr),
        .dmem_wdata        (dmem_wdata),
        .dmem_rdata        (dmem_rdata),
        .coproc_busy       (coproc_busy),
        .debug_pc          (debug_pc),
        .debug_instruction (debug_instruction),
        .debug_reg_write   (debug_reg_write),
        .debug_rd          (debug_rd),
        .debug_wdata       (debug_wdata)
    );

    // 50 MHz Master Clock
    initial clk = 1'b0;
    always #10 clk = ~clk;

    // Instruction Memory Fetch
    always @(*) begin
        if ((imem_addr >> 2) < 1024)
            imem_data = imem[imem_addr >> 2];
        else
            imem_data = 32'h0000_0013; // NOP
    end

    // Cycle & Commit Monitor
    always @(posedge clk) begin
        cycle_num <= cycle_num + 1;
        if (debug_reg_write && (debug_rd != 5'd0)) begin
            shadow_regs[debug_rd] <= debug_wdata;
        end
        if (reset_n) begin
            $display("C%-2d | PCF=0x%04h | Retire: PC=0x%04h Instr=0x%08h | Wr=%b Rd=x%-2d WData=%0d",
                     cycle_num, imem_addr[15:0], debug_pc[15:0], debug_instruction,
                     debug_reg_write, debug_rd, $signed(debug_wdata));
        end
    end

    initial begin
        $dumpfile("pipeline_divider_trace.vcd");
        $dumpvars(0, tb_pipeline_divider_trace);

        cycle_num   = 0;
        errors      = 0;
        reset_n     = 0;
        coproc_busy = 0;
        dmem_rdata  = 32'd0;

        for (k = 0; k < 1024; k = k + 1)
            imem[k] = 32'h0000_0013;
        for (k = 0; k < 32; k = k + 1)
            shadow_regs[k] = 32'd0;

        // ---------------------------------------------------------------------
        // Populate Instruction Memory with Canonical 6-Instruction Timing Trace
        // ---------------------------------------------------------------------
        // 0x00: addi x1, x0, 10
        imem[0] = 32'h00A00093;
        // 0x04: addi x2, x0, 20
        imem[1] = 32'h01400113;
        // 0x08: add  x3, x1, x2  (RAW Forwarding WB -> EX)
        imem[2] = 32'h002081B3;
        // 0x0C: mul  x4, x1, x2  (1-Cycle DSP Multiplier -> x4 = 200)
        imem[3] = 32'h02208233;
        // 0x10: div  x5, x4, x1  (Non-Restoring FSM <= 34 Cycle Stall -> x5 = 200/10 = 20)
        imem[4] = 32'h021242B3;
        // 0x14: addi x6, x5, 5   (RAW Quotient Forwarding at Cycle 39 -> x6 = 20 + 5 = 25)
        imem[5] = 32'h00528313;

        // Reset Pulse
        #40;
        @(posedge clk);
        reset_n = 1;

        // Run through all 45 cycles of execution
        repeat (45) @(posedge clk);

        #20;
        $display("==================================================================");
        $display(" AutoVision-RISC-V: Pipeline Timing Diagram Verification Summary");
        $display("==================================================================");
        $display("Final Register Commits:");
        $display("x1 = %0d (Expected: 10)", shadow_regs[1]);
        $display("x2 = %0d (Expected: 20)", shadow_regs[2]);
        $display("x3 = %0d (Expected: 30)  [RAW Forwarding WB -> EX]", shadow_regs[3]);
        $display("x4 = %0d (Expected: 200) [Single-Cycle DSP Multiplier]", shadow_regs[4]);
        $display("x5 = %0d (Expected: 20)  [Non-Restoring Divider FSM]", shadow_regs[5]);
        $display("x6 = %0d (Expected: 25)  [RAW Quotient Bypass -> addi x6]", shadow_regs[6]);

        if (shadow_regs[1] !== 32'd10)  errors = errors + 1;
        if (shadow_regs[2] !== 32'd20)  errors = errors + 1;
        if (shadow_regs[3] !== 32'd30)  errors = errors + 1;
        if (shadow_regs[4] !== 32'd200) errors = errors + 1;
        if (shadow_regs[5] !== 32'd20)  errors = errors + 1;
        if (shadow_regs[6] !== 32'd25)  errors = errors + 1;

        if (errors == 0) begin
            $display("[TIMING TRACE TEST] PASSED: All 6 pipeline instructions committed with exact expected values!");
        end else begin
            $display("[TIMING TRACE TEST] FAILED: %0d register value mismatches detected!", errors);
        end
        $display("==================================================================");

        $finish;
    end

endmodule
