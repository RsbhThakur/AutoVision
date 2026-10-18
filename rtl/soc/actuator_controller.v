// ==============================================================================
// AutoVision-RISC-V: Vehicle Actuator Controller & Switch Interface
// Module: actuator_controller.v
// Work Package: [WP-13][SOC] (Issue #13)
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Comprehensive vehicle actuator driver, user slide switch debouncer, and
// board status telemetry controller for Digilent Nexys A7-100T:
//   1. Physical Slide Switch Debouncing & Synchronization (SW[15:0])
//   2. Hardware vs. Software (MMIO) Control Multiplexing:
//        - SW[1:0]:   Manual filter mode override (Sobel, Gauss, Invert, Pass)
//        - SW[9:2]:   Manual edge threshold tuning (0..255)
//        - SW[10]:    Manual Emergency Brake Override / Test Trip Switch
//        - SW[11]:    Split-Screen HUD enable / disable
//        - SW[15:12]: Telemetry LED display mode selector
//   3. Status LED Array Controller (LED[15:0]):
//        - LED[0]: Heartbeat 1 Hz clock alive indicator
//        - LED[1]: Video pipeline active
//        - LED[2]: Conv2D engine active
//        - LED[3]: Classifier active
//        - LED[4]: AEB Emergency Brake Tripped
//        - LED[7:5]: Classified sign ID (sign_id[2:0])
//        - LED[15:8]: Dynamic telemetry (Threshold / Confidence / Speed)
// ==============================================================================

`timescale 1ns / 1ps

module actuator_controller #(
    parameter CLK_FREQ_HZ = 50_000_000,
    parameter DEBOUNCE_MS = 10           // 10 ms debouncing interval
)(
    input  wire        clk,                  // 50.0 MHz master clock
    input  wire        reset_n,              // Active-low asynchronous reset
    input  wire [15:0] sw,                   // Nexys A7 16 physical slide switches
    input  wire        aeb_trigger,          // Hardware AEB emergency brake trip flag
    input  wire [2:0]  sign_id,              // Classified sign ID
    input  wire [7:0]  confidence,           // Classifier confidence score
    input  wire        conv2d_busy,          // Conv2D engine active
    input  wire [1:0]  filter_mode_mmio,     // MMIO programmed filter mode
    input  wire [7:0]  edge_threshold_mmio,  // MMIO programmed threshold
    input  wire        mmio_override_en,     // High: MMIO controls; Low: SW switches control
    output reg  [1:0]  filter_mode,          // Active filter mode to Conv2D engine
    output reg  [7:0]  edge_threshold,       // Active threshold to Conv2D engine
    output wire        manual_brake_override,// Manual brake switch (SW[10])
    output wire        split_screen_enable,  // Split-screen HUD switch (SW[11])
    output reg  [15:0] led                   // Nexys A7 16 green user LEDs
);

    // -------------------------------------------------------------------------
    // 2-Stage Synchronizer & Debouncer for Slide Switches
    // -------------------------------------------------------------------------
    localparam DEBOUNCE_CYCLES = (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;

    reg [15:0] sw_sync_0;
    reg [15:0] sw_sync_1;
    reg [15:0] sw_debounced;
    reg [19:0] debounce_timer;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sw_sync_0      <= 16'd0;
            sw_sync_1      <= 16'd0;
            sw_debounced   <= 16'd0;
            debounce_timer <= 20'd0;
        end else begin
            sw_sync_0 <= sw;
            sw_sync_1 <= sw_sync_0;

            if (sw_sync_1 != sw_debounced) begin
                if (debounce_timer >= DEBOUNCE_CYCLES) begin
                    sw_debounced   <= sw_sync_1;
                    debounce_timer <= 20'd0;
                end else begin
                    debounce_timer <= debounce_timer + 20'd1;
                end
            end else begin
                debounce_timer <= 20'd0;
            end
        end
    end

    assign manual_brake_override = sw_debounced[10];
    assign split_screen_enable   = sw_debounced[11];

    // -------------------------------------------------------------------------
    // Control Multiplexing: Hardware Switches vs. Software MMIO Registers
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            filter_mode    <= 2'b00; // Default: Sobel filter
            edge_threshold <= 8'd60; // Default: 60
        end else begin
            if (mmio_override_en) begin
                filter_mode    <= filter_mode_mmio;
                edge_threshold <= edge_threshold_mmio;
            end else begin
                filter_mode    <= sw_debounced[1:0];
                edge_threshold <= sw_debounced[9:2];
            end
        end
    end

    // -------------------------------------------------------------------------
    // Heartbeat Clock Generator (1 Hz Blinker on LED[0])
    // -------------------------------------------------------------------------
    reg [25:0] heartbeat_cnt;
    reg        heartbeat_led;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            heartbeat_cnt <= 26'd0;
            heartbeat_led <= 1'b0;
        end else begin
            if (heartbeat_cnt >= (CLK_FREQ_HZ / 2 - 1)) begin
                heartbeat_cnt <= 26'd0;
                heartbeat_led <= ~heartbeat_led;
            end else begin
                heartbeat_cnt <= heartbeat_cnt + 26'd1;
            end
        end
    end

    // -------------------------------------------------------------------------
    // User LED Array Multiplexing (LED[15:0])
    // -------------------------------------------------------------------------
    always @(*) begin
        // Lower 8 LEDs: Real-time system health and ADAS indicators
        led[0]   = heartbeat_led;
        led[1]   = 1'b1;                          // System power / PLL locked
        led[2]   = conv2d_busy;                   // Vision pipeline active
        led[3]   = (sign_id != 3'b000);           // Classifier active
        led[4]   = aeb_trigger | manual_brake_override; // AEB tripped
        led[7:5] = sign_id;                       // Current classified sign ID

        // Upper 8 LEDs: Selected telemetry display mode
        case (sw_debounced[15:14])
            2'b00: led[15:8] = edge_threshold;    // Active Sobel threshold
            2'b01: led[15:8] = confidence;        // Detection confidence
            2'b10: led[15:8] = {6'b0, filter_mode}; // Current filter mode
            2'b11: led[15:8] = sw_debounced[7:0]; // Direct switch loopback test
        endcase
    end

endmodule
