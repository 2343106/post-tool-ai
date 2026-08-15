# Automated AI Tracking Watch Script
Write-Host "AI Tracking Watch Mode Started" -ForegroundColor Cyan
Write-Host "Taking baseline snapshot..." -ForegroundColor Green
& .\scripts\hooks\pre-tool-use.ps1

$watcher = New-Object System.IO.FileSystemWatcher
$watcher.Path = Resolve-Path ".\src"
$watcher.IncludeSubdirectories = $true
$watcher.Filter = "*.ts"
$watcher.NotifyFilter = [System.IO.NotifyFilters]"LastWrite"

# Action for file changes
$handler = {
    $filePath = $Event.SourceEventArgs.FullPath
    $fileName = Split-Path $filePath -Leaf
    
    if ($fileName -notmatch "spec|test") {
        Write-Host "[$(Get-Date -Format 'HH:mm:ss')] Changed: $fileName" -ForegroundColor Yellow
        & .\scripts\hooks\post-tool-use.ps1
        & .\scripts\hooks\pre-tool-use.ps1
    }
}

Register-ObjectEvent -InputObject $watcher -EventName "Changed" -Action $handler | Out-Null
$watcher.EnableRaisingEvents = $true

Write-Host "Watching src/ for changes... (Press Ctrl+C to stop)" -ForegroundColor Green
try {
    while ($true) { Start-Sleep -Seconds 1 }
}
finally {
    $watcher.EnableRaisingEvents = $false
    $watcher.Dispose()
    Write-Host "Watch mode stopped." -ForegroundColor Yellow
}
