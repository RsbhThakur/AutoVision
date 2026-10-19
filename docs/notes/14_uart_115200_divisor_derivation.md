# UART Transceiver 115200 Baud Divisor Derivation
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
- System clock: 50 MHz.
- Baud rate: 115,200 bps.
- Exact divisor: 50,000,000 / 115,200 = 434.028 ~= 434.
- Baud rate error: < 0.006%, well within RS-232 +/- 2% operating margins.
