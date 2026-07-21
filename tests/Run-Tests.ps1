[CmdletBinding()]
param([string]$Root)

$ErrorActionPreference = 'Stop'
$repoRoot = if ($Root) { [System.IO.Path]::GetFullPath($Root) } else { [System.IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot)) }
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("aiveo-tests-" + [guid]::NewGuid().ToString('N'))
$fixture = Join-Path $testRoot 'repo'
$assertions = [System.Collections.Generic.List[object]]::new()
$gitExe = (Get-Command git.exe -ErrorAction Stop | Select-Object -First 1).Source

function Add-TestResult {
    param([string]$Name, [bool]$Passed, [string]$Evidence)
    $script:assertions.Add([pscustomobject]@{ name = $Name; passed = $Passed; evidence = $Evidence })
    if (-not $Passed) { throw "Assertion failed: $Name - $Evidence" }
}

function Invoke-TestGit {
    param([string[]]$Arguments, [int[]]$AllowedExitCodes = @(0))
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $script:gitExe -C $fixture @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($exitCode -notin $AllowedExitCodes) { throw "git $($Arguments -join ' ') failed: $($output -join ' ')" }
    return $output
}

try {
    New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        @(& $gitExe clone --quiet --no-hardlinks $repoRoot $fixture 2>&1)
        $cloneExitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($cloneExitCode -ne 0) { throw 'Unable to clone the test fixture.' }
    [void](Invoke-TestGit -Arguments @('config', 'user.name', 'AIVEO Test'))
    [void](Invoke-TestGit -Arguments @('config', 'user.email', 'aiveo-test@example.invalid'))
    [void](Invoke-TestGit -Arguments @('switch', '-C', 'main', 'HEAD'))

    & (Join-Path $fixture 'scripts/Test-Workspace.ps1') -Root $fixture | Out-Null
    Add-TestResult -Name 'baseline-validates' -Passed $true -Evidence 'Fresh clone passes Test-Workspace.ps1.'

    $indexPath = Join-Path $fixture 'registry/INDEX.md'
    $indexBeforeBytes = [System.IO.File]::ReadAllBytes($indexPath)
    $indexBefore = [System.Text.Encoding]::UTF8.GetString($indexBeforeBytes)
    . (Join-Path $fixture 'scripts/Aiveo.Common.ps1')
    Update-AiveoIndex -Root $fixture
    $indexAfter = [System.IO.File]::ReadAllText($indexPath, [System.Text.Encoding]::UTF8)
    $normalizedIndexBefore = $indexBefore -replace "`r`n", "`n"
    $normalizedIndexAfter = $indexAfter -replace "`r`n", "`n"
    Add-TestResult -Name 'index-regeneration-is-stable' -Passed ($normalizedIndexAfter -eq $normalizedIndexBefore) -Evidence 'Regenerating the derived index does not create presentation-only drift.'
    [System.IO.File]::WriteAllBytes($indexPath, $indexBeforeBytes)

    $installerText = [System.IO.File]::ReadAllText((Join-Path $fixture 'scripts/Install-LocalIntegration.ps1'), [System.Text.Encoding]::UTF8)
    Add-TestResult -Name 'installer-uses-configured-root' -Passed ($installerText -notmatch '(?i)d:\\wzy\\video') -Evidence 'Installer derives global routing and TOML project identity from -Root.'

    $sourcePath = Join-Path $testRoot 'sample-prompt.md'
    [System.IO.File]::WriteAllText($sourcePath, "A cinematic tracking shot through rain.`n", [System.Text.UTF8Encoding]::new($false))
    $intakeJson = & (Join-Path $fixture 'scripts/New-PromptIntake.ps1') -Root $fixture -SourcePath $sourcePath -Title 'Rain Tracking Shot' -Domain aiveo -SuggestedCategory shot -AsJson
    $intake = $intakeJson | ConvertFrom-Json
    Add-TestResult -Name 'intake-branch-created' -Passed ($intake.branch -like 'intake/prompt/*') -Evidence $intake.branch
    Add-TestResult -Name 'intake-is-pending' -Passed ($intake.status -eq 'pending-user-approval') -Evidence $intake.status
    Add-TestResult -Name 'intake-commit-is-clean' -Passed (@(Invoke-TestGit -Arguments @('status', '--porcelain')).Count -eq 0) -Evidence 'Intake script committed its record.'

    $approvalDenied = $false
    try {
        & (Join-Path $fixture 'scripts/Approve-Prompt.ps1') -Root $fixture -Id $intake.id -Category shot 2>$null | Out-Null
    }
    catch {
        $approvalDenied = $true
    }
    Add-TestResult -Name 'approval-gate-rejects-missing-user-approval' -Passed $approvalDenied -Evidence 'Approve-Prompt refused the call without -UserApproved.'

    $approvalJson = & (Join-Path $fixture 'scripts/Approve-Prompt.ps1') -Root $fixture -Id $intake.id -Category shot -UserApproved -AsJson
    $approval = $approvalJson | ConvertFrom-Json
    Add-TestResult -Name 'promotion-branch-created' -Passed ($approval.branch -like 'promote/prompt/*') -Evidence $approval.branch
    Add-TestResult -Name 'approval-receipt-created' -Passed (Test-Path -LiteralPath (Join-Path $fixture $approval.approval_receipt)) -Evidence $approval.approval_receipt
    Add-TestResult -Name 'approved-target-created' -Passed (Test-Path -LiteralPath (Join-Path $fixture ($approval.target -replace '/', '\'))) -Evidence $approval.target
    & (Join-Path $fixture 'scripts/Test-Workspace.ps1') -Root $fixture | Out-Null

    [void](Invoke-TestGit -Arguments @('switch', 'main'))
    $dummyDir = Join-Path $fixture 'skills/test-retirable-skill'
    New-Item -ItemType Directory -Path $dummyDir -Force | Out-Null
    $dummySkill = @"
---
name: test-retirable-skill
description: Use for the isolated lifecycle fixture only.
---

# Test Retirable Skill

Fixture content.
"@
    [System.IO.File]::WriteAllText((Join-Path $dummyDir 'SKILL.md'), $dummySkill.Trim() + [Environment]::NewLine, [System.Text.UTF8Encoding]::new($false))
    [void](Invoke-TestGit -Arguments @('add', 'skills/test-retirable-skill/SKILL.md'))
    [void](Invoke-TestGit -Arguments @('commit', '-m', 'test: add lifecycle fixture skill'))

    $modifyJson = & (Join-Path $fixture 'scripts/New-SkillChange.ps1') -Root $fixture -Name test-retirable-skill -Action modify -Reason 'exercise modify branch' -AsJson
    $modify = $modifyJson | ConvertFrom-Json
    Add-TestResult -Name 'skill-modify-branch-created' -Passed ($modify.branch -like 'skill/modify/*') -Evidence $modify.branch
    Add-TestResult -Name 'skill-change-record-created' -Passed (Test-Path -LiteralPath (Join-Path $fixture ($modify.record -replace '/', '\'))) -Evidence $modify.record
    [void](Invoke-TestGit -Arguments @('add', 'governance/changes/skills'))
    [void](Invoke-TestGit -Arguments @('commit', '-m', 'test: commit modify lifecycle record'))
    [void](Invoke-TestGit -Arguments @('switch', 'main'))

    $deleteDenied = $false
    try {
        & (Join-Path $fixture 'scripts/New-SkillChange.ps1') -Root $fixture -Name test-retirable-skill -Action delete -Reason 'exercise deletion gate' 2>$null | Out-Null
    }
    catch {
        $deleteDenied = $true
    }
    Add-TestResult -Name 'delete-gate-requires-approval' -Passed $deleteDenied -Evidence 'Delete was rejected without -UserApproved.'

    $deleteJson = & (Join-Path $fixture 'scripts/New-SkillChange.ps1') -Root $fixture -Name test-retirable-skill -Action delete -Reason 'approved fixture retirement' -UserApproved -AsJson
    $delete = $deleteJson | ConvertFrom-Json
    Add-TestResult -Name 'skill-delete-branch-created' -Passed ($delete.branch -like 'skill/delete/*') -Evidence $delete.branch
    Add-TestResult -Name 'skill-tombstone-created' -Passed (Test-Path -LiteralPath (Join-Path $fixture 'governance/tombstones/skills/test-retirable-skill.json')) -Evidence 'Tombstone exists.'
    Add-TestResult -Name 'live-skill-retired' -Passed (-not (Test-Path -LiteralPath (Join-Path $fixture 'skills/test-retirable-skill'))) -Evidence 'Live directory was moved only after explicit test approval.'

    & (Join-Path $fixture 'scripts/Invoke-AiveoMaintenance.ps1') -Root $fixture -Mode DryRun | Out-Null
    Add-TestResult -Name 'maintenance-dry-run-passes' -Passed $true -Evidence 'Dry-run skipped network and completed validation.'

    $passed = @($assertions | Where-Object passed).Count
    [pscustomobject]@{
        result = 'PASS'
        passed = $passed
        total = $assertions.Count
        assertions = @($assertions)
    } | ConvertTo-Json -Depth 6
}
finally {
    if (Test-Path -LiteralPath $testRoot) {
        $resolved = [System.IO.Path]::GetFullPath($testRoot)
        $tempBase = [System.IO.Path]::GetFullPath([System.IO.Path]::GetTempPath())
        if ($resolved.StartsWith($tempBase, [System.StringComparison]::OrdinalIgnoreCase) -and (Split-Path -Leaf $resolved) -like 'aiveo-tests-*') {
            Remove-Item -LiteralPath $resolved -Recurse -Force
        }
    }
}
