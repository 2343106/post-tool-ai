# Verify Hook-Based Tracking System
# Checks all required files and directories are in place
# Usage: .\scripts\verify-hooks.ps1

Write-Host ""
Write-Host "==== COPILOT AGENT HOOK VERIFICATION ====" -ForegroundColor Cyan
Write-Host ""

[void](New-Item ".ai-tracking\snapshots" -ItemType Directory -Force)
[void](New-Item ".ai-tracking\results" -ItemType Directory -Force)

$checks = @{
    "PreToolUse Hook" = "scripts\hooks\pre-tool-use.ps1"
    "PostToolUse Hook" = "scripts\hooks\post-tool-use.ps1"
    "Hook Snapshots Dir" = ".ai-tracking\snapshots"
    "Hook Results Dir" = ".ai-tracking\results"
    "Copilot Instructions" = ".vscode\copilot-instructions.md"
}

$allPassed = $true

foreach ($check in $checks.GetEnumerator()) {
    $exists = Test-Path $check.Value
    $status = if ($exists) { "PASS" } else { "FAIL" }
    $color = if ($exists) { "Green" } else { "Red" }
    
    Write-Host "$status : $($check.Key)" -ForegroundColor $color
    Write-Host "       $($check.Value)" -ForegroundColor Gray
    
    if (-not $exists) { $allPassed = $false }
}

Write-Host ""

if ($allPassed) {
    Write-Host "SUCCESS: All checks passed! Hook system is ready." -ForegroundColor Green
    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Cyan
    Write-Host "  1. Run pre-hook before edit: .\scripts\hooks\pre-tool-use.ps1" -ForegroundColor Gray
    Write-Host "  2. Edit code using Copilot" -ForegroundColor Gray
    Write-Host "  3. Run post-hook after edit: .\scripts\hooks\post-tool-use.ps1" -ForegroundColor Gray
    Write-Host "  4. Review AI contributions in .ai-tracking/results/" -ForegroundColor Gray
} else {
    Write-Host "ERROR: Some checks failed. Please review setup." -ForegroundColor Red
    Write-Host ""
    Write-Host "Quick fix:" -ForegroundColor Cyan
    Write-Host "  mkdir '.ai-tracking\snapshots' -Force" -ForegroundColor Yellow
    Write-Host "  mkdir '.ai-tracking\results' -Force" -ForegroundColor Yellow
}

Write-Host ""
