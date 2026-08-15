# Post-tool-use: Detect changes and inject AI-TRACKING (MVP v3.1 - reliability hardened)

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

function Get-ContentHash([string]$text) {
    $bytes = [System.Security.Cryptography.SHA256]::Create().ComputeHash([System.Text.Encoding]::UTF8.GetBytes($text))
    return (-join ($bytes | ForEach-Object { $_.ToString("x2") }))
}

function Get-ChangedLineStats([string]$oldText, [string]$newText) {
    $oldLines = if ([string]::IsNullOrEmpty($oldText)) { @() } else { $oldText -split "`n" }
    $newLines = if ([string]::IsNullOrEmpty($newText)) { @() } else { $newText -split "`n" }

    $diff = Compare-Object -ReferenceObject $oldLines -DifferenceObject $newLines
    $added = @($diff | Where-Object { $_.SideIndicator -eq "=>" }).Count
    $removed = @($diff | Where-Object { $_.SideIndicator -eq "<=" }).Count
    $changed = [Math]::Max($added, $removed)

    if ($changed -eq 0 -and $oldText -ne $newText) {
        $changed = 1
    }

    return @{
        added = $added
        removed = $removed
        changed = $changed
    }
}

function Get-ChangedLineNumbers([string]$oldText, [string]$newText) {
    $oldLines = if ([string]::IsNullOrEmpty($oldText)) { @() } else { $oldText -split "`n" }
    $newLines = if ([string]::IsNullOrEmpty($newText)) { @() } else { $newText -split "`n" }

    $changedLineNumbers = @()
    $maxLines = [Math]::Max($oldLines.Count, $newLines.Count)

    for ($i = 0; $i -lt $maxLines; $i++) {
        $oldLine = if ($i -lt $oldLines.Count) { $oldLines[$i] } else { $null }
        $newLine = if ($i -lt $newLines.Count) { $newLines[$i] } else { $null }

        if ($oldLine -ne $newLine) {
            $changedLineNumbers += ($i + 1)  # Convert to 1-based line numbers
        }
    }

    # Convert line numbers to ranges (e.g., "1-5, 7, 10-12")
    if ($changedLineNumbers.Count -eq 0) {
        return ""
    }

    $ranges = @()
    $rangeStart = $changedLineNumbers[0]
    $rangeLast = $changedLineNumbers[0]

    for ($i = 1; $i -lt $changedLineNumbers.Count; $i++) {
        if ($changedLineNumbers[$i] -eq $rangeLast + 1) {
            $rangeLast = $changedLineNumbers[$i]
        } else {
            if ($rangeStart -eq $rangeLast) {
                $ranges += "$rangeStart"
            } else {
                $ranges += "$rangeStart-$rangeLast"
            }
            $rangeStart = $changedLineNumbers[$i]
            $rangeLast = $changedLineNumbers[$i]
        }
    }

    # Add final range
    if ($rangeStart -eq $rangeLast) {
        $ranges += "$rangeStart"
    } else {
        $ranges += "$rangeStart-$rangeLast"
    }

    return ($ranges -join ", ")
}

$repoRoot = (Resolve-Path "$PSScriptRoot\..\..").Path
$trackingDir = Join-Path $repoRoot ".ai-tracking"
$snapshotsDir = Join-Path $trackingDir "snapshots"
$resultsDir = Join-Path $trackingDir "results"

[void](New-Item $snapshotsDir -ItemType Directory -Force)
[void](New-Item $resultsDir -ItemType Directory -Force)

$baseline = Get-ChildItem $snapshotsDir -Filter "baseline_*.json" -ErrorAction SilentlyContinue | Sort-Object -Descending -Property CreationTime | Select-Object -First 1

if (!$baseline) { Write-Host "[PostToolUse] No baseline found" -ForegroundColor Yellow; exit 0 }

$baselineData = Get-Content $baseline.FullName -Raw | ConvertFrom-Json
$baselineLookup = @{}
if ($baselineData.files) {
    foreach ($prop in $baselineData.files.PSObject.Properties) {
        $baselineLookup[$prop.Name] = $prop.Value
    }
}

$result = @{
    timestamp = ((Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"))
    preSnapshot = [System.IO.Path]::GetFileNameWithoutExtension($baseline.Name)
    version = "3.1"
    trackingFormat = "silent-merge"
    modified = @()
    created = @()
    deleted = @()
    files = @()
    summary = @{ totalFilesModified = 0; totalAILines = 0; totalLinesInProject = 0 }
}

Write-Host "[PostToolUse] Detecting changes..." -ForegroundColor Cyan

$currentLookup = @{}
if (Test-Path $srcFolder) {
    Get-ChildItem $srcFolder -Filter "*.ts" -File -Recurse | ForEach-Object {
        $absolutePath = $_.FullName
        $relativePath = (Get-RelativePathCompat -basePath $repoRoot -targetPath $absolutePath).Replace("\", "/")
        $content = [System.IO.File]::ReadAllText($absolutePath)
        $normalized = $content -replace "`r`n", "`n"
        $newHash = Get-ContentHash $normalized
        $lineCount = if ($normalized.Length -eq 0) { 0 } else { ($normalized -split "`n").Count }

        $currentLookup[$relativePath] = @{
            absolutePath = $absolutePath
            content = $normalized
            hash = $newHash
            lines = $lineCount
        }
    }
}

foreach ($relativePath in $currentLookup.Keys) {
    $current = $currentLookup[$relativePath]
    $oldEntry = $baselineLookup[$relativePath]

    $isCreated = ($null -eq $oldEntry)
    $isModified = $false
    $sessionAiLines = 0
    $rangeStr = ""

    if ($isCreated) {
        $isModified = $true
        $sessionAiLines = [Math]::Max(1, $current.lines)
        $rangeStr = if ($current.lines -gt 0) { "1-$($current.lines)" } else { "1-1" }
        $result.created += @{
            file = $relativePath
            hash = $current.hash
            lineCount = $current.lines
        }
    } elseif ($current.hash -ne $oldEntry.hash) {
        $isModified = $true
        $oldContent = ""
        if ($oldEntry.contentBase64) {
            try {
                $oldContent = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($oldEntry.contentBase64))
            } catch {
                $oldContent = ""
            }
        }

        $stats = Get-ChangedLineStats -oldText $oldContent -newText $current.content
        $sessionAiLines = [Math]::Max(1, $stats.changed)
        $rangeStr = Get-ChangedLineNumbers -oldText $oldContent -newText $current.content

        $result.modified += @{
            file = $relativePath
            preHash = $oldEntry.hash
            postHash = $current.hash
            preLineCount = $oldEntry.lines
            postLineCount = $current.lines
        }
    }

    if (-not $isModified) {
        continue
    }

    # Create AI-TRACKING metadata
    $contributorObj = New-Object PSObject -Property @{
        userName = $baselineData.user
        aiLines = $sessionAiLines
        aiLineRef = $rangeStr
        timestamp = ((Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"))
        model = "GPT-5.3-Codex"
        tool = "github-copilot"
    }

    # Check if file already has AI-TRACKING and merge (append-only)
    $existingContributors = @($contributorObj)
    $existingAILines = $sessionAiLines
    $existingRanges = @($rangeStr)
    $content = $current.content

    if ($content -match "// AI-TRACKING: ([A-Za-z0-9+/=\-_]+)") {
        $oldBase64 = $matches[1]
        try {
            $oldJson = [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($oldBase64))
            $oldMetadata = $oldJson | ConvertFrom-Json

            $existingContributors = @()
            if ($oldMetadata.contributors) {
                $existingContributors += @($oldMetadata.contributors)
            }
            $existingContributors += $contributorObj

            if ($oldMetadata.aiLineRef) {
                $existingRanges = @($oldMetadata.aiLineRef, $rangeStr)
            }

            if ($oldMetadata.aiLines) {
                $existingAILines = [int]$oldMetadata.aiLines + $sessionAiLines
            }
        } catch {
            Write-Host "    Warning: Could not decode existing tracking" -ForegroundColor Yellow
        }
    }

    $mergedRange = ($existingRanges | Where-Object { $_ }) -join ","
    $totalLines = $current.lines
    $metadata = @{
        aiUsage = if ($totalLines -gt 0) { [Math]::Round(($existingAILines / $totalLines) * 100) } else { 0 }
        aiLines = $existingAILines
        aiLineRef = $mergedRange
        totalLines = $totalLines
        contributors = @($existingContributors)
    }

    $jsonStr = $metadata | ConvertTo-Json -Compress
    $base64 = [System.Convert]::ToBase64String([System.Text.Encoding]::UTF8.GetBytes($jsonStr))
    $hashComment = "// AI-TRACKING: $base64"

    if ($content -match "// AI-TRACKING: ") {
        $content = $content -replace "// AI-TRACKING: [A-Za-z0-9+/=\-_]+", $hashComment
    } else {
        $content = $content.TrimEnd() + "`n$hashComment"
    }

    [System.IO.File]::WriteAllText($current.absolutePath, $content, [System.Text.Encoding]::UTF8)

    $fileEntry = New-Object PSObject -Property @{
        file = $relativePath
        aiLines = $existingAILines
        totalLines = $totalLines
        aiUsage = $metadata.aiUsage
        aiLineRef = $mergedRange
        tracking = $base64
    }
    $fileEntry | Add-Member -MemberType NoteProperty -Name "contributors" -Value @($metadata.contributors)

    $result.files += $fileEntry
    $result.summary.totalFilesModified++
    $result.summary.totalAILines += $sessionAiLines
    $result.summary.totalLinesInProject += $totalLines
}

foreach ($relativePath in $baselineLookup.Keys) {
    if (-not $currentLookup.ContainsKey($relativePath)) {
        $result.deleted += @{
            file = $relativePath
            preHash = $baselineLookup[$relativePath].hash
            preLineCount = $baselineLookup[$relativePath].lines
        }
    }
}

$timestampTag = (Get-Date).ToString("yyyyMMdd_HHmmss_fff")
$timestampedResultPath = Join-Path $resultsDir "result_$timestampTag.json"
$latestResultPath = Join-Path $trackingDir "result.json"

$result | ConvertTo-Json -Depth 10 | Out-File $timestampedResultPath -Encoding UTF8
$result | ConvertTo-Json -Depth 10 | Out-File $latestResultPath -Encoding UTF8

Write-Host "  Files tracked: $($result.files.Count) | Result: $(Split-Path $timestampedResultPath -Leaf)" -ForegroundColor Green
