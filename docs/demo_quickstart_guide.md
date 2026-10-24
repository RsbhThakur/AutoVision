# AutoVision-RISC-V: Physical Board Demonstration & Evaluation Quickstart Guide
**Course**: CS322 / EE330 Advanced Computer Architecture  
**Institution**: Indian Institute of Technology Guwahati (IIT Guwahati)  
**Target Hardware**: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Digilent Nexys A7-100T)  
**Lead Hardware Architect**: Rishabh Thakur (RsbhThakur)  

---

## 1. Physical Hardware Setup

```
+-------------------+           USB Micro-B Cable          +-------------------+
|                   | <==================================> |                   |
|                   |   (Power, JTAG Programming, and     |      Host PC      |
|  Nexys A7-100T    |    115200-baud UART Telemetry)       | (Python OpenCV    |
|    FPGA Board     |                                      |   Dashboard)      |
|                   |           Standard VGA Cable         +-------------------+
|                   | -----------------------------------> +-------------------+
|                   |         (640x480 @ 60Hz RGB444)      |    VGA Monitor    |
+-------------------+                                      +-------------------+
```

1. **Power & Communication**: Connect the Nexys A7 `PROG/UART` micro-USB port (`J6`) to your Host PC USB 3.0 port.
2. **Power Switch**: Slide power switch `SW16` to `ON`. Verify power indicator LED `LD14` illuminates green.
3. **VGA Monitor**: Connect a standard 15-pin VGA cable from the Nexys A7 VGA port (`J2`) to an external LCD monitor.

---

## 2. One-Click Demonstration Execution

### Option A: Physical FPGA Board Connected
```powershell
# Step 1: Program the Artix-7 FPGA bitstream via Vivado JTAG
vivado -mode batch -source scripts/program_fpga.tcl

# Step 2: Launch the Host PC Live ADAS Cockpit Dashboard (replace COM3 with your port)
scripts\run_host_demo.bat COM3
```

### Option B: Software Emulation & Evaluation (No Hardware Required)
```powershell
# Launch the complete live OpenCV dashboard with animated road video in software:
scripts\run_host_demo.bat
```

---

## 3. What Evaluators Will Observe

1. **Host PC Screen (OpenCV ADAS Dashboard)**:
   - **Split-Screen HUD**: Left tile displays raw camera stream (V2X descrambled); right tile displays hardware 9-MAC Sobel edge gradients.
   - **Bounding Box Overlay**: Real-time bounding box tracking approaching traffic obstacles.
   - **Digital Speedometer**: Real-time vehicle speed dynamics ($0..60\text{ km/h}$) and speed limit sign indicators.
   - **Autonomous Emergency Braking (AEB)**: When a STOP sign approaches, the large banner flashes **"EMERGENCY BRAKE (AEB) TRIPPED (<16ms)"** and vehicle speed drops immediately to $0\text{ km/h}$.

2. **Physical Nexys A7 Board**:
   - **8-Digit 7-Segment Display**: Left 4 digits show speed limit (e.g. `0060`); right 4 digits show current vehicle speed (`0060` cruising, `0000` emergency stop).
   - **Tri-Color RGB LED (`LD16`)**:
     - **Green**: Normal cruising (road clear).
     - **Red**: Emergency brake tripped ($<16.6\text{ ms}$ sub-frame response).
   - **Physical Slide Switches (`SW[1:0]`)**: Set `SW[15] = 1` to enable manual override of Conv2D filter modes:
     - `SW[1:0] = 00`: Sobel Edge Gradient
     - `SW[1:0] = 01`: Gaussian Noise Blur
     - `SW[1:0] = 10`: Dynamic Image Inversion
     - `SW[1:0] = 11`: Raw Pass-Through
   - **External VGA Monitor**: Displays clean $640 \times 480$ 60 Hz split-screen video with green vertical separator line.

---

## 4. Full Automated Regression Testing
To verify all hardware and software modules across Issues #5 through #18:
```powershell
python scripts/run_automated_tests.py
```
*Expected Output:* `[ALL REGRESSION TESTS PASSED] Issues #5 to #18 Verified 100%! (0 Errors)`
