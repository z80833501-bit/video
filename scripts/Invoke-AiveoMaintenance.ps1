[CmdletBinding()]
param(
    [ValidateSet('Manual', 'Scheduled', 'DryRun')][string]$Mode = 'Manual',
    [string]$Root
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
$repoRoot = Get-AiveoRoot -Root $Root
Assert-AiveoRepository -Root $repoRoot

$localDir = Join-Path $repoRoot '.local'
$reportDir = Join-Path $localDir 'reports'
New-Item -ItemType Directory -Path $reportDir -Force | Out-Null
$lockPath = Join-Path $localDir 'maintenance.lock'
$lockStream = $null
$lockAcquired = $false
$started = [DateTimeOffset]::UtcNow
$syncStatus = 'not-run'
$validationStatus = 'not-run'
$notes = [System.Collections.Generic.List[string]]::new()
$failed = $false

try {
    try {
        $lockStream = [System.IO.File]::Open($lockPath, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        $lockAcquired = $true
        $lockStream.SetLength(0)
        $payload = [System.Text.Encoding]::UTF8.GetBytes("pid=$PID started=$($started.ToString('o'))")
        $lockStream.Write($payload, 0, $payload.Length)
        $lockStream.Flush()
    }
    catch {
        throw "Another maintenance run appears active: $lockPath"
    }

    $branch = Get-AiveoBranch -Root $repoRoot
    $status = @((Invoke-AiveoGit -Root $repoRoot -Arguments @('status', '--porcelain') -PassThru))
    $clean = ($status.Count -eq 0)

    if ($Mode -eq 'DryRun') {
        $syncStatus = 'dry-run-skipped-network'
    }
    elseif ($branch -ne 'main') {
        $syncStatus = 'skipped-non-main-branch'
        $notes.Add("Current branch is $branch; scheduled sync only updates main.")
    }
    elseif (-not $clean) {
        $syncStatus = 'skipped-dirty-worktree'
        $notes.Add('Local changes are present; no fetch or pull was attempted.')
    }
    else {
        try {
            Invoke-AiveoGit -Root $repoRoot -Arguments @('fetch', 'origin', '--prune')
            $ahead = [int](((Invoke-AiveoGit -Root $repoRoot -Arguments @('rev-list', '--count', 'origin/main..HEAD') -PassThru) -join '').Trim())
            $behind = [int](((Invoke-AiveoGit -Root $repoRoot -Arguments @('rev-list', '--count', 'HEAD..origin/main') -PassThru) -join '').Trim())
            if ($ahead -eq 0 -and $behind -gt 0) {
                Invoke-AiveoGit -Root $repoRoot -Arguments @('pull', '--ff-only', 'origin', 'main')
                $syncStatus = "fast-forwarded-$behind-commit(s)"
            }
            elseif ($ahead -eq 0 -and $behind -eq 0) {
                $syncStatus = 'already-current'
            }
            elseif ($ahead -gt 0 -and $behind -eq 0) {
                $syncStatus = "local-ahead-$ahead-commit(s)"
                $notes.Add('Local main contains unpushed commits; maintenance did not push them.')
            }
            else {
                $syncStatus = "diverged-ahead-$ahead-behind-$behind"
                $notes.Add('Local and remote main diverged; manual reconciliation is required.')
                $failed = $true
            }
        }
        catch {
            $syncStatus = 'fetch-or-pull-failed'
            $notes.Add($_.Exception.Message)
            $failed = $true
        }
    }

    try {
        $validationOutput = @(& (Join-Path $PSScriptRoot 'Test-Workspace.ps1') -Root $repoRoot 2>&1)
        $validationStatus = 'passed'
        foreach ($line in $validationOutput) { $notes.Add([string]$line) }
    }
    catch {
        $validationStatus = 'failed'
        $notes.Add($_.Exception.Message)
        $failed = $true
    }
}
finally {
    if ($lockStream) { $lockStream.Dispose() }
    if ($lockAcquired -and (Test-Path -LiteralPath $lockPath)) { Remove-Item -LiteralPath $lockPath -Force }
}

$finished = [DateTimeOffset]::UtcNow
$report = [ordered]@{
    schema_version = 1
    mode = $Mode
    root = $repoRoot
    started_at = $started.ToString('o')
    finished_at = $finished.ToString('o')
    sync_status = $syncStatus
    validation_status = $validationStatus
    success = (-not $failed)
    notes = @($notes)
}
$reportPath = Join-Path $reportDir "maintenance-$($finished.ToString('yyyyMMdd-HHmmss')).json"
Write-AiveoJson -Path $reportPath -Value $report
$report.report_path = $reportPath
[pscustomobject]$report | Format-List

if ($failed) { throw "Maintenance completed with pending failures. Report: $reportPath" }
