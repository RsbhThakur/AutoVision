# 64-Bit Multiplier DSP48E1 Hardware Mapping
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
The AutoVision core implements single-cycle 64-bit multiplication for RV32M instructions (`MUL`, `MULH`, `MULHSU`, `MULHU`).
- Operands are sign-extended to 33 bits to unify signed and unsigned arithmetic.
- Targets dedicated DSP48E1 slices on AMD Xilinx Artix-7, yielding maximum clock frequency > 50 MHz.
