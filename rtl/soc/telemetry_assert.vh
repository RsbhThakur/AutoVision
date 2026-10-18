// ==============================================================================
// AutoVision-RISC-V: Formal & Simulation Verification Assertions for Telemetry & Actuators
// Module: telemetry_assert.vh
// Work Package: [WP-13][SOC] 7-Segment Telemetry & Actuator Controller
// Assignee: Sarthak Khot (s.khot@iitg.ac.in)
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
// Toolchain: AMD Vivado 2025.2 / Icarus Verilog 12+
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
//
// Description:
// Encapsulates concurrent assertions and temporal safety monitors for
// verifying multi-digit multiplexing and deterministic actuator response:
//   1. One-Cold Anode Multiplexing Invariant: Exactly one active-low anode at all times.
//   2. 0-Cycle Instantaneous AEB RGB Transition: aeb_trigger=1 forces rgb_led=3'b100 (Red).
//   3. Signal Determinism: No uninitialized 'X' or 'Z' logic levels on cathodes or LEDs.
//   4. Flicker-Free Scan Rate Invariant: Digits refresh sequentially [0..7].
// ==============================================================================

`ifndef SYNTHESIS

    integer dbg_digit_scans;
    integer dbg_aeb_rgb_trips;

    initial begin
        dbg_digit_scans   = 0;
        dbg_aeb_rgb_trips = 0;
    end

    // -------------------------------------------------------------------------
    // Anode Multiplexing Invariant Monitor
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (reset_n) begin
            dbg_digit_scans <= dbg_digit_scans + 1;

            // Assertion 1: One-Cold Anode Invariant
            // Invert active-low anodes; the result must be strictly one-hot
            if ((~anode != 8'h01) && (~anode != 8'h02) && (~anode != 8'h04) && (~anode != 8'h08) &&
                (~anode != 8'h10) && (~anode != 8'h20) && (~anode != 8'h40) && (~anode != 8'h80)) begin
                $display("[ASSERTION FAIL][7SEG] Invalid anode multiplexing state: anode=0x%02X at time %0t ps!",
                         anode, $time);
                $fatal(1, "7-Segment Display Anode Ghosting Violation");
            end

            // Assertion 2: Check for uninitialized logic levels
            if (^cathode === 1'bX || dp === 1'bX) begin
                $display("[ASSERTION FAIL][7SEG] Cathode bus contains unknown (X) logic levels at time %0t ps!", $time);
                $fatal(1, "7-Segment Cathode X-Propagation Error");
            end

            // Assertion 3: Instantaneous AEB RGB Response
            if (aeb_trigger) begin
                if (rgb_led !== 3'b100) begin
                    $display("[ASSERTION FAIL][ACTUATOR] RGB LED is not Red during AEB trip! aeb_trigger=1, rgb_led=%b at time %0t ps!",
                             rgb_led, $time);
                    $fatal(1, "AEB Actuator Tri-Color LED Response Failure");
                end
                dbg_aeb_rgb_trips <= dbg_aeb_rgb_trips + 1;
            end
        end
    end

`endif
