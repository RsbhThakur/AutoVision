#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Realistic Scenic Road Video Dataset Generator
Module: generate_road_dataset.py
Work Package: [WP-18][FW] Synthetic Video Stream Dataset Generator
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)

Description:
Generates mathematically parameterized 160x120 24-bit color video sequences
demonstrating realistic vehicle ego-motion through a scenic mountain highway:
  - Realistic gradient sky, drifting clouds, and sun
  - Layered mountain ranges with snowcapped peaks and foothills
  - Roadside green terrain, grass fields, and passing pine trees
  - Perspective-accurate asphalt highway with converging curbs & moving dashes
  - Approaching traffic obstacles:
      0..45:   Clear open highway cruising (60 km/h)
      46..90:  STOP Sign, lead car with brake lights & crosswalk (AEB Trip)
      91..135: Triangular YIELD Sign & highway merge lane (30 km/h)
      136..180: Circular SPEED LIMIT 50 Sign on post & road marking (50 km/h)
==============================================================================
"""

import os
import cv2
import numpy as np

WIDTH = 160
HEIGHT = 120
FPS = 30
TOTAL_FRAMES = 180

def draw_scenic_driving_frame(f_idx):
    """Renders a single high-quality driving perspective frame at 160x120 resolution."""
    img = np.zeros((HEIGHT, WIDTH, 3), dtype=np.uint8)
    horizon = 46

    # 1. Sky Gradient (Warm Daylight Blue)
    for y in range(horizon):
        t = y / float(horizon)
        b = int(235 * (1 - t) + 248 * t)
        g = int(175 * (1 - t) + 225 * t)
        r = int(95 * (1 - t) + 190 * t)
        img[y, :] = (b, g, r)

    # Sun with soft warm glow
    sun_x, sun_y = 135, 14
    cv2.circle(img, (sun_x, sun_y), 9, (190, 245, 255), -1)
    cv2.circle(img, (sun_x, sun_y), 13, (140, 220, 255), 1)

    # Distant Fluffy Clouds (slow drift)
    drift = (f_idx * 0.3) % 180
    for cx0, cy0, rad in [(25 + drift, 14, 7), (33 + drift, 12, 9), (42 + drift, 14, 7),
                          (95 + drift*0.7, 18, 6), (103 + drift*0.7, 16, 8), (111 + drift*0.7, 18, 6)]:
        cx = int(cx0) % (WIDTH + 30) - 15
        cv2.circle(img, (cx, cy0), rad, (250, 250, 250), -1)

    # 2. Distant Mountains (Layer 1 - Far peaks with snowcaps)
    pts_m1 = np.array([
        [-5, horizon],
        [10, 32], [28, 22], [45, 30], [65, 24], [85, 18],
        [105, 26], [125, 20], [145, 28], [165, horizon]
    ], np.int32)
    cv2.fillPoly(img, [pts_m1], (165, 130, 115))
    # Snowcaps on peaks
    cv2.fillPoly(img, [np.array([[24, 25], [28, 22], [33, 25]], np.int32)], (240, 240, 245))
    cv2.fillPoly(img, [np.array([[80, 22], [85, 18], [91, 22]], np.int32)], (240, 240, 245))
    cv2.fillPoly(img, [np.array([[120, 24], [125, 20], [130, 24]], np.int32)], (240, 240, 245))

    # Mountains (Layer 2 - Rolling Foothills)
    pts_m2 = np.array([
        [-5, horizon],
        [0, 40], [25, 33], [55, 38], [80, 32], [110, 37], [138, 31], [165, 39], [165, horizon]
    ], np.int32)
    cv2.fillPoly(img, [pts_m2], (95, 125, 80))

    # 3. Ground / Grass Terrain
    for y in range(horizon, HEIGHT):
        factor = (y - horizon) / float(HEIGHT - horizon)
        img[y, :] = (int(38 - 10 * factor), int(128 - 25 * factor), int(48 - 12 * factor))

    # 4. Realistic Asphalt Road with True Perspective
    # Road trapezoid: (x=71..89 at horizon) -> (x=6..154 at bottom)
    pts_road = np.array([
        [71, horizon],
        [89, horizon],
        [154, HEIGHT],
        [6, HEIGHT]
    ], np.int32)
    cv2.fillPoly(img, [pts_road], (55, 56, 58)) # Asphalt grey

    # Road Shoulders / Curbs (White Solid Boundary Lines)
    cv2.line(img, (71, horizon), (6, HEIGHT), (220, 220, 225), 2)
    cv2.line(img, (89, horizon), (154, HEIGHT), (220, 220, 225), 2)

    # Roadside Pine Trees (Left and Right, with perspective motion)
    tree_cycle = (f_idx * 4) % 60
    for base_x, dir_mult in [(35, -1), (125, 1)]:
        for t_off in [tree_cycle, (tree_cycle + 30) % 60]:
            rel_d = t_off / 60.0 # 0 (distant) to 1.0 (near)
            ty = int(horizon + 2 + 55 * (rel_d ** 1.8))
            if ty >= HEIGHT:
                continue
            tx = int(80 + dir_mult * (18 + 55 * (rel_d ** 1.3)))
            scale = 0.3 + 1.2 * rel_d
            th = int(14 * scale)
            tw = int(10 * scale)
            # Trunk
            cv2.rectangle(img, (tx - max(1, int(tw*0.15)), ty - int(th*0.4)),
                               (tx + max(1, int(tw*0.15)), ty), (25, 55, 105), -1)
            # Pine needle foliage (triangle crown)
            cv2.fillPoly(img, [np.array([
                [tx, ty - th],
                [tx - tw // 2, ty - int(th*0.3)],
                [tx + tw // 2, ty - int(th*0.3)]
            ], np.int32)], (20, 85, 30))

    # 5. Animated Center Dashed Line (Perspective Geometry)
    dash_speed = 0.08
    base_phase = (f_idx * dash_speed) % 1.0
    for step in range(5):
        d0 = ((base_phase + step * 0.22) % 1.0)
        d1 = d0 + 0.10
        if 0.02 < d0 < 0.95:
            y0 = int(horizon + (HEIGHT - horizon) * (d0 ** 1.7))
            y1 = int(horizon + (HEIGHT - horizon) * (min(1.0, d1) ** 1.7))
            w = max(1, int(1 + 3.0 * d0))
            cv2.line(img, (80, y0), (80, y1), (245, 245, 250), w)

    # 6. Approaching Traffic Signs & Obstacles Timeline
    # Scenarios:
    #   0..45:   Clear Scenic Cruising (60 km/h)
    #   46..90:  STOP Sign & Crosswalk + Lead Car (AEB Trip -> 0 km/h)
    #   91..135: YIELD Sign & Road Merge (30 km/h)
    #   136..180: SPEED 50 Sign & Speed Marker (50 km/h)
    if 46 <= f_idx <= 90:
        s = min(1.0, (f_idx - 45) / 35.0)

        # Zebra Crosswalk on Road
        if s > 0.3:
            cw_y = int(horizon + 50 * (s ** 1.5))
            if cw_y < HEIGHT - 6:
                cw_w = int(20 + 80 * (s ** 1.2))
                for bx in range(80 - cw_w // 2, 80 + cw_w // 2, 10):
                    cv2.rectangle(img, (bx, cw_y), (bx + 6, cw_y + 4), (230, 230, 235), -1)

        # Preceding Lead Car ahead
        if s > 0.2:
            car_s = (s - 0.2) / 0.8
            car_w = int(14 + 32 * car_s)
            car_h = int(10 + 22 * car_s)
            car_cx = 80
            car_cy = int(horizon + 6 + 48 * (car_s ** 1.3))
            x0 = car_cx - car_w // 2
            y0 = car_cy - car_h
            # Car body (Ruby Red)
            cv2.rectangle(img, (x0, y0 + car_h // 3), (x0 + car_w, y0 + car_h), (35, 40, 185), -1)
            # Cabin roof & Rear windshield
            cv2.rectangle(img, (x0 + car_w // 6, y0), (x0 + car_w - car_w // 6, y0 + car_h // 2), (25, 30, 140), -1)
            cv2.rectangle(img, (x0 + car_w // 5, y0 + 2), (x0 + car_w - car_w // 5, y0 + car_h // 2 - 2), (160, 120, 70), -1)
            # Glowing Brake Lights
            bl_w = max(2, int(car_w * 0.2))
            cv2.rectangle(img, (x0 + 1, y0 + int(car_h * 0.45)), (x0 + 1 + bl_w, y0 + int(car_h * 0.75)), (0, 0, 255), -1)
            cv2.rectangle(img, (x0 + car_w - 1 - bl_w, y0 + int(car_h * 0.45)), (x0 + car_w - 1, y0 + int(car_h * 0.75)), (0, 0, 255), -1)
            # License plate
            cv2.rectangle(img, (car_cx - 4, y0 + int(car_h * 0.7)), (car_cx + 4, y0 + int(car_h * 0.88)), (240, 240, 240), -1)

        # Realistic STOP Sign on Right Post
        sign_scale = 0.25 + 0.75 * s
        sign_sz = int(16 + 28 * s)
        post_x = int(98 + 36 * (s ** 1.3))
        ground_y = int(horizon + 4 + 50 * (s ** 1.4))
        post_top = ground_y - int(sign_sz * 1.5)
        # Silver metal post
        cv2.line(img, (post_x, post_top), (post_x, ground_y), (170, 175, 180), max(1, int(2 * s)))
        # Octagonal STOP Sign (Red with white border)
        oct_cx, oct_cy = post_x, post_top - sign_sz // 2
        r = sign_sz // 2
        angles = np.linspace(np.pi / 8, 2 * np.pi + np.pi / 8, 8, endpoint=False)
        pts_oct = np.array([[int(oct_cx + r * np.cos(a)), int(oct_cy + r * np.sin(a))] for a in angles], np.int32)
        cv2.fillPoly(img, [pts_oct], (25, 25, 210))
        cv2.polylines(img, [pts_oct], True, (250, 250, 250), max(1, int(1.5 * sign_scale)))
        if sign_sz >= 18:
            font_sc = 0.25 + 0.35 * s
            cv2.putText(img, "STOP", (oct_cx - int(10 * font_sc * 1.8), oct_cy + int(4 * font_sc * 1.8)),
                        cv2.FONT_HERSHEY_SIMPLEX, font_sc, (255, 255, 255), 1)

    elif 91 <= f_idx <= 135:
        s = min(1.0, (f_idx - 90) / 35.0)
        # YIELD Sign on Right Shoulder
        sign_sz = int(16 + 26 * s)
        post_x = int(98 + 36 * (s ** 1.3))
        ground_y = int(horizon + 4 + 50 * (s ** 1.4))
        post_top = ground_y - int(sign_sz * 1.4)
        cv2.line(img, (post_x, post_top), (post_x, ground_y), (170, 175, 180), max(1, int(2 * s)))
        # Inverted Triangle
        tri_cx, tri_cy = post_x, post_top - sign_sz // 2
        pts_tri = np.array([
            [tri_cx, tri_cy + sign_sz // 2],
            [tri_cx - sign_sz // 2, tri_cy - sign_sz // 2],
            [tri_cx + sign_sz // 2, tri_cy - sign_sz // 2]
        ], np.int32)
        cv2.fillPoly(img, [pts_tri], (245, 245, 245))
        cv2.polylines(img, [pts_tri], True, (25, 25, 220), max(2, int(3 * s)))
        if sign_sz >= 20:
            font_sc = 0.20 + 0.25 * s
            cv2.putText(img, "YIELD", (tri_cx - int(10 * font_sc * 1.6), tri_cy - int(2 * font_sc)),
                        cv2.FONT_HERSHEY_SIMPLEX, font_sc, (25, 25, 220), 1)

    elif 136 <= f_idx <= 180:
        s = min(1.0, (f_idx - 135) / 35.0)
        # SPEED LIMIT 50 Sign on Right Shoulder
        sign_sz = int(16 + 24 * s)
        post_x = int(98 + 36 * (s ** 1.3))
        ground_y = int(horizon + 4 + 50 * (s ** 1.4))
        post_top = ground_y - int(sign_sz * 1.4)
        cv2.line(img, (post_x, post_top), (post_x, ground_y), (170, 175, 180), max(1, int(2 * s)))
        # Circle
        c_x, c_y = post_x, post_top - sign_sz // 2
        rad = sign_sz // 2
        cv2.circle(img, (c_x, c_y), rad, (245, 245, 245), -1)
        cv2.circle(img, (c_x, c_y), rad, (25, 25, 220), max(2, int(3 * s)))
        if rad >= 8:
            font_sc = 0.30 + 0.35 * s
            cv2.putText(img, "50", (c_x - int(7 * font_sc * 1.5), c_y + int(4 * font_sc * 1.5)),
                        cv2.FONT_HERSHEY_SIMPLEX, font_sc, (20, 20, 20), 1)

    return img

def generate_video(out_path):
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    fourcc = cv2.VideoWriter_fourcc(*'MJPG')
    out = cv2.VideoWriter(out_path, fourcc, FPS, (WIDTH, HEIGHT), isColor=True)

    print(f"[GENERATING] Rendering {TOTAL_FRAMES} high-fidelity scenic road frames...")
    for f in range(TOTAL_FRAMES):
        frame = draw_scenic_driving_frame(f)
        out.write(frame)

    out.release()
    print(f"  [SAVED] Synthetic video generated at {out_path} ({TOTAL_FRAMES} frames, {WIDTH}x{HEIGHT})")

if __name__ == '__main__':
    target = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "traffic_demo_drive.avi")
    generate_video(target)
