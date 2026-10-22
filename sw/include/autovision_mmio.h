// ==============================================================================
// AutoVision-RISC-V: Memory-Mapped I/O (MMIO) Hardware Register Definitions
// Header: autovision_mmio.h
// Work Package: [WP-18][FW] Embedded ADAS Firmware Architecture
// Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
// Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
// ==============================================================================

#ifndef AUTOVISION_MMIO_H
#define AUTOVISION_MMIO_H

#ifdef __cplusplus
extern "C" {
#endif

// -----------------------------------------------------------------------------
// Fixed-width integer definitions for bare-metal RISC-V execution
// -----------------------------------------------------------------------------
typedef unsigned char      uint8_t;
typedef unsigned short     uint16_t;
typedef unsigned int       uint32_t;
typedef signed char        int8_t;
typedef signed short       int16_t;
typedef signed int         int32_t;

// Volatile register access macros
#define MMIO_REG32(addr)   (*(volatile uint32_t *)(addr))
#define MMIO_REG16(addr)   (*(volatile uint16_t *)(addr))
#define MMIO_REG8(addr)    (*(volatile uint8_t  *)(addr))

// -----------------------------------------------------------------------------
// SoC Address Map Allocation (matches rtl/soc/mmio_crossbar.v)
// -----------------------------------------------------------------------------
#define IMEM_BASE_ADDR           0x00000000U // Instruction BRAM (16 KB)
#define DMEM_BASE_ADDR           0x00010000U // Data BRAM (16 KB)
#define PERIPH_BASE_ADDR         0x80000000U // MMIO Peripheral Base

// 1. Conv2D Spatial Filtering Accelerator Engine (0x8000_0010 - 0x8000_001F)
#define CONV2D_BASE_ADDR         0x80000010U
#define REG_CONV2D_FILTER_MODE   MMIO_REG32(CONV2D_BASE_ADDR + 0x00U) // [1:0] 0:Sobel, 1:Gauss, 2:Invert, 3:Pass
#define REG_CONV2D_THRESHOLD     MMIO_REG32(CONV2D_BASE_ADDR + 0x04U) // [7:0] Edge detection magnitude threshold
#define REG_CONV2D_ENABLE        MMIO_REG32(CONV2D_BASE_ADDR + 0x08U) // [0]   1: Enable engine

#define FILTER_MODE_SOBEL        0x00U
#define FILTER_MODE_GAUSSIAN     0x01U
#define FILTER_MODE_INVERT       0x02U
#define FILTER_MODE_PASS         0x03U

// 2. Edge-AI Geometric Obstacle Classifier & AEB Telemetry (0x8000_0020 - 0x8000_002F)
#define CLASSIFIER_BASE_ADDR     0x80000020U
#define REG_CLASSIFIER_SIGN_ID   MMIO_REG32(CLASSIFIER_BASE_ADDR + 0x00U) // [2:0] Detected traffic obstacle ID
#define REG_CLASSIFIER_CONF      MMIO_REG32(CLASSIFIER_BASE_ADDR + 0x04U) // [15:0] Confidence score / edge density
#define REG_CLASSIFIER_BBOX      MMIO_REG32(CLASSIFIER_BASE_ADDR + 0x08U) // {ymin[31:24], xmin[23:16], ymax[15:8], xmax[7:0]}
#define REG_CLASSIFIER_AEB_TRIP  MMIO_REG32(CLASSIFIER_BASE_ADDR + 0x0CU) // [0]   Hardware AEB emergency brake trip

#define SIGN_ID_NONE             0x00U
#define SIGN_ID_STOP             0x01U // Octagonal STOP Sign (Triggers AEB Emergency Brake)
#define SIGN_ID_YIELD            0x02U // Triangular YIELD Sign (Caution Alert)
#define SIGN_ID_SPEED_50         0x03U // Speed Limit 50 km/h Sign
#define SIGN_ID_PEDESTRIAN       0x04U // Pedestrian Crossing Hazard

// 3. Actuator & RGB LED Controller (0x8000_0030 - 0x8000_003F)
#define ACTUATOR_BASE_ADDR       0x80000030U
#define REG_ACTUATOR_OVERRIDE    MMIO_REG32(ACTUATOR_BASE_ADDR + 0x00U) // [1:0] 0:Auto, 1:Force Trip, 2:Force Release
#define REG_ACTUATOR_MANUAL_RGB  MMIO_REG32(ACTUATOR_BASE_ADDR + 0x04U) // [3]:Manual En, [2]:Red, [1]:Green, [0]:Blue
#define REG_ACTUATOR_LEDS        MMIO_REG32(ACTUATOR_BASE_ADDR + 0x08U) // [15:0] 16 Nexys A7 user LEDs

#define BRAKE_MODE_AUTO          0x00U
#define BRAKE_MODE_FORCE_TRIP    0x01U
#define BRAKE_MODE_FORCE_CLEAR   0x02U

#define RGB_COLOR_OFF            0x00U
#define RGB_COLOR_BLUE           0x01U
#define RGB_COLOR_GREEN          0x02U
#define RGB_COLOR_CYAN           0x03U
#define RGB_COLOR_RED            0x04U
#define RGB_COLOR_MAGENTA        0x05U
#define RGB_COLOR_YELLOW         0x06U
#define RGB_COLOR_WHITE          0x07U

// 4. 8-Digit Multiplexed 7-Segment Display Controller (0x8000_0040 - 0x8000_004F)
#define SEVEN_SEG_BASE_ADDR      0x80000040U
#define REG_SEVEN_SEG_LOW        MMIO_REG32(SEVEN_SEG_BASE_ADDR + 0x00U) // Digits 3..0 (4 bits hex each: [15:0])
#define REG_SEVEN_SEG_HIGH       MMIO_REG32(SEVEN_SEG_BASE_ADDR + 0x04U) // Digits 7..4 (4 bits hex each: [15:0])
#define REG_SEVEN_SEG_DP         MMIO_REG32(SEVEN_SEG_BASE_ADDR + 0x08U) // [7:0] Decimal point active-high enables

// 5. 115200-Baud Bi-Directional UART Transceiver (0x8000_0050 - 0x8000_005F)
#define UART_BASE_ADDR           0x80000050U
#define REG_UART_DATA            MMIO_REG32(UART_BASE_ADDR + 0x00U) // Read: RX Byte (acks RX); Write: TX Byte
#define REG_UART_STATUS          MMIO_REG32(UART_BASE_ADDR + 0x04U) // [1]: rx_valid, [0]: tx_ready
#define REG_UART_BAUD_DIV        MMIO_REG32(UART_BASE_ADDR + 0x08U) // [15:0] Clocks per bit (Default: 434)

#define UART_STATUS_TX_READY     (1U << 0)
#define UART_STATUS_RX_VALID     (1U << 1)
#define UART_DEFAULT_BAUD_DIV    434U // 50 MHz / 115200 baud

// 6. 16-Bit Galois LFSR Cryptographic Stream Cipher (0x8000_0060 - 0x8000_006F)
#define CIPHER_BASE_ADDR         0x80000060U
#define REG_CIPHER_SEED          MMIO_REG32(CIPHER_BASE_ADDR + 0x00U) // [15:0] LFSR Initial Seed Key
#define REG_CIPHER_ENABLE        MMIO_REG32(CIPHER_BASE_ADDR + 0x04U) // [0]    1: Enable real-time descrambling

#define CIPHER_DEFAULT_SEED      0xACE1U

// 7. Video Frame Buffer Dual-Port BRAM (19.2 KB = 160 x 120 bytes)
#define VRAM_BASE_ADDR           0x80010000U // Clean alias base
#define VRAM_FRAME_WIDTH         160U
#define VRAM_FRAME_HEIGHT        120U
#define VRAM_FRAME_BYTES         (VRAM_FRAME_WIDTH * VRAM_FRAME_HEIGHT) // 19,200 bytes

#ifdef __cplusplus
}
#endif

#endif // AUTOVISION_MMIO_H
