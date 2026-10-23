# Host PC Streaming Bridge & Cockpit Dashboard
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
Python/OpenCV streaming pipeline:
- Video acquisition thread feeds frames to UART at up to 75+ FPS.
- Ingestion thread parses 15-byte packets with XOR checksum validation.
- HUD renders split-screen camera feed, edge contours, speedometer dial, and AEB alert banner.
