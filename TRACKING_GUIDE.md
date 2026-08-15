# AI Tracking Guide

## 2-Minute Quick Start

### 1. Verify setup
```powershell
.\scripts\verify-hooks.ps1
```

### 2. Pick a trigger mode

- Continuous (recommended while coding):
```powershell
.\scripts\watch-ai-tracking.ps1
```
- Guided single session:
```powershell
.\scripts\run-with-tracking.ps1
```

### 3. Edit with Copilot

Use Copilot suggestions or chat, then accept changes.

### 4. View latest tracked result
```powershell
$latest = Get-ChildItem '.ai-tracking\results\result_*.json' | Sort-Object LastWriteTime -Descending | Select-Object -First 1
Get-Content $latest.FullName | ConvertFrom-Json | Format-List
```

## What This Tracks

- Hash and line-count changes for source files under `src/*.ts`
- Created, modified, and deleted files between baseline and post-run
- Result outputs in:
  - `.ai-tracking\results\result_YYYYMMDD_HHmmss_fff.json`
  - `.ai-tracking\result.json` (latest snapshot of result)

## Trigger Behavior (Important)

This system is script-driven.

- `pre-tool-use.ps1` and `post-tool-use.ps1` are triggered by:
  - `watch-ai-tracking.ps1`
  - `run-with-tracking.ps1`
  - manual execution
- `.vscode/copilot-instructions.md` is documentation/guidance, not a guaranteed runtime hook registration path for every Copilot edit mode.

---

## Advanced Appendix

### A. Architecture

1. `pre-tool-use.ps1`
- Captures baseline for tracked files
- Stores SHA256 hash, line count, and normalized content metadata
- Writes to `.ai-tracking\snapshots\baseline_*.json`

2. `post-tool-use.ps1`
- Loads latest baseline
- Computes current hashes and compares
- Generates `modified`, `created`, `deleted`, and aggregate summary
- Writes both timestamped result and latest result

3. `watch-ai-tracking.ps1`
- Runs pre once on start
- Watches `src/` for `.ts` file events
- Runs post after change detection, then refreshes baseline

### B. Commands Reference

| Command | Purpose |
|---------|---------|
| `.\scripts\verify-hooks.ps1` | Validate setup and required paths |
| `.\scripts\watch-ai-tracking.ps1` | Continuous trigger mode |
| `.\scripts\run-with-tracking.ps1` | Guided single-session mode |
| `.\scripts\hooks\pre-tool-use.ps1` | Manual baseline capture |
| `.\scripts\hooks\post-tool-use.ps1` | Manual comparison and result generation |

### C. Result Examples

Quick list of recent sessions:
```powershell
Get-ChildItem '.ai-tracking\results\result_*.json' | Sort-Object LastWriteTime -Descending | Select-Object -First 10 | ForEach-Object {
    $r = Get-Content $_.FullName -Raw | ConvertFrom-Json
    "{0} | modified={1} created={2} deleted={3} aiLines={4}" -f $_.Name, $r.modified.Count, $r.created.Count, $r.deleted.Count, $r.summary.totalAILines
}
```

Export one result to CSV:
```powershell
$result = Get-Content '.ai-tracking\results\result_YYYYMMDD_HHmmss_fff.json' -Raw | ConvertFrom-Json
$result.modified + $result.created | Select-Object file, preLineCount, postLineCount, lineCount | Export-Csv tracking-results.csv -NoTypeInformation
```

### D. Troubleshooting

No snapshots created:
```powershell
Test-Path '.ai-tracking\snapshots'
Get-ChildItem '.ai-tracking\snapshots\baseline_*.json' -ErrorAction SilentlyContinue | Measure-Object
```

No results created:
```powershell
Get-ChildItem '.ai-tracking\results\result_*.json' -ErrorAction SilentlyContinue | Measure-Object
```

Results empty:

- Confirm code was actually changed
- Confirm baseline existed before post-run
- Prefer watch mode for automatic pre/post sequencing

Execution policy blocks scripts:
```powershell
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
```

### E. Performance Notes

- Snapshot creation is typically fast for small/medium TypeScript projects
- Post comparison cost grows with file count and file size
- Snapshot retention is auto-limited (latest 10 baseline files)

### F. File Map

```
scripts/
  hooks/
    pre-tool-use.ps1
    post-tool-use.ps1
  verify-hooks.ps1
  watch-ai-tracking.ps1
  run-with-tracking.ps1

.ai-tracking/
  snapshots/
  results/
  result.json
```

