// ==============================================================================
// AutoVision-RISC-V: Tri-Color RGB AEB Brake Driver & Actuator Controller
// Module: actuator_controller.v
// Work Package: [WP-13][SOC] (Issue #13), [WP-15][SOC]
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Autonomous Emergency Braking (AEB) physical actuator driver and board telemetry
// controller interfacing with Nexys A7 tri-color RGB LEDs, 16 user LEDs, and 16 switches.
//
// Actuator States:
//   - RED   (Emergency Brake): Tripped by hardware edge classifier or CPU override
//   - AMBER (Caution / Yield): Tripped by YIELD geometric sign detection
//   - GREEN (Cruising): Nominal obstacle-free autonomous transit
// ==============================================================================

`timescale 1ns / 1ps

module actuator_controller (
    input  wire        clk,
    input  wire        reset_n,

    // Hardware Autonomous Interlock & Classifier Telemetry
    input  wire        aeb_hardware_trip,
    input  wire [2:0]  detected_sign_id,

    // CPU MMIO Override Registers
    input  wire [1:0]  manual_brake_override, // 0: Auto, 1: Force Brake, 2: Force Release
    input  wire        manual_rgb_enable,
    input  wire [2:0]  manual_rgb_color,      // {Red, Green, Blue}
    input  wire [15:0] mmio_led_data,

    // Nexys A7 Physical Board Inputs
    input  wire [15:0] board_switches,

    // Physical Actuator Outputs (Nexys A7 Pins)
    output reg         rgb_led_red,
    output reg         rgb_led_green,
    output reg         rgb_led_blue,
    output reg  [15:0] board_leds,

    // Interconnect Feedbacks
    output reg         effective_aeb_active,
    output wire [1:0]  filter_mode_switch,
    output wire [7:0]  threshold_switch,
    output wire        switch_override_enable
);

    // Switch decoding
    // Immediate override when SW[15] is UP, OR whenever model switches SW[1:0] or threshold switches SW[9:2] are manipulated!
    assign switch_override_enable = board_switches[15] || (board_switches[1:0] != 2'b00) || (board_switches[9:2] != 8'd0);
    assign filter_mode_switch     = board_switches[1:0];
    assign threshold_switch       = board_switches[9:2];

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            rgb_led_red          <= 1'b0;
            rgb_led_green        <= 1'b1; // Default green cruise
            rgb_led_blue         <= 1'b0;
            board_leds           <= 16'h0000;
            effective_aeb_active <= 1'b0;
        end else begin
            // -----------------------------------------------------------------
            // AEB Arbitration Logic: Controlled directly by SW[10]
            // Emergency brake is applied ONLY when break switch SW[10] is ON!
            // When SW[10] is OFF, emergency brake is immediately released.
            // -----------------------------------------------------------------
            if (board_switches[10]) begin
                effective_aeb_active <= 1'b1;
            end else if (manual_brake_override == 2'b10) begin
                effective_aeb_active <= 1'b0;
            end else if (aeb_hardware_trip && !board_switches[15]) begin
                effective_aeb_active <= 1'b1;
            end else begin
                effective_aeb_active <= 1'b0;
            end

            // -----------------------------------------------------------------
            // Tri-Color RGB LED Actuation
            // -----------------------------------------------------------------
            if (manual_rgb_enable) begin
                rgb_led_red   <= manual_rgb_color[2];
                rgb_led_green <= manual_rgb_color[1];
                rgb_led_blue  <= manual_rgb_color[0];
            end else if (board_switches[10] || (aeb_hardware_trip && !board_switches[15])) begin
                // Solid RED: Emergency Brake Active
                rgb_led_red   <= 1'b1;
                rgb_led_green <= 1'b0;
                rgb_led_blue  <= 1'b0;
            end else if (detected_sign_id == 3'b010) begin
                // AMBER / YELLOW: Caution / Yield
                rgb_led_red   <= 1'b1;
                rgb_led_green <= 1'b1;
                rgb_led_blue  <= 1'b0;
            end else begin
                // GREEN: Cruising / Nominal Path
                rgb_led_red   <= 1'b0;
                rgb_led_green <= 1'b1;
                rgb_led_blue  <= 1'b0;
            end

            // -----------------------------------------------------------------
            // 16-Bit Board Status LEDs Mapping
            // -----------------------------------------------------------------
            board_leds[15:8] <= mmio_led_data[15:8];
            board_leds[7:5]  <= detected_sign_id;
            board_leds[4]    <= board_switches[10];
            board_leds[3:1]  <= detected_sign_id;
            board_leds[0]    <= board_switches[10];
        end
    end

endmodule
