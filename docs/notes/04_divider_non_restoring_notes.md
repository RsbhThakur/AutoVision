# Non-Restoring Division State Machine Specification
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Implements multi-cycle non-restoring division for `DIV`, `DIVU`, `REM`, `REMU`:
- **States:** `IDLE` (cycle 0), `DIVIDE` (cycles 1..32), `SIGN_ADJ` (cycle 33), `DONE` (cycle 34).
- Division by zero returns all 1s for division and dividend for remainder per RISC-V privileged specification.
