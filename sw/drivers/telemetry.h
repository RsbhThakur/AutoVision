// ==============================================================================
// AutoVision-RISC-V: Telemetry & Actuator Display Device Driver Interface
// Header: telemetry.h
// Work Package: [WP-18][FW] Telemetry & HUD Actuator Driver
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#ifndef TELEMETRY_H
#define TELEMETRY_H

#include "../include/autovision_mmio.h"

#ifdef __cplusplus
extern "C" {
#endif

// 7-Segment telemetry routines
void seven_seg_init(void);
void seven_seg_write_raw(uint32_t low_digits, uint32_t high_digits, uint8_t decimal_points);
void seven_seg_display_hex(uint32_t val);
void seven_seg_display_speed(uint16_t current_speed_kmh, uint16_t limit_speed_kmh);
void seven_seg_display_adas(uint8_t sign_id, uint16_t confidence, uint8_t aeb_active);

// Actuator and RGB LED routines
void actuator_init(void);
void actuator_set_brake_override(uint8_t mode);
void rgb_led_set_manual(uint8_t enable_manual, uint8_t color_3bit);
void board_leds_write(uint16_t mask);

#ifdef __cplusplus
}
#endif

#endif // TELEMETRY_H
