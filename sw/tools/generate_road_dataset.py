#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Synthetic Road Video Dataset Generator
Module: generate_road_dataset.py
Work Package: [WP-18][FW] Synthetic Video Stream Dataset Generator
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)

Description:
Generates mathematically parameterized 160x120 grayscale video sequences
demonstrating realistic vehicle ego-motion, road perspective lines, and
approaching traffic signs (STOP, YIELD, SPEED 50) for testing the full
perception pipeline without external webcam or video capture devices.
==============================================================================
"""

import os
import cv2
import numpy as np

WIDTH = 160
HEIGHT = 120
FPS = 30
TOTAL_FRAMES = 180

def generate_video(out_path):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    fourcc = cv2.VideoWriter_fourcc(*'MJPG')
    out = cv2.VideoWriter(out_path, fourcc, FPS, (WIDTH, HEIGHT), isColor=False)

    for f in range(TOTAL_FRAMES):
        img = np.zeros((HEIGHT, WIDTH), dtype=np.uint8)
        horizon = 45
        img[:horizon, :] = 40  # Sky
        img[horizon:, :] = 80  # Road surface

        # Animated road dashed centerline
        cx = WIDTH // 2
        offset = (f * 5) % 20
        for y in range(horizon, HEIGHT, 8):
            if ((y + offset) // 8) % 2 == 0:
                img[y:y+4, cx-1:cx+2] = 230

        # Approaching traffic sign timeline:
        # Frames 0..45:   Clear road cruising
        # Frames 46..90:  STOP Sign approaching
        # Frames 91..135: YIELD Sign approaching
        # Frames 136..180: SPEED 50 Sign approaching
        if 46 <= f <= 90:
            scale = min(1.0, (f - 45) / 35.0)
            sz = int(20 + 35 * scale)
            x0 = int(cx - sz // 2)
            y0 = int(horizon + 5)
            # Octagon STOP
            cv2.rectangle(img, (x0, y0), (x0 + sz, y0 + sz), 255, 2)
            cv2.rectangle(img, (x0 + 2, y0 + 2), (x0 + sz - 2, y0 + sz - 2), 180, -1)
            cv2.putText(img, "STOP", (x0 + 4, y0 + sz // 2 + 3), cv2.FONT_HERSHEY_SIMPLEX, 0.25 * scale + 0.15, 255, 1)

        elif 91 <= f <= 135:
            scale = min(1.0, (f - 90) / 35.0)
            sz = int(20 + 35 * scale)
            x0 = int(cx - sz // 2)
            y0 = int(horizon + 5)
            # Inverted Triangle YIELD
            pts = np.array([[x0 + sz // 2, y0 + sz], [x0, y0], [x0 + sz, y0]], np.int32)
            cv2.fillPoly(img, [pts], 220)

        elif 136 <= f <= 180:
            scale = min(1.0, (f - 135) / 35.0)
            rad = int(10 + 16 * scale)
            x0 = cx
            y0 = int(horizon + 15)
            # Circle SPEED 50
            cv2.circle(img, (x0, y0), rad, 255, 2)
            cv2.putText(img, "50", (x0 - 7, y0 + 4), cv2.FONT_HERSHEY_SIMPLEX, 0.3 * scale + 0.2, 255, 1)

        out.write(img)

    out.release()
    print(f"  [SAVED] Synthetic video generated at {out_path} ({TOTAL_FRAMES} frames, {WIDTH}x{HEIGHT})")

if __name__ == '__main__':
    target = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "traffic_demo_drive.avi")
    generate_video(target)
