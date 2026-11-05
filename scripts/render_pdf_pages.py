import os
import pypdfium2 as pdfium

pdf_path = r"C:\Users\risha\OneDrive\Desktop\AutoVision\docs\Final_Report_Group21.pdf"
out_dir = r"C:\Users\risha\.gemini\antigravity\brain\685340e0-fa4d-40ef-a8cb-ccfb71d7e1bc"

pdf = pdfium.PdfDocument(pdf_path)
print(f"[INFO] Rendering {len(pdf)} pages to PNG...")

for i, page in enumerate(pdf):
    # Render at 150 DPI (scale ~2.08) for crisp, readable images
    image = page.render(scale=2.08).to_pil()
    page_filename = f"final_report_p{i+1:02d}.png"
    out_path = os.path.join(out_dir, page_filename)
    image.save(out_path)

print(f"[SUCCESS] All {len(pdf)} pages rendered successfully.")
