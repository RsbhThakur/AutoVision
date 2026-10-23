# UART Telemetry Packet Framing & XOR Checksum Specification
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
15-Byte Telemetry Frame Structure:
- Byte 0-1: Sync Header 0xAA 0x55
- Byte 2-3: 16-bit Sequence Number
- Byte 4: Sign ID (0: Clear, 1: STOP, 2: YIELD, 3: SPEED 50)
- Byte 5-6: Confidence (0..1000)
- Byte 7-8: Current Speed & Speed Limit (km/h)
- Byte 9: AEB Trip Flag
- Byte 10-13: Bounding Box (Xmin, Ymin, Xmax, Ymax)
- Byte 14: 8-bit XOR Checksum of Bytes 2..13
