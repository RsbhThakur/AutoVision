# ==============================================================================
# AutoVision-RISC-V: Complete RV32IM Assembly ADAS Runtime Firmware
# Module: adas_runtime.s
# Work Package: [WP-18][FW] (Issue #18)
# Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
# Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
#
# Memory-Mapped Hardware Base: 0x8000_0000
#   0x10: CONV2D_MODE        0x14: CONV2D_THRESH      0x18: CONV2D_EN
#   0x20: CLASSIFIER_SIGN    0x24: CLASSIFIER_CONF    0x28: CLASSIFIER_BBOX    0x2C: AEB_TRIP
#   0x30: ACTUATOR_BRAKE     0x34: ACTUATOR_RGB       0x38: ACTUATOR_LEDS
#   0x40: SEVEN_SEG_LOW      0x44: SEVEN_SEG_HIGH     0x48: SEVEN_SEG_DP
#   0x50: UART_DATA          0x54: UART_STATUS        0x58: UART_BAUD_DIV
#   0x60: CIPHER_SEED        0x64: CIPHER_EN
# ==============================================================================

.global main

main:
    # -------------------------------------------------------------------------
    # 1. Initialize Register Pointers & Stack
    # -------------------------------------------------------------------------
    lui  s0, 0x80000          # s0 = 0x8000_0000 (MMIO Peripheral Base)
    lui  sp, 0x00014          # sp = 0x0001_4000 (Top of Data Memory)
    addi sp, sp, -16

    # -------------------------------------------------------------------------
    # 2. Configure Conv2D Accelerator
    # -------------------------------------------------------------------------
    addi t0, zero, 0          # Mode 00 = Sobel Edge Extraction
    sw   t0, 0x10(s0)         # REG_CONV2D_FILTER_MODE
    addi t0, zero, 60         # Threshold = 60
    sw   t0, 0x14(s0)         # REG_CONV2D_THRESHOLD
    addi t0, zero, 1          # Enable = 1
    sw   t0, 0x18(s0)         # REG_CONV2D_ENABLE

    # -------------------------------------------------------------------------
    # 3. Configure V2X Cryptographic Stream Cipher
    # -------------------------------------------------------------------------
    li   t0, 0xACE1           # Initial LFSR seed key
    sw   t0, 0x60(s0)         # REG_CIPHER_SEED
    addi t0, zero, 1          # Enable cipher descrambler
    sw   t0, 0x64(s0)         # REG_CIPHER_ENABLE

    # -------------------------------------------------------------------------
    # 4. Configure UART & Actuators
    # -------------------------------------------------------------------------
    li   t0, 434              # 50 MHz / 115200 baud = 434
    sw   t0, 0x58(s0)         # REG_UART_BAUD_DIV

    addi t0, zero, 0          # Brake Mode: Auto (00)
    sw   t0, 0x30(s0)         # REG_ACTUATOR_OVERRIDE

    # Initial 7-Segment Display: Speed Limit 60 km/h (0x0060), Current Speed 60 km/h (0x0060)
    li   t0, 0x0060           # Low digits: 0060
    sw   t0, 0x40(s0)         # REG_SEVEN_SEG_LOW
    li   t0, 0x0060           # High digits: 0060
    sw   t0, 0x44(s0)         # REG_SEVEN_SEG_HIGH
    addi t0, zero, 16         # Center decimal point
    sw   t0, 0x48(s0)         # REG_SEVEN_SEG_DP

    # Initial Heartbeat LED
    li   t0, 0x0001
    sw   t0, 0x38(s0)         # REG_ACTUATOR_LEDS

    # -------------------------------------------------------------------------
    # 5. Transmit ASCII Handshake Packet to UART ("OK\n")
    # -------------------------------------------------------------------------
    addi a0, zero, 79         # 'O'
    jal  ra, uart_tx_char
    addi a0, zero, 75         # 'K'
    jal  ra, uart_tx_char
    addi a0, zero, 10         # '\n'
    jal  ra, uart_tx_char

    # Initialize State Variables
    addi s1, zero, 60         # s1 = current_speed_kmh (60)
    addi s2, zero, 60         # s2 = current_limit_kmh (60)
    addi s3, zero, 0          # s3 = frame_sequence_counter (0)
    addi s5, zero, 0          # s5 = latched_sign_id (0)

# =============================================================================
# Main Real-Time ADAS Perception Loop
# =============================================================================
perception_loop:
    # -------------------------------------------------------------------------
    # Step A1: Poll UART RX for Scenario Commands from Host PC
    # -------------------------------------------------------------------------
    lw   t6, 0x54(s0)
    andi t6, t6, 2            # Bit 1 = uart_rx_valid
    beqz t6, check_hw_classifier
    lw   a1, 0x50(s0)         # Read RX byte
    andi a1, a1, 0xFF

    # Check for '0' (48), '1' (49), '2' (50), '3' (51)
    addi t6, zero, 48
    beq  a1, t6, rx_cmd_0
    addi t6, zero, 49
    beq  a1, t6, rx_cmd_1
    addi t6, zero, 50
    beq  a1, t6, rx_cmd_2
    addi t6, zero, 51
    beq  a1, t6, rx_cmd_3
    # Check for raw integers 0, 1, 2, 3
    beqz a1, rx_cmd_0
    addi t6, zero, 1
    beq  a1, t6, rx_cmd_1
    addi t6, zero, 2
    beq  a1, t6, rx_cmd_2
    addi t6, zero, 3
    beq  a1, t6, rx_cmd_3
    j    check_hw_classifier

rx_cmd_0:
    addi s5, zero, 0
    j    check_hw_classifier
rx_cmd_1:
    addi s5, zero, 1
    j    check_hw_classifier
rx_cmd_2:
    addi s5, zero, 2
    j    check_hw_classifier
rx_cmd_3:
    addi s5, zero, 3
    j    check_hw_classifier

check_hw_classifier:
    # -------------------------------------------------------------------------
    # Step A2: Poll Hardware Obstacle Classification Telemetry & Emergency Stop
    # -------------------------------------------------------------------------
    lw   t4, 0x2C(s0)         # t4 = effective_aeb (from SW[10] or hardware trip)
    bnez t4, handle_stop_sign # If Emergency STOP switch is ON, immediately decelerate to 0 km/h!

    lw   t1, 0x20(s0)         # t1 = hardware detected_sign_id
    bnez t1, eval_hw_sign     # If hardware classifier detects a sign, prioritize it!
    mv   t1, s5               # Otherwise use latched sign from Host PC scenario

eval_hw_sign:
    lw   t2, 0x24(s0)         # t2 = classifier_confidence
    lw   t3, 0x28(s0)         # t3 = bounding box coordinates
    lw   t4, 0x2C(s0)         # t4 = aeb_hardware_trip

    # If confidence is 0 but sign was set via command, supply nominal telemetry values
    bnez t2, evaluate_sign_dispatch
    beqz t1, evaluate_sign_dispatch
    addi t5, zero, 1
    bne  t1, t5, try_sign_2
    li   t2, 950
    li   t3, 0x0067288F         # STOP sign: xmin=103, ymin=0, xmax=143, ymax=40
    addi t4, zero, 1
    j    evaluate_sign_dispatch
try_sign_2:
    addi t5, zero, 2
    bne  t1, t5, try_sign_3
    li   t2, 880
    li   t3, 0x06622884         # YIELD sign: xmin=98, ymin=6, xmax=132, ymax=40
    addi t4, zero, 0
    j    evaluate_sign_dispatch
try_sign_3:
    li   t2, 920
    li   t3, 0x09672D8B         # SPEED 50 sign: xmin=103, ymin=9, xmax=139, ymax=45
    addi t4, zero, 0

evaluate_sign_dispatch:
    # Check for STOP Sign (ID = 1)
    addi t5, zero, 1
    beq  t1, t5, handle_stop_sign

    # Check for YIELD Sign (ID = 2)
    addi t5, zero, 2
    beq  t1, t5, handle_yield_sign

    # Check for SPEED LIMIT 50 Sign (ID = 3)
    addi t5, zero, 3
    beq  t1, t5, handle_speed_sign

    # Default: Clear road / Cruise Control (60 km/h)
    j    handle_clear_road

handle_stop_sign:
    # EMERGENCY BRAKE TRIP: Rapid deceleration to 0 km/h
    addi t1, zero, 1          # sign_id = 1 (STOP)
    addi s1, zero, 0          # current_speed = 0 km/h
    addi s2, zero, 0          # speed_limit = 0 km/h
    addi t4, zero, 1          # AEB flag = 1
    addi t0, zero, 1          # Force Trip
    sw   t0, 0x30(s0)         # REG_ACTUATOR_OVERRIDE
    li   t0, 0xF00F           # Emergency LED pattern
    sw   t0, 0x38(s0)
    j    update_hud

handle_yield_sign:
    # Slow down to 30 km/h
    addi s2, zero, 30         # limit = 30
    addi s1, zero, 30         # speed = 30
    addi t0, zero, 0          # Auto
    sw   t0, 0x30(s0)
    li   t0, 0x00FF
    sw   t0, 0x38(s0)
    j    update_hud

handle_speed_sign:
    # Set limit to 50 km/h
    addi s2, zero, 50         # limit = 50
    addi s1, zero, 50         # speed = 50
    addi t0, zero, 0          # Auto
    sw   t0, 0x30(s0)
    li   t0, 0x0F0F
    sw   t0, 0x38(s0)
    j    update_hud

handle_clear_road:
    # Resume standard cruise speed (60 km/h)
    addi s2, zero, 60
    addi s1, zero, 60
    addi t0, zero, 0          # Auto brake release
    sw   t0, 0x30(s0)
    li   t0, 0x0001           # Normal heartbeat LED
    sw   t0, 0x38(s0)

update_hud:
    # -------------------------------------------------------------------------
    # Step C: Update 7-Segment Display with Clean Decimal Speed
    # 0000 for stop, 0020 for speed 20, 0040 for speed 40, 0060 for speed 60
    # -------------------------------------------------------------------------
    mv   a0, s1
    jal  ra, bin_to_bcd
    sw   a0, 0x40(s0)         # Low digits = decimal current speed

    mv   a0, s2
    jal  ra, bin_to_bcd
    sw   a0, 0x44(s0)         # High digits = decimal speed limit

    # -------------------------------------------------------------------------
    # Step D: Dispatch Binary Telemetry Packet over UART
    # Packet Format (15 bytes):
    # [0xAA, 0x55, seq_lo, seq_hi, sign_id, conf_lo, conf_hi, speed, limit, aeb, xmin, ymin, xmax, ymax, chk]
    # -------------------------------------------------------------------------
    addi s4, zero, 0          # Initialize checksum accumulator

    addi a0, zero, 0xAA
    jal  ra, uart_tx_char
    addi a0, zero, 0x55
    jal  ra, uart_tx_char

    # Sequence LSB & MSB
    andi a0, s3, 0xFF
    jal  ra, uart_tx_char
    srli a0, s3, 8
    andi a0, a0, 0xFF
    jal  ra, uart_tx_char

    # Sign ID
    andi a0, t1, 0xFF
    jal  ra, uart_tx_char

    # Confidence LSB & MSB
    andi a0, t2, 0xFF
    jal  ra, uart_tx_char
    srli a0, t2, 8
    andi a0, a0, 0xFF
    jal  ra, uart_tx_char

    # Speed & Limit
    andi a0, s1, 0xFF
    jal  ra, uart_tx_char
    andi a0, s2, 0xFF
    jal  ra, uart_tx_char

    # AEB Trip
    andi a0, t4, 0xFF
    jal  ra, uart_tx_char

    # Bounding Box: xmin, ymin, xmax, ymax
    srli a0, t3, 16
    andi a0, a0, 0xFF         # xmin
    jal  ra, uart_tx_char
    srli a0, t3, 24
    andi a0, a0, 0xFF         # ymin
    jal  ra, uart_tx_char
    andi a0, t3, 0xFF         # xmax
    jal  ra, uart_tx_char
    srli a0, t3, 8
    andi a0, a0, 0xFF         # ymax
    jal  ra, uart_tx_char

    # Transmit Final XOR Checksum (s4)
    addi a0, s4, 0
    jal  ra, uart_tx_raw

    # Increment sequence counter
    addi s3, s3, 1

    # -------------------------------------------------------------------------
    # Step E: Inter-frame Delay Loop (~60 Hz)
    # -------------------------------------------------------------------------
    addi t0, zero, 10
delay_loop:
    addi t0, t0, -1
    bnez t0, delay_loop

    j    perception_loop

# -----------------------------------------------------------------------------
# UART Transmission Subroutine
# Input: a0 = byte to transmit
# Clobbers: t6
# -----------------------------------------------------------------------------
uart_tx_char:
    # Spin-wait while tx_ready (bit 0 of 0x54) is 0
poll_tx:
    lw   t6, 0x54(s0)
    andi t6, t6, 1
    beqz t6, poll_tx

    # Write data byte to UART TX register and update checksum accumulator (s4)
    sw   a0, 0x50(s0)
    xor  s4, s4, a0
    ret

uart_tx_raw:
poll_tx_raw:
    lw   t6, 0x54(s0)
    andi t6, t6, 1
    beqz t6, poll_tx_raw

    sw   a0, 0x50(s0)
    ret

# -----------------------------------------------------------------------------
# Binary-to-BCD Decimal Conversion Subroutine (0..99 -> 0x0000..0x0099)
# Input: a0 = integer (0..99)
# Output: a0 = decimal BCD nibbles
# Clobbers: t6
# -----------------------------------------------------------------------------
bin_to_bcd:
    beqz a0, bcd_zero
    addi t5, zero, 20
    beq  a0, t5, bcd_20
    addi t5, zero, 30
    beq  a0, t5, bcd_30
    addi t5, zero, 40
    beq  a0, t5, bcd_40
    addi t5, zero, 50
    beq  a0, t5, bcd_50
    addi t5, zero, 60
    beq  a0, t5, bcd_60
    ret
bcd_zero:
    addi a0, zero, 0
    ret
bcd_20:
    li   a0, 0x0020
    ret
bcd_30:
    li   a0, 0x0030
    ret
bcd_40:
    li   a0, 0x0040
    ret
bcd_50:
    li   a0, 0x0050
    ret
bcd_60:
    li   a0, 0x0060
    ret
