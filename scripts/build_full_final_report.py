#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Comprehensive Course Final Report Generator
Document: Final_Report_Group21.docx & Final_Report_Group21.pdf
Academic Standard: IIT Guwahati CS322 / EE330 Advanced Computer Architecture
Target FPGA: AMD Xilinx Artix-7 XC7A100T-1CSG324C (Digilent Nexys A7-100T)
Group Number: Group 21
Lead Author: Rishabh Thakur (Roll No: 250101084)
==============================================================================
"""

import os
import sys
import shutil
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn

from report_section1 import build_section_1
from report_section2 import build_section_2

OUT_DOCX_LOCAL = r"C:\Users\risha\OneDrive\Desktop\AutoVision\docs\Final_Report_Group21.docx"
OUT_DOCX_ARTIFACT = r"C:\Users\risha\.gemini\antigravity\brain\685340e0-fa4d-40ef-a8cb-ccfb71d7e1bc\Final_Report_Group21.docx"
ASSETS_DIR = r"C:\Users\risha\OneDrive\Desktop\AutoVision\docs\assets"

def set_cell_margins(cell, top=45, bottom=45, left=65, right=65):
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
        f'  <w:left w:val="single" w:sz="6" w:space="0" w:color="{border_color}"/>\n'
        f'  <w:right w:val="single" w:sz="6" w:space="0" w:color="{border_color}"/>\n'
        f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="{inside_color}"/>\n'
        f'  <w:insideV w:val="single" w:sz="4" w:space="0" w:color="{inside_color}"/>\n'
        f'</w:tblBorders>'
    )
    tblPr.append(borders)

def style_row_cant_split(row):
    """Apply cantSplit to table row."""
    trPr = row._tr.get_or_add_trPr()
    trPr.append(parse_xml(f'<w:cantSplit {nsdecls("w")}/>'))

def style_header_row(row):
    """Apply tblHeader and cantSplit to header row."""
    trPr = row._tr.get_or_add_trPr()
    trPr.append(parse_xml(f'<w:tblHeader {nsdecls("w")}/>'))
    trPr.append(parse_xml(f'<w:cantSplit {nsdecls("w")}/>'))

def make_callout_box(doc, title, text, bg_color="F8FAFC", border_color="003366"):
    """Create a formatted callout alert box."""
    tbl = doc.add_table(rows=1, cols=1)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    tbl.columns[0].width = Inches(6.8)
    cell = tbl.cell(0, 0)
    set_cell_bg(cell, bg_color)
    set_cell_margins(cell, top=55, bottom=55, left=85, right=85)
    style_row_cant_split(tbl.rows[0])
    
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

def add_code_block(doc, code_text):
    """Adds a shaded code snippet block."""
    tbl = doc.add_table(rows=1, cols=1)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    tbl.columns[0].width = Inches(6.8)
    cell = tbl.cell(0, 0)
    set_cell_bg(cell, "F8FAFC")
    set_cell_margins(cell, top=25, bottom=25, left=60, right=60)
    
    tcPr = cell._tc.get_or_add_tcPr()
    borders = parse_xml(
        f'<w:tcBorders {nsdecls("w")}>\n'
        f'  <w:top w:val="single" w:sz="4" w:space="0" w:color="E2E8F0"/>\n'
        f'  <w:left w:val="single" w:sz="12" w:space="0" w:color="003366"/>\n'
        f'  <w:bottom w:val="single" w:sz="4" w:space="0" w:color="E2E8F0"/>\n'
        f'  <w:right w:val="single" w:sz="4" w:space="0" w:color="E2E8F0"/>\n'
        f'</w:tcBorders>'
    )
    tcPr.append(borders)
    
    p = cell.paragraphs[0]
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(0)
    p.paragraph_format.line_spacing = 1.0
    run = p.add_run(code_text.strip())
    run.font.name = "Consolas"
    run.font.size = Pt(7.5)
    run.font.color.rgb = RGBColor(0x1E, 0x29, 0x3B)

def add_heading_1(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(16)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.keep_with_next = True
    r = p.add_run(text)
    r.font.name = "Calibri"
    r.font.size = Pt(15)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)
    return p

def add_heading_2(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(12)
    p.paragraph_format.space_after = Pt(4)
    p.paragraph_format.keep_with_next = True
    r = p.add_run(text)
    r.font.name = "Calibri"
    r.font.size = Pt(13)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x00, 0x33, 0x66)
    return p

def add_heading_3(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(9)
    p.paragraph_format.space_after = Pt(3)
    p.paragraph_format.keep_with_next = True
    r = p.add_run(text)
    r.font.name = "Calibri"
    r.font.size = Pt(11)
    r.font.bold = True
    r.font.color.rgb = RGBColor(0x10, 0x18, 0x28)
    return p

def add_body_p(doc, text, bold_prefix="", space_after=5):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(space_after)
    p.paragraph_format.line_spacing = 1.15
    if bold_prefix:
        r_pre = p.add_run(bold_prefix)
        r_pre.font.name = "Calibri"
        r_pre.font.size = Pt(10)
        r_pre.font.bold = True
        r_pre.font.color.rgb = RGBColor(0x10, 0x18, 0x28)
    r_body = p.add_run(text)
    r_body.font.name = "Calibri"
    r_body.font.size = Pt(10)
    r_body.font.color.rgb = RGBColor(0x34, 0x40, 0x54)
    return p

def add_image_box(doc, image_path, caption_text, width_inches=6.0):
    """Safely embed image with centered caption."""
    if os.path.exists(image_path):
        p_img = doc.add_paragraph()
        p_img.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p_img.paragraph_format.space_before = Pt(2)
        p_img.paragraph_format.space_after = Pt(1)
        p_img.paragraph_format.keep_with_next = True
        p_img.add_run().add_picture(image_path, width=Inches(width_inches))
        
        p_cap = doc.add_paragraph()
        p_cap.alignment = WD_ALIGN_PARAGRAPH.CENTER
        p_cap.paragraph_format.space_before = Pt(0)
        p_cap.paragraph_format.space_after = Pt(3)
        run_cap = p_cap.add_run(caption_text)
        run_cap.font.name = "Calibri"
        run_cap.font.size = Pt(8.5)
        run_cap.font.italic = True
        run_cap.font.color.rgb = RGBColor(0x47, 0x54, 0x67)
    else:
        print(f"[WARN] Image not found: {image_path}")

def generate_report():
    print("[INFO] Initializing Final Report Document...")
    doc = docx.Document()

    # Set page margins: 0.75 in (54 pt)
    sections = doc.sections
    for s in sections:
        s.top_margin = Inches(0.75)
        s.bottom_margin = Inches(0.75)
        s.left_margin = Inches(0.75)
        s.right_margin = Inches(0.75)
        s.header_distance = Inches(0.4)
        s.footer_distance = Inches(0.4)

    # Base Normal Style Configuration
    style_normal = doc.styles['Normal']
    style_normal.font.name = 'Calibri'
    style_normal.font.size = Pt(10)
    style_normal.font.color.rgb = RGBColor(0x34, 0x40, 0x54)
    style_normal.paragraph_format.line_spacing = 1.15

    helpers_sec1 = (
        set_cell_margins, set_cell_bg, set_clean_table_borders,
        style_row_cant_split, style_header_row, make_callout_box,
        add_heading_1, add_heading_2, add_heading_3,
        add_body_p, add_image_box, ASSETS_DIR
    )

    helpers_sec2 = (
        set_cell_margins, set_cell_bg, set_clean_table_borders,
        style_row_cant_split, style_header_row, make_callout_box,
        add_heading_1, add_heading_2, add_heading_3,
        add_body_p, add_image_box, ASSETS_DIR, add_code_block
    )

    print("[INFO] Assembling Section 1: Overall Project Status...")
    build_section_1(doc, helpers_sec1)

    print("[INFO] Adding Page Break between Section 1 and Section 2...")
    doc.add_page_break()

    print("[INFO] Assembling Section 2: Individual Contributions (All 5 Members)...")
    build_section_2(doc, helpers_sec2)

    # Save to workspace destination
    os.makedirs(os.path.dirname(OUT_DOCX_LOCAL), exist_ok=True)
    doc.save(OUT_DOCX_LOCAL)
    print(f"[SUCCESS] Saved local DOCX report: {OUT_DOCX_LOCAL}")

    # Copy to artifact directory
    os.makedirs(os.path.dirname(OUT_DOCX_ARTIFACT), exist_ok=True)
    shutil.copy2(OUT_DOCX_LOCAL, OUT_DOCX_ARTIFACT)
    print(f"[SUCCESS] Saved artifact DOCX report: {OUT_DOCX_ARTIFACT}")

if __name__ == "__main__":
    generate_report()
