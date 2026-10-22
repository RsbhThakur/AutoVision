# Embedded RV32IM ADAS Perception Firmware Architecture
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Firmware execution flow in `sw/workloads/05_adas_runtime/`:
1. `crt0.s`: Sets stack pointer sp = 0x0000_1000, clears BSS, and jumps to perception loop.
2. `adas_runtime.s`: Polls UART RX FIFO, samples hardware edge classifier registers, regulates vehicle speed, and dispatches telemetry packets.
