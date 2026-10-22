# ==============================================================================
# AutoVision-RISC-V: Bare-Metal C Runtime 0 (crt0.s) Startup Assembly
# Module: crt0.s
# Work Package: [WP-18][FW] RV32IM Runtime Startup
# Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
# Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)
# ==============================================================================

.section .text.init
.global _start

_start:
    # 1. Initialize Stack Pointer (Top of 16 KB Data Memory: 0x00014000)
    lui  sp, 0x00014
    addi sp, sp, -4

    # 2. Initialize Global Pointer (Middle of Data RAM)
    lui  gp, 0x00012

    # 3. Clear zero register x0 and temporary registers
    addi x1,  x0, 0
    addi x2,  sp, 0
    addi x3,  gp, 0
    addi x4,  x0, 0
    addi x5,  x0, 0
    addi x6,  x0, 0
    addi x7,  x0, 0
    addi x8,  x0, 0
    addi x9,  x0, 0
    addi x10, x0, 0
    addi x11, x0, 0

    # 4. Jump to Main Application Entry Point
    jal  ra, main

_halt:
    # Safe infinite loop on exit
    j    _halt
