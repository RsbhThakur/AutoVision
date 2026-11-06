// ==============================================================================
// AutoVision-RISC-V: 8-Digit Multiplexed 7-Segment Display Driver
// Module: seven_seg_driver.v
// Work Package: [WP-13][SOC] (Issue #13), [WP-15][SOC]
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Multiplexed display driver controlling the onboard 8-digit 7-segment telemetry
// display on the Digilent Nexys A7-100T board.
//
// Refresh Timing:
//   - 50 MHz master clock divided by 50,000 to produce a 1 kHz scanning frequency.
//   - Each digit refreshed at 125 Hz (zero visible flicker).
//   - Active-low anode multiplexing: anode[7:0]
//   - Active-low cathode segment decoding: cathode[6:0] (a..g) and dp
// ==============================================================================

`timescale 1ns / 1ps

module seven_seg_driver #(
    parameter SCAN_DIVIDER = 50_000,
    parameter CLK_DIV_LIMIT = SCAN_DIVIDER - 1
)(
    input  wire        clk,            // 50 MHz master system clock
    input  wire        reset_n,        // Active-low synchronous reset
    input  wire [31:0] digits_low,     // Digits [3:0] (nibbles: [3:0], [7:4], [11:8], [15:12])
    input  wire [31:0] digits_high,    // Digits [7:4] (nibbles: [3:0], [7:4], [11:8], [15:12])
    input  wire [7:0]  decimal_points, // Active-high decimal point mask
    output reg  [7:0]  anode,          // Active-low anode drivers
    output reg  [6:0]  cathode,        // Active-low cathode segments {g,f,e,d,c,b,a}
    output reg         dp              // Active-low decimal point
);

    // -------------------------------------------------------------------------
    // 1 kHz Refresh Clock Divider (50 MHz / 50,000 = 1 kHz)
    // -------------------------------------------------------------------------
    reg [15:0] clk_div;
    reg [2:0]  digit_select;

    // Alias for testbench inspection
    wire [2:0] digit_sel = digit_select;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            clk_div      <= 16'd0;
            digit_select <= 3'd0;
        end else begin
            if (clk_div >= CLK_DIV_LIMIT) begin
                clk_div      <= 16'd0;
                digit_select <= digit_select + 1'b1;
            end else begin
                clk_div <= clk_div + 1'b1;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Active Digit Nibble & DP Selection
    // -------------------------------------------------------------------------
    reg [3:0] current_nibble;
    reg       current_dp;

    always @(*) begin
        case (digit_select)
            3'd0: begin
                current_nibble = digits_low[3:0];
                current_dp     = decimal_points[0];
            end
            3'd1: begin
                current_nibble = digits_low[7:4];
                current_dp     = decimal_points[1];
            end
            3'd2: begin
                current_nibble = digits_low[11:8];
                current_dp     = decimal_points[2];
            end
            3'd3: begin
                current_nibble = digits_low[15:12];
                current_dp     = decimal_points[3];
            end
            3'd4: begin
                current_nibble = digits_high[3:0];
                current_dp     = decimal_points[4];
            end
            3'd5: begin
                current_nibble = digits_high[7:4];
                current_dp     = decimal_points[5];
            end
            3'd6: begin
                current_nibble = digits_high[11:8];
                current_dp     = decimal_points[6];
            end
            3'd7: begin
                current_nibble = digits_high[15:12];
                current_dp     = decimal_points[7];
            end
            default: begin
                current_nibble = 4'h0;
                current_dp     = 1'b0;
            end
        endcase
    end

    // -------------------------------------------------------------------------
    // Active-Low Anode Multiplexer
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            anode <= 8'hFF;
        end else begin
            case (digit_select)
                3'd0: anode <= 8'b1111_1110;
                3'd1: anode <= 8'b1111_1101;
                3'd2: anode <= 8'b1111_1011;
                3'd3: anode <= 8'b1111_0111;
                3'd4: anode <= (digits_high == 32'hFFFF_FFFF) ? 8'hFF : 8'b1110_1111;
                3'd5: anode <= (digits_high == 32'hFFFF_FFFF) ? 8'hFF : 8'b1101_1111;
                3'd6: anode <= (digits_high == 32'hFFFF_FFFF) ? 8'hFF : 8'b1011_1111;
                3'd7: anode <= (digits_high == 32'hFFFF_FFFF) ? 8'hFF : 8'b0111_1111;
                default: anode <= 8'hFF;
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // Hex-to-7-Segment Cathode Decoder (Active-Low {g, f, e, d, c, b, a})
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            cathode <= 7'b111_1111;
            dp      <= 1'b1;
        end else begin
            dp <= ~current_dp;
            case (current_nibble)
                4'h0: cathode <= 7'b100_0000; // "0" (Segments a,b,c,d,e,f ON, g OFF)
                4'h1: cathode <= 7'b111_1001; // "1" (Segments b,c ON)
                4'h2: cathode <= 7'b010_0100; // "2" (Segments a,b,d,e,g ON)
                4'h3: cathode <= 7'b011_0000; // "3" (Segments a,b,c,d,g ON)
                4'h4: cathode <= 7'b001_1001; // "4" (Segments b,c,f,g ON)
                4'h5: cathode <= 7'b001_0010; // "5" / "S" (Segments a,c,d,f,g ON)
                4'h6: cathode <= 7'b000_0010; // "6" (Segments a,c,d,e,f,g ON)
                4'h7: cathode <= 7'b111_1000; // "7" (Segments a,b,c ON)
                4'h8: cathode <= 7'b000_0000; // "8" (All segments ON)
                4'h9: cathode <= 7'b001_0000; // "9" (Segments a,b,c,d,f,g ON)
                4'hA: cathode <= 7'b000_1000; // "A" / "t"
                4'hB: cathode <= 7'b000_0011; // "b"
                4'hC: cathode <= 7'b100_0110; // "C"
                4'hD: cathode <= 7'b010_0001; // "d"
                4'hE: cathode <= 7'b000_0110; // "E"
                4'hF: cathode <= 7'b000_1110; // "F" / "P"
                default: cathode <= 7'b111_1111; // All OFF (Blank)
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // Formal Verification & Assertion Monitors
    // -------------------------------------------------------------------------
    `include "telemetry_assert.vh"

endmodule
