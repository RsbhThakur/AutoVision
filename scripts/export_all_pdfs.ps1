$docsDir = "C:\Users\risha\OneDrive\Desktop\AutoVision\docs"
$artifactDir = "C:\Users\risha\.gemini\antigravity\brain\685340e0-fa4d-40ef-a8cb-ccfb71d7e1bc"

Write-Host "[INFO] Initializing Word Application for Batch PDF Export..."
$word = New-Object -ComObject Word.Application
$word.Visible = $false

try {
    $docxFiles = Get-ChildItem -Path $docsDir -Filter "*.docx"
    foreach ($file in $docxFiles) {
        $pdfPath = [System.IO.Path]::ChangeExtension($file.FullName, ".pdf")
        Write-Host "[INFO] Exporting $($file.Name) -> $([System.IO.Path]::GetFileName($pdfPath))..."
        $doc = $word.Documents.Open($file.FullName)
        $doc.SaveAs([ref]$pdfPath, [ref]17)
        $doc.Close()
        
        # Copy both DOCX and PDF to artifact directory
        Copy-Item -Path $file.FullName -Destination (Join-Path $artifactDir $file.Name) -Force
        Copy-Item -Path $pdfPath -Destination (Join-Path $artifactDir ([System.IO.Path]::GetFileName($pdfPath))) -Force
        Write-Host "  [SUCCESS] Exported and synced to artifacts."
    }
} catch {
    Write-Error "[ERROR] Batch export failed: $_"
    exit 1
} finally {
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
    [System.GC]::Collect()
    [System.GC]::WaitForPendingFinalizers()
}

Write-Host "[SUCCESS] All documents successfully exported to PDF and synced to artifacts."
