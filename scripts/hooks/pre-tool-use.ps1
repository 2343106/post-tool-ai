# Pre-tool-use: Capture baseline (MVP v3.1 - reliability hardened)

Param([string]$srcFolder = "$PSScriptRoot\..\..\src")

function Get-RelativePathCompat([string]$basePath, [string]$targetPath) {
    $baseFull = [System.IO.Path]::GetFullPath($basePath)
    $targetFull = [System.IO.Path]::GetFullPath($targetPath)

    if (!$baseFull.EndsWith("\")) {
        $baseFull = "$baseFull\"
    }

    $baseUri = New-Object System.Uri($baseFull)
    $targetUri = New-Object System.Uri($targetFull)
    $relativeUri = $baseUri.MakeRelativeUri($targetUri)
    return [System.Uri]::UnescapeDataString($relativeUri.ToString()).Replace("/", "\\")
}

$repoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$snapshotsDir = Join-Path $repoRoot ".ai-tracking\snapshots"
[void](New-Item $snapshotsDir -ItemType Directory -Force)

# Hooks can run in non-interactive contexts. Never prompt here.
$gitUser = $env:AI_TRACKING_USER
if (!$gitUser) {
    $gitUser = git config user.name 2>$null
    if (!$gitUser) { $gitUser = $env:USERNAME }
    if (!$gitUser) { $gitUser = "unknown-user" }
    $env:AI_TRACKING_USER = $gitUser
}

$snapshot = @{
    timestamp = ((Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"))
    user = $gitUser
    files = @{}
}

Write-Host "[PreToolUse] Capturing baseline..." -ForegroundColor Cyan

if (Test-Path $srcFolder) {
    Get-ChildItem $srcFolder -Filter "*.ts" -File -Recurse | ForEach-Object {
        $content = [System.IO.File]::ReadAllText($_.FullName)
        $normalized = $content -replace "`r`n", "`n"
        $bytes = [System.Security.Cryptography.SHA256]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes($normalized))
        $hash = -join ($bytes | ForEach-Object { $_.ToString("x2") })

        $relativePath = (Get-RelativePathCompat -basePath $repoRoot -targetPath $_.FullName).Replace("\", "/")
        $lineCount = if ($normalized.Length -eq 0) { 0 } else { ($normalized -split "`n").Count }

        $snapshot.files[$relativePath] = @{
            hash = $hash
            lines = $lineCount
            contentBase64 = [System.Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($normalized))
        }
    }
}

$ts = (Get-Date).Ticks
$snapshotPath = "$snapshotsDir\baseline_$ts.json"
$snapshot | ConvertTo-Json -Depth 6 | Out-File $snapshotPath -Encoding UTF8

# Cleanup old
Get-ChildItem $snapshotsDir -Filter "baseline_*.json" -ErrorAction SilentlyContinue | Sort-Object -Descending -Property CreationTime | Select-Object -Skip 10 | Remove-Item -Force

Write-Host "  Files: $($snapshot.files.Count) | User: $gitUser | Baseline: baseline_$ts.json" -ForegroundColor Green
