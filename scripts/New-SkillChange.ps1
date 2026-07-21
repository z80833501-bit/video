[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][ValidatePattern('^[a-z0-9]+(?:-[a-z0-9]+)*$')][string]$Name,
    [Parameter(Mandatory = $true)][ValidateSet('create', 'modify', 'delete')][string]$Action,
    [Parameter(Mandatory = $true)][string]$Reason,
    [string]$Replacement,
    [switch]$UserApproved,
    [string]$Root,
    [switch]$AsJson
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
$repoRoot = Get-AiveoRoot -Root $Root
Assert-AiveoRepository -Root $repoRoot
if ((Get-AiveoBranch -Root $repoRoot) -ne 'main') {
    throw 'Skill lifecycle changes must start from a clean main branch.'
}
if ($Action -eq 'delete' -and -not $UserApproved) {
    throw 'Deleting a skill requires explicit user approval and the -UserApproved switch.'
}

$skillDir = Join-Path $repoRoot "skills/$Name"
if ($Action -eq 'create' -and (Test-Path -LiteralPath $skillDir)) { throw "Skill already exists: $Name" }
if ($Action -in @('modify', 'delete') -and -not (Test-Path -LiteralPath (Join-Path $skillDir 'SKILL.md'))) {
    throw "Skill does not exist: $Name"
}

$now = [DateTimeOffset]::UtcNow
$stamp = $now.ToString('yyyyMMdd-HHmmss')
$branch = "skill/$Action/$Name-$stamp"
[void](New-AiveoBranch -Root $repoRoot -Name $branch -AllowedSourcePatterns @('main'))

$references = @()
if ($Action -eq 'delete') {
    $matches = @((Invoke-AiveoGit -Root $repoRoot -Arguments @('grep', '-n', '-I', '-e', $Name, '--', '.', ':(exclude)archive/**', ':(exclude)governance/tombstones/**') -AllowedExitCodes @(0, 1) -PassThru))
    $references = @($matches)
}

$recordRelative = "governance/changes/skills/$stamp-$Action-$Name.json"
$record = [ordered]@{
    schema_version = 1
    skill = $Name
    action = $Action
    reason = $Reason
    replacement = if ($Replacement) { $Replacement } else { $null }
    branch = $branch
    created_at = $now.ToString('o')
    status = 'prepared'
    explicit_user_approval = [bool]$UserApproved
    references_to_review = $references
}
Write-AiveoJson -Path (Join-Path $repoRoot ($recordRelative -replace '/', '\')) -Value $record

if ($Action -eq 'create') {
    $description = "TODO: describe when to use $Name and what outcome it provides."
    $scaffold = @"
---
name: $Name
description: $description
---

# $Name

Define the purpose, ordered workflow, safety boundaries, and final output contract before committing this skill.
"@
    Write-AiveoUtf8 -Path (Join-Path $skillDir 'SKILL.md') -Content ($scaffold.Trim() + [Environment]::NewLine)
}
elseif ($Action -eq 'delete') {
    $archiveRelative = "archive/skills/$Name/$stamp"
    $archivePath = Join-Path $repoRoot ($archiveRelative -replace '/', '\')
    New-Item -ItemType Directory -Path (Split-Path -Parent $archivePath) -Force | Out-Null
    Move-Item -LiteralPath $skillDir -Destination $archivePath

    $lastCommit = ((Invoke-AiveoGit -Root $repoRoot -Arguments @('log', '-1', '--format=%H', '--', "skills/$Name") -PassThru) -join '').Trim()
    $tombstone = [ordered]@{
        schema_version = 1
        skill = $Name
        retired_at = $now.ToString('o')
        reason = $Reason
        replacement = if ($Replacement) { $Replacement } else { $null }
        last_live_commit = $lastCommit
        archive_path = $archiveRelative
        references_to_review = $references
        approved_by_user = $true
    }
    Write-AiveoJson -Path (Join-Path $repoRoot "governance/tombstones/skills/$Name.json") -Value $tombstone

    $catalog = Get-AiveoCatalog -Root $repoRoot
    foreach ($entry in @($catalog.entries | Where-Object { $_.kind -eq 'skill' -and $_.name -eq $Name })) {
        $entry.status = 'retired'
        $entry.path = "$archiveRelative/SKILL.md"
    }
    $catalog.updated_at = $now.ToString('o')
    Write-AiveoJson -Path (Join-Path $repoRoot 'registry/catalog.json') -Value $catalog
    Update-AiveoIndex -Root $repoRoot
}

$result = [ordered]@{
    skill = $Name
    action = $Action
    branch = $branch
    record = $recordRelative
    status = if ($Action -eq 'delete') { 'retired-in-working-tree-pending-validation' } else { 'prepared-for-editing' }
    references_to_review = $references.Count
    next = 'Complete the skill change, run .\aiveo.cmd validate, then commit on this branch.'
}
if ($AsJson) { $result | ConvertTo-Json -Depth 6 } else { [pscustomobject]$result | Format-List }
