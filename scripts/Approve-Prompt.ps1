[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Id,
    [ValidateSet('aiveo', 'aigc', 'shared')][string]$Domain,
    [Parameter(Mandatory = $true)]
    [ValidateSet('ideation', 'story', 'shot', 'character', 'style', 'audio', 'post-production', 'general')]
    [string]$Category,
    [string]$ApprovedBy = 'user',
    [Parameter(Mandatory = $true)][switch]$UserApproved,
    [string]$Root,
    [switch]$AsJson
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
if (-not $UserApproved) {
    throw 'Promotion requires explicit user approval in the current conversation and the -UserApproved switch.'
}

$repoRoot = Get-AiveoRoot -Root $Root
Assert-AiveoRepository -Root $repoRoot
$sourceBranch = Get-AiveoBranch -Root $repoRoot
if ($sourceBranch -notlike 'intake/prompt/*') {
    throw "Approval must run from the matching intake branch. Current branch: $sourceBranch"
}

$intakeDir = Join-Path $repoRoot "intake/prompts/$Id"
$recordPath = Join-Path $intakeDir 'record.json'
if (-not (Test-Path -LiteralPath $recordPath)) { throw "Intake record not found: $Id" }
$record = Read-AiveoJson -Path $recordPath
if ($record.status -ne 'pending-user-approval') { throw "Intake is not pending approval: $($record.status)" }
if ($record.kind -ne 'prompt') { throw "Approve-Prompt only promotes prompt records. This intake is kind '$($record.kind)'." }
if (-not $Domain) { $Domain = $record.domain }

$sourceFile = Join-Path $repoRoot ($record.source_file -replace '/', '\')
if (-not (Test-Path -LiteralPath $sourceFile)) { throw "Recorded source is missing: $($record.source_file)" }
$actualHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $sourceFile).Hash.ToLowerInvariant()
if ($actualHash -ne $record.sha256) { throw 'Recorded source hash changed after intake; create a new intake record.' }

$now = [DateTimeOffset]::UtcNow
$slug = ConvertTo-AiveoSlug -Value $record.title
$branch = "promote/prompt/$Id"
[void](New-AiveoBranch -Root $repoRoot -Name $branch -AllowedSourcePatterns @('intake/prompt/*'))

$extension = [System.IO.Path]::GetExtension($sourceFile)
$textExtensions = @('.md', '.txt', '.json', '.yaml', '.yml')
if ($extension.ToLowerInvariant() -in $textExtensions) {
    $targetRelative = "prompts/approved/$Domain/$Category/$slug$extension"
}
else {
    $targetRelative = "materials/approved/$Domain/$Category/$Id/$([System.IO.Path]::GetFileName($sourceFile))"
}
$targetPath = Join-Path $repoRoot ($targetRelative -replace '/', '\')
$targetParent = Split-Path -Parent $targetPath
New-Item -ItemType Directory -Path $targetParent -Force | Out-Null
Copy-Item -LiteralPath $sourceFile -Destination $targetPath

$archiveDir = Join-Path $repoRoot "governance/approvals/prompts/$Id"
New-Item -ItemType Directory -Path (Split-Path -Parent $archiveDir) -Force | Out-Null
Move-Item -LiteralPath $intakeDir -Destination $archiveDir

$receiptPath = Join-Path $archiveDir 'record.json'
$receipt = Read-AiveoJson -Path $receiptPath
$receipt.status = 'approved'
$receipt.domain = $Domain
$receipt.suggested_category = $Category
$receipt.suggested_target = $targetRelative
$receipt.approval = [ordered]@{
    approved_by = $ApprovedBy
    approved_at = $now.ToString('o')
    explicit_user_approval = $true
    source_sha256 = $actualHash
}
Write-AiveoJson -Path $receiptPath -Value $receipt

$catalog = Get-AiveoCatalog -Root $repoRoot
$newEntry = [pscustomobject]@{
    id = "prompt:$Id"
    kind = 'prompt'
    domain = $Domain
    category = $Category
    name = $record.title
    status = 'approved'
    path = $targetRelative
    source_sha256 = $actualHash
    approved_at = $now.ToString('o')
}
$catalog.entries = @($catalog.entries | Where-Object { $_.id -ne $newEntry.id }) + @($newEntry)
$catalog.updated_at = $now.ToString('o')
Write-AiveoJson -Path (Join-Path $repoRoot 'registry/catalog.json') -Value $catalog
Update-AiveoIndex -Root $repoRoot

$stagePaths = @('intake', 'prompts', 'governance/approvals', 'registry')
if (Test-Path -LiteralPath (Join-Path $repoRoot 'materials')) { $stagePaths += 'materials' }
Invoke-AiveoGit -Root $repoRoot -Arguments (@('add', '-A', '--') + $stagePaths)
Invoke-AiveoGit -Root $repoRoot -Arguments @('commit', '-m', "promote(prompt): approve $slug as $Domain/$Category")

$result = [ordered]@{
    id = $Id
    status = 'approved-on-promotion-branch'
    branch = $branch
    target = $targetRelative
    approval_receipt = Get-AiveoRelativePath -Root $repoRoot -Path $receiptPath
    next = '.\aiveo.cmd validate'
}
if ($AsJson) { $result | ConvertTo-Json -Depth 6 } else { [pscustomobject]$result | Format-List }
