# RV32I Pipelined Core Datapath Specification
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
This document outlines the architectural micro-architecture of the AutoVision 3-stage pipelined RV32IM processor core:
1. **Instruction Fetch (IF):** Program counter calculation, branch target selection, instruction memory fetch with synchronous stall freeze.
2. **Instruction Decode & Execute (ID/EX):** Immediate field reconstruction, 32-entry dual-read register file with write-through bypass, single-cycle ALU operations, and 64-bit DSP48E1 multiplier coprocessor.
3. **Writeback (WB):** Memory load sign/zero extension, store alignment, and register writeback multiplexing.
