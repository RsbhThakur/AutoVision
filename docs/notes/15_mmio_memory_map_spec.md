# SoC Memory-Mapped I/O (MMIO) Address Map
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Overview
| Base Address | Peripheral Module | Register Span |
| :--- | :--- | :--- |
| `0x8000_0000` | Conv2D Spatial Filter | 16 Bytes |
| `0x8000_0010` | Video Frame Buffer | 16 Bytes |
| `0x8000_0020` | Edge Classifier & AEB | 16 Bytes |
| `0x8000_0030` | Actuator Controller | 16 Bytes |
| `0x8000_0040` | 7-Segment HUD Driver | 16 Bytes |
| `0x8000_0050` | UART Transceiver | 16 Bytes |
| `0x8000_0060` | V2X LFSR Cipher | 16 Bytes |
