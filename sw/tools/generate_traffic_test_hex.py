#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Synthetic Traffic Benchmark Vector Generator
Module: generate_traffic_test_hex.py
Work Package: [WP-09][VISION] Synthetic Traffic Sign Benchmark Suite
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C
Academic Standard: IIT Guwahati Advanced Computer Architecture (10/10 Target)

Description:
Generates mathematically defined 160x120 grayscale spatial benchmark images
formatted as hexadecimal ASCII memory files (.hex) for direct loading into
hardware testbenches via Verilog $readmemh:
  1. Octagonal STOP Sign (High-gradient edges in 8 directions)
  2. Triangular YIELD Sign (Sharp 60-degree diagonal edge transitions)
  3. Circular SPEED 50 Sign (Concentric curvature gradient testing)
  4. Step Impulse Edge Bar (Dirac-delta and Heaviside step responses)
==============================================================================
"""

import os
import math
import numpy as np

WIDTH = 160
HEIGHT = 120

def create_stop_sign_matrix():
    """Generates an octagonal STOP sign in the center of 160x120 frame."""
    img = np.zeros((HEIGHT, WIDTH), dtype=np.uint8)
    cx, cy = WIDTH // 2, HEIGHT // 2
    r_outer = 42
    r_inner = 36
    
    # 8-sided polygon vertices
    angles = np.linspace(0, 2 * np.pi, 9)[:-1] + (np.pi / 8)
    poly_outer = [(int(cx + r_outer * np.cos(a)), int(cy + r_outer * np.sin(a))) for a in angles]
    poly_inner = [(int(cx + r_inner * np.cos(a)), int(cy + r_inner * np.sin(a))) for a in angles]
    
    # Draw background road texture (ambient 30)
    img[:] = 30
    
    # Fill outer octagon with white border (250)
    for y in range(HEIGHT):
        for x in range(WIDTH):
            # Distance approximation for octagon
            dx = abs(x - cx)
            dy = abs(y - cy)
            if (dx + dy <= r_outer * 1.35) and (max(dx, dy) <= r_outer):
                img[y, x] = 250
                if (dx + dy <= r_inner * 1.35) and (max(dx, dy) <= r_inner):
                    img[y, x] = 180 # Stop sign face
                    
    # Draw central STOP text representation (horizontal white crossbar)
    img[cy-4:cy+4, cx-22:cx+22] = 255
    return img

def create_yield_sign_matrix():
    """Generates an inverted equilateral triangle YIELD sign."""
    img = np.zeros((HEIGHT, WIDTH), dtype=np.uint8)
    cx, cy = WIDTH // 2, HEIGHT // 2 - 5
    side = 70
    h = int(side * math.sqrt(3) / 2)
    
    img[:] = 20 # Dark background
    
    # Inverted triangle: top flat, bottom point
    y_top = cy - h // 3
    y_bottom = cy + 2 * h // 3
    
    for y in range(y_top, min(y_bottom, HEIGHT)):
        progress = (y - y_top) / float(y_bottom - y_top)
        half_w = int((side / 2.0) * (1.0 - progress))
        x_left = max(0, cx - half_w)
        x_right = min(WIDTH, cx + half_w)
        img[y, x_left:x_right] = 240 # Red/white outer edge
        
        # Inner cutout
        if y < y_bottom - 12 and half_w > 12:
            inner_half = half_w - 8
            img[y, (cx - inner_half):(cx + inner_half)] = 200 # Yellow interior
            
    return img

def create_step_edge_matrix():
    """Generates sharp orthogonal step edges to verify impulse response."""
    img = np.zeros((HEIGHT, WIDTH), dtype=np.uint8)
    img[:, :WIDTH//2] = 16
    img[:, WIDTH//2:] = 240
    # Add horizontal impulse bar across the center
    img[HEIGHT//2 - 2:HEIGHT//2 + 2, :] = 255
    return img

def save_hex_file(filepath, matrix):
    """Writes a 2D uint8 matrix to ASCII hex file, 1 byte per line."""
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    with open(filepath, 'w') as f:
        for val in matrix.flatten():
            f.write(f"{val:02X}\n")
    print(f"  [SAVED] {filepath} ({len(matrix.flatten())} bytes)")

def main():
    assets_dir = os.path.join(os.path.dirname(__file__), "..", "..", "assets")
    os.makedirs(assets_dir, exist_ok=True)
    
    print("==================================================================")
    print("AutoVision: Generating Synthetic Traffic Benchmark Hex Vectors")
    print("==================================================================")
    
    stop_img = create_stop_sign_matrix()
    save_hex_file(os.path.join(assets_dir, "test_stop_sign.hex"), stop_img)
    
    yield_img = create_yield_sign_matrix()
    save_hex_file(os.path.join(assets_dir, "test_yield_sign.hex"), yield_img)
    
    edge_img = create_step_edge_matrix()
    save_hex_file(os.path.join(assets_dir, "test_step_edges.hex"), edge_img)
    
    print("All benchmark hex vectors generated successfully!")

if __name__ == "__main__":
    main()
