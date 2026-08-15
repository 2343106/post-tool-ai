# One-Command AI Tracking Automation
# Wraps the entire pre-edit, edit, post-edit workflow
# Usage: .\scripts\run-with-tracking.ps1

Write-Host ""
Write-Host "╔══════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   AI TRACKING - EDIT AUTOMATION WORKFLOW         ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""

# Step 1: Pre-snapshot
Write-Host "STEP 1: Taking baseline snapshot..." -ForegroundColor Green
& .\scripts\hooks\pre-tool-use.ps1

Write-Host ""
Write-Host "✓ Snapshot saved" -ForegroundColor Green
Write-Host ""
Write-Host "STEP 2: Make your edits" -ForegroundColor Cyan
Write-Host "  • Use Copilot Agent (Ctrl+I or Ctrl+Shift+A)" -ForegroundColor Gray
Write-Host "  • Make your code changes" -ForegroundColor Gray
Write-Host ""

# Wait for user to confirm edits are done
Write-Host "Press Enter when you're done editing..." -ForegroundColor Yellow
Read-Host

# Step 2: Post-snapshot and compare
Write-Host ""
Write-Host "STEP 3: Comparing and tracking changes..." -ForegroundColor Green
& .\scripts\hooks\post-tool-use.ps1

# Step 3: Display results
Write-Host ""
Write-Host "╔══════════════════════════════════════════════════╗" -ForegroundColor Cyan
Write-Host "║   TRACKING COMPLETE                             ║" -ForegroundColor Cyan
Write-Host "╚══════════════════════════════════════════════════╝" -ForegroundColor Cyan
Write-Host ""
Write-Host "✓ AI contributions tracked and saved" -ForegroundColor Green
Write-Host ""

# Show result
Write-Host "Tracking result:" -ForegroundColor Cyan
$resultFile = ".\.ai-tracking\result.json"

if (Test-Path $resultFile) {
    Write-Host "  File: result.json" -ForegroundColor Gray
    Write-Host "  Path: $resultFile" -ForegroundColor Gray
    Write-Host ""
    
    $result = Get-Content $resultFile -Raw | ConvertFrom-Json
    Write-Host "  Summary:" -ForegroundColor Cyan
    Write-Host "    • Modified files: $($result.modified.Count)" -ForegroundColor Gray
    Write-Host "    • Created files: $($result.created.Count)" -ForegroundColor Gray
    Write-Host "    • Deleted files: $($result.deleted.Count)" -ForegroundColor Gray
    Write-Host "    • Session AI lines: $($result.summary.totalAILines)" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  View latest timestamped result:" -ForegroundColor Cyan
    Write-Host "    Get-ChildItem '.ai-tracking\results\result_*.json' | Sort-Object LastWriteTime -Descending | Select-Object -First 1 | % { Get-Content $_.FullName | ConvertFrom-Json | Format-List }" -ForegroundColor Yellow
} else {
    Write-Host "  No result file found" -ForegroundColor Yellow
}

Write-Host ""
