# AI Tracking Cleanup Script
# Removes old timestamped result files to reduce file size

param(
    [switch]$DryRun = $false,
    [switch]$Force = $false
)

Write-Host "=== AI Tracking Cleanup ===" -ForegroundColor Cyan

# Check if results directory exists
if (-not (Test-Path '.ai-tracking/results')) {
    Write-Host "No results directory found. Nothing to clean." -ForegroundColor Yellow
    exit 0
}

# Get all timestamped result files
$resultsToDelete = Get-ChildItem '.ai-tracking/results/result_*.json' -ErrorAction SilentlyContinue

if ($resultsToDelete.Count -eq 0) {
    Write-Host "No old results to clean." -ForegroundColor Green
    exit 0
}

# Calculate space
$totalSize = ($resultsToDelete | Measure-Object -Property Length -Sum).Sum
$sizeKB = [math]::Round($totalSize / 1KB, 2)

Write-Host "`nOld Results Found: $($resultsToDelete.Count)" -ForegroundColor Yellow
Write-Host "Total Space: $sizeKB KB"
Write-Host "`nFiles to delete:"
$resultsToDelete | ForEach-Object {
    Write-Host "  - $($_.Name)" -ForegroundColor Gray
}

# Dry run mode
if ($DryRun) {
    Write-Host "`n[DRY RUN] No files deleted" -ForegroundColor Cyan
    exit 0
}

# Confirmation (unless -Force)
if (-not $Force) {
    $confirm = Read-Host "`nDelete these files? (y/n)"
    if ($confirm -ne 'y') {
        Write-Host "Cleanup cancelled" -ForegroundColor Yellow
        exit 0
    }
}

# Delete files
try {
    $resultsToDelete | Remove-Item -Force -ErrorAction Stop
    Write-Host "`n[OK] Cleanup complete!" -ForegroundColor Green
    Write-Host "  Deleted: $($resultsToDelete.Count) files" -ForegroundColor Green
    Write-Host "  Freed: $sizeKB KB" -ForegroundColor Green
}
catch {
    Write-Host "[ERROR] Error during cleanup: $_" -ForegroundColor Red
    exit 1
}
