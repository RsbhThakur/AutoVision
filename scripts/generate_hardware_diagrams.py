#!/usr/bin/env python3
# ==============================================================================
# AutoVision-RISC-V: Hardware Architecture & Digital Timing Diagram Generator
# Target: Publication-Grade IEEE-Standard Architectural Schematics & Waveforms
# Toolchain: Python 3.10+ / Matplotlib / Patches
# Author: Rishabh Thakur (250101084) & AutoVision Engineering Team
# ==============================================================================

import os
import shutil
import numpy as np
import matplotlib.pyplot as plt
import matplotlib.patches as patches
from matplotlib.patches import FancyBboxPatch, ArrowStyle, FancyArrowPatch, Polygon
from matplotlib.path import Path

# Target directories
BASE_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS_DIR = os.path.join(BASE_DIR, "docs", "assets")
ARTIFACT_DIR = r"C:\Users\risha\.gemini\antigravity\brain\685340e0-fa4d-40ef-a8cb-ccfb71d7e1bc"

os.makedirs(ASSETS_DIR, exist_ok=True)
if os.path.exists(ARTIFACT_DIR):
    os.makedirs(ARTIFACT_DIR, exist_ok=True)

# Common styling constants
PALETTE = {
    'bg': '#FFFFFF',
    'panel_bg': '#F8FAFC',
    'panel_border': '#CBD5E1',
    'core_fill': '#EFF6FF',
    'core_stroke': '#1E40AF',
    'mem_fill': '#FEF3C7',
    'mem_stroke': '#B45309',
    'accel_fill': '#ECFDF5',
    'accel_stroke': '#047857',
    'ctrl_fill': '#FDF2F8',
    'ctrl_stroke': '#BE185D',
    'aeb_fill': '#FEF2F2',
    'aeb_stroke': '#B91C1C',
    'mux_fill': '#F3E8FF',
    'mux_stroke': '#6B21A8',
    'bus': '#1E293B',
    'wire': '#475569',
    'clock': '#0284C7',
    'text': '#0F172A',
    'text_muted': '#64748B',
    'grid': '#E2E8F0',
    'high': '#059669',
    'low': '#475569',
    'bus_fill': '#E0E7FF',
    'bus_stroke': '#3730A3',
    'accent_gold': '#D97706',
    'alert_red': '#DC2626'
}

def setup_canvas(width=16, height=10, title=""):
    fig, ax = plt.subplots(figsize=(width, height), dpi=300)
    fig.patch.set_facecolor(PALETTE['bg'])
    ax.set_facecolor(PALETTE['bg'])
    ax.set_xlim(0, 100)
    ax.set_ylim(0, 100)
    ax.axis('off')
    
    # Title header banner
    if title:
        ax.text(50, 97.5, title, ha='center', va='center', fontsize=16, fontweight='bold', color=PALETTE['text'], family='sans-serif')
        ax.plot([4, 96], [95, 95], color=PALETTE['panel_border'], lw=1.5)
        
    return fig, ax

def draw_module_box(ax, x, y, w, h, title, subtitle=None, fill='#FFFFFF', stroke='#000000', lw=1.5, rx=1.0):
    box = FancyBboxPatch((x, y), w, h, boxstyle=f"round,pad=0,rounding_size={rx}",
                         fc=fill, ec=stroke, lw=lw, zorder=2)
    ax.add_patch(box)
    if title and not subtitle:
        ax.text(x + w/2, y + h/2, title, ha='center', va='center', fontsize=9.5, fontweight='bold', color=PALETTE['text'], zorder=3)
    elif title and subtitle:
        ax.text(x + w/2, y + h*0.62, title, ha='center', va='center', fontsize=9.5, fontweight='bold', color=PALETTE['text'], zorder=3)
        ax.text(x + w/2, y + h*0.32, subtitle, ha='center', va='center', fontsize=8, color=PALETTE['text_muted'], zorder=3)
    return box

def draw_wire(ax, pts, label=None, bus_width=None, color=PALETTE['bus'], lw=1.5, ls='-', arrow=True, label_pos=0.5, label_offset=(0, 1.2), fontsize=8):
    for i in range(len(pts)-1):
        x0, y0 = pts[i]
        x1, y1 = pts[i+1]
        is_last = (i == len(pts)-2)
        if is_last and arrow:
            ax.annotate('', xy=(x1, y1), xytext=(x0, y0),
                        arrowprops=dict(arrowstyle="-|>", color=color, lw=lw, shrinkA=0, shrinkB=0, mutation_scale=12),
                        zorder=4)
        else:
            ax.plot([x0, x1], [y0, y1], color=color, lw=lw, ls=ls, zorder=4)
            
    # Slash and bus width indicator
    if bus_width:
        mid_idx = int(len(pts) / 2) - 1
        mx = (pts[mid_idx][0] + pts[mid_idx+1][0]) / 2
        my = (pts[mid_idx][1] + pts[mid_idx+1][1]) / 2
        ax.plot([mx-0.4, mx+0.4], [my-0.6, my+0.6], color=color, lw=lw*0.9, zorder=5)
        ax.text(mx+0.5, my+0.6, str(bus_width), fontsize=7, fontweight='bold', color=color, ha='left', va='bottom', zorder=5)
        
    if label:
        lx = pts[0][0] + (pts[-1][0] - pts[0][0]) * label_pos + label_offset[0]
        ly = pts[0][1] + (pts[-1][1] - pts[0][1]) * label_pos + label_offset[1]
        ax.text(lx, ly, label, fontsize=fontsize, fontweight='semibold', color=color, ha='center', va='center',
                bbox=dict(boxstyle='square,pad=0.15', fc='#FFFFFF', ec='none', alpha=0.85), zorder=6)

def draw_mux(ax, x, y, w, h, title="MUX", sel="sel", fill=PALETTE['mux_fill'], stroke=PALETTE['mux_stroke']):
    pts = [[x, y], [x+w, y+h*0.15], [x+w, y+h*0.85], [x, y+h], [x, y]]
    poly = Polygon(pts, closed=True, fc=fill, ec=stroke, lw=1.5, zorder=3)
    ax.add_patch(poly)
    ax.text(x+w/2, y+h/2, title, ha='center', va='center', fontsize=8, fontweight='bold', color=stroke, zorder=4)
    if sel:
        ax.text(x+w/2, y-1.5, sel, ha='center', va='top', fontsize=7, color=stroke, zorder=4)

def save_and_sync(fig, filename):
    out_path = os.path.join(ASSETS_DIR, filename)
    fig.savefig(out_path, dpi=300, bbox_inches='tight', facecolor=fig.get_facecolor(), edgecolor='none')
    plt.close(fig)
    print(f"[SUCCESS] Saved: {out_path}")
    if os.path.exists(ARTIFACT_DIR):
        artifact_copy = os.path.join(ARTIFACT_DIR, filename)
        shutil.copy2(out_path, artifact_copy)
        print(f"  -> Synced to Artifact: {artifact_copy}")

print("Core generator helper primitives configured.")

# ==============================================================================
# 1. CONV2D ENGINE BLOCK DIAGRAM
# ==============================================================================
def generate_conv2d_block():
    fig, ax = setup_canvas(17, 10.5, "AutoVision-RISC-V: Hardware Architecture of Conv2D Spatial Convolution Accelerator Engine (conv2d_engine.v)")
    
    # Outer SoC Module Boundary
    draw_module_box(ax, 3, 4, 94, 88, "", fill='#FAFAFA', stroke=PALETTE['accel_stroke'], lw=2.2, rx=1.5)
    ax.text(5, 90, "MODULE: conv2d_engine.v  [WP-08][ACCEL]  (Author: Rishabh Thakur, Roll 250101084)", 
            fontsize=10.5, fontweight='bold', color=PALETTE['accel_stroke'])
    
    # Primary Inputs
    inputs = [
        ("clk (25 MHz)", 83, None),
        ("reset_n", 79, None),
        ("enable", 75, None),
        ("pixel_valid_in", 67, None),
        ("pixel_in[7:0]", 61, 8),
        ("filter_mode[1:0]", 24, 2),
        ("edge_threshold[7:0]", 17, 8)
    ]
    for name, y_pos, b_w in inputs:
        ax.plot([0, 5], [y_pos, y_pos], color=PALETTE['bus'], lw=1.8)
        if b_w:
            ax.plot([2.2, 2.8], [y_pos-0.5, y_pos+0.5], color=PALETTE['bus'], lw=1.5)
            ax.text(2.5, y_pos+0.7, str(b_w), fontsize=7, fontweight='bold', color=PALETTE['bus'], ha='center')
        ax.text(0.5, y_pos+0.8, name, fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
    # Line Buffer Submodule: conv2d_line_buffer.v
    draw_module_box(ax, 6, 52, 22, 28, "conv2d_line_buffer.v", "Dual Circular Line Buffer FIFO (320 Bytes)", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=1.8)
    
    # Internal arrays in Line Buffer
    draw_module_box(ax, 7.5, 68, 19, 4, "line_buf_0 [0:159]", "Holds Row N-2 (lag: 320 cycles)", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.2)
    draw_module_box(ax, 7.5, 61, 19, 4, "line_buf_1 [0:159]", "Holds Row N-1 (lag: 160 cycles)", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.2)
    draw_module_box(ax, 7.5, 54, 19, 4, "Circular Pointer: ptr[7:0]", "Mod 160 Counter (Read-Before-Write)", fill='#FEF08A', stroke=PALETTE['mem_stroke'], lw=1.2)
    
    # Input wire connections to Line Buffer
    draw_wire(ax, [[5, 67], [6, 67]], arrow=True) # pixel_valid_in
    draw_wire(ax, [[5, 61], [6, 61]], arrow=True, bus_width=8) # pixel_in
    
    # Line buffer outputs
    draw_wire(ax, [[28, 70], [33, 70]], label="row0_in[7:0]", bus_width=8, arrow=True)
    draw_wire(ax, [[28, 63], [33, 63]], label="row1_in[7:0]", bus_width=8, arrow=True)
    draw_wire(ax, [[28, 56], [33, 56]], label="row2_in[7:0]", bus_width=8, arrow=True)
    
    # 3x3 Sliding Window Matrix Registers
    draw_module_box(ax, 33, 49, 18, 34, "3x3 SLIDING SPATIAL WINDOW REGISTERS", "Concurrent 9-Pixel Neighborhood Access", 
                    fill=PALETTE['core_fill'], stroke=PALETTE['core_stroke'], lw=1.8)
    
    # Draw 9 individual register cells
    for r in range(3):
        for c in range(3):
            rx = 34.5 + c * 5.0
            ry = 72 - r * 8.5
            reg_name = f"p{r}{c}"
            sub = "Center" if (r==1 and c==1) else f"R{r}C{c}"
            cell_fill = '#BFDBFE' if (r==1 and c==1) else '#FFFFFF'
            draw_module_box(ax, rx, ry, 4.2, 5.8, reg_name, sub, fill=cell_fill, stroke=PALETTE['core_stroke'], lw=1.2)
            
    # Window shifting arrows
    for r in range(3):
        ry = 75 - r * 8.5
        draw_wire(ax, [[34.5+4.2, ry], [34.5+5.0, ry]], arrow=True, lw=1.2)
        draw_wire(ax, [[34.5+5.0+4.2, ry], [34.5+10.0, ry]], arrow=True, lw=1.2)
        
    # Spatial Coordinate Tracker Box
    draw_module_box(ax, 6, 33, 22, 14, "SPATIAL COORDINATE TRACKER", "Raster Scanline & Boundary Logic", 
                    fill='#F1F5F9', stroke='#475569', lw=1.5)
    draw_module_box(ax, 7.5, 39, 19, 3.2, "col_count[7:0] (0..159)", fill='#FFFFFF', stroke='#64748B', lw=1.0)
    draw_module_box(ax, 7.5, 34.5, 19, 3.2, "row_count[6:0] (0..119)", fill='#FFFFFF', stroke='#64748B', lw=1.0)
    draw_wire(ax, [[28, 40], [31, 40], [31, 44], [56, 44], [56, 38], [58, 38]], label="window_valid", arrow=True, color='#0284C7')
    
    # 4 Parallel Datapaths (Sobel, Gaussian, Invert, Pass)
    
    # 1. SOBEL DATAPATH (Mode 2'b00)
    draw_module_box(ax, 55, 62, 24, 25, "SOBEL EDGE ARITHMETIC UNIT", "Mode 2'b00: Gradient Extraction", 
                    fill=PALETTE['accel_fill'], stroke=PALETTE['accel_stroke'], lw=1.8)
    # Gx & Gy arithmetic
    draw_module_box(ax, 56.5, 78, 21, 4.5, "Gx = (p02 + 2*p12 + p22) - (p00 + 2*p10 + p20)", "11-bit signed sum, |Gx| absolute magnitude", 
                    fill='#FFFFFF', stroke=PALETTE['accel_stroke'], lw=1.0)
    draw_module_box(ax, 56.5, 72.5, 21, 4.5, "Gy = (p20 + 2*p21 + p22) - (p00 + 2*p01 + p02)", "11-bit signed sum, |Gy| absolute magnitude", 
                    fill='#FFFFFF', stroke=PALETTE['accel_stroke'], lw=1.0)
    draw_module_box(ax, 56.5, 67.5, 21, 4.2, "Gradient: |Gx| + |Gy| [11:0]", "12-bit Combined Absolute Spatial Gradient", 
                    fill='#A7F3D0', stroke=PALETTE['accel_stroke'], lw=1.0)
    draw_module_box(ax, 56.5, 63.2, 21, 3.8, "Comparator: Gradient >= threshold ? 0xFF : 0x00", "Binary edge segmentation", 
                    fill='#FFFFFF', stroke=PALETTE['accel_stroke'], lw=1.0)
    
    # 2. GAUSSIAN NOISE SMOOTHING (Mode 2'b01)
    draw_module_box(ax, 55, 47, 24, 13, "GAUSSIAN LOW-PASS FILTER", "Mode 2'b01: Noise Reduction", 
                    fill='#EFF6FF', stroke='#2563EB', lw=1.5)
    draw_module_box(ax, 56.5, 54, 21, 4.2, "9-MAC Weighted Sum Tree [11:0]", "Kernel: 1/16 * [1 2 1; 2 4 2; 1 2 1]", 
                    fill='#FFFFFF', stroke='#2563EB', lw=1.0)
    draw_module_box(ax, 56.5, 48.5, 21, 4.2, "Shift Divider: sum[11:4] >> 4", "Division by 16 without DSP multipliers", 
                    fill='#DBEAFE', stroke='#2563EB', lw=1.0)
    
    # 3. DYNAMIC INVERSION (Mode 2'b10)
    draw_module_box(ax, 55, 34, 24, 11, "DYNAMIC INVERSION UNIT", "Mode 2'b10: Contrast Inversion", 
                    fill='#FEF3C7', stroke='#D97706', lw=1.5)
    draw_module_box(ax, 56.5, 36, 21, 6, "Subtractor: 8'd255 - p11", "Pixel Inversion: 255 - Raw Center Pixel", 
                    fill='#FFFFFF', stroke='#D97706', lw=1.0)
    
    # 4. PASS-THROUGH (Mode 2'b11)
    draw_module_box(ax, 55, 21, 24, 11, "RAW PASS-THROUGH", "Mode 2'b11: Direct Video Stream", 
                    fill='#F1F5F9', stroke='#64748B', lw=1.5)
    draw_module_box(ax, 56.5, 23, 21, 6, "Direct Buffer: pass_pixel = p11", "Zero-transformation pixel forwarding", 
                    fill='#FFFFFF', stroke='#64748B', lw=1.0)
    
    # Bus routing from 3x3 window to arithmetic units
    draw_wire(ax, [[51, 68], [55, 68]], label="9 pixels [7:0]", bus_width=72, arrow=True)
    draw_wire(ax, [[51, 53], [55, 53]], arrow=True)
    draw_wire(ax, [[51, 39], [55, 39]], arrow=True)
    draw_wire(ax, [[51, 26], [55, 26]], arrow=True)
    
    # 4:1 Mode Output Multiplexer
    draw_mux(ax, 82, 38, 4.5, 38, title="4:1\nMUX", sel="filter_mode[1:0]", fill=PALETTE['mux_fill'], stroke=PALETTE['mux_stroke'])
    
    # Wires from 4 datapaths to MUX
    draw_wire(ax, [[79, 70], [82, 70]], label="sobel_pixel", bus_width=8, arrow=True)
    draw_wire(ax, [[79, 53], [82, 58]], label="gauss_pixel", bus_width=8, arrow=True)
    draw_wire(ax, [[79, 39], [82, 47]], label="invert_pixel", bus_width=8, arrow=True)
    draw_wire(ax, [[79, 26], [82, 40]], label="pass_pixel", bus_width=8, arrow=True)
    
    # MUX Control wire
    draw_wire(ax, [[5, 24], [84.2, 24], [84.2, 36.5]], arrow=True, bus_width=2, color=PALETTE['mux_stroke'])
    
    # Threshold wire to Sobel comparator
    draw_wire(ax, [[5, 17], [53, 17], [53, 64], [56.5, 64]], arrow=True, bus_width=8, color=PALETTE['accel_stroke'])
    
    # Pipelined Output Stage (Registers)
    draw_module_box(ax, 88.5, 50, 6, 12, "REG\npixel_out", "[7:0]\n1-Cyc DFF", fill='#E0E7FF', stroke='#3730A3', lw=1.5)
    draw_wire(ax, [[86.5, 56], [88.5, 56]], bus_width=8, arrow=True)
    draw_wire(ax, [[94.5, 56], [98, 56]], bus_width=8, arrow=True)
    ax.text(98.5, 56, "pixel_out[7:0]", fontsize=8.5, fontweight='bold', color=PALETTE['bus'], va='center')
    
    # Valid output register & gating
    draw_module_box(ax, 88.5, 34, 6, 10, "REG\nvalid_out", "1-Cyc DFF", fill='#E0E7FF', stroke='#3730A3', lw=1.5)
    draw_wire(ax, [[86.5, 38], [88.5, 38]], arrow=True)
    draw_wire(ax, [[94.5, 38], [98, 38]], arrow=True)
    ax.text(98.5, 38, "pixel_valid_out", fontsize=8.5, fontweight='bold', color=PALETTE['bus'], va='center')
    
    # Raw Center Pixel Direct Tap
    draw_wire(ax, [[42, 63], [42, 10], [98, 10]], bus_width=8, arrow=True, color='#0D9488', ls='--')
    ax.text(98.5, 10, "raw_center_pixel[7:0] (p11 bypass)", fontsize=8, fontweight='bold', color='#0D9488', va='center')
    
    # Callout features banner
    features_text = (
        "Key Hardware Specifications:\n"
        "• Target Clock: 25.0 MHz (VESA Pixel Clock, 40 ns period) | Sustained Processing: 1 Output Pixel / Clock Cycle (25 Mpix/s)\n"
        "• Dual Circular FIFO: 320 Bytes RAM (infers 0.08 Artix-7 BRAM / Distributed LUTRAM) | Line Preload Latency: 322 clock cycles (12.88 μs)\n"
        "• Parallel 9-MAC Arithmetic Datapath: Zero DSP multiplier consumption (evaluates Sobel Gx, Gy & Gaussian kernels via bit shifts and adder tree)"
    )
    ax.text(50, 6.5, features_text, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.5', fc='#F8FAFC', ec='#CBD5E1', lw=1.0))
    
    save_and_sync(fig, "conv2d_block_diagram.png")


# ==============================================================================
# 2. CONV2D TIMING DIAGRAM
# ==============================================================================
def generate_conv2d_timing():
    fig, ax = plt.subplots(figsize=(16.5, 9.5), dpi=300)
    fig.patch.set_facecolor('#FFFFFF')
    ax.set_facecolor('#FFFFFF')
    
    # Title
    ax.text(8.5, 15.2, "AutoVision-RISC-V: Cycle-Accurate Timing Waveform of Conv2D Accelerator (conv2d_engine.v)",
            fontsize=14, fontweight='bold', ha='center', color=PALETTE['text'])
    ax.plot([0.5, 16.5], [14.8, 14.8], color='#CBD5E1', lw=1.2)
    
    # Define timing signals
    signals = [
        ("clk (25 MHz, 40ns)", "clock"),
        ("reset_n", "digital"),
        ("enable", "digital"),
        ("pixel_valid_in", "digital"),
        ("pixel_in[7:0]", "bus"),
        ("ptr[7:0] (line buf)", "bus"),
        ("row_count[6:0]", "bus"),
        ("col_count[7:0]", "bus"),
        ("line_buf_0[ptr] (N-2)", "bus"),
        ("line_buf_1[ptr] (N-1)", "bus"),
        ("p11[7:0] (center px)", "bus"),
        ("window_valid", "digital"),
        ("sobel_gradient[11:0]", "bus"),
        ("pixel_valid_out", "digital"),
        ("pixel_out[7:0]", "bus")
    ]
    
    n_signals = len(signals)
    ax.set_xlim(-0.5, 17)
    ax.set_ylim(-0.5, n_signals + 1)
    ax.axis('off')
    
    # Time cycles: 0 to 14
    # Cycles represent: C0, C1 (Reset), C2, C3 (Preload starts), ... Break ... C321, C322 (Window Valid), C323 (Output Valid), C324, C325
    cycle_names = ["C0", "C1", "C2", "C3", "...", "C320", "C321", "C322", "C323", "C324", "C325", "C326", "C327", "C328"]
    n_cycles = len(cycle_names)
    
    # Grid lines and cycle headers
    for i, cname in enumerate(cycle_names):
        x = 3.0 + i * 0.95
        ax.plot([x, x], [0, n_signals + 0.2], color='#F1F5F9', lw=1.0, ls='--', zorder=1)
        ax.text(x + 0.47, n_signals + 0.4, cname, ha='center', va='bottom', fontsize=8, fontweight='bold', color='#475569')
        
    # Phase annotations at top
    ax.annotate('', xy=(3.0, n_signals + 0.9), xytext=(6.8, n_signals + 0.9),
                arrowprops=dict(arrowstyle="<->", color='#2563EB', lw=1.2))
    ax.text(4.9, n_signals + 1.1, "Reset & Buffer Precharge Phase", ha='center', fontsize=7.5, fontweight='bold', color='#2563EB')
    
    ax.annotate('', xy=(6.8, n_signals + 0.9), xytext=(9.65, n_signals + 0.9),
                arrowprops=dict(arrowstyle="<->", color='#D97706', lw=1.2))
    ax.text(8.2, n_signals + 1.1, "Preload Transition (Line 2 Buffered)", ha='center', fontsize=7.5, fontweight='bold', color='#D97706')
    
    ax.annotate('', xy=(9.65, n_signals + 0.9), xytext=(16.3, n_signals + 0.9),
                arrowprops=dict(arrowstyle="<->", color='#059669', lw=1.2))
    ax.text(13.0, n_signals + 1.1, "Steady-State Pipelined Streaming (1 Px/Cyc)", ha='center', fontsize=7.5, fontweight='bold', color='#059669')
    
    # Function to draw waveform traces
    for s_idx, (sig_name, sig_type) in enumerate(reversed(signals)):
        y_center = s_idx + 0.5
        ax.text(2.7, y_center, sig_name, ha='right', va='center', fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
        # Draw waveform based on signal type
        if sig_type == "clock":
            for i in range(n_cycles):
                x = 3.0 + i * 0.95
                ax.plot([x, x, x+0.475, x+0.475, x+0.95], 
                        [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                        color=PALETTE['clock'], lw=1.4)
        elif sig_type == "digital":
            # Determine high/low values for this signal
            vals = []
            if sig_name == "reset_n":
                vals = [0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
            elif sig_name == "enable":
                vals = [0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
            elif sig_name == "pixel_valid_in":
                vals = [0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
            elif sig_name == "window_valid":
                vals = [0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1]
            elif sig_name == "pixel_valid_out":
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1]
                
            for i in range(n_cycles):
                x = 3.0 + i * 0.95
                lvl = y_center + 0.3 if vals[i] else y_center - 0.3
                ax.plot([x, x+0.95], [lvl, lvl], color=PALETTE['high'] if vals[i] else PALETTE['low'], lw=1.5)
                if i > 0 and vals[i] != vals[i-1]:
                    prev_lvl = y_center + 0.3 if vals[i-1] else y_center - 0.3
                    ax.plot([x, x], [prev_lvl, lvl], color=PALETTE['high'] if vals[i] else PALETTE['low'], lw=1.5)
        elif sig_type == "bus":
            # Bus values
            b_vals = []
            if "pixel_in" in sig_name:
                b_vals = ["00", "00", "P0,0", "P0,1", "...", "P2,0", "P2,1", "P2,2", "P2,3", "P2,4", "P2,5", "P2,6", "P2,7", "P2,8"]
            elif "ptr" in sig_name:
                b_vals = ["0", "0", "0", "1", "...", "0", "1", "2", "3", "4", "5", "6", "7", "8"]
            elif "row_count" in sig_name:
                b_vals = ["0", "0", "0", "0", "...", "2", "2", "2", "2", "2", "2", "2", "2", "2"]
            elif "col_count" in sig_name:
                b_vals = ["0", "0", "0", "1", "...", "0", "1", "2", "3", "4", "5", "6", "7", "8"]
            elif "line_buf_0" in sig_name:
                b_vals = ["0", "0", "0", "0", "...", "P0,0", "P0,1", "P0,2", "P0,3", "P0,4", "P0,5", "P0,6", "P0,7", "P0,8"]
            elif "line_buf_1" in sig_name:
                b_vals = ["0", "0", "0", "0", "...", "P1,0", "P1,1", "P1,2", "P1,3", "P1,4", "P1,5", "P1,6", "P1,7", "P1,8"]
            elif "p11" in sig_name:
                b_vals = ["0", "0", "0", "0", "...", "0", "0", "P1,1", "P1,2", "P1,3", "P1,4", "P1,5", "P1,6", "P1,7"]
            elif "sobel_gradient" in sig_name:
                b_vals = ["0", "0", "0", "0", "...", "0", "0", "0x01A", "0x14C", "0x028", "0x2F0", "0x012", "0x180", "0x008"]
            elif "pixel_out" in sig_name:
                b_vals = ["00", "00", "00", "00", "...", "00", "00", "00", "0x00", "0xFF", "0x00", "0xFF", "0x00", "0xFF"]
                
            for i in range(n_cycles):
                x = 3.0 + i * 0.95
                w = 0.95
                val = b_vals[i]
                # Draw bus polygon
                pts = [[x, y_center], [x+0.1, y_center+0.28], [x+w-0.1, y_center+0.28], 
                       [x+w, y_center], [x+w-0.1, y_center-0.28], [x+0.1, y_center-0.28], [x, y_center]]
                poly = Polygon(pts, closed=True, fc='#E0E7FF' if val not in ["0", "00"] else '#F1F5F9',
                               ec='#4338CA' if val not in ["0", "00"] else '#94A3B8', lw=1.0)
                ax.add_patch(poly)
                ax.text(x + w/2, y_center, val, ha='center', va='center', fontsize=6.5, 
                        fontweight='bold' if val not in ["0", "00"] else 'normal',
                        color='#1E1B4B' if val not in ["0", "00"] else '#64748B')
                
    # Hardware Annotation Callouts
    # 1. Window Valid trip
    wx = 3.0 + 7 * 0.95 + 0.47
    wy = 3.5
    ax.annotate('row_count >= 2 && col_count >= 2\nwindow_valid asserts', xy=(wx, wy), xytext=(wx-1.8, wy-1.2),
                arrowprops=dict(arrowstyle="->", color='#0284C7', lw=1.2),
                fontsize=7, fontweight='bold', color='#0284C7',
                bbox=dict(boxstyle='round,pad=0.2', fc='#E0F2FE', ec='#0284C7', lw=0.8))
                
    # 2. Pipeline latency
    px = 3.0 + 8 * 0.95 + 0.47
    py = 1.5
    ax.annotate('1-Cycle Pipeline Latency\npixel_valid_out asserts', xy=(px, py), xytext=(px+0.5, py-1.1),
                arrowprops=dict(arrowstyle="->", color='#059669', lw=1.2),
                fontsize=7, fontweight='bold', color='#059669',
                bbox=dict(boxstyle='round,pad=0.2', fc='#D1FAE5', ec='#059669', lw=0.8))
                
    # Bottom timing note
    note = (
        "Timing Invariant Verification: Line Buffer Preload Latency = (2 * LINE_WIDTH) + 2 clock cycles = 322 clock cycles (12.88 μs at 25 MHz).\n"
        "After cycle 322, arithmetic datapath sustains exactly 1 output pixel per clock cycle (25 Mpix/s throughput with 0 stall bubbles)."
    )
    ax.text(8.5, 0.2, note, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.4', fc='#F8FAFC', ec='#CBD5E1', lw=1.0))
            
    save_and_sync(fig, "conv2d_timing_diagram.png")


# ==============================================================================
# 3. MULTIPLIER COPROCESSOR BLOCK DIAGRAM
# ==============================================================================
def generate_multiplier_block():
    fig, ax = setup_canvas(16.5, 9.5, "AutoVision-RISC-V: Hardware Architecture of 64-Bit Single-Cycle DSP Multiplier (multiplier.v)")
    
    # Outer Module Boundary
    draw_module_box(ax, 4, 5, 92, 86, "", fill='#FAFAFA', stroke=PALETTE['core_stroke'], lw=2.2, rx=1.5)
    ax.text(6, 88.5, "MODULE: multiplier.v  [WP-03][CORE]  (RV32M Standard M-Extension Multiplier)", 
            fontsize=10.5, fontweight='bold', color=PALETTE['core_stroke'])
    
    # Left Input Ports
    inputs = [
        ("clk (50 MHz)", 78, None),
        ("reset_n", 73, None),
        ("enable", 68, None),
        ("funct3[2:0]", 57, 3),
        ("operand_a[31:0]", 44, 32),
        ("operand_b[31:0]", 28, 32)
    ]
    for name, y_pos, b_w in inputs:
        ax.plot([1, 6], [y_pos, y_pos], color=PALETTE['bus'], lw=1.8)
        if b_w:
            ax.plot([3.2, 3.8], [y_pos-0.5, y_pos+0.5], color=PALETTE['bus'], lw=1.5)
            ax.text(3.5, y_pos+0.7, str(b_w), fontsize=7, fontweight='bold', color=PALETTE['bus'], ha='center')
        ax.text(1.5, y_pos+0.8, name, fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
    # Funct3 Instruction Mode Decoder
    draw_module_box(ax, 14, 51, 16, 16, "INSTRUCTION DECODER", "Funct3 M-Extension Logic", 
                    fill=PALETTE['ctrl_fill'], stroke=PALETTE['ctrl_stroke'], lw=1.5)
    draw_wire(ax, [[6, 57], [14, 57]], bus_width=3, arrow=True)
    ax.text(22, 59, "000: MUL\n001: MULH\n010: MULHSU\n011: MULHU", fontsize=7.5, color=PALETTE['text_muted'], ha='center')
    
    # Sign Determination Logic
    draw_module_box(ax, 35, 60, 16, 12, "SIGN_A DECODER", "sign_a = funct3 != MULHU\n? operand_a[31] : 0", 
                    fill='#FEF3C7', stroke='#B45309', lw=1.2)
    draw_module_box(ax, 35, 24, 16, 12, "SIGN_B DECODER", "sign_b = (funct3==MUL ||\nfunct3==MULH) ? op_b[31] : 0", 
                    fill='#FEF3C7', stroke='#B45309', lw=1.2)
                    
    draw_wire(ax, [[30, 61], [35, 61]], label="is_signed_a", arrow=True, color='#B45309')
    draw_wire(ax, [[30, 53], [32, 53], [32, 30], [35, 30]], label="is_signed_b", arrow=True, color='#B45309')
    
    # Operand Routing & Sign Extension Concatenation
    draw_wire(ax, [[6, 44], [35, 44]], bus_width=32, arrow=True)
    draw_wire(ax, [[6, 28], [35, 28]], bus_width=32, arrow=True)
    
    # Sign extension concatenation units
    draw_module_box(ax, 55, 54, 8, 12, "{sign_a,\noperand_a}", "ext_a[32:0]\n33-bit signed", fill='#E0E7FF', stroke='#3730A3', lw=1.2)
    draw_module_box(ax, 55, 30, 8, 12, "{sign_b,\noperand_b}", "ext_b[32:0]\n33-bit signed", fill='#E0E7FF', stroke='#3730A3', lw=1.2)
    
    draw_wire(ax, [[51, 66], [53, 66], [53, 60], [55, 60]], label="sign_a", arrow=True)
    draw_wire(ax, [[35, 44], [40, 44], [40, 56], [55, 56]], bus_width=32, arrow=True)
    
    draw_wire(ax, [[51, 30], [53, 30], [53, 34], [55, 34]], label="sign_b", arrow=True)
    draw_wire(ax, [[35, 28], [55, 28]], bus_width=32, arrow=True)
    
    # 33x33 Signed Multiplier Core (4x DSP48E1 hard slices)
    draw_module_box(ax, 68, 34, 14, 30, "4x DSP48E1 HARD SLICES", "33x33 Signed Array Multiplier", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=2.0)
    ax.text(75, 46, "ext_a[32:0] * ext_b[32:0]\n\nFull 66-Bit Precision\nproduct_66[65:0]", 
            ha='center', va='center', fontsize=8, fontweight='bold', color='#78350F')
            
    draw_wire(ax, [[63, 60], [68, 60]], label="ext_a[32:0]", bus_width=33, arrow=True)
    draw_wire(ax, [[63, 36], [68, 36]], label="ext_b[32:0]", bus_width=33, arrow=True)
    
    # Result Slicer & Multiplexer
    draw_mux(ax, 85, 32, 4.5, 34, title="RESULT\nMUX", sel="funct3[1:0]", fill=PALETTE['mux_fill'], stroke=PALETTE['mux_stroke'])
    
    draw_wire(ax, [[82, 58], [85, 58]], label="product_66[31:0] (MUL)", bus_width=32, arrow=True)
    draw_wire(ax, [[82, 40], [85, 40]], label="product_66[63:32] (MULH*)", bus_width=32, arrow=True)
    
    # MUX output to Result
    draw_wire(ax, [[89.5, 49], [94, 49]], bus_width=32, arrow=True)
    ax.text(94.5, 49, "result[31:0]", fontsize=9, fontweight='bold', color=PALETTE['bus'], va='center')
    
    # Ready Combinational Output
    ax.plot([6, 94], [16, 16], color='#059669', lw=1.8)
    ax.annotate('', xy=(94, 16), xytext=(90, 16), arrowprops=dict(arrowstyle="-|>", color='#059669', lw=1.8, mutation_scale=12))
    ax.text(10, 18, "Hardwired ready = 1'b1 (Zero-Stall Single-Cycle Execution, CPI = 1.00)", fontsize=8.5, fontweight='bold', color='#059669')
    ax.text(94.5, 16, "ready", fontsize=9, fontweight='bold', color='#059669', va='center')
    
    # Bottom specs banner
    specs = (
        "FPGA Architecture Notes:\n"
        "• Artix-7 DSP Mapping: Inactive operands gated to 0. Exactly 4x DSP48E1 slices cascaded to evaluate 33b x 33b in 1 clock cycle.\n"
        "• Timing: Clock 50 MHz (20 ns). Maximum combinational critical path = 14.2 ns (Slack = +5.8 ns against 20.0 ns constraint)."
    )
    ax.text(50, 8.5, specs, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.4', fc='#F8FAFC', ec='#CBD5E1', lw=1.0))
            
    save_and_sync(fig, "multiplier_block_diagram.png")


# ==============================================================================
# 4. MULTIPLIER TIMING DIAGRAM
# ==============================================================================
def generate_multiplier_timing():
    fig, ax = plt.subplots(figsize=(16, 8.5), dpi=300)
    fig.patch.set_facecolor('#FFFFFF')
    ax.set_facecolor('#FFFFFF')
    
    ax.text(8.0, 9.8, "AutoVision-RISC-V: Cycle-Accurate Timing Waveform of Multiplier Coprocessor (multiplier.v)",
            fontsize=14, fontweight='bold', ha='center', color=PALETTE['text'])
    ax.plot([0.5, 15.5], [9.4, 9.4], color='#CBD5E1', lw=1.2)
    
    signals = [
        ("clk (50 MHz, 20ns)", "clock"),
        ("reset_n", "digital"),
        ("enable", "digital"),
        ("funct3[2:0]", "bus"),
        ("operand_a[31:0]", "bus"),
        ("operand_b[31:0]", "bus"),
        ("sign_a / sign_b", "bus"),
        ("product_66[65:0]", "bus"),
        ("ready (comb)", "digital"),
        ("result[31:0]", "bus")
    ]
    
    n_signals = len(signals)
    ax.set_xlim(-0.5, 16)
    ax.set_ylim(-0.5, n_signals + 1)
    ax.axis('off')
    
    cycle_names = ["C0 (Reset)", "C1 (MUL)", "C2 (MULH)", "C3 (MULHSU)", "C4 (MULHU)", "C5 (Disabled)"]
    n_cycles = len(cycle_names)
    
    for i, cname in enumerate(cycle_names):
        x = 3.2 + i * 2.0
        ax.plot([x, x], [0, n_signals + 0.2], color='#F1F5F9', lw=1.0, ls='--', zorder=1)
        ax.text(x + 1.0, n_signals + 0.35, cname, ha='center', va='bottom', fontsize=8.5, fontweight='bold', color='#475569')
        
    for s_idx, (sig_name, sig_type) in enumerate(reversed(signals)):
        y_center = s_idx + 0.5
        ax.text(2.9, y_center, sig_name, ha='right', va='center', fontsize=8.5, fontweight='bold', color=PALETTE['bus'])
        
        if sig_type == "clock":
            for i in range(n_cycles):
                x = 3.2 + i * 2.0
                ax.plot([x, x, x+1.0, x+1.0, x+2.0], [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                        color=PALETTE['clock'], lw=1.5)
        elif sig_type == "digital":
            vals = []
            if sig_name == "reset_n":
                vals = [0, 1, 1, 1, 1, 1]
            elif sig_name == "enable":
                vals = [0, 1, 1, 1, 1, 0]
            elif "ready" in sig_name:
                vals = [1, 1, 1, 1, 1, 1]
                
            for i in range(n_cycles):
                x = 3.2 + i * 2.0
                lvl = y_center + 0.3 if vals[i] else y_center - 0.3
                ax.plot([x, x+2.0], [lvl, lvl], color=PALETTE['high'] if vals[i] else PALETTE['low'], lw=1.6)
                if i > 0 and vals[i] != vals[i-1]:
                    prev_lvl = y_center + 0.3 if vals[i-1] else y_center - 0.3
                    ax.plot([x, x], [prev_lvl, lvl], color=PALETTE['high'] if vals[i] else PALETTE['low'], lw=1.6)
        elif sig_type == "bus":
            b_vals = []
            if "funct3" in sig_name:
                b_vals = ["000", "000 (MUL)", "001 (MULH)", "010 (MULHSU)", "011 (MULHU)", "000"]
            elif "operand_a" in sig_name:
                b_vals = ["0x00000000", "0x00000014 (+20)", "0x80000000 (-2^31)", "0xFFFFFFFE (-2)", "0x80000000 (2^31)", "0x00000000"]
            elif "operand_b" in sig_name:
                b_vals = ["0x00000000", "0x0000000A (+10)", "0x00000002 (+2)", "0x00000003 (+3)", "0x00000002 (2)", "0x00000000"]
            elif "sign_a" in sig_name:
                b_vals = ["0 / 0", "0 / 0", "1 / 0", "1 / 0", "0 / 0", "0 / 0"]
            elif "product_66" in sig_name:
                b_vals = ["0x00000000", "0x0000_00C8", "0xFFFF_FFFF_0000_0000", "0xFFFF_FFFF_FFFFFFFA", "0x0000_0001_0000_0000", "0x00000000"]
            elif "result" in sig_name:
                b_vals = ["0x00000000", "0x000000C8 (+200)", "0xFFFFFFFF (-1)", "0xFFFFFFFF (-1)", "0x00000001 (+1)", "0x00000000"]
                
            for i in range(n_cycles):
                x = 3.2 + i * 2.0
                w = 2.0
                val = b_vals[i]
                pts = [[x, y_center], [x+0.15, y_center+0.28], [x+w-0.15, y_center+0.28], 
                       [x+w, y_center], [x+w-0.15, y_center-0.28], [x+0.15, y_center-0.28], [x, y_center]]
                poly = Polygon(pts, closed=True, fc='#E0E7FF' if val != "0x00000000" else '#F1F5F9',
                               ec='#4338CA' if val != "0x00000000" else '#94A3B8', lw=1.0)
                ax.add_patch(poly)
                ax.text(x + w/2, y_center, val, ha='center', va='center', fontsize=6.8, 
                        fontweight='bold' if val != "0x00000000" else 'normal',
                        color='#1E1B4B' if val != "0x00000000" else '#64748B')
                        
    # Annotations
    ax.annotate('Combinational Evaluation:\nResult valid in same cycle (CPI = 1.00)', 
                xy=(6.2, 0.5), xytext=(6.2, 1.8),
                arrowprops=dict(arrowstyle="->", color='#059669', lw=1.2),
                fontsize=8, fontweight='bold', color='#059669',
                bbox=dict(boxstyle='round,pad=0.2', fc='#D1FAE5', ec='#059669', lw=0.8))
                
    save_and_sync(fig, "multiplier_timing_diagram.png")


# ==============================================================================
# 5. EDGE CLASSIFIER & AEB TRIP CIRCUIT BLOCK DIAGRAM
# ==============================================================================
def generate_classifier_block():
    fig, ax = setup_canvas(17, 10.5, "AutoVision-RISC-V: Hardware Architecture of Edge-AI Geometric Obstacle Classifier & AEB Trip Circuit (edge_classifier.v)")
    
    # Outer Module Boundary
    draw_module_box(ax, 3, 4, 94, 88, "", fill='#FAFAFA', stroke=PALETTE['aeb_stroke'], lw=2.2, rx=1.5)
    ax.text(5, 90, "MODULE: edge_classifier.v  [WP-12][ACCEL], [WP-15][SOC]  (Assignee: Sarthak Khot, IIT Guwahati)", 
            fontsize=10.5, fontweight='bold', color=PALETTE['aeb_stroke'])
            
    # Left Input Ports
    inputs = [
        ("clk (50 MHz)", 82, None),
        ("reset_n", 77, None),
        ("enable", 72, None),
        ("pixel_valid_in", 63, None),
        ("edge_pixel_in[7:0]", 56, 8),
        ("frame_tick (VGA sync)", 45, None),
        ("aeb_clear_in (CPU ack)", 22, None)
    ]
    for name, y_pos, b_w in inputs:
        ax.plot([0, 5], [y_pos, y_pos], color=PALETTE['bus'], lw=1.8)
        if b_w:
            ax.plot([2.2, 2.8], [y_pos-0.5, y_pos+0.5], color=PALETTE['bus'], lw=1.5)
            ax.text(2.5, y_pos+0.7, str(b_w), fontsize=7, fontweight='bold', color=PALETTE['bus'], ha='center')
        ax.text(0.5, y_pos+0.8, name, fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
    # Raster Coordinate Generator & Edge Comparator
    draw_module_box(ax, 6, 50, 20, 28, "RASTER TRACKER & COMPARATOR", "Streaming Pixel Coordinate Extraction", 
                    fill='#F1F5F9', stroke='#475569', lw=1.5)
    draw_module_box(ax, 7.5, 66, 17, 4.5, "auto_x[7:0] (0..159)", "Column Counter with Wrap", fill='#FFFFFF', stroke='#64748B', lw=1.0)
    draw_module_box(ax, 7.5, 59.5, 17, 4.5, "auto_y[6:0] (0..119)", "Row Counter with Frame Wrap", fill='#FFFFFF', stroke='#64748B', lw=1.0)
    draw_module_box(ax, 7.5, 52, 17, 5.5, "Edge Detector\nedge_pixel_in >= 8'd128", "is_edge_pixel Binary Strobe", 
                    fill='#FEF3C7', stroke='#B45309', lw=1.2)
                    
    draw_wire(ax, [[5, 63], [7.5, 63]], arrow=True)
    draw_wire(ax, [[5, 56], [7.5, 56]], bus_width=8, arrow=True)
    
    # Active Frame Spatial Moment Accumulators
    draw_module_box(ax, 30, 42, 24, 44, "SPATIAL MOMENT ACCUMULATORS", "Active Frame Statistics Hardware Engine", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=1.8)
                    
    draw_module_box(ax, 31.5, 78, 21, 5, "curr_edge_count [15:0]", "count <= count + 1 on valid edge", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
    draw_module_box(ax, 31.5, 71, 21, 5, "curr_sum_x [23:0]", "sum_x <= sum_x + cur_x", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
    draw_module_box(ax, 31.5, 64, 21, 5, "curr_sum_y [23:0]", "sum_y <= sum_y + cur_y", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
    draw_module_box(ax, 31.5, 56.5, 21, 5.5, "Bounding Box Min/Max", "curr_xmin/xmax [7:0], ymin/ymax [6:0]", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
    draw_module_box(ax, 31.5, 49.5, 21, 5, "curr_max_row_edges [7:0]", "Horizontal Flat Edge Peak Tracker", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
    draw_module_box(ax, 31.5, 43.5, 21, 5, "curr_lower_roi_edges [15:0]", "Accumulates if cur_y >= AEB_Y_ROI (60)", fill='#FEE2E2', stroke='#B91C1C', lw=1.2)
    
    # Routing from tracker to accumulators
    draw_wire(ax, [[24.5, 55], [30, 55]], label="is_edge_pixel", arrow=True, color='#B45309')
    draw_wire(ax, [[24.5, 68], [27, 68], [27, 72], [30, 72]], label="cur_x / cur_y", bus_width=15, arrow=True)
    
    # Geometric Classification Decision Tree (Evaluated on frame_tick)
    draw_module_box(ax, 58, 48, 22, 38, "GEOMETRIC SHAPE CLASSIFIER", "Frame-Boundary Geometric Heuristics", 
                    fill=PALETTE['core_fill'], stroke=PALETTE['core_stroke'], lw=1.8)
                    
    draw_module_box(ax, 59.5, 76, 19, 7.5, "Bounding Box Dimensions\nwidth = xmax - xmin [7:0]\nheight = ymax - ymin [6:0]", 
                    "aspect_diff = |width - height|", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.0)
    draw_module_box(ax, 59.5, 65, 19, 9, "Centroid Skew Estimator\ny_mid = (ymin + ymax) >> 1\ny_skew = |sum_y - (y_mid*count)|\nskew_thresh = 3 * count", 
                    "Calculates vertical mass displacement", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.0)
    draw_module_box(ax, 59.5, 50, 19, 13, "Shape Decision Tree\n• y_skew >= thresh: YIELD (3'b010)\n• aspect<=12 & flat_edges: STOP (3'b001)\n• aspect<=10: SPEED_LIMIT (3'b011)\n• count < 24: NONE (3'b000)", 
                    "Deterministic multi-class classifier", fill='#DBEAFE', stroke=PALETTE['core_stroke'], lw=1.2)
                    
    draw_wire(ax, [[54, 70], [58, 70]], label="stats bus", bus_width=72, arrow=True)
    draw_wire(ax, [[5, 45], [56, 45], [56, 52], [58, 52]], label="frame_tick", arrow=True, color='#2563EB')
    
    # Autonomous Hardware AEB Interlock Trip Circuit
    draw_module_box(ax, 58, 14, 22, 28, "AUTONOMOUS AEB TRIP CIRCUIT", "Sub-Frame Hardware Brake Interlock", 
                    fill=PALETTE['aeb_fill'], stroke=PALETTE['aeb_stroke'], lw=2.2)
                    
    draw_module_box(ax, 59.5, 27, 19, 11, "Fast Trip Logic Comparator\n1. detected_sign_id == SIGN_STOP\n2. curr_lower_roi_edges >= 50\n3. is_edge && y>=60 && lower>=30", 
                    "Zero-software direct trip trigger", fill='#FFFFFF', stroke=PALETTE['aeb_stroke'], lw=1.2)
    draw_module_box(ax, 59.5, 16.5, 19, 8, "Hardware Trip Latch (RS-FF)\n• Set on Obstacle Hazard\n• Clear on aeb_clear_in strobe", 
                    "Latency: < 40 ns (2 clock cycles)", fill='#FEE2E2', stroke=PALETTE['aeb_stroke'], lw=1.2)
                    
    draw_wire(ax, [[54, 46], [56, 46], [56, 33], [59.5, 33]], label="lower_roi_edges", bus_width=16, arrow=True, color='#B91C1C')
    draw_wire(ax, [[5, 22], [58, 22]], label="aeb_clear_in", arrow=True, color='#B91C1C')
    
    # Outputs to SoC
    outputs = [
        ("detected_sign_id[2:0]", 80, 3, PALETTE['bus']),
        ("confidence[15:0]", 73, 16, PALETTE['bus']),
        ("bbox_valid", 66, None, PALETTE['bus']),
        ("bbox_coords {xmin,ymin,xmax,ymax}", 58, 32, PALETTE['bus']),
        ("aeb_trigger (CRITICAL BRAKE TRIP)", 20.5, None, PALETTE['alert_red'])
    ]
    
    # Wire from classifier logic to outputs
    draw_wire(ax, [[80, 80], [94, 80]], bus_width=3, arrow=True)
    draw_wire(ax, [[80, 73], [94, 73]], bus_width=16, arrow=True)
    draw_wire(ax, [[80, 66], [94, 66]], arrow=True)
    draw_wire(ax, [[80, 58], [94, 58]], bus_width=32, arrow=True)
    
    # Direct AEB hardware trigger line
    ax.plot([80, 94], [20.5, 20.5], color=PALETTE['alert_red'], lw=2.5)
    ax.annotate('', xy=(94, 20.5), xytext=(90, 20.5), arrowprops=dict(arrowstyle="-|>", color=PALETTE['alert_red'], lw=2.5, mutation_scale=14))
    
    for name, y_pos, b_w, col in outputs:
        ax.text(94.5, y_pos, name, fontsize=8.5, fontweight='bold', color=col, va='center')
        
    # Bottom specs note
    note = (
        "AEB Safety Interlock Highlights:\n"
        "• Deterministic Latency: Trips within 2 clock cycles (40.0 ns at 50 MHz) upon lower ROI obstacle accumulation crossing 50 edges.\n"
        "• Failsafe Bypass: Functions completely autonomously even if the RV32IM CPU core hangs, stalls, or crashes."
    )
    ax.text(50, 7.5, note, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.4', fc='#F8FAFC', ec='#CBD5E1', lw=1.0))
            
    save_and_sync(fig, "classifier_block_diagram.png")


# ==============================================================================
# 6. EDGE CLASSIFIER & AEB TIMING DIAGRAM
# ==============================================================================
def generate_classifier_timing():
    fig, ax = plt.subplots(figsize=(16.5, 9.5), dpi=300)
    fig.patch.set_facecolor('#FFFFFF')
    ax.set_facecolor('#FFFFFF')
    
    ax.text(8.5, 14.2, "AutoVision-RISC-V: Cycle-Accurate Timing Waveform of Edge Classifier & AEB Trip (edge_classifier.v)",
            fontsize=14, fontweight='bold', ha='center', color=PALETTE['text'])
    ax.plot([0.5, 16.5], [13.8, 13.8], color='#CBD5E1', lw=1.2)
    
    signals = [
        ("clk (50 MHz, 20ns)", "clock"),
        ("pixel_valid_in", "digital"),
        ("auto_y[6:0] (raster row)", "bus"),
        ("edge_pixel_in[7:0]", "bus"),
        ("is_edge_pixel", "digital"),
        ("curr_lower_roi_edges[15:0]", "bus"),
        ("aeb_trigger (HW TRIP)", "digital"),
        ("frame_tick (EOF)", "digital"),
        ("detected_sign_id[2:0]", "bus"),
        ("confidence[15:0]", "bus"),
        ("bbox_valid", "digital"),
        ("bbox_coords", "bus")
    ]
    
    n_signals = len(signals)
    ax.set_xlim(-0.5, 17)
    ax.set_ylim(-0.5, n_signals + 1)
    ax.axis('off')
    
    cycle_names = ["C100", "C101", "C102", "C103", "C104", "C105", "...", "C450", "C451 (EOF)", "C452", "C453", "C454"]
    n_cycles = len(cycle_names)
    
    for i, cname in enumerate(cycle_names):
        x = 3.2 + i * 1.1
        ax.plot([x, x], [0, n_signals + 0.2], color='#F1F5F9', lw=1.0, ls='--', zorder=1)
        ax.text(x + 0.55, n_signals + 0.35, cname, ha='center', va='bottom', fontsize=8, fontweight='bold', color='#475569')
        
    for s_idx, (sig_name, sig_type) in enumerate(reversed(signals)):
        y_center = s_idx + 0.5
        sig_col = PALETTE['alert_red'] if "aeb_trigger" in sig_name else PALETTE['bus']
        ax.text(2.9, y_center, sig_name, ha='right', va='center', fontsize=8, fontweight='bold', color=sig_col)
        
        if sig_type == "clock":
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                ax.plot([x, x, x+0.55, x+0.55, x+1.1], [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                        color=PALETTE['clock'], lw=1.4)
        elif sig_type == "digital":
            vals = []
            if sig_name == "pixel_valid_in":
                vals = [1, 1, 1, 1, 1, 1, 0, 1, 0, 0, 0, 0]
            elif sig_name == "is_edge_pixel":
                vals = [1, 1, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0]
            elif "aeb_trigger" in sig_name:
                vals = [0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]  # Trips on C102!
            elif "frame_tick" in sig_name:
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]  # Pulses on C451
            elif "bbox_valid" in sig_name:
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1]
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                lvl = y_center + 0.3 if vals[i] else y_center - 0.3
                col = PALETTE['alert_red'] if "aeb_trigger" in sig_name and vals[i] else (PALETTE['high'] if vals[i] else PALETTE['low'])
                lw = 2.0 if "aeb_trigger" in sig_name and vals[i] else 1.5
                ax.plot([x, x+1.1], [lvl, lvl], color=col, lw=lw)
                if i > 0 and vals[i] != vals[i-1]:
                    prev_lvl = y_center + 0.3 if vals[i-1] else y_center - 0.3
                    ax.plot([x, x], [prev_lvl, lvl], color=col, lw=lw)
        elif sig_type == "bus":
            b_vals = []
            if "auto_y" in sig_name:
                b_vals = ["62", "62", "62", "62", "62", "62", "...", "119", "119", "0", "0", "0"]
            elif "edge_pixel_in" in sig_name:
                b_vals = ["0xFF", "0xFF", "0xFF", "0x00", "0xFF", "0xFF", "...", "0x00", "0x00", "0x00", "0x00", "0x00"]
            elif "curr_lower_roi_edges" in sig_name:
                b_vals = ["48", "49", "50 (TRIP)", "50", "51", "52", "...", "120", "120", "0", "0", "0"]
            elif "detected_sign_id" in sig_name:
                b_vals = ["0 (NONE)", "0", "0", "0", "0", "0", "...", "0", "1 (STOP)", "1", "1", "1"]
            elif "confidence" in sig_name:
                b_vals = ["0", "0", "0", "0", "0", "0", "...", "0", "245", "245", "245", "245"]
            elif "bbox_coords" in sig_name:
                b_vals = ["0,0,0,0", "0,0,0,0", "0,0,0,0", "0,0,0,0", "0,0,0,0", "0,0,0,0", "...", "0,0,0,0", "[32,48,80,96]", "[32,48,80,96]", "[32,48,80,96]", "[32,48,80,96]"]
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                w = 1.1
                val = b_vals[i]
                is_alert = "TRIP" in val or "STOP" in val
                pts = [[x, y_center], [x+0.1, y_center+0.28], [x+w-0.1, y_center+0.28], 
                       [x+w, y_center], [x+w-0.1, y_center-0.28], [x+0.1, y_center-0.28], [x, y_center]]
                poly = Polygon(pts, closed=True, 
                               fc='#FEE2E2' if is_alert else ('#E0E7FF' if val not in ["0", "0,0,0,0"] else '#F1F5F9'),
                               ec='#DC2626' if is_alert else ('#4338CA' if val not in ["0", "0,0,0,0"] else '#94A3B8'), 
                               lw=1.2 if is_alert else 1.0)
                ax.add_patch(poly)
                ax.text(x + w/2, y_center, val, ha='center', va='center', fontsize=6.3, 
                        fontweight='bold' if (is_alert or val not in ["0", "0,0,0,0"]) else 'normal',
                        color='#991B1B' if is_alert else ('#1E1B4B' if val not in ["0", "0,0,0,0"] else '#64748B'))
                        
    # Hardware Annotation Callouts
    ax.annotate('Threshold Crossing (50 Edges):\nInstantaneous Hardware Brake Trip (< 40 ns)', 
                xy=(5.4, 5.5), xytext=(4.2, 7.2),
                arrowprops=dict(arrowstyle="->", color=PALETTE['alert_red'], lw=1.5),
                fontsize=7.5, fontweight='bold', color=PALETTE['alert_red'],
                bbox=dict(boxstyle='round,pad=0.25', fc='#FEE2E2', ec=PALETTE['alert_red'], lw=1.0))
                
    ax.annotate('Frame Boundary Tick:\nGeometric classification & BBox latched', 
                xy=(12.0, 4.5), xytext=(10.5, 2.5),
                arrowprops=dict(arrowstyle="->", color='#2563EB', lw=1.2),
                fontsize=7.5, fontweight='bold', color='#2563EB',
                bbox=dict(boxstyle='round,pad=0.25', fc='#DBEAFE', ec='#2563EB', lw=0.8))
                
    save_and_sync(fig, "classifier_timing_diagram.png")


# ==============================================================================
# 7. V2X CRYPTOGRAPHIC STREAM CIPHER BLOCK DIAGRAM
# ==============================================================================
def generate_v2x_cipher_block():
    fig, ax = setup_canvas(16.5, 9.5, "AutoVision-RISC-V: Hardware Architecture of 16-Bit Galois LFSR V2X Stream Cipher (v2x_cipher.v)")
    
    # Outer Module Boundary
    draw_module_box(ax, 4, 5, 92, 86, "", fill='#FAFAFA', stroke='#7C3AED', lw=2.2, rx=1.5)
    ax.text(6, 88.5, "MODULE: v2x_cipher.v  [WP-14][ACCEL][STRETCH]  (V2X Stream Decryption & Security)", 
            fontsize=10.5, fontweight='bold', color='#7C3AED')
            
    # Left Input Ports
    inputs = [
        ("clk (50 MHz)", 80, None),
        ("reset_n", 75, None),
        ("enable", 70, None),
        ("load_seed (MMIO strobe)", 58, None),
        ("seed_in[15:0] (MMIO key)", 50, 16),
        ("pixel_valid_in", 36, None),
        ("cipher_pixel_in[7:0]", 24, 8)
    ]
    for name, y_pos, b_w in inputs:
        ax.plot([1, 6], [y_pos, y_pos], color=PALETTE['bus'], lw=1.8)
        if b_w:
            ax.plot([3.2, 3.8], [y_pos-0.5, y_pos+0.5], color=PALETTE['bus'], lw=1.5)
            ax.text(3.5, y_pos+0.7, str(b_w), fontsize=7, fontweight='bold', color=PALETTE['bus'], ha='center')
        ax.text(1.5, y_pos+0.8, name, fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
    # Dynamic Seed Loader & All-Zero Protection Trap
    draw_module_box(ax, 14, 46, 18, 18, "DYNAMIC SEED LOADER", "All-Zero Trap Guard Logic", 
                    fill='#FDF4FF', stroke='#A855F7', lw=1.5)
    draw_module_box(ax, 15.5, 48, 15, 6, "seed_in != 16'h0000 ?\nseed_in : 16'hACE1", "Guards against lockup", 
                    fill='#FFFFFF', stroke='#A855F7', lw=1.0)
                    
    draw_wire(ax, [[6, 58], [14, 58]], label="load_seed", arrow=True, color='#A855F7')
    draw_wire(ax, [[6, 50], [14, 50]], bus_width=16, arrow=True)
    
    # 16-Bit Galois LFSR Keystream Engine
    draw_module_box(ax, 38, 40, 26, 42, "16-BIT GALOIS LFSR CORE", "Primitive Polynomial: P(x) = x^16 + x^14 + x^13 + x^11 + 1", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=1.8)
                    
    draw_module_box(ax, 40, 68, 22, 6, "LFSR State Register: lfsr_reg[15:0]", "Default Seed: 16'hACE1", 
                    fill='#FEF08A', stroke=PALETTE['mem_stroke'], lw=1.2)
                    
    draw_module_box(ax, 40, 56, 22, 9, "Galois Feedback Tap Mask: 16'hD400\nNext = (lfsr_reg >> 1) ^\n(lfsr_reg[0] ? 16'hD400 : 16'h0000)", 
                    "Single-Cycle Shift & Conditional XOR", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
                    
    draw_module_box(ax, 40, 43, 22, 8, "Keystream Extractor\nkeystream[7:0] = lfsr_reg[7:0]", 
                    "Low-byte PRNG pseudorandom pad", fill='#FFFFFF', stroke=PALETTE['mem_stroke'], lw=1.0)
                    
    draw_wire(ax, [[32, 55], [38, 55]], label="init_seed", bus_width=16, arrow=True)
    
    # Decryption Operator (XOR Gate)
    draw_module_box(ax, 70, 22, 10, 10, "XOR", "cipher ^ key", fill='#E0E7FF', stroke='#3730A3', lw=1.5)
    
    # Routing keystream to XOR
    draw_wire(ax, [[62, 47], [75, 47], [75, 32]], label="keystream[7:0]", bus_width=8, arrow=True, color='#B45309')
    
    # Routing cipher pixel to XOR
    draw_wire(ax, [[6, 24], [70, 24]], bus_width=8, arrow=True)
    
    # Bypass Multiplexer
    draw_mux(ax, 84, 18, 4.0, 18, title="BYPASS\nMUX", sel="enable", fill=PALETTE['mux_fill'], stroke=PALETTE['mux_stroke'])
    
    # Wire from XOR to MUX (descrambled)
    draw_wire(ax, [[80, 27], [84, 27]], label="plain_pixel", bus_width=8, arrow=True)
    
    # Bypass wire directly from cipher_pixel_in
    draw_wire(ax, [[30, 24], [30, 14], [84, 14], [84, 21]], label="bypass (raw)", bus_width=8, arrow=True, ls='--')
    
    # Enable control line
    draw_wire(ax, [[6, 70], [86, 70], [86, 36]], label="enable", arrow=True, color=PALETTE['mux_stroke'])
    
    # Registered Output Stage
    draw_module_box(ax, 90, 22, 5, 8, "REG", "1-Cyc", fill='#E0E7FF', stroke='#3730A3', lw=1.2)
    draw_wire(ax, [[88, 26], [90, 26]], bus_width=8, arrow=True)
    draw_wire(ax, [[95, 26], [98, 26]], bus_width=8, arrow=True)
    ax.text(98.5, 26, "plain_pixel_out[7:0]", fontsize=8.5, fontweight='bold', color=PALETTE['bus'], va='center')
    
    # Valid Strobe Output
    draw_wire(ax, [[6, 36], [90, 36], [90, 36]], arrow=True)
    draw_module_box(ax, 90, 34, 5, 6, "REG", "1-Cyc", fill='#E0E7FF', stroke='#3730A3', lw=1.2)
    draw_wire(ax, [[95, 37], [98, 37]], arrow=True)
    ax.text(98.5, 37, "pixel_valid_out", fontsize=8.5, fontweight='bold', color=PALETTE['bus'], va='center')
    
    # Notes banner
    notes = (
        "Cryptographic Stream Properties:\n"
        "• Period: Maximum length $2^{16} - 1 = 65,535$ pseudorandom cycles before repetition.\n"
        "• Throughput: Sustained 1 pixel per clock cycle (50 MB/s at 50 MHz) with zero buffer stalls."
    )
    ax.text(50, 9, notes, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.4', fc='#F8FAFC', ec='#CBD5E1', lw=1.0))
            
    save_and_sync(fig, "v2x_cipher_block_diagram.png")


# ==============================================================================
# 8. V2X CRYPTOGRAPHIC STREAM CIPHER TIMING DIAGRAM
# ==============================================================================
def generate_v2x_cipher_timing():
    fig, ax = plt.subplots(figsize=(16, 8.5), dpi=300)
    fig.patch.set_facecolor('#FFFFFF')
    ax.set_facecolor('#FFFFFF')
    
    ax.text(8.0, 9.8, "AutoVision-RISC-V: Cycle-Accurate Timing Waveform of V2X Stream Cipher Descrambler (v2x_cipher.v)",
            fontsize=14, fontweight='bold', ha='center', color=PALETTE['text'])
    ax.plot([0.5, 15.5], [9.4, 9.4], color='#CBD5E1', lw=1.2)
    
    signals = [
        ("clk (50 MHz, 20ns)", "clock"),
        ("reset_n", "digital"),
        ("enable", "digital"),
        ("load_seed", "digital"),
        ("seed_in[15:0]", "bus"),
        ("pixel_valid_in", "digital"),
        ("cipher_pixel_in[7:0]", "bus"),
        ("lfsr_reg[15:0]", "bus"),
        ("keystream[7:0]", "bus"),
        ("plain_pixel_out[7:0]", "bus"),
        ("pixel_valid_out", "digital")
    ]
    
    n_signals = len(signals)
    ax.set_xlim(-0.5, 16)
    ax.set_ylim(-0.5, n_signals + 1)
    ax.axis('off')
    
    cycle_names = ["C0 (Reset)", "C1 (Load Seed)", "C2 (Byte 0)", "C3 (Byte 1)", "C4 (Byte 2)", "C5 (Byte 3)", "C6 (Bypass Mode)"]
    n_cycles = len(cycle_names)
    
    for i, cname in enumerate(cycle_names):
        x = 3.2 + i * 1.8
        ax.plot([x, x], [0, n_signals + 0.2], color='#F1F5F9', lw=1.0, ls='--', zorder=1)
        ax.text(x + 0.9, n_signals + 0.35, cname, ha='center', va='bottom', fontsize=8, fontweight='bold', color='#475569')
        
    for s_idx, (sig_name, sig_type) in enumerate(reversed(signals)):
        y_center = s_idx + 0.5
        ax.text(2.9, y_center, sig_name, ha='right', va='center', fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
        if sig_type == "clock":
            for i in range(n_cycles):
                x = 3.2 + i * 1.8
                ax.plot([x, x, x+0.9, x+0.9, x+1.8], [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                        color=PALETTE['clock'], lw=1.5)
        elif sig_type == "digital":
            vals = []
            if sig_name == "reset_n":
                vals = [0, 1, 1, 1, 1, 1, 1]
            elif sig_name == "enable":
                vals = [0, 1, 1, 1, 1, 1, 0] # Disabled in C6
            elif sig_name == "load_seed":
                vals = [0, 1, 0, 0, 0, 0, 0] # Pulses in C1
            elif sig_name == "pixel_valid_in":
                vals = [0, 0, 1, 1, 1, 1, 1]
            elif sig_name == "pixel_valid_out":
                vals = [0, 0, 0, 1, 1, 1, 1] # 1 cycle lag
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.8
                lvl = y_center + 0.3 if vals[i] else y_center - 0.3
                ax.plot([x, x+1.8], [lvl, lvl], color=PALETTE['high'] if vals[i] else PALETTE['low'], lw=1.6)
                if i > 0 and vals[i] != vals[i-1]:
                    prev_lvl = y_center + 0.3 if vals[i-1] else y_center - 0.3
                    ax.plot([x, x], [prev_lvl, lvl], color=PALETTE['high'] if vals[i] else PALETTE['low'], lw=1.6)
        elif sig_type == "bus":
            b_vals = []
            if "seed_in" in sig_name:
                b_vals = ["0x0000", "0xACE1", "0xACE1", "0xACE1", "0xACE1", "0xACE1", "0xACE1"]
            elif "cipher_pixel_in" in sig_name:
                b_vals = ["0x00", "0x00", "0x7A", "0x3F", "0xE2", "0x89", "0x55"]
            elif "lfsr_reg" in sig_name:
                b_vals = ["0xACE1", "0xACE1", "0x5670", "0x2B38", "0x159C", "0x0ACE", "0x0ACE"]
            elif "keystream" in sig_name:
                b_vals = ["0xE1", "0xE1", "0x70", "0x38", "0x9C", "0xCE", "0xCE"]
            elif "plain_pixel_out" in sig_name:
                b_vals = ["0x00", "0x00", "0x00", "0x9B (7A^E1)", "0x4F (3F^70)", "0xDA (E2^38)", "0x55 (Bypass)"]
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.8
                w = 1.8
                val = b_vals[i]
                pts = [[x, y_center], [x+0.12, y_center+0.28], [x+w-0.12, y_center+0.28], 
                       [x+w, y_center], [x+w-0.12, y_center-0.28], [x+0.12, y_center-0.28], [x, y_center]]
                poly = Polygon(pts, closed=True, fc='#E0E7FF' if val != "0x00" else '#F1F5F9',
                               ec='#4338CA' if val != "0x00" else '#94A3B8', lw=1.0)
                ax.add_patch(poly)
                ax.text(x + w/2, y_center, val, ha='center', va='center', fontsize=6.8, 
                        fontweight='bold' if val != "0x00" else 'normal',
                        color='#1E1B4B' if val != "0x00" else '#64748B')
                        
    # Annotation
    ax.annotate('Dynamic Seed Latch:\nKey 0xACE1 Loaded via MMIO', xy=(5.0, 6.5), xytext=(5.0, 7.8),
                arrowprops=dict(arrowstyle="->", color='#A855F7', lw=1.2),
                fontsize=7.5, fontweight='bold', color='#A855F7',
                bbox=dict(boxstyle='round,pad=0.2', fc='#FDF4FF', ec='#A855F7', lw=0.8))
                
    save_and_sync(fig, "v2x_cipher_timing_diagram.png")


# ==============================================================================
# 9. DIVIDER COPROCESSOR BLOCK DIAGRAM
# ==============================================================================
def generate_divider_block():
    fig, ax = setup_canvas(17, 10.5, "AutoVision-RISC-V: Hardware Architecture of Multi-Cycle Non-Restoring Integer Divider (divider.v)")
    
    # Outer Module Boundary
    draw_module_box(ax, 3, 4, 94, 88, "", fill='#FAFAFA', stroke='#2563EB', lw=2.2, rx=1.5)
    ax.text(5, 90, "MODULE: divider.v  [WP-05][CORE]  (RV32M Multi-Cycle Integer Divider with Fast-Bypass)", 
            fontsize=10.5, fontweight='bold', color='#2563EB')
            
    # Left Input Ports
    inputs = [
        ("clk (50 MHz)", 82, None),
        ("reset_n", 77, None),
        ("start (Issue strobe)", 70, None),
        ("funct3[2:0] (DIV/REM)", 60, 3),
        ("dividend_in[31:0]", 46, 32),
        ("divisor_in[31:0]", 28, 32)
    ]
    for name, y_pos, b_w in inputs:
        ax.plot([0, 5], [y_pos, y_pos], color=PALETTE['bus'], lw=1.8)
        if b_w:
            ax.plot([2.2, 2.8], [y_pos-0.5, y_pos+0.5], color=PALETTE['bus'], lw=1.5)
            ax.text(2.5, y_pos+0.7, str(b_w), fontsize=7, fontweight='bold', color=PALETTE['bus'], ha='center')
        ax.text(0.5, y_pos+0.8, name, fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
    # Fast-Path Corner Case Bypass Unit
    draw_module_box(ax, 7, 36, 18, 16, "CORNER BYPASS LOGIC", "Single-Cycle Zero / Overflow Bypass", 
                    fill='#FEF2F2', stroke='#DC2626', lw=1.5)
    draw_module_box(ax, 8.5, 43, 15, 3.8, "is_div_by_zero = (div==0)", "Returns -1 or Dividend in 1 Cyc", fill='#FFFFFF', stroke='#DC2626', lw=1.0)
    draw_module_box(ax, 8.5, 38, 15, 3.8, "is_overflow = (-2^31 / -1)", "Returns -2^31 in 1 Cyc", fill='#FFFFFF', stroke='#DC2626', lw=1.0)
    
    draw_wire(ax, [[5, 28], [7, 28], [7, 36]], bus_width=32, arrow=True)
    draw_wire(ax, [[5, 46], [7, 46]], bus_width=32, arrow=True)
    
    # 5-State One-Hot FSM Controller
    draw_module_box(ax, 30, 62, 22, 24, "5-STATE ONE-HOT FSM", "Division Execution Controller", 
                    fill=PALETTE['ctrl_fill'], stroke=PALETTE['ctrl_stroke'], lw=1.8)
                    
    states = ["IDLE (00001)", "INIT (00010)", "DIV_STEP (00100)", "RESTORE_REM (01000)", "DONE (10000)"]
    for i, st in enumerate(states):
        draw_module_box(ax, 31.5, 80 - i*4.2, 19, 3.2, st, fill='#FFFFFF', stroke=PALETTE['ctrl_stroke'], lw=1.0)
        
    draw_wire(ax, [[5, 70], [30, 70]], label="start", arrow=True, color=PALETTE['ctrl_stroke'])
    draw_wire(ax, [[25, 44], [30, 44], [30, 64]], label="bypass_trig", arrow=True, color='#DC2626')
    
    # Sign Pre-Processing Units
    draw_module_box(ax, 30, 16, 22, 38, "SIGN PRE-PROCESSING", "Absolute Magnitude Extraction", 
                    fill='#FEF3C7', stroke='#B45309', lw=1.5)
    draw_module_box(ax, 31.5, 44, 19, 7.5, "abs_dividend [31:0]\n(signed && neg) ? -A : A", "Positive dividend register", fill='#FFFFFF', stroke='#B45309', lw=1.0)
    draw_module_box(ax, 31.5, 33, 19, 7.5, "abs_divisor [31:0]\n(signed && neg) ? -B : B", "Positive divisor register", fill='#FFFFFF', stroke='#B45309', lw=1.0)
    draw_module_box(ax, 31.5, 22, 19, 8, "Sign Tracking Flags\nneg_quot = dividend[31] ^ divisor[31]\nneg_rem  = dividend[31]", "RISC-V compliant sign recovery", fill='#FFFFFF', stroke='#B45309', lw=1.0)
    
    # Non-Restoring 65-Bit Datapath & 33-Bit ALU
    draw_module_box(ax, 58, 36, 22, 48, "NON-RESTORING DATAPATH", "Shift Register & 33-bit Sub/Add ALU", 
                    fill=PALETTE['core_fill'], stroke=PALETTE['core_stroke'], lw=2.0)
                    
    draw_module_box(ax, 59.5, 74, 19, 7.5, "65-Bit Shift Register: shift_reg\n[64:32]: Partial Remainder (33b)\n[31:0]: Evolving Quotient (32b)", 
                    "Shift left + trial quotient bit insertion", fill='#BFDBFE', stroke=PALETTE['core_stroke'], lw=1.2)
                    
    draw_module_box(ax, 59.5, 60, 19, 11, "33-Bit Arithmetic Adder/Subtractor\nIf rem[32] == 1 (negative):\n  next_rem = shifted_rem + divisor\nElse (positive):\n  next_rem = shifted_rem - divisor", 
                    "next_quotient_bit = ~next_rem[32]", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.2)
                    
    draw_module_box(ax, 59.5, 48, 19, 8, "Iteration Down-Counter: count[4:0]\nInitialized to 5'd31\nDecrements each DIV_STEP cycle", 
                    "Loop terminal count detection (count==0)", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.0)
                    
    draw_module_box(ax, 59.5, 38, 19, 7.5, "Remainder Restoration Adder\nIf shift_reg[64] == 1:\n  rem <= rem + divisor_reg", 
                    "STATE_RESTORE_REM fixup step", fill='#DBEAFE', stroke=PALETTE['core_stroke'], lw=1.0)
                    
    draw_wire(ax, [[52, 48], [58, 48]], label="abs_operands", bus_width=32, arrow=True)
    draw_wire(ax, [[42, 62], [42, 58], [58, 58]], label="FSM Step Strobe", arrow=True, color=PALETTE['ctrl_stroke'])
    
    # Sign Correction & Output Selection Multiplexer
    draw_module_box(ax, 84, 40, 10, 36, "RESULT\nMUX", "Sign Correction &\nDIV/REM Selection", 
                    fill=PALETTE['mux_fill'], stroke=PALETTE['mux_stroke'], lw=1.8)
                    
    draw_wire(ax, [[80, 68], [84, 68]], label="final_quot", bus_width=32, arrow=True)
    draw_wire(ax, [[80, 48], [84, 48]], label="final_rem", bus_width=32, arrow=True)
    
    # Outputs
    draw_wire(ax, [[94, 58], [98, 58]], bus_width=32, arrow=True)
    ax.text(98.5, 58, "result[31:0]", fontsize=9, fontweight='bold', color=PALETTE['bus'], va='center')
    
    draw_wire(ax, [[52, 74], [94, 74], [98, 74]], arrow=True, color='#B45309')
    ax.text(98.5, 74, "busy (multi-cycle stall)", fontsize=8.5, fontweight='bold', color='#B45309', va='center')
    
    draw_wire(ax, [[52, 64], [94, 64], [98, 64]], arrow=True, color='#059669')
    ax.text(98.5, 64, "done (commit strobe)", fontsize=8.5, fontweight='bold', color='#059669', va='center')
    
    # Bottom specs note
    note = (
        "Divider Performance Characteristics:\n"
        "• Corner-Case Fast-Path: 1 clock cycle latency (CPI = 1.00) for division-by-zero or signed overflow (-2^31 / -1).\n"
        "• Normal Division: 32 non-restoring iteration steps + 1 restore cycle = 34 clock cycles maximum latency at 50 MHz."
    )
    ax.text(50, 7.5, note, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.4', fc='#F8FAFC', ec='#CBD5E1', lw=1.0))
            
    save_and_sync(fig, "divider_block_diagram.png")


# ==============================================================================
# 10. DIVIDER COPROCESSOR TIMING DIAGRAM
# ==============================================================================
def generate_divider_timing():
    fig, ax = plt.subplots(figsize=(16.5, 9.5), dpi=300)
    fig.patch.set_facecolor('#FFFFFF')
    ax.set_facecolor('#FFFFFF')
    
    ax.text(8.5, 13.2, "AutoVision-RISC-V: Cycle-Accurate Timing Waveform of Non-Restoring Divider (divider.v)",
            fontsize=14, fontweight='bold', ha='center', color=PALETTE['text'])
    ax.plot([0.5, 16.5], [12.8, 12.8], color='#CBD5E1', lw=1.2)
    
    signals = [
        ("clk (50 MHz, 20ns)", "clock"),
        ("reset_n", "digital"),
        ("start", "digital"),
        ("funct3[2:0]", "bus"),
        ("dividend_in[31:0]", "bus"),
        ("divisor_in[31:0]", "bus"),
        ("FSM state", "bus"),
        ("count[4:0]", "bus"),
        ("shift_reg[64:0]", "bus"),
        ("busy (core stall)", "digital"),
        ("done (writeback)", "digital"),
        ("result[31:0]", "bus")
    ]
    
    n_signals = len(signals)
    ax.set_xlim(-0.5, 17)
    ax.set_ylim(-0.5, n_signals + 1)
    ax.axis('off')
    
    # Two phases: Phase 1 (Standard 34-cycle division 100/7), Phase 2 (Fast bypass div-by-zero 45/0)
    cycle_names = ["C0", "C1 (Start)", "C2 (Step 31)", "C3 (Step 30)", "...", "C32 (Step 1)", "C33 (Step 0)", "C34 (Restore)", "C35 (Done)", "C36 (Div-0)", "C37 (Done)", "C38"]
    n_cycles = len(cycle_names)
    
    for i, cname in enumerate(cycle_names):
        x = 3.2 + i * 1.1
        ax.plot([x, x], [0, n_signals + 0.2], color='#F1F5F9', lw=1.0, ls='--', zorder=1)
        ax.text(x + 0.55, n_signals + 0.35, cname, ha='center', va='bottom', fontsize=7.5, fontweight='bold', color='#475569')
        
    for s_idx, (sig_name, sig_type) in enumerate(reversed(signals)):
        y_center = s_idx + 0.5
        ax.text(2.9, y_center, sig_name, ha='right', va='center', fontsize=8, fontweight='bold', color=PALETTE['bus'])
        
        if sig_type == "clock":
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                ax.plot([x, x, x+0.55, x+0.55, x+1.1], [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                        color=PALETTE['clock'], lw=1.4)
        elif sig_type == "digital":
            vals = []
            if sig_name == "reset_n":
                vals = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
            elif sig_name == "start":
                vals = [0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0] # Pulses C1 and C36
            elif "busy" in sig_name:
                vals = [0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0] # Busy during 32 steps
            elif "done" in sig_name:
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0] # Commits on C35 and C37
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                lvl = y_center + 0.3 if vals[i] else y_center - 0.3
                col = PALETTE['high'] if vals[i] else PALETTE['low']
                ax.plot([x, x+1.1], [lvl, lvl], color=col, lw=1.6)
                if i > 0 and vals[i] != vals[i-1]:
                    prev_lvl = y_center + 0.3 if vals[i-1] else y_center - 0.3
                    ax.plot([x, x], [prev_lvl, lvl], color=col, lw=1.6)
        elif sig_type == "bus":
            b_vals = []
            if "funct3" in sig_name:
                b_vals = ["DIV", "DIV", "DIV", "DIV", "DIV", "DIV", "DIV", "DIV", "DIV", "DIV", "DIV", "DIV"]
            elif "dividend_in" in sig_name:
                b_vals = ["100", "100", "100", "100", "...", "100", "100", "100", "100", "45", "45", "45"]
            elif "divisor_in" in sig_name:
                b_vals = ["7", "7", "7", "7", "...", "7", "7", "7", "7", "0", "0", "0"]
            elif "FSM" in sig_name:
                b_vals = ["IDLE", "STEP", "STEP", "STEP", "...", "STEP", "STEP", "RESTORE", "DONE", "DONE", "IDLE", "IDLE"]
            elif "count" in sig_name:
                b_vals = ["-", "31", "30", "29", "...", "1", "0", "-", "-", "-", "-", "-"]
            elif "shift_reg" in sig_name:
                b_vals = ["-", "0x0..64", "0x0..C8", "...", "...", "0x0..E", "0x0..E", "0x2..E", "0x2..E", "-", "-", "-"]
            elif "result" in sig_name:
                b_vals = ["-", "-", "-", "-", "...", "-", "-", "-", "14 (0xE)", "-", "0xFFFFFFFF", "-"]
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                w = 1.1
                val = b_vals[i]
                is_done = "14" in val or "0xFFFFFFFF" in val
                pts = [[x, y_center], [x+0.1, y_center+0.28], [x+w-0.1, y_center+0.28], 
                       [x+w, y_center], [x+w-0.1, y_center-0.28], [x+0.1, y_center-0.28], [x, y_center]]
                poly = Polygon(pts, closed=True, 
                               fc='#D1FAE5' if is_done else ('#E0E7FF' if val != "-" else '#F1F5F9'),
                               ec='#059669' if is_done else ('#4338CA' if val != "-" else '#94A3B8'), lw=1.0)
                ax.add_patch(poly)
                ax.text(x + w/2, y_center, val, ha='center', va='center', fontsize=6.3, 
                        fontweight='bold' if is_done else 'normal',
                        color='#065F46' if is_done else ('#1E1B4B' if val != "-" else '#64748B'))
                        
    # Hardware Annotation Callouts
    ax.annotate('Standard Iteration (34 Cycles):\n100 / 7 = 14 (Quotient committed)', 
                xy=(12.0, 1.5), xytext=(10.0, 3.2),
                arrowprops=dict(arrowstyle="->", color='#059669', lw=1.2),
                fontsize=7.5, fontweight='bold', color='#059669',
                bbox=dict(boxstyle='round,pad=0.25', fc='#D1FAE5', ec='#059669', lw=0.8))
                
    ax.annotate('Zero-Divisor Fast-Path (1 Cycle):\n45 / 0 -> Immediately commits 0xFFFFFFFF', 
                xy=(14.2, 1.5), xytext=(12.5, 4.5),
                arrowprops=dict(arrowstyle="->", color='#DC2626', lw=1.2),
                fontsize=7.5, fontweight='bold', color='#DC2626',
                bbox=dict(boxstyle='round,pad=0.25', fc='#FEE2E2', ec='#DC2626', lw=0.8))
                
    save_and_sync(fig, "divider_timing_diagram.png")


# ==============================================================================
# 11. TOP-LEVEL SOC ARCHITECTURAL BLOCK DIAGRAM
# ==============================================================================
def generate_top_soc_block():
    fig, ax = setup_canvas(18, 12, "AutoVision-RISC-V: Complete System-on-Chip (SoC) Architectural Block Diagram (autovision_soc.v & Nexys A7)")
    
    # Outer Nexys A7 Board Boundary
    draw_module_box(ax, 2, 3, 96, 90, "", fill='#F8FAFC', stroke='#0F172A', lw=2.5, rx=2.0)
    ax.text(4, 91.5, "DIGILENT NEXYS A7-100T FPGA BOARD (AMD XILINX ARTIX-7 XC7A100T-1CSG324C)", 
            fontsize=11.5, fontweight='bold', color='#0F172A')
            
    # Mixed-Mode Clock Manager (MMCM)
    draw_module_box(ax, 4, 76, 15, 12, "CLOCK GENERATOR\n(MMCME2_BASE)", "CLK100MHZ Input\n-> 50 MHz SoC Core\n-> 25 MHz VGA Pixel", 
                    fill='#E0F2FE', stroke='#0284C7', lw=1.5)
    ax.plot([0, 4], [84, 84], color=PALETTE['bus'], lw=2.0)
    ax.text(0.5, 85, "CLK100MHZ", fontsize=8, fontweight='bold', color=PALETTE['bus'])
    ax.plot([0, 4], [78, 78], color='#DC2626', lw=2.0)
    ax.text(0.5, 79, "CPU_RESETN", fontsize=8, fontweight='bold', color='#DC2626')
    
    # RV32IM CPU Core (3-Stage Pipeline + Coprocessors)
    draw_module_box(ax, 4, 18, 22, 54, "RV32IM PROCESSOR CORE (riscv_core.v)", "3-Stage Pipelined RISC-V M-Extension Microarchitecture", 
                    fill=PALETTE['core_fill'], stroke=PALETTE['core_stroke'], lw=2.0)
                    
    draw_module_box(ax, 5.5, 58, 19, 8, "IF STAGE (if_stage.v)\nProgram Counter (PC) Gen\nBranch Target Buffer (BTB)", 
                    "Single-cycle Instruction Fetch", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.0)
    draw_module_box(ax, 5.5, 47, 19, 9.5, "ID/EX STAGE (id_ex_stage.v)\nInstruction Decoder & 32x32 Regfile\n32-bit ALU (alu.v) & Hazard Unit", 
                    "Data Forwarding & Load Stall Unit", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.0)
                    
    # Coprocessors embedded inside core
    draw_module_box(ax, 5.5, 34, 19, 11, "M-EXTENSION COPROCESSORS\n• multiplier.v (1-Cyc, 4x DSP48E1)\n• divider.v (34-Cyc Non-Restoring)", 
                    "Zero-Stall Mult & 1-Cyc Corner Div Bypass", fill='#FEF3C7', stroke='#B45309', lw=1.2)
                    
    draw_module_box(ax, 5.5, 21, 19, 11, "WB STAGE (wb_stage.v)\nResult Commit Mux & Reg Writeback\nCPU Debug Interface (PC, Instr, Rd)", 
                    "Deterministic In-Order Retirement", fill='#FFFFFF', stroke=PALETTE['core_stroke'], lw=1.0)
                    
    # 32-Bit MMIO Interconnect Crossbar
    draw_module_box(ax, 30, 18, 12, 68, "32-BIT MMIO CROSSBAR\n(mmio_crossbar.v)", "Single-Cycle Shared Bus Interconnect", 
                    fill=PALETTE['ctrl_fill'], stroke=PALETTE['ctrl_stroke'], lw=2.0)
                    
    # CPU Core to MMIO Crossbar Buses
    draw_wire(ax, [[26, 62], [30, 62]], label="dmem_addr[31:0]", bus_width=32, arrow=True)
    draw_wire(ax, [[26, 52], [30, 52]], label="dmem_wdata[31:0]", bus_width=32, arrow=True)
    draw_wire(ax, [[30, 42], [26, 42]], label="dmem_rdata[31:0]", bus_width=32, arrow=True)
    draw_wire(ax, [[26, 32], [30, 32]], label="req / byte_en", arrow=True)
    
    # Slave Peripherals & Memory Banks
    
    # 1. Instruction BRAM
    draw_module_box(ax, 46, 74, 18, 10, "INSTRUCTION BRAM (16 KB)", "Addr: 0x0000_0000 - 0x0000_3FFF\n4096 Words, $readmemh hex loader", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=1.2)
    draw_wire(ax, [[42, 79], [46, 79]], label="cs_imem", arrow=True)
    draw_wire(ax, [[46, 75], [26, 75]], label="imem_data[31:0]", bus_width=32, arrow=True, color=PALETTE['mem_stroke'])
    
    # 2. Data BRAM
    draw_module_box(ax, 46, 61, 18, 10, "DATA BRAM (16 KB)", "Addr: 0x0000_4000 - 0x0000_7FFF\nByte-Addressable Dual-Port SRAM", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=1.2)
    draw_wire(ax, [[42, 66], [46, 66]], label="cs_dmem", arrow=True)
    
    # 3. V2X Cipher Descrambler
    draw_module_box(ax, 46, 48, 18, 10, "V2X STREAM CIPHER (v2x_cipher.v)", "Addr: 0x9000_0060 (Seed & Control)\n16-Bit Galois LFSR Descrambler", 
                    fill='#FDF4FF', stroke='#A855F7', lw=1.2)
    draw_wire(ax, [[42, 53], [46, 53]], label="cs_cipher", arrow=True)
    
    # 4. Video Frame Buffer (19.2 KB BRAM)
    draw_module_box(ax, 46, 35, 18, 10, "VIDEO FRAME BUFFER (frame_buffer.v)", "Addr: 0x8000_0000 (19.2 KB Block RAM)\n160x120 Grayscale, Dual-Port A/B", 
                    fill=PALETTE['mem_fill'], stroke=PALETTE['mem_stroke'], lw=1.5)
    draw_wire(ax, [[42, 40], [46, 40]], label="cs_vram", arrow=True)
    
    # 5. Actuators, 7-Seg, UART
    draw_module_box(ax, 46, 22, 18, 10, "ACTUATORS & IO PERIPHERALS", "• Actuator Controller (0x9000_0040)\n• 7-Segment Driver (0x9000_0080)\n• UART Transceiver (0x9000_00A0)", 
                    fill='#F1F5F9', stroke='#475569', lw=1.2)
    draw_wire(ax, [[42, 27], [46, 27]], label="cs_io", arrow=True)
    
    # Real-Time Perception Acceleration Pipeline (Right Side)
    
    # A. Conv2D Accelerator
    draw_module_box(ax, 68, 56, 17, 28, "CONV2D ACCELERATOR (conv2d_engine.v)", "Addr: 0x9000_0000 | 25 MHz Pixel Clock\nDual Circular Line Buffer (320B)\nParallel 9-MAC Sobel / Gaussian Unit", 
                    fill=PALETTE['accel_fill'], stroke=PALETTE['accel_stroke'], lw=2.0)
                    
    draw_wire(ax, [[42, 70], [68, 70]], label="cs_conv2d", arrow=True)
    draw_wire(ax, [[64, 40], [66, 40], [66, 62], [68, 62]], label="pixel_stream", bus_width=8, arrow=True)
    
    # B. Edge-AI Classifier & Autonomous AEB
    draw_module_box(ax, 68, 22, 17, 30, "EDGE-AI CLASSIFIER & AEB (edge_classifier.v)", "Addr: 0x9000_0020 | Sub-40ns Brake Trip\nSpatial Moment Accumulator Tree\nGeometric Octagon/Triangle/Circle FSM", 
                    fill=PALETTE['aeb_fill'], stroke=PALETTE['aeb_stroke'], lw=2.2)
                    
    draw_wire(ax, [[42, 30], [68, 30]], label="cs_classifier", arrow=True)
    draw_wire(ax, [[76.5, 56], [76.5, 52]], label="conv_edges[7:0]", bus_width=8, arrow=True, color=PALETTE['accel_stroke'])
    
    # Direct AEB Hardware Trip Line
    ax.plot([85, 87, 87, 85], [32, 32, 14, 14], color=PALETTE['alert_red'], lw=2.5)
    ax.annotate('', xy=(85, 14), xytext=(87, 14), arrowprops=dict(arrowstyle="-|>", color=PALETTE['alert_red'], lw=2.5, mutation_scale=14))
    ax.text(88, 23, "DIRECT AEB TRIP (< 40 ns)", fontsize=8, fontweight='bold', color=PALETTE['alert_red'], rotation=-90, va='center')
    
    # C. Split-Screen VGA Compositor & Controller
    draw_module_box(ax, 68, 6, 26, 13, "SPLIT-SCREEN VGA COMPOSITOR (split_screen_mux.v & vga_controller.v)", 
                    "VESA 640x480 @ 60Hz (25 MHz) | Left: Raw Camera View | Right: Real-Time Sobel Edges\nHardware Bounding Box Graphic Overlay | Dynamic Flashing Red AEB Border", 
                    fill='#EFF6FF', stroke='#2563EB', lw=1.8)
                    
    draw_wire(ax, [[64, 37], [66, 37], [66, 15], [68, 15]], label="raw_vga_pixels", bus_width=8, arrow=True)
    draw_wire(ax, [[85, 62], [88, 62], [88, 19]], label="edge_vga_pixels", bus_width=8, arrow=True, color=PALETTE['accel_stroke'])
    
    # Physical FPGA Board Peripherals (Right Edge Outputs)
    
    # VGA Connector
    ax.plot([94, 98], [12, 12], color='#2563EB', lw=2.0)
    ax.text(98.5, 12, "VGA_R, G, B, HS, VS (12-bit DAC)", fontsize=8, fontweight='bold', color='#2563EB', va='center')
    
    # RGB LED Actuators
    draw_module_box(ax, 88, 26, 8, 14, "ACTUATOR\nDRIVER", "RGB LED\n& Relays", fill='#FEE2E2', stroke='#DC2626', lw=1.2)
    ax.plot([96, 98], [33, 33], color='#DC2626', lw=2.5)
    ax.text(98.5, 33, "LED16_RGB (AEB Trip Actuator)", fontsize=8, fontweight='bold', color='#DC2626', va='center')
    
    # 7-Segment Display
    ax.plot([64, 98], [24, 24], color='#B45309', lw=1.8)
    ax.text(98.5, 24, "AN[7:0], CA..CG, DP (8-Digit Telemetry)", fontsize=8, fontweight='bold', color='#B45309', va='center')
    
    # USB-UART FTDI Port
    ax.plot([0, 46], [49, 49], color='#7C3AED', lw=1.8)
    ax.text(0.5, 50, "UART_TXD_IN (115200 Baud Video Stream)", fontsize=8, fontweight='bold', color='#7C3AED')
    ax.plot([64, 98], [27, 27], color='#7C3AED', lw=1.8)
    ax.text(98.5, 27, "UART_RXD_OUT (Telemetry Stream)", fontsize=8, fontweight='bold', color='#7C3AED', va='center')
    
    # Slide Switches & Discrete LEDs
    ax.plot([0, 46], [24, 24], color='#475569', lw=1.8)
    ax.text(0.5, 25, "SW[15:0] (Manual Filter/AEB Override)", fontsize=8, fontweight='bold', color='#475569')
    ax.plot([64, 98], [21, 21], color='#475569', lw=1.8)
    ax.text(98.5, 21, "LED[15:0] (System Heartbeat & Status)", fontsize=8, fontweight='bold', color='#475569', va='center')
    
    # Top SoC Architectural Invariant Banner
    banner = (
        "AutoVision-RISC-V System-on-Chip Master Architecture Summary:\n"
        "• Heterogeneous Microarchitecture: 3-Stage In-Order RV32IM CPU Core @ 50 MHz tightly coupled with 4 Hardware Accelerators via 32-bit MMIO Crossbar.\n"
        "• Dual Clock Domains: 50.0 MHz System Clock (CPU, BRAM, MMIO, Cipher, Classifier) and 25.0 MHz VESA Video Clock (Conv2D Line Buffer, VGA Compositor).\n"
        "• Mission-Critical Failsafe AEB: Pure hardware trip line asserts in < 40.0 ns, completely bypassing software and firmware polling bottlenecks."
    )
    ax.text(50, 4.5, banner, ha='center', va='center', fontsize=7.5, color='#334155',
            bbox=dict(boxstyle='round,pad=0.4', fc='#FFFFFF', ec='#94A3B8', lw=1.2))
            
    save_and_sync(fig, "top_soc_block_diagram.png")


# ==============================================================================
# 12. TOP-LEVEL SOC END-TO-END SYSTEM TIMING DIAGRAM
# ==============================================================================
def generate_top_soc_timing():
    fig, ax = plt.subplots(figsize=(17, 10), dpi=300)
    fig.patch.set_facecolor('#FFFFFF')
    ax.set_facecolor('#FFFFFF')
    
    ax.text(8.5, 14.4, "AutoVision-RISC-V: End-to-End System Timing Waveform (Perception -> AEB Trip -> CPU -> VGA)",
            fontsize=14, fontweight='bold', ha='center', color=PALETTE['text'])
    ax.plot([0.5, 16.5], [14.0, 14.0], color='#CBD5E1', lw=1.2)
    
    signals = [
        ("clk_50m (System Clock)", "clock"),
        ("clk_25m (VGA Clock)", "clock_slow"),
        ("uart_rx_byte[7:0]", "bus"),
        ("v2x_plain_pixel[7:0]", "bus"),
        ("fb_we_a (Port A Write)", "digital"),
        ("conv2d_pixel_out[7:0]", "bus"),
        ("curr_lower_roi_edges", "bus"),
        ("aeb_hardware_trip (AEB)", "digital"),
        ("rgb_led_red (Actuator)", "digital"),
        ("cpu_irq / mmio_status", "bus"),
        ("uart_tx_byte (Telemetry)", "bus"),
        ("vga_vsync (60Hz)", "digital"),
        ("vga_hud_overlay", "bus")
    ]
    
    n_signals = len(signals)
    ax.set_xlim(-0.5, 17)
    ax.set_ylim(-0.5, n_signals + 1)
    ax.axis('off')
    
    # Multi-domain timeline
    cycle_names = ["T0 (Ingest)", "T1 (Decrypt)", "T2 (VRAM Write)", "...", "T322 (Filter Start)", "T323 (Edges)", "...", "T500 (Hazard)", "T501 (AEB TRIP)", "T502 (RGB Red)", "T503 (CPU IRQ)", "T504 (UART TX)"]
    n_cycles = len(cycle_names)
    
    for i, cname in enumerate(cycle_names):
        x = 3.2 + i * 1.1
        ax.plot([x, x], [0, n_signals + 0.2], color='#F1F5F9', lw=1.0, ls='--', zorder=1)
        ax.text(x + 0.55, n_signals + 0.35, cname, ha='center', va='bottom', fontsize=7.2, fontweight='bold', color='#475569')
        
    for s_idx, (sig_name, sig_type) in enumerate(reversed(signals)):
        y_center = s_idx + 0.5
        sig_col = PALETTE['alert_red'] if ("aeb" in sig_name or "rgb_led_red" in sig_name) else PALETTE['bus']
        ax.text(2.9, y_center, sig_name, ha='right', va='center', fontsize=8, fontweight='bold', color=sig_col)
        
        if sig_type == "clock":
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                ax.plot([x, x, x+0.55, x+0.55, x+1.1], [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                        color=PALETTE['clock'], lw=1.4)
        elif sig_type == "clock_slow":
            for i in range(int(n_cycles/2) + 1):
                x = 3.2 + i * 2.2
                if x + 2.2 <= 3.2 + n_cycles * 1.1 + 0.1:
                    ax.plot([x, x, x+1.1, x+1.1, x+2.2], [y_center-0.3, y_center+0.3, y_center+0.3, y_center-0.3, y_center-0.3], 
                            color='#2563EB', lw=1.4)
        elif sig_type == "digital":
            vals = []
            if "fb_we_a" in sig_name:
                vals = [0, 0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0]
            elif "aeb_hardware_trip" in sig_name:
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1]  # Trips on T501!
            elif "rgb_led_red" in sig_name:
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1]  # Trips on T502!
            elif "vga_vsync" in sig_name:
                vals = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0]
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                lvl = y_center + 0.3 if vals[i] else y_center - 0.3
                is_alert = ("aeb" in sig_name or "rgb_led" in sig_name) and vals[i]
                col = PALETTE['alert_red'] if is_alert else (PALETTE['high'] if vals[i] else PALETTE['low'])
                lw = 2.0 if is_alert else 1.5
                ax.plot([x, x+1.1], [lvl, lvl], color=col, lw=lw)
                if i > 0 and vals[i] != vals[i-1]:
                    prev_lvl = y_center + 0.3 if vals[i-1] else y_center - 0.3
                    ax.plot([x, x], [prev_lvl, lvl], color=col, lw=lw)
        elif sig_type == "bus":
            b_vals = []
            if "uart_rx_byte" in sig_name:
                b_vals = ["0x7A", "0x7A", "-", "-", "-", "-", "-", "-", "-", "-", "-", "-"]
            elif "v2x_plain" in sig_name:
                b_vals = ["-", "0x9B", "0x9B", "-", "-", "-", "-", "-", "-", "-", "-", "-"]
            elif "conv2d_pixel" in sig_name:
                b_vals = ["-", "-", "-", "-", "0x00", "0xFF", "...", "0xFF", "0xFF", "0xFF", "0xFF", "0xFF"]
            elif "curr_lower_roi" in sig_name:
                b_vals = ["-", "-", "-", "-", "0", "1", "...", "49", "50 (TRIP)", "50", "50", "50"]
            elif "cpu_irq" in sig_name:
                b_vals = ["IDLE", "IDLE", "IDLE", "...", "IDLE", "IDLE", "...", "IDLE", "IDLE", "POLL", "AEB_TRIP", "HANDLE"]
            elif "uart_tx_byte" in sig_name:
                b_vals = ["-", "-", "-", "-", "-", "-", "-", "-", "-", "-", "-", "0x21 (!)"]
            elif "vga_hud" in sig_name:
                b_vals = ["NORMAL", "NORMAL", "NORMAL", "...", "NORMAL", "NORMAL", "...", "NORMAL", "ALERT_RED", "ALERT_RED", "ALERT_RED", "ALERT_RED"]
                
            for i in range(n_cycles):
                x = 3.2 + i * 1.1
                w = 1.1
                val = b_vals[i]
                is_alert = "TRIP" in val or "ALERT_RED" in val or "AEB_TRIP" in val or "!" in val
                pts = [[x, y_center], [x+0.1, y_center+0.28], [x+w-0.1, y_center+0.28], 
                       [x+w, y_center], [x+w-0.1, y_center-0.28], [x+0.1, y_center-0.28], [x, y_center]]
                poly = Polygon(pts, closed=True, 
                               fc='#FEE2E2' if is_alert else ('#E0E7FF' if val != "-" else '#F1F5F9'),
                               ec='#DC2626' if is_alert else ('#4338CA' if val != "-" else '#94A3B8'), 
                               lw=1.2 if is_alert else 1.0)
                ax.add_patch(poly)
                ax.text(x + w/2, y_center, val, ha='center', va='center', fontsize=6.3, 
                        fontweight='bold' if (is_alert or val != "-") else 'normal',
                        color='#991B1B' if is_alert else ('#1E1B4B' if val != "-" else '#64748B'))
                        
    # Hardware Annotation Callouts
    ax.annotate('Hardware AEB Emergency Trip:\nLatency = 20-40 ns (< 1 Video Scanline)\nAutonomous brake line asserted', 
                xy=(12.0, 5.5), xytext=(10.0, 7.5),
                arrowprops=dict(arrowstyle="->", color=PALETTE['alert_red'], lw=1.6),
                fontsize=7.5, fontweight='bold', color=PALETTE['alert_red'],
                bbox=dict(boxstyle='round,pad=0.25', fc='#FEE2E2', ec=PALETTE['alert_red'], lw=1.0))
                
    ax.annotate('Tri-Color RGB LED Actuator:\nIlluminates Bright Red on Next Edge', 
                xy=(13.1, 4.5), xytext=(11.5, 2.8),
                arrowprops=dict(arrowstyle="->", color='#DC2626', lw=1.2),
                fontsize=7.5, fontweight='bold', color='#DC2626',
                bbox=dict(boxstyle='round,pad=0.25', fc='#FEE2E2', ec='#DC2626', lw=0.8))
                
    ax.annotate('CPU Software Interactivity:\nMMIO register polled & UART telemetry dispatched', 
                xy=(14.2, 2.5), xytext=(12.5, 1.0),
                arrowprops=dict(arrowstyle="->", color='#3730A3', lw=1.2),
                fontsize=7.5, fontweight='bold', color='#3730A3',
                bbox=dict(boxstyle='round,pad=0.25', fc='#E0E7FF', ec='#3730A3', lw=0.8))
                
    save_and_sync(fig, "top_soc_timing_diagram.png")


# ==============================================================================
# MAIN EXECUTION ENTRY POINT
# ==============================================================================
def main():
    print("="*80)
    print("AutoVision-RISC-V: Starting Generation of All 12 Hardware Diagrams...")
    print("="*80)
    generate_conv2d_block()
    generate_conv2d_timing()
    generate_multiplier_block()
    generate_multiplier_timing()
    generate_classifier_block()
    generate_classifier_timing()
    generate_v2x_cipher_block()
    generate_v2x_cipher_timing()
    generate_divider_block()
    generate_divider_timing()
    generate_top_soc_block()
    generate_top_soc_timing()
    print("="*80)
    print("[ALL COMPLETE] All 12 Hardware Diagrams Generated and Synced Successfully!")
    print("="*80)

if __name__ == "__main__":
    main()
