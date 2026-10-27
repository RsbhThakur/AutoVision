#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: FPGA Hardware Interface Guide Generator (DOCX & PDF)
==============================================================================
Generates a beautifully paced 4-page reference manual:
  Page 1: Title, System Overview, Section 1 (7-Segment HUD & Hex Callout)
  Page 2: Section 2 (RGB LEDs) & Section 3 (16 User LEDs)
  Page 3: Section 4 (16 Slide Switches) & Section 5 (Pushbuttons & Ports)
  Page 4: Section 6 (Live Demo Presentation Cheat Sheet & TA Q&A Matrix)
==============================================================================
"""

import os
import sys
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn

OUT_DOCX_LOCAL = r"C:\Users\risha\OneDrive\Desktop\AutoVision\docs\FPGA_Hardware_Interface_Guide_Group21.docx"
OUT_DOCX_ARTIFACT = r"C:\Users\risha\.gemini\antigravity\brain\685340e0-fa4d-40ef-a8cb-ccfb71d7e1bc\FPGA_Hardware_Interface_Guide_Group21.docx"

def set_cell_margins(cell, top=50, bottom=50, left=80, right=80):
    """Set inner cell padding in twips/dxa."""
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement('w:tcMar')
    for m, val in [('top', top), ('bottom', bottom), ('left', left), ('right', right)]:
        node = OxmlElement(f'w:{m}')
        node.set(qn('w:w'), str(val))
        node.set(qn('w:type'), 'dxa')
        tcMar.append(node)
    tcPr.append(tcMar)

def set_cell_bg(cell, color_hex):
    """Set cell background shading."""
    tcPr = cell._tc.get_or_add_tcPr()
    shd = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{color_hex}"/>')
    tcPr.append(shd)

def set_clean_table_borders(table, border_color="000000", inside_color="D0D5DD"):
    """Set crisp table borders."""
    tblPr = table._tbl.tblPr
    borders = parse_xml(
        f'<w:tblBorders {nsdecls("w")}>\n'
        f'  <w:top w:val="single" w:sz="6" w:space="0" w:color="{border_color}"/>\n'
        f'  <w:bottom w:val="single" w:sz="6" w:space="0" w:color="{border_color}"/>\n'
        f'  <w:left w:val="none"/>\n'
        f'  <w:right w:val="none"/>\n'
        f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{inside_color}"/>\n'
        f'  <w:insideV w:val="single" w:sz="4" w:space="0" w:color="{inside_color}"/>\n'
        f'</w:tblBorders>'
    )
    tblPr.append(borders)

def make_callout_box(doc, title, text, bg_color="F8FAFC", border_color="003366"):
    """Create a formatted callout alert box."""
    tbl = doc.add_table(rows=1, cols=1)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    tbl.columns[0].width = Inches(6.8)
    cell = tbl.cell(0, 0)
    set_cell_bg(cell, bg_color)
    set_cell_margins(cell, top=65, bottom=65, left=100, right=100)
    
    # Left border only
    tcPr = cell._tc.get_or_add_tcPr()
    borders = parse_xml(
        f'<w:tcBorders {nsdecls("w")}>\n'
        f'  <w:top w:val="none"/>\n'
        f'  <w:left w:val="single" w:sz="24" w:space="0" w:color="{border_color}"/>\n'
        f'  <w:bottom w:val="none"/>\n'
        f'  <w:right w:val="none"/>\n'
        f'</w:tcBorders>'
    )
    tcPr.append(borders)
    
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(2)
    p.paragraph_format.line_spacing = 1.15
    run_t = p.add_run(title + "\n")
    run_t.font.name = "Calibri"
    run_t.font.size = Pt(10.5)
    run_t.font.bold = True
    run_t.font.color.rgb = RGBColor(0x00, 0x33, 0x66)
    
    run_b = p.add_run(text)
    run_b.font.name = "Calibri"
    run_b.font.size = Pt(9.5)
    run_b.font.color.rgb = RGBColor(0x34, 0x40, 0x54)

def build_guide():
    doc = docx.Document()
    
    # Standard 0.80-inch top/bottom, 0.85-inch left/right margins
    sections = doc.sections
    for s in sections:
        s.top_margin = Inches(0.80)
        s.bottom_margin = Inches(0.80)
        s.left_margin = Inches(0.85)
        s.right_margin = Inches(0.85)
        s.different_first_page_header_footer = False
        
        # Header / Footer
        header = s.header
        hp = header.paragraphs[0]
        hp.text = "AutoVision-RISC-V  |  FPGA Hardware Interface & Board Telemetry Guide"
        hp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
        if hp.runs:
            hp.runs[0].font.name = "Calibri"
            hp.runs[0].font.size = Pt(8.5)
            hp.runs[0].font.color.rgb = RGBColor(0x88, 0x88, 0x88)
            
        footer = s.footer
        fp = footer.paragraphs[0]
        fp.text = "Digilent Nexys A7-100T (Artix-7 XC7A100T)  |  Group 21  |  Mini Demo Guide"
        fp.alignment = WD_ALIGN_PARAGRAPH.LEFT
        if fp.runs:
            fp.runs[0].font.name = "Calibri"
            fp.runs[0].font.size = Pt(8.5)
            fp.runs[0].font.color.rgb = RGBColor(0x88, 0x88, 0x88)

    # =========================================================================
    # PAGE 1: Title, Overview, Section 1 (7-Segment HUD)
    # =========================================================================
    p_title = doc.add_paragraph()
    p_title.alignment = WD_ALIGN_PARAGRAPH.LEFT
    p_title.paragraph_format.space_before = Pt(0)
    p_title.paragraph_format.space_after = Pt(2)
    run_t = p_title.add_run("AutoVision-RISC-V: FPGA Board Hardware Guide")
    run_t.font.name = "Calibri"
    run_t.font.size = Pt(20)
    run_t.font.bold = True
    run_t.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    p_sub = doc.add_paragraph()
    p_sub.alignment = WD_ALIGN_PARAGRAPH.LEFT
    p_sub.paragraph_format.space_before = Pt(0)
    p_sub.paragraph_format.space_after = Pt(4)
    run_s = p_sub.add_run("Simple-Language Guide to Nexys A7 LEDs, Switches, and 7-Segment HUD")
    run_s.font.name = "Calibri"
    run_s.font.size = Pt(12)
    run_s.font.color.rgb = RGBColor(0x47, 0x54, 0x67)

    # Metadata banner
    p_meta = doc.add_paragraph()
    p_meta.paragraph_format.space_before = Pt(0)
    p_meta.paragraph_format.space_after = Pt(8)
    run_m = p_meta.add_run("Target Hardware: Digilent Nexys A7-100T (AMD Artix-7 XC7A100T)  |  Group: 21  |  Date: 27 October 2026")
    run_m.font.name = "Calibri"
    run_m.font.size = Pt(9.5)
    run_m.font.bold = True
    run_m.font.color.rgb = RGBColor(0x05, 0x96, 0x69)

    # Intro overview
    p_intro = doc.add_paragraph()
    p_intro.paragraph_format.space_before = Pt(0)
    p_intro.paragraph_format.space_after = Pt(8)
    p_intro.paragraph_format.line_spacing = 1.15
    run_in = p_intro.add_run(
        "This guide provides a crystal-clear, beginner-friendly explanation of everything visible on the physical "
        "Digilent Nexys A7 FPGA board while running the AutoVision-RISC-V ADAS perception system. "
        "It details what each component displays, why specific letters/numbers appear, and how to operate the "
        "interactive switches during a live demonstration."
    )
    run_in.font.name = "Calibri"
    run_in.font.size = Pt(10.0)

    # Section 1
    h1 = doc.add_paragraph()
    h1.paragraph_format.space_before = Pt(8)
    h1.paragraph_format.space_after = Pt(4)
    h1.paragraph_format.keep_with_next = True
    r = h1.add_run("1. The 8-Digit 7-Segment Display (Digital Speedometer HUD)")
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    p_7seg = doc.add_paragraph()
    p_7seg.paragraph_format.space_before = Pt(0)
    p_7seg.paragraph_format.space_after = Pt(6)
    p_7seg.paragraph_format.line_spacing = 1.15
    p_7seg.add_run(
        "The board features an 8-digit digital display. In AutoVision, this display acts like a digital car dashboard (HUD), "
        "split neatly into two 4-digit clusters:\n"
        "  • Left 4 Digits (Digits 7 to 4): The Current Road Speed Limit (in km/h)\n"
        "  • Right 4 Digits (Digits 3 to 0): The Actual Regulated Vehicle Speed (in km/h)\n"
        "A central decimal point serves as a visual separator between the speed limit and the vehicle speed."
    )
    p_7seg.runs[0].font.name = "Calibri"
    p_7seg.runs[0].font.size = Pt(9.8)

    # Table of 7-Segment States
    t_7seg = doc.add_table(rows=5, cols=4)
    t_7seg.alignment = WD_TABLE_ALIGNMENT.CENTER
    t_7seg.autofit = False
    set_clean_table_borders(t_7seg)
    col_w = [Inches(1.8), Inches(1.3), Inches(1.2), Inches(2.5)]
    
    headers = ["Driving Scenario", "Display Readout", "Speed / Limit", "What It Means in Simple Terms"]
    for j, h in enumerate(headers):
        cell = t_7seg.cell(0, j)
        cell.width = col_w[j]
        set_cell_bg(cell, "F2F4F7")
        set_cell_margins(cell, top=45, bottom=45, left=65, right=65)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = p.add_run(h)
        run.font.name = "Calibri"
        run.font.size = Pt(9.2)
        run.font.bold = True
        run.font.color.rgb = RGBColor(0x10, 0x18, 0x28)

    rows_data = [
        ("Normal Cruise (Default)", "0060 0060\n(or 003C 003C)", "60 / 60 km/h", "Road is clear. Car cruises comfortably at 60 km/h matching the 60 km/h limit."),
        ("Emergency Stop (STOP Sign)", "0060 0000\n(or 003C 0000)", "0 / 60 km/h", "Autonomous Emergency Brake (AEB) tripped! Speed instantly drops to 0 km/h to prevent collision."),
        ("Caution Zone (YIELD Sign)", "0030 0030\n(or 001E 001E)", "30 / 30 km/h", "YIELD sign detected. System lowers limit to 30 km/h and smoothly slows the vehicle down."),
        ("Speed Regulation (SPEED 50)", "0050 0050\n(or 0032 0032)", "50 / 50 km/h", "Speed Limit 50 sign detected. Vehicle speed automatically regulates to exactly 50 km/h.")
    ]

    for i, rdata in enumerate(rows_data):
        row = t_7seg.rows[i+1]
        for j, val in enumerate(rdata):
            cell = row.cells[j]
            cell.width = col_w[j]
            set_cell_margins(cell, top=40, bottom=40, left=65, right=65)
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if j in (1, 2) else WD_ALIGN_PARAGRAPH.LEFT
            run = p.add_run(val)
            run.font.name = "Calibri"
            run.font.size = Pt(8.8)
            if j == 0:
                run.font.bold = True
            elif j == 1:
                run.font.bold = True
                run.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    # Explanation of Hexadecimal & Factory Demo
    make_callout_box(
        doc,
        "Why Did My Board Show 'F3AA', 'E1AA', or 'AAAA'?",
        "1. SRAM FPGA Bitstream is Volatile: When the board is powered off, the FPGA loses its configuration.\n"
        "2. Default Factory Demo: When turned on without programming, the board automatically loads Digilent's "
        "built-in factory test program from read-only flash ROM. That program tests onboard sensors (accelerometer, "
        "mic, temperature) and displays cycling test characters like 'AAAA', 'E1AA', or sensor values.\n"
        "3. The Solution: Simply run 'scripts\\run_program_fpga.bat'. This programs our AutoVision bitstream into SRAM, "
        "and the display immediately switches to our vehicle speed HUD!\n"
        "4. Note on '3C': In digital electronics, numbers are often decoded in hexadecimal. 60 km/h in hex is 0x3C, "
        "30 km/h is 0x1E, and 50 km/h is 0x32. Both represent the exact same vehicle telemetry."
    )

    # =========================================================================
    # PAGE 2: Section 2 (RGB LEDs) & Section 3 (16 Discrete User LEDs)
    # =========================================================================
    doc.add_page_break()

    h2 = doc.add_paragraph()
    h2.paragraph_format.space_before = Pt(0)
    h2.paragraph_format.space_after = Pt(4)
    h2.paragraph_format.keep_with_next = True
    r = h2.add_run("2. The Multi-Color RGB LEDs (Brake Actuator & Heartbeat)")
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    p_rgb = doc.add_paragraph()
    p_rgb.paragraph_format.space_before = Pt(0)
    p_rgb.paragraph_format.space_after = Pt(6)
    p_rgb.paragraph_format.line_spacing = 1.15
    p_rgb.add_run(
        "Directly above the slide switches on the lower-left are two bright multi-color RGB LEDs: "
        "LD16 (Brake Actuator) and LD17 (System Diagnostic Monitor). They provide instant visual feedback of the vehicle safety state."
    )
    p_rgb.runs[0].font.name = "Calibri"
    p_rgb.runs[0].font.size = Pt(9.8)

    t_rgb = doc.add_table(rows=7, cols=4)
    t_rgb.alignment = WD_TABLE_ALIGNMENT.CENTER
    t_rgb.autofit = False
    set_clean_table_borders(t_rgb)
    col_w_rgb = [Inches(1.3), Inches(1.4), Inches(1.4), Inches(2.7)]

    rgb_headers = ["LED Name", "Color / State", "Hardware Meaning", "Simple Explanation"]
    for j, h in enumerate(rgb_headers):
        cell = t_rgb.cell(0, j)
        cell.width = col_w_rgb[j]
        set_cell_bg(cell, "F2F4F7")
        set_cell_margins(cell, top=45, bottom=45, left=65, right=65)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = p.add_run(h)
        run.font.name = "Calibri"
        run.font.size = Pt(9.2)
        run.font.bold = True
        run.font.color.rgb = RGBColor(0x10, 0x18, 0x28)

    rgb_rows = [
        ("LD16\n(Brake Actuator)", "Bright GREEN", "Nominal Cruise", "The road is safe and clear. The vehicle cruises at normal speed."),
        ("LD16\n(Brake Actuator)", "AMBER / YELLOW", "Caution / Yield", "A YIELD sign or road obstacle was detected. The car is slowing down."),
        ("LD16\n(Brake Actuator)", "Bright RED", "EMERGENCY BRAKE!", "CRITICAL! The emergency brake was tripped in 40 ns. The car stops instantly."),
        ("LD17\n(Diagnostic)", "Pulsing GREEN\n(~1.5 Hz blink)", "CPU Alive Heartbeat", "Blinks like a heartbeat. Proves the 50 MHz CPU clock is running and healthy."),
        ("LD17\n(Diagnostic)", "Flickering BLUE", "UART Activity", "Flickers when the Host PC sends road video or scenario commands over USB."),
        ("LD17\n(Diagnostic)", "Solid RED", "Clock Error", "Indicates the internal PLL lost lock. (Should always stay OFF).")
    ]

    for i, rdata in enumerate(rgb_rows):
        row = t_rgb.rows[i+1]
        for j, val in enumerate(rdata):
            cell = row.cells[j]
            cell.width = col_w_rgb[j]
            set_cell_margins(cell, top=40, bottom=40, left=65, right=65)
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if j in (0, 1) else WD_ALIGN_PARAGRAPH.LEFT
            run = p.add_run(val)
            run.font.name = "Calibri"
            run.font.size = Pt(8.8)
            if j == 0:
                run.font.bold = True
            elif j == 1:
                run.font.bold = True
                if "GREEN" in val:
                    run.font.color.rgb = RGBColor(0x05, 0x96, 0x69)
                elif "RED" in val:
                    run.font.color.rgb = RGBColor(0xD9, 0x2D, 0x20)
                elif "AMBER" in val or "YELLOW" in val:
                    run.font.color.rgb = RGBColor(0xB5, 0x47, 0x08)
                elif "BLUE" in val:
                    run.font.color.rgb = RGBColor(0x17, 0x5C, 0xD3)

    # Section 3
    h3 = doc.add_paragraph()
    h3.paragraph_format.space_before = Pt(12)
    h3.paragraph_format.space_after = Pt(4)
    h3.paragraph_format.keep_with_next = True
    r = h3.add_run("3. The 16 Discrete User LEDs (LED[15:0])")
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    p_leds = doc.add_paragraph()
    p_leds.paragraph_format.space_before = Pt(0)
    p_leds.paragraph_format.space_after = Pt(6)
    p_leds.paragraph_format.line_spacing = 1.15
    p_leds.add_run(
        "A row of 16 green LEDs is mounted directly above the 16 slide switches. "
        "They act like real-time digital status flags showing the internal state of the processor and perception engine:"
    )
    p_leds.runs[0].font.name = "Calibri"
    p_leds.runs[0].font.size = Pt(9.8)

    t_leds = doc.add_table(rows=6, cols=3)
    t_leds.alignment = WD_TABLE_ALIGNMENT.CENTER
    t_leds.autofit = False
    set_clean_table_borders(t_leds)
    col_w_led = [Inches(1.5), Inches(1.8), Inches(3.5)]

    led_headers = ["LED Range", "Signal in Code", "What It Shows on the Board"]
    for j, h in enumerate(led_headers):
        cell = t_leds.cell(0, j)
        cell.width = col_w_led[j]
        set_cell_bg(cell, "F2F4F7")
        set_cell_margins(cell, top=45, bottom=45, left=65, right=65)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = p.add_run(h)
        run.font.name = "Calibri"
        run.font.size = Pt(9.2)
        run.font.bold = True
        run.font.color.rgb = RGBColor(0x10, 0x18, 0x28)

    led_rows = [
        ("LED 0\n(Far Right)", "effective_aeb_active", "Emergency Brake Flag: Turns ON (bright green) when the emergency brake is engaged. Stays OFF during normal cruise."),
        ("LED 3, 2, 1\n(Bits 3..1)", "detected_sign_id[2:0]", "Obstacle Type Code:\n• All OFF: Clear road (No obstacle)\n• LED 1 ON: STOP Sign detected\n• LED 2 ON: YIELD Sign detected\n• LED 1 & 2 ON: SPEED 50 Sign detected"),
        ("LED 4", "manual_brake_override", "Manual Brake Switch Indicator: Lights up immediately if you flip physical switch SW[10] UP."),
        ("LED 7, 6, 5", "detected_sign_id[2:0]", "Secondary Sign Channel: Confirms the hardware classifier output matches the CPU register."),
        ("LED 15 down to 8\n(Left Half)", "mmio_led_data[15:8]", "Firmware Activity Byte: Flashes dynamically as the RISC-V firmware processes frames and sends telemetry.")
    ]

    for i, rdata in enumerate(led_rows):
        row = t_leds.rows[i+1]
        for j, val in enumerate(rdata):
            cell = row.cells[j]
            cell.width = col_w_led[j]
            set_cell_margins(cell, top=40, bottom=40, left=65, right=65)
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if j == 0 else WD_ALIGN_PARAGRAPH.LEFT
            run = p.add_run(val)
            run.font.name = "Calibri"
            run.font.size = Pt(8.8)
            if j == 0:
                run.font.bold = True

    # =========================================================================
    # PAGE 3: Section 4 (16 Slide Switches) & Section 5 (Pushbuttons & Ports)
    # =========================================================================
    doc.add_page_break()

    h4 = doc.add_paragraph()
    h4.paragraph_format.space_before = Pt(0)
    h4.paragraph_format.space_after = Pt(4)
    h4.paragraph_format.keep_with_next = True
    r = h4.add_run("4. The 16 Physical Slide Switches (SW[15:0])")
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    p_sw = doc.add_paragraph()
    p_sw.paragraph_format.space_before = Pt(0)
    p_sw.paragraph_format.space_after = Pt(6)
    p_sw.paragraph_format.line_spacing = 1.15
    p_sw.add_run(
        "Along the bottom edge of the board are 16 slide switches. By default, all switches should be kept DOWN (0). "
        "Here is what each switch does when flipped UP (1):"
    )
    p_sw.runs[0].font.name = "Calibri"
    p_sw.runs[0].font.size = Pt(9.8)

    t_sw = doc.add_table(rows=6, cols=4)
    t_sw.alignment = WD_TABLE_ALIGNMENT.CENTER
    t_sw.autofit = False
    set_clean_table_borders(t_sw)
    col_w_sw = [Inches(1.2), Inches(1.1), Inches(1.7), Inches(2.8)]

    sw_headers = ["Switch", "Default", "Function Name", "What Happens When You Flip It UP"]
    for j, h in enumerate(sw_headers):
        cell = t_sw.cell(0, j)
        cell.width = col_w_sw[j]
        set_cell_bg(cell, "F2F4F7")
        set_cell_margins(cell, top=45, bottom=45, left=65, right=65)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = p.add_run(h)
        run.font.name = "Calibri"
        run.font.size = Pt(9.2)
        run.font.bold = True
        run.font.color.rgb = RGBColor(0x10, 0x18, 0x28)

    sw_rows = [
        ("SW 10\n(Key Demo Switch!)", "DOWN (0)", "Manual Emergency Brake Trip", "Emergency Handbrake! Instantly trips the AEB brake in hardware. RGB LED turns RED, LED 0 & 4 turn ON, speed drops to 0 km/h."),
        ("SW 15\n(Override Enable)", "DOWN (0)", "Hardware Override Enable", "DOWN = Normal software mode. UP = Turns ON manual hardware control for the video filters using SW 1..0 and SW 9..2."),
        ("SW 1 and SW 0\n(Far Right)", "DOWN (00)", "Spatial Filter Selector\n(Active when SW 15 is UP)", "Switches the Conv2D video filter:\n• 00: Sobel 3x3 Edge Detection (Default)\n• 01: Gaussian Blur (Noise reduction)\n• 10: Inverted Colors (Black <-> White)\n• 11: Raw Camera Feed (Pass-through)"),
        ("SW 9 down to 2\n(Middle 8 SW)", "00111100\n(Decimal 60)", "Edge Sensitivity Knob\n(Active when SW 15 is UP)", "Sets the 8-bit edge threshold (0 to 255). Flipping more switches UP makes the filter ignore faint lines; flipping DOWN makes it sensitive."),
        ("SW 14, 13, 12, 11", "DOWN (0)", "Unmapped Spares", "Reserved for future hardware extensions. Keep DOWN.")
    ]

    for i, rdata in enumerate(sw_rows):
        row = t_sw.rows[i+1]
        for j, val in enumerate(rdata):
            cell = row.cells[j]
            cell.width = col_w_sw[j]
            set_cell_margins(cell, top=40, bottom=40, left=65, right=65)
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if j in (0, 1) else WD_ALIGN_PARAGRAPH.LEFT
            run = p.add_run(val)
            run.font.name = "Calibri"
            run.font.size = Pt(8.8)
            if j == 0:
                run.font.bold = True
                if "SW 10" in val:
                    run.font.color.rgb = RGBColor(0xD9, 0x2D, 0x20)

    # Section 5
    h5 = doc.add_paragraph()
    h5.paragraph_format.space_before = Pt(12)
    h5.paragraph_format.space_after = Pt(4)
    h5.paragraph_format.keep_with_next = True
    r = h5.add_run("5. Pushbuttons, Status LEDs & Cable Ports")
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    t_ports = doc.add_table(rows=6, cols=3)
    t_ports.alignment = WD_TABLE_ALIGNMENT.CENTER
    t_ports.autofit = False
    set_clean_table_borders(t_ports)
    col_w_p = [Inches(1.8), Inches(1.5), Inches(3.5)]

    p_headers = ["Item Name", "Location on Board", "Function & Operational Role"]
    for j, h in enumerate(p_headers):
        cell = t_ports.cell(0, j)
        cell.width = col_w_p[j]
        set_cell_bg(cell, "F2F4F7")
        set_cell_margins(cell, top=45, bottom=45, left=65, right=65)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = p.add_run(h)
        run.font.name = "Calibri"
        run.font.size = Pt(9.2)
        run.font.bold = True
        run.font.color.rgb = RGBColor(0x10, 0x18, 0x28)

    port_rows = [
        ("Red Button (CPU RESETN)", "Lower-Left above switches", "Master CPU Reset (Active-Low): Instantly resets the RV32IM processor, flushes pipelines, and restarts ADAS firmware."),
        ("DONE LED (Yellow/Green)", "Top-Center next to JTAG", "FPGA Programmed Status: Turns solid ON when the bitstream finishes loading into SRAM."),
        ("POWER LED (Red)", "Top-Left next to switch", "5V Power Good: Confirms the board is receiving clean 5V DC power over USB."),
        ("Micro-USB Port J6", "Top-Left (PROG / UART)", "Dual-channel FTDI interface: Channel A handles JTAG bitstream download; Channel B handles COM12 serial UART."),
        ("VGA Port J7", "Right Edge (12-bit DAC)", "Video Out: Plug a monitor in here to watch the hardware split-screen 640x480@60Hz video feed directly.")
    ]

    for i, rdata in enumerate(port_rows):
        row = t_ports.rows[i+1]
        for j, val in enumerate(rdata):
            cell = row.cells[j]
            cell.width = col_w_p[j]
            set_cell_margins(cell, top=40, bottom=40, left=65, right=65)
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.CENTER if j in (0, 1) else WD_ALIGN_PARAGRAPH.LEFT
            run = p.add_run(val)
            run.font.name = "Calibri"
            run.font.size = Pt(8.8)
            if j == 0:
                run.font.bold = True

    # =========================================================================
    # PAGE 4: Section 6 (Quick Demo Presentation Cheat Sheet & TA Q&A Matrix)
    # =========================================================================
    doc.add_page_break()

    h6 = doc.add_paragraph()
    h6.paragraph_format.space_before = Pt(0)
    h6.paragraph_format.space_after = Pt(4)
    h6.paragraph_format.keep_with_next = True
    r = h6.add_run("6. Quick Demo Presentation Cheat Sheet (How to Present to the TA)")
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    make_callout_box(
        doc,
        "4-Step Live Demonstration Routine",
        "Step 1: Program Board -> In PowerShell, run: .\\scripts\\run_program_fpga.bat\n"
        "        (Watch the DONE LED turn ON and the 7-segment display light up with 0060 0060!)\n\n"
        "Step 2: Launch Dashboard -> In PowerShell, run: .\\scripts\\run_host_demo.bat\n"
        "        (The OpenCV Cockpit opens showing live video, Sobel edge view, and dashboard HUD!)\n\n"
        "Step 3: Test Interactive Key Controls:\n"
        "        • Press '1' -> Emergency Brake! Screen flashes RED banner; board RGB turns RED; speed drops to 0 km/h!\n"
        "        • Press '2' -> YIELD sign! Screen shows YIELD badge; board RGB turns AMBER; speed slows to 30 km/h!\n"
        "        • Press '3' -> Speed 50 sign! Screen shows LIMIT 50; speed regulates to 50 km/h!\n"
        "        • Press '0' -> Clear road! Screen shows CRUISE OK; board RGB turns GREEN; speed returns to 60 km/h!\n"
        "        • Press 'a' -> Resumes automated continuous driving video loop!\n\n"
        "Step 4: Show the Physical Switch -> Flip SW[10] UP on the board. The emergency brake trips instantly in hardware!",
        bg_color="F0FDF4",
        border_color="059669"
    )

    p_qa = doc.add_paragraph()
    p_qa.paragraph_format.space_before = Pt(10)
    p_qa.paragraph_format.space_after = Pt(4)
    p_qa.paragraph_format.keep_with_next = True
    r_qa = p_qa.add_run("Key Technical Answers for Likely TA Questions:")
    r_qa.font.name = "Calibri"
    r_qa.font.size = Pt(10.5)
    r_qa.font.bold = True
    r_qa.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

    t_qa = doc.add_table(rows=5, cols=2)
    t_qa.alignment = WD_TABLE_ALIGNMENT.CENTER
    t_qa.autofit = False
    set_clean_table_borders(t_qa)
    col_w_qa = [Inches(2.2), Inches(4.6)]

    qa_headers = ["Question Asked by TA", "Precise Technical Answer to Give"]
    for j, h in enumerate(qa_headers):
        cell = t_qa.cell(0, j)
        cell.width = col_w_qa[j]
        set_cell_bg(cell, "F2F4F7")
        set_cell_margins(cell, top=45, bottom=45, left=65, right=65)
        p = cell.paragraphs[0]
        p.alignment = WD_ALIGN_PARAGRAPH.CENTER
        run = p.add_run(h)
        run.font.name = "Calibri"
        run.font.size = Pt(9.2)
        run.font.bold = True
        run.font.color.rgb = RGBColor(0x10, 0x18, 0x28)

    qa_rows = [
        ("How do you handle division stalls?", "The non-restoring divider takes 34 cycles. It asserts 'div_busy' which causes the hazard unit to freeze the PC and IF/ID registers while inserting a bubble in EX/WB until done."),
        ("Why use circular line buffers?", "Reading a 3x3 window from frame BRAM requires 9 sequential reads per pixel (<7 FPS). Dual 160-byte line buffers sustain 1 output pixel/cycle (60 FPS) with only 320 bytes of BRAM."),
        ("How is the AEB deadline met?", "The AEB brake is tripped in pure hardware in edge_classifier.v within 2 clock cycles (40 ns) when lower-ROI edge density exceeds threshold, bypassing CPU software polling entirely."),
        ("What is your FPGA footprint?", "Artix-7 XC7A100T utilization: 6,075 LUTs (9.58%), 4,404 FFs (3.47%), 8 RAMB36 tiles (5.93%), and 4 DSP48E1 slices (1.67%). Clock is 50.00 MHz with +0.178 ns WNS timing slack.")
    ]

    for i, rdata in enumerate(qa_rows):
        row = t_qa.rows[i+1]
        for j, val in enumerate(rdata):
            cell = row.cells[j]
            cell.width = col_w_qa[j]
            set_cell_margins(cell, top=40, bottom=40, left=65, right=65)
            p = cell.paragraphs[0]
            p.alignment = WD_ALIGN_PARAGRAPH.LEFT
            run = p.add_run(val)
            run.font.name = "Calibri"
            run.font.size = Pt(8.8)
            if j == 0:
                run.font.bold = True

    # Ensure parent dirs exist
    os.makedirs(os.path.dirname(OUT_DOCX_LOCAL), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_DOCX_ARTIFACT), exist_ok=True)
    
    doc.save(OUT_DOCX_LOCAL)
    print(f"[SUCCESS] Saved local document: {OUT_DOCX_LOCAL}")
    doc.save(OUT_DOCX_ARTIFACT)
    print(f"[SUCCESS] Saved artifact document: {OUT_DOCX_ARTIFACT}")

if __name__ == '__main__':
    build_guide()
