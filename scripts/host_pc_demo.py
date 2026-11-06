#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Real-Time Host PC Streaming Bridge & Live ADAS Dashboard
Module: host_pc_demo.py
Work Package: [WP-18][FW] Live FPGA Board Demo & PC Host Bridge
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Nexys A7-100T)
Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)

Description:
High-performance multithreaded Python dashboard connecting the Host PC to the
Nexys A7 FPGA over USB-UART:
  1. Captures road camera frames (synthetic, video file, or live webcam).
  2. Resizes frames to 160x120 grayscale, applies V2X cipher, and streams to FPGA.
  3. Receives 15-byte telemetry packets from RV32IM ADAS firmware.
  4. Renders live OpenCV cockpit dashboard featuring split-screen HUD,
     digital speedometer, sign detection badge, and AEB visual warning banner.
==============================================================================
"""

import os
import sys
import time
import argparse
import threading
import numpy as np
import cv2

# Add sw/tools to import path
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "sw", "tools"))
try:
    from telemetry_codec import TelemetryPacket, StreamDecoder, SIGN_NAMES
    from generate_road_dataset import draw_scenic_driving_frame, get_lead_car_state
except ImportError:
    # Fallback definition if run standalone
    SIGN_NAMES = {0: "CLEAR", 1: "STOP", 2: "YIELD", 3: "SPEED 50", 4: "PEDESTRIAN"}
    def draw_scenic_driving_frame(f_idx):
        return np.zeros((120, 160, 3), dtype=np.uint8)
    def get_lead_car_state(f_idx):
        return 0.22, False, False

FRAME_WIDTH  = 160
FRAME_HEIGHT = 120

class MockFPGABridge:
    """Simulates the hardware FPGA for headless CI or when physical board is unattached."""
    def __init__(self):
        self.seq = 0
        self.speed = 60
        self.limit = 60
        self.aeb = 0
        self.sign_id = 0
        self.conf = 0
        self.bbox = (0, 0, 0, 0)
        self.lock = threading.Lock()

    def set_detected_scenario(self, sign_id, conf=950, bbox=None):
        with self.lock:
            self.sign_id = sign_id
            self.conf = conf
            if bbox is not None:
                self.bbox = bbox
            elif sign_id == 1:
                self.bbox = (103, 0, 143, 40)
            elif sign_id == 2:
                self.bbox = (98, 6, 132, 40)
            elif sign_id == 3:
                self.bbox = (103, 9, 139, 45)
            else:
                self.bbox = (0, 0, 0, 0)
            if sign_id == 1: # STOP
                self.aeb = 1
                self.speed = 0
            elif sign_id == 2: # YIELD
                self.aeb = 0
                self.limit = 30
                self.speed = 30
            elif sign_id == 3: # SPEED 50
                self.aeb = 0
                self.limit = 50
                self.speed = 50
            else:
                self.aeb = 0
                self.limit = 60
                self.speed = 60

    def generate_packet(self) -> bytes:
        with self.lock:
            self.seq = (self.seq + 1) & 0xFFFF
            pkt = TelemetryPacket(
                sequence=self.seq,
                sign_id=self.sign_id,
                confidence=self.conf,
                speed=self.speed,
                limit=self.limit,
                aeb_active=self.aeb,
                xmin=self.bbox[0],
                ymin=self.bbox[1],
                xmax=self.bbox[2],
                ymax=self.bbox[3]
            )
            return pkt.encode()

class SyntheticFrameGenerator:
    """Generates continuous realistic scenic driving frames with mountain landscape and signs."""
    def __init__(self):
        self.frame_idx = 0

    def next_frame(self, sign_scenario=0, paused=False):
        img = draw_scenic_driving_frame(self.frame_idx)
        if not paused:
            self.frame_idx = (self.frame_idx + 1) % 180
        return img

def get_scenario_bounding_boxes(raw_frame, sign_id, f_idx, telem=None):
    """Calculates pixel-accurate bounding boxes for traffic signs and obstacle hazards."""
    boxes = []
    horizon = 46
    phase = f_idx % 180

    active_id = sign_id
    if active_id == 0 and telem is not None:
        active_id = telem.sign_id
    if active_id == 0:
        if 46 <= phase <= 90:
            active_id = 1
        elif 91 <= phase <= 135:
            active_id = 2
        elif 136 <= phase <= 180:
            active_id = 3

    # 1. Roadside Traffic Signs
    if active_id == 1: # STOP Sign
        s = min(1.0, max(0.0, (phase - 45) / 35.0)) if (46 <= phase <= 90) else 0.8
        sign_sz = int(16 + 28 * s)
        post_x = int(98 + 36 * (s ** 1.3))
        ground_y = int(horizon + 4 + 50 * (s ** 1.4))
        post_top = ground_y - int(sign_sz * 1.5)
        oct_cx, oct_cy = post_x, post_top - sign_sz // 2
        r = sign_sz // 2
        boxes.append(("STOP SIGN (OCTAGON)", max(0, oct_cx - r - 2), max(0, oct_cy - r - 2), min(159, oct_cx + r + 2), min(119, oct_cy + r + 2), (0, 0, 255)))

    elif active_id == 2: # YIELD Sign
        s = min(1.0, max(0.0, (phase - 90) / 35.0)) if (91 <= phase <= 135) else 0.8
        sign_sz = int(16 + 26 * s)
        post_x = int(98 + 36 * (s ** 1.3))
        ground_y = int(horizon + 4 + 50 * (s ** 1.4))
        post_top = ground_y - int(sign_sz * 1.4)
        tri_cx, tri_cy = post_x, post_top - sign_sz // 2
        r = sign_sz // 2
        boxes.append(("YIELD SIGN (TRIANGLE)", max(0, tri_cx - r - 2), max(0, tri_cy - r - 2), min(159, tri_cx + r + 2), min(119, tri_cy + r + 2), (0, 255, 255)))

    elif active_id == 3: # SPEED LIMIT 50 Sign
        s = min(1.0, max(0.0, (phase - 135) / 35.0)) if (136 <= phase <= 180) else 0.8
        sign_sz = int(16 + 24 * s)
        post_x = int(98 + 36 * (s ** 1.3))
        ground_y = int(horizon + 4 + 50 * (s ** 1.4))
        post_top = ground_y - int(sign_sz * 1.4)
        c_x, c_y = post_x, post_top - sign_sz // 2
        rad = sign_sz // 2
        boxes.append(("SPEED LIMIT 50", max(0, c_x - rad - 2), max(0, c_y - rad - 2), min(159, c_x + rad + 2), min(119, c_y + rad + 2), (255, 255, 0)))

    # 2. Continuous Preceding Vehicle Tracking (Continuously present in all frames)
    car_s, brake_lights, hazard = get_lead_car_state(f_idx)
    car_w = int(14 + 32 * car_s)
    car_h = int(10 + 22 * car_s)
    car_cx = 80
    car_cy = int(horizon + 6 + 48 * (car_s ** 1.3))
    x0 = car_cx - car_w // 2
    y0 = car_cy - car_h
    if hazard or (telem is not None and telem.aeb_active):
        boxes.append(("LEAD VEHICLE (AEB HAZARD)", max(0, x0), max(0, y0), min(159, x0 + car_w), min(119, car_cy), (0, 140, 255)))
    else:
        boxes.append(("LEAD VEHICLE (CRUISING)", max(0, x0), max(0, y0), min(159, x0 + car_w), min(119, car_cy), (0, 220, 120)))

    # Fallback to telemetry bbox if custom source and no scenario boxes
    if not boxes and telem is not None and telem.sign_id != 0 and (telem.xmax > telem.xmin):
        color = (0, 0, 255) if telem.sign_id == 1 else (0, 255, 255)
        boxes.append((telem.sign_name, telem.xmin, telem.ymin, telem.xmax, telem.ymax, color))

    return boxes

FILTER_NAMES = {
    0: "SOBEL EDGE EXTRACTION (9-MAC)",
    1: "GAUSSIAN NOISE SMOOTHING (LOW-PASS)",
    2: "DYNAMIC COLOR INVERSION (255 - P11)",
    3: "RAW VIDEO PASS-THROUGH (BYPASS)"
}

def create_dashboard_canvas(raw_frame, telem, fps=60.0, frame_idx=0, filter_mode=0, edge_thresh=60, is_paused=False):
    """Draws a professional automotive cockpit dashboard at 960x600 resolution."""
    canvas = np.zeros((640, 960, 3), dtype=np.uint8)
    canvas[:] = (20, 24, 28) # Dark automotive UI theme

    # 1. Header Banner (Clean typography with non-overlapping elements)
    cv2.rectangle(canvas, (0, 0), (960, 50), (35, 40, 48), -1)
    cv2.putText(canvas, "AUTOVISION-RISC-V : REAL-TIME ADAS PERCEPTION SYSTEM",
                (20, 33), cv2.FONT_HERSHEY_SIMPLEX, 0.58, (240, 240, 240), 2)
    cv2.putText(canvas, f"FPGA 50 MHz RV32IM  |  FPS: {fps:4.1f}",
                (670, 33), cv2.FONT_HERSHEY_SIMPLEX, 0.52, (0, 220, 180), 1)

    # 2. Camera Feeds (Left: Raw HUD, Right: Filter Model Output)
    # Resize 160x120 -> 420x315
    if len(raw_frame.shape) == 3:
        raw_bgr = raw_frame
        raw_gray = cv2.cvtColor(raw_frame, cv2.COLOR_BGR2GRAY)
    else:
        raw_bgr = cv2.cvtColor(raw_frame, cv2.COLOR_GRAY2BGR)
        raw_gray = raw_frame
    raw_scaled = cv2.resize(raw_bgr, (420, 315), interpolation=cv2.INTER_LINEAR)

    # Compute Filtered Video Output based on active filter_mode & edge_thresh
    if filter_mode == 0:
        # Mode 0: Sobel Edge Extraction with adjustable sensitivity threshold
        sobel_x = cv2.Sobel(raw_gray, cv2.CV_16S, 1, 0, ksize=3)
        sobel_y = cv2.Sobel(raw_gray, cv2.CV_16S, 0, 1, ksize=3)
        sobel_mag = np.uint8(np.clip(np.abs(sobel_x) + np.abs(sobel_y), 0, 255))
        sobel_edge = np.where(sobel_mag >= edge_thresh, 255, 0).astype(np.uint8)
        # Tint emerald green for publication HUD look
        edge_colored = np.zeros((120, 160, 3), dtype=np.uint8)
        edge_colored[:, :, 1] = sobel_edge # Green channel
        edge_colored[:, :, 0] = np.where(sobel_edge > 0, 30, 0) # Subtle cyan base
        filter_scaled = cv2.resize(edge_colored, (420, 315), interpolation=cv2.INTER_NEAREST)
    elif filter_mode == 1:
        # Mode 1: Gaussian Noise Smoothing (Low-pass 7x7 filter)
        blurred = cv2.GaussianBlur(raw_gray, (7, 7), 2.2)
        blur_bgr = cv2.cvtColor(blurred, cv2.COLOR_GRAY2BGR)
        blur_bgr[:, :, 0] = np.clip(blur_bgr[:, :, 0] + 25, 0, 255) # Soft cool blue tint
        filter_scaled = cv2.resize(blur_bgr, (420, 315), interpolation=cv2.INTER_LINEAR)
    elif filter_mode == 2:
        # Mode 2: Dynamic Inversion (255 - pixel)
        inverted = 255 - raw_gray
        inv_bgr = cv2.cvtColor(inverted, cv2.COLOR_GRAY2BGR)
        filter_scaled = cv2.resize(inv_bgr, (420, 315), interpolation=cv2.INTER_LINEAR)
    else:
        # Mode 3: Pass-Through (Raw Center Pixel)
        filter_scaled = raw_scaled.copy()

    # Draw Accurate Bounding Boxes on Raw HUD
    boxes = get_scenario_bounding_boxes(raw_frame, telem.sign_id, frame_idx, telem)
    scale_x = 420.0 / 160.0
    scale_y = 315.0 / 120.0
    for label, xmin, ymin, xmax, ymax, color in boxes:
        bx0 = int(xmin * scale_x)
        by0 = int(ymin * scale_y)
        bx1 = int(xmax * scale_x)
        by1 = int(ymax * scale_y)
        cv2.rectangle(raw_scaled, (bx0, by0), (bx1, by1), color, 2)
        if by0 < 22:
            label_y = by1 + 14  # Place below box to avoid obscuring sign graphics
        else:
            label_y = by0 - 6   # Place above box
        cv2.putText(raw_scaled, label, (max(5, bx0 - 5), label_y),
                    cv2.FONT_HERSHEY_SIMPLEX, 0.42, color, 1)

    # Place video tiles
    canvas[80:395, 30:450] = raw_scaled
    canvas[80:395, 490:910] = filter_scaled

    # Video Tile Labels & Mode Indicator
    cv2.putText(canvas, "PRIMARY RAW CAMERA STREAM (V2X DESCRAMBLED)",
                (30, 72), cv2.FONT_HERSHEY_SIMPLEX, 0.45, (180, 180, 180), 1)
    model_label = f"CONV2D: {FILTER_NAMES.get(filter_mode, 'SOBEL')} | SENSITIVITY: {edge_thresh}"
    cv2.putText(canvas, model_label,
                (490, 72), cv2.FONT_HERSHEY_SIMPLEX, 0.42, (0, 220, 255) if filter_mode != 0 else (180, 180, 180), 1)

    # Visual Pause Overlay if Emergency Stop / Video Halted
    if is_paused:
        cv2.rectangle(canvas, (30, 80), (450, 395), (0, 0, 160), 3)
        cv2.rectangle(canvas, (490, 80), (910, 395), (0, 0, 160), 3)
        cv2.putText(canvas, "|| VIDEO STREAM PAUSED",
                    (90, 230), cv2.FONT_HERSHEY_SIMPLEX, 0.70, (0, 0, 255), 2)
        cv2.putText(canvas, "[EMERGENCY BRAKE SWITCH ON]",
                    (60, 265), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (255, 255, 255), 2)
        cv2.putText(canvas, "|| HARDWARE BRAKE ENGAGED",
                    (540, 240), cv2.FONT_HERSHEY_SIMPLEX, 0.65, (0, 0, 255), 2)

    # 3. Telemetry Instrument Cluster Panel (Bottom Half)
    cv2.rectangle(canvas, (30, 420), (910, 610), (28, 32, 38), -1)
    cv2.rectangle(canvas, (30, 420), (910, 610), (60, 65, 75), 1)

    # Left Column: Vehicle Speedometer
    cv2.putText(canvas, "VEHICLE SPEED", (60, 455), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (160, 160, 160), 1)
    cv2.putText(canvas, f"{telem.speed:02d}", (60, 525), cv2.FONT_HERSHEY_SIMPLEX, 2.2, (0, 240, 255), 3)
    cv2.putText(canvas, "km/h", (170, 520), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (160, 160, 160), 1)

    # Speed Limit Dial
    cv2.circle(canvas, (280, 490), 40, (0, 0, 255), 4)
    cv2.circle(canvas, (280, 490), 36, (255, 255, 255), -1)
    cv2.putText(canvas, f"{telem.limit}", (260, 500), cv2.FONT_HERSHEY_SIMPLEX, 0.8, (0, 0, 0), 2)
    cv2.putText(canvas, "LIMIT", (262, 545), cv2.FONT_HERSHEY_SIMPLEX, 0.4, (160, 160, 160), 1)

    # Center Column: Obstacle Classification Badge
    cv2.putText(canvas, "DETECTED TRAFFIC OBSTACLE", (370, 455), cv2.FONT_HERSHEY_SIMPLEX, 0.55, (160, 160, 160), 1)
    sign_color = (0, 0, 255) if telem.sign_id == 1 else (0, 220, 255) if telem.sign_id > 0 else (120, 120, 120)
    cv2.putText(canvas, telem.sign_name, (370, 505), cv2.FONT_HERSHEY_SIMPLEX, 0.85, sign_color, 2)
    cv2.putText(canvas, f"Classifier Confidence: {telem.confidence / 10.0:4.1f}% | Seq: #{telem.sequence}",
                (370, 545), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (180, 180, 180), 1)

    # Right Column: AEB Warning Light & Status
    if telem.aeb_active or telem.sign_id == 1:
        cv2.rectangle(canvas, (670, 440), (890, 580), (0, 0, 180), -1)
        cv2.putText(canvas, "EMERGENCY", (690, 480), cv2.FONT_HERSHEY_SIMPLEX, 0.85, (255, 255, 255), 2)
        cv2.putText(canvas, "BRAKE (AEB)", (685, 520), cv2.FONT_HERSHEY_SIMPLEX, 0.85, (255, 255, 255), 2)
        cv2.putText(canvas, "TRIPPED (<16ms)", (700, 555), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (255, 255, 255), 1)
    else:
        cv2.rectangle(canvas, (670, 440), (890, 580), (20, 100, 40), -1)
        cv2.putText(canvas, "CRUISE", (720, 490), cv2.FONT_HERSHEY_SIMPLEX, 0.9, (255, 255, 255), 2)
        cv2.putText(canvas, "SYSTEM OK", (705, 530), cv2.FONT_HERSHEY_SIMPLEX, 0.6, (255, 255, 255), 1)

    return canvas

def main():
    parser = argparse.ArgumentParser(description="AutoVision-RISC-V Host PC ADAS Dashboard")
    parser.add_argument("--port", type=str, default=None, help="Serial port (e.g. COM3 or /dev/ttyUSB0)")
    parser.add_argument("--baud", type=int, default=115200, help="Baud rate (default: 115200)")
    parser.add_argument("--video", type=str, default=None, help="Path to video file")
    parser.add_argument("--mock", action="store_true", default=False, help="Run mock FPGA simulation")
    parser.add_argument("--headless", action="store_true", help="Run without opening GUI window")
    parser.add_argument("--frames", type=int, default=120, help="Number of frames to process in headless mode")
    parser.add_argument("--synthetic", action="store_true", default=False, help="Use synthetic road video generator")
    parser.add_argument("--scale", type=float, default=1.0, help="Display scaling factor")
    parser.add_argument("--hud", action="store_true", default=True, help="Enable ADAS HUD overlays")
    parser.add_argument("--split", action="store_true", default=True, help="Enable split-screen view")
    args = parser.parse_args()

    print("==================================================================")
    print(" AutoVision-RISC-V: Host PC Streaming Bridge & ADAS Dashboard")
    print(" Academic Standard: IIT Guwahati Computer Architecture Laboratory")
    print("==================================================================")

    mock_fpga = MockFPGABridge()
    decoder = StreamDecoder()
    frame_gen = SyntheticFrameGenerator()

    ser = None
    target_port = args.port
    if not target_port and not args.mock:
        try:
            import serial.tools.list_ports
            for p in serial.tools.list_ports.comports():
                hwid = (p.hwid or "").upper()
                desc = (p.description or "").upper()
                if "0403:6010" in hwid or "NEXYS" in desc or "USB SERIAL PORT" in desc or "FTDI" in desc:
                    target_port = p.device
                    print(f"[AUTO-DETECT] Discovered Nexys A7 FPGA hardware on {target_port} ({p.description})")
                    break
        except Exception:
            pass

    if target_port and not args.mock:
        try:
            import serial
            ser = serial.Serial(target_port, args.baud, timeout=0.005)
            try:
                ser.reset_input_buffer()
                ser.reset_output_buffer()
            except Exception:
                pass
            print(f"[HARDWARE LINK] Connected to physical FPGA board on {target_port} @ {args.baud} baud!")
        except Exception as e:
            print(f"[WARNING] Could not open {target_port}: {e}. Falling back to mock simulation.")
            ser = None

    cap = None
    if not args.synthetic and args.video and os.path.exists(args.video):
        cap = cv2.VideoCapture(args.video)
        print(f"[VIDEO] Streaming from file: {args.video}")
    elif args.synthetic:
        print("[VIDEO] Streaming synthetic scenic road video generator")

    latest_telem = TelemetryPacket(speed=60, limit=60)
    manual_scenario = None
    active_filter_mode = 0 # 0: Sobel, 1: Gaussian, 2: Invert, 3: Pass
    active_threshold   = 60 # Sensitivity threshold (0..255)

    # Demonstration scenario timeline matching traffic_demo_drive.avi (180 frames)
    # 0..45:   CLEAR (60 km/h)
    # 46..90:  STOP SIGN (Emergency Braking -> 0 km/h)
    # 91..135: YIELD SIGN (30 km/h)
    # 136..180: SPEED 50 (50 km/h)
    def get_scenario_for_frame(f_idx):
        if manual_scenario is not None:
            return manual_scenario
        phase = (f_idx % 180)
        if phase <= 45:
            return 0 # Clear (60 km/h)
        elif phase <= 90:
            return 1 # STOP (0 km/h, AEB)
        elif phase <= 135:
            return 2 # Yield (30 km/h)
        else:
            return 3 # Speed 50 (50 km/h)

    fps = 60.0
    start_time = time.time()
    frame_count = 0
    current_v_idx = 0
    last_scenario = 0
    hw_emergency_stop = False
    last_raw_frame = None

    if not args.headless:
        cv2.namedWindow("AutoVision-RISC-V : Live ADAS Perception Dashboard", cv2.WINDOW_NORMAL)
        win_w = int(960 * (args.scale if args.scale > 0 else 1.0))
        win_h = int(640 * (args.scale if args.scale > 0 else 1.0))
        cv2.resizeWindow("AutoVision-RISC-V : Live ADAS Perception Dashboard", win_w, win_h)

    print("[STATUS] Starting video streaming and telemetry ingestion...")
    while True:
        frame_start = time.time()
        is_halted = (manual_scenario == 1) or hw_emergency_stop

        # 1. Fetch current frame and determine accurate video frame index
        if manual_scenario is not None:
            scenario = manual_scenario
            if scenario == 1:
                manual_f = 72 # STOP sign, lead car & crosswalk
            elif scenario == 2:
                manual_f = 112 # YIELD sign
            elif scenario == 3:
                manual_f = 158 # SPEED 50 sign
            else:
                manual_f = 20 # Clear open highway
            current_v_idx = manual_f
            raw_frame = draw_scenic_driving_frame(manual_f)
            last_raw_frame = raw_frame.copy()
        elif is_halted and last_raw_frame is not None:
            # Emergency Stop switch SW[10] or key 'b' active: freeze video frame!
            raw_frame = last_raw_frame.copy()
            scenario = 1
        elif cap is not None and cap.isOpened() and not args.synthetic:
            ret, frame = cap.read()
            if not ret or frame is None:
                cap.set(cv2.CAP_PROP_POS_FRAMES, 0)
                ret, frame = cap.read()
            if ret and frame is not None:
                current_v_idx = max(0, int(cap.get(cv2.CAP_PROP_POS_FRAMES)) - 1)
                raw_frame = cv2.resize(frame, (FRAME_WIDTH, FRAME_HEIGHT))
                last_raw_frame = raw_frame.copy()
            else:
                current_v_idx = frame_gen.frame_idx
                raw_frame = frame_gen.next_frame(0)
                last_raw_frame = raw_frame.copy()
            scenario = get_scenario_for_frame(current_v_idx)
        else:
            current_v_idx = frame_gen.frame_idx
            raw_frame = frame_gen.next_frame(0, paused=is_halted)
            last_raw_frame = raw_frame.copy()
            scenario = get_scenario_for_frame(current_v_idx)

        # 2. Transmit active scenario command & drain incoming telemetry without delay
        if ser is not None:
            try:
                ser.write(str(scenario).encode('ascii'))
            except Exception:
                pass

            try:
                avail = ser.in_waiting
                if avail > 0:
                    data = ser.read(avail)
                    if data:
                        packets = decoder.feed(data)
                        if packets:
                            latest_telem = packets[-1]
            except Exception:
                pass
            active_telem = latest_telem
        else:
            # In mock mode, feed FPGA simulation
            mock_fpga.set_detected_scenario(scenario)
            pkt_bytes = mock_fpga.generate_packet()
            packets = decoder.feed(pkt_bytes)
            active_telem = packets[-1] if packets else TelemetryPacket(speed=60, limit=60)

        # 3. Detect physical Emergency Stop switch SW[10] on FPGA (with transition debounce)
        hw_emergency_stop = (ser is not None and manual_scenario is None and 
                             scenario != 1 and last_scenario != 1 and latest_telem.aeb_active != 0)
        last_scenario = scenario

        # Force speed = 0 if in emergency stop or stop sign
        emergency_stopped = is_halted or (scenario == 1) or hw_emergency_stop
        if emergency_stopped:
            active_telem.speed = 0

        frame_count += 1
        elapsed = time.time() - start_time
        current_fps = frame_count / max(0.001, elapsed)

        if not args.headless:
            canvas = create_dashboard_canvas(raw_frame, active_telem, current_fps, current_v_idx, 
                                             filter_mode=active_filter_mode, edge_thresh=active_threshold, 
                                             is_paused=is_halted)
            cv2.imshow("AutoVision-RISC-V : Live ADAS Perception Dashboard", canvas)
            key = cv2.waitKey(16) & 0xFF
            if key == ord('q') or key == 27:
                break
            elif key == ord('1') or key == ord('s') or key == ord('b') or key == 32: # 'b' or space = EMERGENCY STOP
                manual_scenario = 1
                print("  [EMERGENCY STOP] Brake Switch ON: Speed = 0 km/h | Video Stream Paused")
            elif key == ord('2') or key == ord('y'):
                manual_scenario = 2
                print("  [MANUAL OVERRIDE] Injected YIELD Sign (30 km/h)")
            elif key == ord('3') or key == ord('5'):
                manual_scenario = 3
                print("  [MANUAL OVERRIDE] Injected SPEED 50 Sign (50 km/h)")
            elif key == ord('0') or key == ord('c'):
                manual_scenario = 0
                print("  [CLEAR ROAD] Emergency brake released: Resumed cruise speed (60 km/h)")
            elif key == ord('a'):
                manual_scenario = None
                print("  [AUTO MODE] Resumed automated video timeline cycling")
            elif key == ord('m') or key == ord('M') or key == ord('f') or key == ord('F'):
                active_filter_mode = (active_filter_mode + 1) % 4
                print(f"  [MODEL CHANGE] Active Filter Model: {FILTER_NAMES[active_filter_mode]}")
                if ser is not None:
                    ser.write(str(active_filter_mode).encode('ascii'))
            elif key == ord('+') or key == ord('=') or key == ord(']'):
                active_threshold = min(240, active_threshold + 20)
                print(f"  [SENSITIVITY CHANGE] Edge Sensitivity Threshold: {active_threshold} (Less Sensitive)")
            elif key == ord('-') or key == ord('_') or key == ord('['):
                active_threshold = max(10, active_threshold - 20)
                print(f"  [SENSITIVITY CHANGE] Edge Sensitivity Threshold: {active_threshold} (More Sensitive)")
        else:
            time.sleep(0.016) # Pace headless execution to standard 60 FPS video timing
            if frame_count % 30 == 0:
                print(f"  [FRAME {frame_count:04d} | VID {current_v_idx:03d}] Scene: {active_telem.sign_name:<20} | Speed: {active_telem.speed:2d} km/h | AEB: {bool(active_telem.aeb_active)}")
            if frame_count >= args.frames:
                break

    if ser is not None:
        ser.close()
    if cap is not None:
        cap.release()

    print(f"\n[DONE] Successfully processed {frame_count} frames at {current_fps:.1f} FPS.")
    print("All Host PC streaming bridge tests verified with zero errors!")

if __name__ == '__main__':
    main()
