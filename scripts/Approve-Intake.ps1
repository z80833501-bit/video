[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Id,
    [ValidateSet('aiveo', 'aigc', 'shared')][string]$Domain,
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
if ($sourceBranch -notmatch '^intake/(?<kind>prompt|workflow|skill|asset)/(?<id>.+)$') {
    throw "Approval must run from the matching intake branch. Current branch: $sourceBranch"
}

$branchKind = $Matches['kind']
$branchId = $Matches['id']
if ($branchId -ne $Id) {
    throw "Approval ID '$Id' does not match intake branch ID '$branchId'."
}
if ($branchKind -eq 'skill') {
    throw 'Skill candidates cannot be activated directly. Review the package, return to main, then use skill-change -Action create and rebuild it on the governed Skill branch.'
}

$kindDirectory = @{
    prompt = 'prompts'
    workflow = 'workflows'
    asset = 'assets'
}[$branchKind]
$intakeDir = Join-Path $repoRoot "intake/$kindDirectory/$Id"
$recordPath = Join-Path $intakeDir 'record.json'
if (-not (Test-Path -LiteralPath $recordPath)) { throw "Intake record not found: $Id" }
$record = Read-AiveoJson -Path $recordPath
if ($record.status -ne 'pending-user-approval') { throw "Intake is not pending approval: $($record.status)" }
if ($record.kind -ne $branchKind) { throw "Intake kind '$($record.kind)' does not match branch kind '$branchKind'." }
if (-not $Domain) { $Domain = $record.domain }
if (-not $Category) { $Category = $record.suggested_category }

$sourceFile = Resolve-AiveoRepositoryPath -Root $repoRoot -RelativePath $record.source_file
if (-not (Test-Path -LiteralPath $sourceFile -PathType Leaf)) { throw "Recorded source is missing: $($record.source_file)" }
$actualHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $sourceFile).Hash.ToLowerInvariant()
if ($actualHash -ne $record.sha256) { throw 'Recorded source hash changed after intake; create a new intake record.' }

$now = [DateTimeOffset]::UtcNow
$slug = ConvertTo-AiveoSlug -Value $record.title
$branch = "promote/$branchKind/$Id"
[void](New-AiveoBranch -Root $repoRoot -Name $branch -AllowedSourcePatterns @("intake/$branchKind/*"))

$extension = [System.IO.Path]::GetExtension($sourceFile)
$targetRelative = switch ($branchKind) {
    'prompt' {
        if ($extension.ToLowerInvariant() -in @('.md', '.txt', '.json', '.yaml', '.yml')) {
            "prompts/approved/$Domain/$Category/$slug$extension"
        }
        else {
            "materials/approved/$Domain/$Category/$Id/$([System.IO.Path]::GetFileName($sourceFile))"
        }
    }
    'workflow' { "workflows/$Domain/$slug$extension" }
    'asset' { "assets/$Domain/$Id/$([System.IO.Path]::GetFileName($sourceFile))" }
}
$targetPath = Resolve-AiveoRepositoryPath -Root $repoRoot -RelativePath $targetRelative
if (Test-Path -LiteralPath $targetPath) { throw "Approved target already exists: $targetRelative" }
New-Item -ItemType Directory -Path (Split-Path -Parent $targetPath) -Force | Out-Null
Copy-Item -LiteralPath $sourceFile -Destination $targetPath

$archiveDir = Join-Path $repoRoot "governance/approvals/$kindDirectory/$Id"
if (Test-Path -LiteralPath $archiveDir) { throw "Approval receipt already exists: $archiveDir" }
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
    id = "$branchKind`:$Id"
    kind = $branchKind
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

$targetRoot = ($targetRelative -split '/')[0]
$stagePaths = @('intake', 'governance/approvals', 'registry', $targetRoot) | Select-Object -Unique
Invoke-AiveoGit -Root $repoRoot -Arguments (@('add', '-A', '--') + $stagePaths)
Invoke-AiveoGit -Root $repoRoot -Arguments @('commit', '-m', "promote($branchKind): approve $slug as $Domain/$Category")

$result = [ordered]@{
    id = $Id
    kind = $branchKind
    status = 'approved-on-promotion-branch'
    branch = $branch
    target = $targetRelative
    approval_receipt = Get-AiveoRelativePath -Root $repoRoot -Path $receiptPath
    next = '.\aiveo.cmd validate'
}
if ($AsJson) { $result | ConvertTo-Json -Depth 6 } else { [pscustomobject]$result | Format-List }
