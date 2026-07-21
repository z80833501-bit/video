[CmdletBinding(DefaultParameterSetName = 'File')]
param(
    [Parameter(Mandatory = $true, ParameterSetName = 'File')][string]$SourcePath,
    [Parameter(Mandatory = $true, ParameterSetName = 'Text')][string]$Text,
    [Parameter(Mandatory = $true)][string]$Title,
    [ValidateSet('prompt', 'workflow', 'skill', 'asset')][string]$Kind = 'prompt',
    [ValidateSet('aiveo', 'aigc', 'shared')][string]$Domain = 'shared',
    [ValidateSet('ideation', 'story', 'shot', 'character', 'style', 'audio', 'post-production', 'general')]
    [string]$SuggestedCategory = 'general',
    [string]$SourceNote = 'user-provided',
    [string]$Root,
    [switch]$AsJson
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
$repoRoot = Get-AiveoRoot -Root $Root
Assert-AiveoRepository -Root $repoRoot
if ((Get-AiveoBranch -Root $repoRoot) -ne 'main') {
    throw 'New intake must start from a clean main branch.'
}

if ($PSCmdlet.ParameterSetName -eq 'File') {
    $sourceItem = Get-Item -LiteralPath $SourcePath -ErrorAction Stop
    if ($sourceItem.PSIsContainer) { throw 'SourcePath must be a file.' }
    $extension = $sourceItem.Extension
}
else {
    $extension = '.md'
}

$now = [DateTimeOffset]::UtcNow
$stamp = $now.ToString('yyyyMMdd-HHmmss')
$slug = ConvertTo-AiveoSlug -Value $Title
$id = "$stamp-$slug"
$branch = "intake/$Kind/$id"
[void](New-AiveoBranch -Root $repoRoot -Name $branch -AllowedSourcePatterns @('main'))

$kindDirectory = @{
    prompt = 'prompts'
    workflow = 'workflows'
    skill = 'skills'
    asset = 'assets'
}[$Kind]
$intakeDir = Join-Path $repoRoot "intake/$kindDirectory/$id"
New-Item -ItemType Directory -Path $intakeDir -Force | Out-Null
$sourceName = "source$extension"
$targetSource = Join-Path $intakeDir $sourceName
if ($PSCmdlet.ParameterSetName -eq 'File') {
    Copy-Item -LiteralPath $sourceItem.FullName -Destination $targetSource
}
else {
    Write-AiveoUtf8 -Path $targetSource -Content ($Text.TrimEnd() + [Environment]::NewLine)
}

$hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $targetSource).Hash.ToLowerInvariant()
$suggestedTarget = switch ($Kind) {
    'prompt' { "prompts/approved/$Domain/$SuggestedCategory/$slug$extension" }
    'workflow' { "workflows/$Domain/$slug$extension" }
    'asset' { "assets/$Domain/$id/$sourceName" }
    'skill' { "skills/$slug/" }
}
$record = [ordered]@{
    schema_version = 1
    id = $id
    title = $Title
    kind = $Kind
    domain = $Domain
    suggested_category = $SuggestedCategory
    status = 'pending-user-approval'
    source_note = $SourceNote
    source_file = Get-AiveoRelativePath -Root $repoRoot -Path $targetSource
    sha256 = $hash
    created_at = $now.ToString('o')
    created_by = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    suggested_target = $suggestedTarget
    approval = $null
}
Write-AiveoJson -Path (Join-Path $intakeDir 'record.json') -Value $record

$readmeLines = @(
    "# $Title",
    '',
    '- Status: pending-user-approval',
    "- Domain: $Domain",
    "- Suggested category: $SuggestedCategory",
    "- Source: $sourceName",
    "- SHA-256: $hash",
    '',
    'This record is captured but is not approved as active library content.'
)
Write-AiveoUtf8 -Path (Join-Path $intakeDir 'README.md') -Content (($readmeLines -join [Environment]::NewLine) + [Environment]::NewLine)

Invoke-AiveoGit -Root $repoRoot -Arguments @('add', '--', "intake/$kindDirectory/$id")
Invoke-AiveoGit -Root $repoRoot -Arguments @('commit', '-m', "intake($Kind): record $slug for approval")

$result = [ordered]@{
    id = $id
    kind = $Kind
    status = 'pending-user-approval'
    branch = $branch
    record = "intake/$kindDirectory/$id/record.json"
    sha256 = $hash
    next = if ($Kind -eq 'skill') { 'Review and rebuild this candidate through skill-change after explicit user approval; packages are never activated directly.' } else { ".\aiveo.cmd approve -Id $id -Category $SuggestedCategory -UserApproved" }
}
if ($AsJson) { $result | ConvertTo-Json -Depth 6 } else { [pscustomobject]$result | Format-List }
