# Pipeline Hazard Resolution & Forwarding Analysis
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Hazard management in the 3-stage core:
- **RAW Data Hazards:** Resolved in zero cycles via WB -> EX bypass multiplexers when destination register matches source registers.
- **Control Hazards:** Branch and jump resolution occurs in the ID/EX stage; branch bubbles flush the IF stage instruction buffer.
- **Coprocessor Multi-Cycle Stalls:** Divider division in progress asserts `div_busy`, freezing the PC and IF/ID pipeline registers.
