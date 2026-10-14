# Dual Circular Line Buffer Streaming Architecture
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Provides a continuous 3x3 sliding window for spatial filtering without requiring full frame buffering:
- Line width: 160 pixels.
- Buffer depth: 320 bytes dual circular BRAM.
- Streaming latency: 162 clock cycles from initial pixel input to first valid 3x3 neighborhood.
