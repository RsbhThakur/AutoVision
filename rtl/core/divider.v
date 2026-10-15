// ==============================================================================
// AutoVision-RISC-V: Multi-Cycle Non-Restoring Integer Divider Coprocessor
// Module: divider.v
// Work Package: [WP-05][CORE] (Issue #5)
// Assignee: AutoVision Core Engineering Team
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Supported Instructions (RV32M Extension):
//   1. DIV  (funct3 = 3'b100): Signed quotient
//   2. DIVU (funct3 = 3'b101): Unsigned quotient
//   3. REM  (funct3 = 3'b110): Signed remainder (sign matching dividend)
//   4. REMU (funct3 = 3'b111): Unsigned remainder
//
// RISC-V Specification Compliance (v20191213):
//   - Division by zero:
//       DIV(x, 0)  = 32'hFFFF_FFFF (-1)
//       DIVU(x, 0) = 32'hFFFF_FFFF (2^32 - 1)
//       REM(x, 0)  = x (dividend)
//       REMU(x, 0) = x (dividend)
//   - Signed Overflow:
//       DIV(-2^31, -1) = -2^31 (32'h8000_0000)
//       REM(-2^31, -1) = 0
//   - Remainder Sign: Strictly matches sign of dividend.
//   - Corner-Case Latency: Combinationally bypassed in 1 clock cycle (0 stalls).
//   - Normal Division Latency: 32 iterative non-restoring cycles (<= 34 total).
// ==============================================================================

`timescale 1ns / 1ps
`include "opcodes.vh"

module divider (
    input  wire        clk,
    input  wire        reset_n,
    input  wire        start,
    input  wire [2:0]  funct3,
    input  wire [31:0] dividend_in,
    input  wire [31:0] divisor_in,
    output reg  [31:0] result,
    output reg         busy,
    output reg         done
);

    // -------------------------------------------------------------------------
    // FSM State Encodings (One-Hot Encoded for FPGA Performance)
    // -------------------------------------------------------------------------
    localparam STATE_IDLE         = 5'b00001;
    localparam STATE_INIT         = 5'b00010;
    localparam STATE_DIV_STEP     = 5'b00100;
    localparam STATE_RESTORE_REM  = 5'b01000;
    localparam STATE_DONE         = 5'b10000;

    reg [4:0] state, next_state;

    // -------------------------------------------------------------------------
    // Internal Registers & Datapath Wires
    // -------------------------------------------------------------------------
    reg [4:0]  count;
    reg [31:0] divisor_reg;
    reg [31:0] dividend_reg;
    reg [64:0] shift_reg;        // [64:32]: partial remainder (33b), [31:0]: quotient
    reg        is_signed;
    reg        is_rem_op;
    reg        neg_quotient;
    reg        neg_remainder;

    // -------------------------------------------------------------------------
    // Corner Case Detection Logic (Single-Cycle Combinational Bypass)
    // -------------------------------------------------------------------------
    wire is_div_by_zero = (divisor_in == 32'd0);
    wire is_signed_op   = (funct3 == `FUNCT3_DIV) || (funct3 == `FUNCT3_REM);
    wire is_overflow    = is_signed_op && (dividend_in == 32'h8000_0000) && (divisor_in == 32'hFFFF_FFFF);

    // Absolute value converters for signed inputs
    wire [31:0] abs_dividend = (is_signed_op && dividend_in[31]) ? (-dividend_in) : dividend_in;
    wire [31:0] abs_divisor  = (is_signed_op && divisor_in[31])  ? (-divisor_in)  : divisor_in;

    // -------------------------------------------------------------------------
    // Non-Restoring Arithmetic ALU Operations
    // -------------------------------------------------------------------------
    wire [32:0] current_rem = shift_reg[64:32];
    wire [32:0] shifted_rem = {shift_reg[63:31]}; // rem shifted left by 1 with next bit

    wire [32:0] rem_minus_div = current_rem - {1'b0, divisor_reg};
    wire [32:0] rem_plus_div  = current_rem + {1'b0, divisor_reg};

    // Next bit calculation based on partial remainder sign
    wire rem_is_neg = current_rem[32];
    wire [32:0] next_trial_rem = rem_is_neg ? 
                                 ({shift_reg[63:0], 1'b0}[64:32] + {1'b0, divisor_reg}) : 
                                 ({shift_reg[63:0], 1'b0}[64:32] - {1'b0, divisor_reg});

    wire next_quotient_bit = ~next_trial_rem[32];

    // Restored remainder if negative at the end of 32 steps
    wire [31:0] final_rem_corrected = shift_reg[64] ? 
                                      (shift_reg[63:32] + divisor_reg) : 
                                      shift_reg[63:32];

    // Sign corrected outputs
    wire [31:0] final_quotient  = neg_quotient  ? (-shift_reg[31:0]) : shift_reg[31:0];
    wire [31:0] final_remainder = neg_remainder ? (-final_rem_corrected) : final_rem_corrected;

    // -------------------------------------------------------------------------
    // FSM State Transition & Datapath Register Updates
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state         <= STATE_IDLE;
            count         <= 5'd0;
            divisor_reg   <= 32'd0;
            dividend_reg  <= 32'd0;
            shift_reg     <= 65'd0;
            is_signed     <= 1'b0;
            is_rem_op     <= 1'b0;
            neg_quotient  <= 1'b0;
            neg_remainder <= 1'b0;
            result        <= 32'd0;
            busy          <= 1'b0;
            done          <= 1'b0;
        end else begin
            case (state)
                STATE_IDLE: begin
                    done <= 1'b0;
                    if (start) begin
                        // Corner Case 1: Division by zero
                        if (is_div_by_zero) begin
                            busy  <= 1'b0;
                            done  <= 1'b1;
                            state <= STATE_DONE;
                            case (funct3)
                                `FUNCT3_DIV, `FUNCT3_DIVU: result <= 32'hFFFF_FFFF;
                                `FUNCT3_REM, `FUNCT3_REMU: result <= dividend_in;
                                default:                   result <= 32'hFFFF_FFFF;
                            endcase
                        end
                        // Corner Case 2: Signed overflow (-2^31 / -1)
                        else if (is_overflow) begin
                            busy  <= 1'b0;
                            done  <= 1'b1;
                            state <= STATE_DONE;
                            if (funct3 == `FUNCT3_DIV)
                                result <= 32'h8000_0000;
                            else // FUNCT3_REM
                                result <= 32'h0000_0000;
                        end
                        // Normal Multi-Cycle Division
                        else begin
                            busy          <= 1'b1;
                            count         <= 5'd31;
                            is_signed     <= is_signed_op;
                            is_rem_op     <= (funct3 == `FUNCT3_REM) || (funct3 == `FUNCT3_REMU);
                            neg_quotient  <= is_signed_op && (dividend_in[31] ^ divisor_in[31]);
                            neg_remainder <= is_signed_op && dividend_in[31];
                            divisor_reg   <= abs_divisor;
                            dividend_reg  <= abs_dividend;

                            // Initialize shift register: [64:32]=0, [31:0]=abs_dividend
                            // Execute first shift and subtract combinationally
                            shift_reg     <= {33'd0, abs_dividend};
                            state         <= STATE_DIV_STEP;
                        end
                    end else begin
                        busy <= 1'b0;
                    end
                end

                STATE_DIV_STEP: begin
                    busy <= 1'b1;
                    // Non-restoring division step
                    shift_reg <= {next_trial_rem, shift_reg[30:0], next_quotient_bit};

                    if (count == 5'd0) begin
                        state <= STATE_RESTORE_REM;
                    end else begin
                        count <= count - 5'd1;
                    end
                end

                STATE_RESTORE_REM: begin
                    busy  <= 1'b0;
                    done  <= 1'b1;
                    state <= STATE_DONE;

                    if (is_rem_op) begin
                        result <= final_remainder;
                    end else begin
                        result <= final_quotient;
                    end
                end

                STATE_DONE: begin
                    busy  <= 1'b0;
                    done  <= 1'b0;
                    state <= STATE_IDLE;
                end

                default: begin
                    state <= STATE_IDLE;
                    busy  <= 1'b0;
                    done  <= 1'b0;
                end
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // Formal & Simulation Assertion Monitor
    // -------------------------------------------------------------------------
    `include "divider_assert.vh"

endmodule
