// ==============================================================================
// AutoVision-RISC-V: ADAS Perception & Speed Control Implementation
// Module: adas.c
// Work Package: [WP-18][FW] ADAS Perception & Speed Management
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#include "adas.h"
#include "telemetry.h"

static uint16_t s_vehicle_speed_kmh = 60U; // Nominal cruising speed: 60 km/h
static uint16_t s_speed_limit_kmh   = 60U;
static uint32_t s_frame_counter     = 0U;

void adas_init(uint8_t filter_mode, uint8_t edge_threshold) {
    REG_CONV2D_FILTER_MODE = (uint32_t)(filter_mode & 0x03U);
    REG_CONV2D_THRESHOLD   = (uint32_t)(edge_threshold & 0xFFU);
    REG_CONV2D_ENABLE      = 0x01U;

    // Enable V2X Cipher with standard seed
    REG_CIPHER_SEED        = CIPHER_DEFAULT_SEED;
    REG_CIPHER_ENABLE      = 0x01U;

    s_vehicle_speed_kmh    = 60U;
    s_speed_limit_kmh      = 60U;
    s_frame_counter        = 0U;
}

void adas_set_filter_mode(uint8_t mode) {
    REG_CONV2D_FILTER_MODE = (uint32_t)(mode & 0x03U);
}

void adas_set_edge_threshold(uint8_t thresh) {
    REG_CONV2D_THRESHOLD = (uint32_t)(thresh & 0xFFU);
}

void adas_read_telemetry(adas_telemetry_t *telem) {
    if (!telem) return;

    telem->sign_id           = (uint8_t)(REG_CLASSIFIER_SIGN_ID & 0x07U);
    telem->confidence        = (uint16_t)(REG_CLASSIFIER_CONF & 0xFFFFU);
    
    uint32_t bbox_raw        = REG_CLASSIFIER_BBOX;
    telem->bbox_ymin         = (uint8_t)((bbox_raw >> 24) & 0xFFU);
    telem->bbox_xmin         = (uint8_t)((bbox_raw >> 16) & 0xFFU);
    telem->bbox_ymax         = (uint8_t)((bbox_raw >> 8)  & 0xFFU);
    telem->bbox_xmax         = (uint8_t)(bbox_raw & 0xFFU);
    
    telem->aeb_hardware_trip = (uint8_t)(REG_CLASSIFIER_AEB_TRIP & 0x01U);
    telem->current_speed_kmh = s_vehicle_speed_kmh;
    telem->current_limit_kmh = s_speed_limit_kmh;
    telem->frame_sequence    = s_frame_counter++;
}

void adas_update_vehicle_state(adas_telemetry_t *telem) {
    if (!telem) return;

    // Emergency STOP switch or Autonomous Emergency Braking (AEB) Trip
    if (telem->aeb_hardware_trip != 0) {
        s_vehicle_speed_kmh = 0;
        s_speed_limit_kmh   = 0;
        actuator_set_brake_override(BRAKE_MODE_FORCE_TRIP);
        return;
    }

    // Evaluate Obstacle Classification and trigger Autonomous Emergency Braking
    switch (telem->sign_id) {
        case SIGN_ID_STOP:
            // Immediate hardware AEB brake trip: rapid deceleration to 0 km/h
            if (s_vehicle_speed_kmh > 0) {
                if (s_vehicle_speed_kmh >= 15) {
                    s_vehicle_speed_kmh -= 15;
                } else {
                    s_vehicle_speed_kmh = 0;
                }
            }
            actuator_set_brake_override(BRAKE_MODE_FORCE_TRIP);
            break;

        case SIGN_ID_YIELD:
            // Yield / caution sign: slow to 30 km/h
            s_speed_limit_kmh = 30;
            if (s_vehicle_speed_kmh > 30) {
                s_vehicle_speed_kmh -= 5;
            }
            actuator_set_brake_override(BRAKE_MODE_AUTO);
            break;

        case SIGN_ID_SPEED_50:
            // Speed Limit 50 km/h detected
            s_speed_limit_kmh = 50;
            if (s_vehicle_speed_kmh > 50) {
                s_vehicle_speed_kmh -= 2;
            } else if (s_vehicle_speed_kmh < 50) {
                s_vehicle_speed_kmh += 1;
            }
            actuator_set_brake_override(BRAKE_MODE_AUTO);
            break;

        case SIGN_ID_NONE:
        default:
            // Cruise control acceleration back to speed limit
            if (s_vehicle_speed_kmh < s_speed_limit_kmh) {
                s_vehicle_speed_kmh += 1;
            } else if (s_vehicle_speed_kmh > s_speed_limit_kmh) {
                s_vehicle_speed_kmh -= 1;
            }
            actuator_set_brake_override(BRAKE_MODE_AUTO);
            break;
    }

    telem->current_speed_kmh = s_vehicle_speed_kmh;
    telem->current_limit_kmh = s_speed_limit_kmh;
}
