# 19.2 KB Dual-Port Video Frame Buffer Memory Layout
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
- Resolution: 160 x 120 pixels, 8-bit grayscale (19,200 bytes).
- Port A (Write): Pixel stream from Conv2D edge accelerator or UART video receiver.
- Port B (Read): Asynchronous pixel readout by split-screen VGA compositor.
