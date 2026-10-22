// ==============================================================================
// AutoVision-RISC-V: Telemetry & Actuator Display Device Driver Implementation
// Module: telemetry.c
// Work Package: [WP-18][FW] Telemetry & HUD Actuator Driver
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#include "telemetry.h"

void seven_seg_init(void) {
    REG_SEVEN_SEG_LOW  = 0x00000000U;
    REG_SEVEN_SEG_HIGH = 0x00000000U;
    REG_SEVEN_SEG_DP   = 0x00000000U;
}

void seven_seg_write_raw(uint32_t low_digits, uint32_t high_digits, uint8_t decimal_points) {
    REG_SEVEN_SEG_LOW  = low_digits;
    REG_SEVEN_SEG_HIGH = high_digits;
    REG_SEVEN_SEG_DP   = (uint32_t)decimal_points;
}

void seven_seg_display_hex(uint32_t val) {
    REG_SEVEN_SEG_LOW  = val & 0xFFFFU;
    REG_SEVEN_SEG_HIGH = (val >> 16) & 0xFFFFU;
    REG_SEVEN_SEG_DP   = 0x00U;
}

void seven_seg_display_speed(uint16_t current_speed_kmh, uint16_t limit_speed_kmh) {
    // Digits 3..0 (Low): Current vehicle speed (e.g., 0048)
    // Digits 7..4 (High): Speed limit (e.g., 0050)
    uint32_t c_d0 = (current_speed_kmh % 10);
    uint32_t c_d1 = ((current_speed_kmh / 10) % 10);
    uint32_t c_d2 = ((current_speed_kmh / 100) % 10);
    uint32_t c_d3 = 0;
    uint32_t low_val = (c_d3 << 12) | (c_d2 << 8) | (c_d1 << 4) | c_d0;

    uint32_t l_d0 = (limit_speed_kmh % 10);
    uint32_t l_d1 = ((limit_speed_kmh / 10) % 10);
    uint32_t l_d2 = ((limit_speed_kmh / 100) % 10);
    uint32_t l_d3 = 0;
    uint32_t high_val = (l_d3 << 12) | (l_d2 << 8) | (l_d1 << 4) | l_d0;

    REG_SEVEN_SEG_LOW  = low_val;
    REG_SEVEN_SEG_HIGH = high_val;
    REG_SEVEN_SEG_DP   = 0x10U; // Center dot separator
}

void seven_seg_display_adas(uint8_t sign_id, uint16_t confidence, uint8_t aeb_active) {
    // High digits (7..4): Sign ID and AEB alert flag
    // e.g. 0x01 = STOP, 0x02 = YIELD, 0x03 = SPEED
    uint32_t high_val = ((uint32_t)sign_id << 12) | ((uint32_t)aeb_active << 8) | 0x00U;
    // Low digits (3..0): Confidence percentage or edge magnitude
    uint32_t low_val  = (uint32_t)(confidence & 0xFFFFU);

    REG_SEVEN_SEG_LOW  = low_val;
    REG_SEVEN_SEG_HIGH = high_val;
    REG_SEVEN_SEG_DP   = aeb_active ? 0xFFU : 0x00U;
}

void actuator_init(void) {
    REG_ACTUATOR_OVERRIDE   = BRAKE_MODE_AUTO;
    REG_ACTUATOR_MANUAL_RGB = 0x00U;
    REG_ACTUATOR_LEDS       = 0x0001U; // Heartbeat LED on bit 0
}

void actuator_set_brake_override(uint8_t mode) {
    REG_ACTUATOR_OVERRIDE = (uint32_t)(mode & 0x03U);
}

void rgb_led_set_manual(uint8_t enable_manual, uint8_t color_3bit) {
    uint32_t val = ((uint32_t)(enable_manual & 0x01U) << 3) | (uint32_t)(color_3bit & 0x07U);
    REG_ACTUATOR_MANUAL_RGB = val;
}

void board_leds_write(uint16_t mask) {
    REG_ACTUATOR_LEDS = (uint32_t)mask;
}
