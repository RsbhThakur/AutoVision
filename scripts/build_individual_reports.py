#!/usr/bin/env python3
"""
==============================================================================
AutoVision-RISC-V: Individual Student Report Generator
Builds separate DOCX reports for each team member:
  1. Complete Report (Section 1 + Member's Section 2):
     - Final_Report_Rishabh_Thakur_250101084.docx
     - Final_Report_Prakhar_Mourya_250101076.docx
     - Final_Report_Rohit_Yadav_250101086.docx
     - Final_Report_Sarthak_Khot_250101091.docx
     - Final_Report_Sajan_Kumar_250101089.docx
  2. Standalone Individual Report (Title + Member's Section 2):
     - Individual_Report_Rishabh_Thakur_250101084.docx
     - Individual_Report_Prakhar_Mourya_250101076.docx
     - Individual_Report_Rohit_Yadav_250101086.docx
     - Individual_Report_Sarthak_Khot_250101091.docx
     - Individual_Report_Sajan_Kumar_250101089.docx
Academic Standard: IIT Guwahati CS322 / EE330 Advanced Computer Architecture
Lead Author: Rishabh Thakur (Roll No: 250101084)
==============================================================================
"""

import os
import shutil
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import OxmlElement, parse_xml
from docx.oxml.ns import nsdecls, qn

from report_section1 import build_section_1
from report_section2 import build_individual_member, MEMBER_INFO

DOCS_DIR = r"C:\Users\risha\OneDrive\Desktop\AutoVision\docs"
ARTIFACT_DIR = r"C:\Users\risha\.gemini\antigravity\brain\685340e0-fa4d-40ef-a8cb-ccfb71d7e1bc"
ASSETS_DIR = r"C:\Users\risha\OneDrive\Desktop\AutoVision\docs\assets"

def set_cell_margins(cell, top=45, bottom=45, left=65, right=65):
    tcPr = cell._tc.get_or_add_tcPr()
    tcMar = OxmlElement('w:tcMar')
    for m, val in [('top', top), ('bottom', bottom), ('left', left), ('right', right)]:
        node = OxmlElement(f'w:{m}')
        node.set(qn('w:w'), str(val))
        node.set(qn('w:type'), 'dxa')
        tcMar.append(node)
    tcPr.append(tcMar)

def set_cell_bg(cell, color_hex):
    tcPr = cell._tc.get_or_add_tcPr()
    shd = parse_xml(f'<w:shd {nsdecls("w")} w:fill="{color_hex}"/>')
    tcPr.append(shd)

def set_clean_table_borders(table, border_color="000000", inside_color="D0D5DD"):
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
    trPr = row._tr.get_or_add_trPr()
    trPr.append(parse_xml(f'<w:cantSplit {nsdecls("w")}/>'))

def style_header_row(row):
    trPr = row._tr.get_or_add_trPr()
    trPr.append(parse_xml(f'<w:tblHeader {nsdecls("w")}/>'))
    trPr.append(parse_xml(f'<w:cantSplit {nsdecls("w")}/>'))

def make_callout_box(doc, title, text, bg_color="F8FAFC", border_color="003366"):
    tbl = doc.add_table(rows=1, cols=1)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    tbl.columns[0].width = Inches(7.0)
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
    run_t.font.size = Pt(13.0)
    run_t.font.bold = True
    run_t.font.color.rgb = RGBColor(0x00, 0x33, 0x66)
    
    run_b = p.add_run(text)
    run_b.font.name = "Calibri"
    run_b.font.size = Pt(11.0)
    run_b.font.color.rgb = RGBColor(0x34, 0x40, 0x54)

def add_code_block(doc, code_text):
    tbl = doc.add_table(rows=1, cols=1)
    tbl.alignment = WD_TABLE_ALIGNMENT.CENTER
    tbl.autofit = False
    tbl.columns[0].width = Inches(7.0)
    cell = tbl.cell(0, 0)
    set_cell_bg(cell, "F8FAFC")
    set_cell_margins(cell, top=35, bottom=35, left=70, right=70)
    
    tcPr = cell._tc.get_or_add_tcPr()
    borders = parse_xml(
        f'<w:tcBorders {nsdecls("w")}>\n'
        f'  <w:top w:val="single" w:sz="4" w:space="0" w:color="E2E8F0"/>\n'
        f'  <w:left w:val="single" w:sz="16" w:space="0" w:color="003366"/>\n'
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
    run.font.size = Pt(11.0)
    run.font.color.rgb = RGBColor(0x1E, 0x29, 0x3B)

def add_heading_1(doc, text):
    p = doc.add_paragraph()
    p.paragraph_format.space_before = Pt(16)
    p.paragraph_format.space_after = Pt(6)
    p.paragraph_format.keep_with_next = True
    r = p.add_run(text)
    r.font.name = "Calibri"
    r.font.size = Pt(23.0)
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
    r.font.size = Pt(17.0)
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
    r.font.size = Pt(13.5)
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
        r_pre.font.size = Pt(11.5)
        r_pre.font.bold = True
        r_pre.font.color.rgb = RGBColor(0x10, 0x18, 0x28)
    r_body = p.add_run(text)
    r_body.font.name = "Calibri"
    r_body.font.size = Pt(11.5)
    r_body.font.color.rgb = RGBColor(0x34, 0x40, 0x54)
    return p

def add_image_box(doc, image_path, caption_text, width_inches=6.0):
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
        p_cap.paragraph_format.space_after = Pt(4)
        run_cap = p_cap.add_run(caption_text)
        run_cap.font.name = "Calibri"
        run_cap.font.size = Pt(11.0)
        run_cap.font.italic = True
        run_cap.font.color.rgb = RGBColor(0x47, 0x54, 0x67)
    else:
        print(f"[WARN] Image not found: {image_path}")

def init_doc():
    doc = docx.Document()
    for s in doc.sections:
        s.top_margin = Inches(0.75)
        s.bottom_margin = Inches(0.75)
        s.left_margin = Inches(0.75)
        s.right_margin = Inches(0.75)
        s.header_distance = Inches(0.4)
        s.footer_distance = Inches(0.4)

    style_normal = doc.styles['Normal']
    style_normal.font.name = 'Calibri'
    style_normal.font.size = Pt(11.5)
    style_normal.font.color.rgb = RGBColor(0x34, 0x40, 0x54)
    style_normal.paragraph_format.line_spacing = 1.15
    return doc

def build_all_individual_reports():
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

    os.makedirs(DOCS_DIR, exist_ok=True)
    os.makedirs(ARTIFACT_DIR, exist_ok=True)

    generated_files = []

    for idx, (name, roll, mod_file, mod_desc) in MEMBER_INFO.items():
        clean_name = name.replace(" ", "_")
        
        # ---------------------------------------------------------------------
        # 1. Complete Final Report for Member (Section 1 + Individual Section 2)
        # ---------------------------------------------------------------------
        print(f"\n[INFO] Generating Complete Report for Member {idx}: {name} ({roll})...")
        doc_complete = init_doc()
        
        # Build Section 1
        build_section_1(doc_complete, helpers_sec1)
        
        # Build Section 2 specifically for this student
        build_individual_member(doc_complete, helpers_sec2, idx)
        
        out_complete_docx = os.path.join(DOCS_DIR, f"Final_Report_{clean_name}_{roll}.docx")
        doc_complete.save(out_complete_docx)
        shutil.copy2(out_complete_docx, os.path.join(ARTIFACT_DIR, os.path.basename(out_complete_docx)))
        print(f"  [SAVED] {out_complete_docx}")
        generated_files.append(out_complete_docx)

        # ---------------------------------------------------------------------
        # 2. Standalone Individual Contribution Report (Section 2 Only)
        # ---------------------------------------------------------------------
        print(f"[INFO] Generating Standalone Report for Member {idx}: {name} ({roll})...")
        doc_standalone = init_doc()
        
        # Add Title Paragraph for Standalone report
        p_top = doc_standalone.add_paragraph()
        p_top.paragraph_format.space_before = Pt(0)
        p_top.paragraph_format.space_after = Pt(2)
        r_top = p_top.add_run("AutoVision-RISC-V: Individual Course Report")
        r_top.font.name = "Calibri"
        r_top.font.size = Pt(28.0)
        r_top.font.bold = True
        r_top.font.color.rgb = RGBColor(0x00, 0x33, 0x66)

        p_sub = doc_standalone.add_paragraph()
        p_sub.paragraph_format.space_before = Pt(0)
        p_sub.paragraph_format.space_after = Pt(8)
        r_sub = p_sub.add_run(f"Student: {name} (Roll No: {roll}) | Group 21 | Nexys A7-100T FPGA\nModule: {mod_desc} ({mod_file})")
        r_sub.font.name = "Calibri"
        r_sub.font.size = Pt(13.0)
        r_sub.font.italic = True
        r_sub.font.color.rgb = RGBColor(0x47, 0x54, 0x67)

        # Build Section 2 for this student (standalone without page break)
        # We can call builder directly with with_sec2_header=True, but remove page_break_before on first header
        build_individual_member(doc_standalone, helpers_sec2, idx)
        
        # Set page_break_before to False on first heading in standalone document
        for p in doc_standalone.paragraphs[:5]:
            if "Section 2" in p.text:
                p.paragraph_format.page_break_before = False

        out_standalone_docx = os.path.join(DOCS_DIR, f"Individual_Report_{clean_name}_{roll}.docx")
        doc_standalone.save(out_standalone_docx)
        shutil.copy2(out_standalone_docx, os.path.join(ARTIFACT_DIR, os.path.basename(out_standalone_docx)))
        print(f"  [SAVED] {out_standalone_docx}")
        generated_files.append(out_standalone_docx)

    print("\n[SUCCESS] All 10 individual DOCX reports generated successfully!")
    return generated_files

if __name__ == "__main__":
    build_all_individual_reports()
