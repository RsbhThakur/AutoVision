// ==============================================================================
// AutoVision-RISC-V: Multiplexed 8-Digit 7-Segment Display & RGB Driver
// Module: seven_seg_driver.v
// Work Package: [WP-13][SOC] (Issue #13)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Multiplexed 8-digit 7-segment display driver and vehicle actuator RGB LED
// controller for the Digilent Nexys A7-100T FPGA board:
//   1. 1 kHz Flicker-Free Time-Division Multiplexer (TDM) across 8 digits.
//   2. Real-Time ADAS Telemetry Display:
//        - Digits [7:4]: Vehicle speed / target speed limit (e.g., SP-50, 0050)
//        - Digits [3:0]: Detected sign code / AEB status (e.g., StOP, CLr, brAK)
//   3. Tri-Color RGB Actuator LED Controller:
//        - RED   (3'b100): Autonomous Emergency Brake Tripped (aeb_trigger=1)
//        - AMBER (3'b110): Warning / Yield Sign Ahead
//        - GREEN (3'b010): Normal Cruise / Path Clear
// ==============================================================================

`timescale 1ns / 1ps

module seven_seg_driver #(
    parameter CLK_FREQ_HZ  = 50_000_000,
    parameter SCAN_DIVIDER = 6250         // 50 MHz / (1000 Hz * 8 digits) = 6250 cycles/digit
)(
    input  wire        clk,               // 50.0 MHz master system clock
    input  wire        reset_n,           // Active-low asynchronous reset
    input  wire [15:0] speed_data,        // Digits [7:4] BCD/Hex telemetry value
    input  wire [15:0] status_code,       // Digits [3:0] ADAS status mnemonic
    input  wire        aeb_trigger,       // Direct hardware AEB trip flag
    output reg  [7:0]  anode,             // Active-low digit select anodes (AN[7:0])
    output reg  [6:0]  cathode,           // Active-low segment cathodes (CA..CG)
    output reg         dp,                // Active-low decimal point cathode
    output reg  [2:0]  rgb_led            // Tri-color RGB LED drive {R, G, B}
);

    // -------------------------------------------------------------------------
    // 1 kHz Multiplexing Scan Prescaler
    // -------------------------------------------------------------------------
    reg [15:0] scan_counter;
    reg [2:0]  digit_sel;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            scan_counter <= 16'd0;
            digit_sel    <= 3'd0;
        end else begin
            if (scan_counter >= (SCAN_DIVIDER - 1)) begin
                scan_counter <= 16'd0;
                digit_sel    <= digit_sel + 3'd1;
            end else begin
                scan_counter <= scan_counter + 16'd1;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Anode Active-Low Decoder (One-Cold Invariant)
    // -------------------------------------------------------------------------
    always @(*) begin
        case (digit_sel)
            3'd0: anode = 8'b11111110; // Digit 0 (Rightmost)
            3'd1: anode = 8'b11111101; // Digit 1
            3'd2: anode = 8'b11111011; // Digit 2
            3'd3: anode = 8'b11110111; // Digit 3
            3'd4: anode = 8'b11101111; // Digit 4
            3'd5: anode = 8'b11011111; // Digit 5
            3'd6: anode = 8'b10111111; // Digit 6
            3'd7: anode = 8'b01111111; // Digit 7 (Leftmost)
            default: anode = 8'b11111111;
        endcase
    end

    // -------------------------------------------------------------------------
    // Multiplexed Nibble Selector
    // -------------------------------------------------------------------------
    reg [3:0] curr_nibble;

    always @(*) begin
        case (digit_sel)
            3'd0: curr_nibble = status_code[3:0];
            3'd1: curr_nibble = status_code[7:4];
            3'd2: curr_nibble = status_code[11:8];
            3'd3: curr_nibble = status_code[15:12];
            3'd4: curr_nibble = speed_data[3:0];
            3'd5: curr_nibble = speed_data[7:4];
            3'd6: curr_nibble = speed_data[11:8];
            3'd7: curr_nibble = speed_data[15:12];
            default: curr_nibble = 4'h0;
        endcase
    end

    // -------------------------------------------------------------------------
    // 7-Segment Active-Low Font Decoder: {ca, cb, cc, cd, ce, cf, cg}
    // -------------------------------------------------------------------------
    always @(*) begin
        case (curr_nibble)
            4'h0: cathode = 7'b0000001; // "0"
            4'h1: cathode = 7'b1001111; // "1"
            4'h2: cathode = 7'b0010010; // "2"
            4'h3: cathode = 7'b0000110; // "3"
            4'h4: cathode = 7'b1001100; // "4"
            4'h5: cathode = 7'b0100100; // "5" / "S"
            4'h6: cathode = 7'b0100000; // "6"
            4'h7: cathode = 7'b0001111; // "7"
            4'h8: cathode = 7'b0000000; // "8"
            4'h9: cathode = 7'b0000100; // "9"
            4'hA: cathode = 7'b0001000; // "A" / "t"
            4'hB: cathode = 7'b1100000; // "b"
            4'hC: cathode = 7'b0110001; // "C"
            4'hD: cathode = 7'b1000010; // "d"
            4'hE: cathode = 7'b0110000; // "E"
            4'hF: cathode = 7'b0111000; // "F" / "P"
            default: cathode = 7'b1111111;
        endcase
    end

    // Decimal point cathode (active low, active on digit 4 as separator)
    always @(*) begin
        dp = (digit_sel == 3'd4) ? 1'b0 : 1'b1;
    end

    // -------------------------------------------------------------------------
    // Tri-Color RGB LED Actuator Logic
    // Instantaneous combinational trip logic for 0-cycle hardware latency
    // -------------------------------------------------------------------------
    always @(*) begin
        if (aeb_trigger) begin
            // Autonomous Emergency Brake Tripped: High-Intensity RED
            rgb_led = 3'b100;
        end else if (status_code[15:12] == 4'hE || status_code[3:0] == 4'h2) begin
            // Warning / Yield ahead: AMBER / YELLOW (Red + Green)
            rgb_led = 3'b110;
        end else begin
            // Clear path / normal cruise: GREEN
            rgb_led = 3'b010;
        end
    end

    // -------------------------------------------------------------------------
    // Formal Verification & Assertion Monitors
    // -------------------------------------------------------------------------
    `include "telemetry_assert.vh"

endmodule
