// ==============================================================================
// AutoVision-RISC-V: ADAS Perception & Speed Control Interface
// Header: adas.h
// Work Package: [WP-18][FW] ADAS Perception & Speed Management
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#ifndef ADAS_H
#define ADAS_H

#include "../include/autovision_mmio.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    uint8_t  sign_id;
    uint16_t confidence;
    uint8_t  bbox_xmin;
    uint8_t  bbox_ymin;
    uint8_t  bbox_xmax;
    uint8_t  bbox_ymax;
    uint8_t  aeb_hardware_trip;
    uint16_t current_speed_kmh;
    uint16_t current_limit_kmh;
    uint32_t frame_sequence;
} adas_telemetry_t;

void adas_init(uint8_t filter_mode, uint8_t edge_threshold);
void adas_set_filter_mode(uint8_t mode);
void adas_set_edge_threshold(uint8_t thresh);
void adas_read_telemetry(adas_telemetry_t *telem);
void adas_update_vehicle_state(adas_telemetry_t *telem);

#ifdef __cplusplus
}
#endif

#endif // ADAS_H
