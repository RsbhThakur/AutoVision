param(
    [string]$DocxPath,
    [string]$PdfPath
)

if (-not $DocxPath) {
    $DocxPath = "C:\Users\risha\OneDrive\Desktop\AutoVision\docs\Final_Report_Group21.docx"
}
if (-not $PdfPath) {
    $PdfPath = "C:\Users\risha\OneDrive\Desktop\AutoVision\docs\Final_Report_Group21.pdf"
}

Write-Host "[INFO] Converting '$DocxPath' to '$PdfPath' via Word COM..."
$word = New-Object -ComObject Word.Application
$word.Visible = $false
try {
    $doc = $word.Documents.Open($DocxPath)
    $doc.SaveAs([ref]$PdfPath, [ref]17)
    $doc.Close()
    Write-Host "[SUCCESS] PDF exported successfully: $PdfPath"
} catch {
    Write-Error "[ERROR] Word COM conversion failed: $_"
    exit 1
} finally {
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [System.GC]::Collect()
    [System.GC]::WaitForPendingFinalizers()
}
