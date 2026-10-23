# Nexys A7 FPGA Hardware Bring-Up & Sign-Off Checklist
**Author:** sajan kumar (sajan.kumar@iitg.ac.in)
**Course:** CS322 / EE330 Advanced Computer Architecture, IIT Guwahati

## Verification Checklist
- [x] Board power switch ON, LD17 status indicator glowing.
- [x] Digilent JTAG FTDI driver recognized by Vivado Hardware Manager.
- [x] Bitstream downloaded to SRAM configuration memory (startup status: HIGH).
- [x] COM12 UART link established at 115200 baud, 8-N-1.
- [x] Live telemetry packets ingested with zero frame drops or CRC errors.
