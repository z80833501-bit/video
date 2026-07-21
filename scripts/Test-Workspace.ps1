[CmdletBinding()]
param(
    [string]$Root,
    [switch]$AsJson
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
$repoRoot = Get-AiveoRoot -Root $Root
$errors = [System.Collections.Generic.List[string]]::new()
$warnings = [System.Collections.Generic.List[string]]::new()

foreach ($relative in @(
    'AGENTS.md',
    'README.md',
    'docs/GOVERNANCE.md',
    'meta/AIVEO-AIGC-META-PROMPT.md',
    'registry/catalog.json',
    'registry/INDEX.md',
    'scripts/aiveo.ps1',
    'skills/aiveo-aigc-neat-freak/SKILL.md'
)) {
    if (-not (Test-Path -LiteralPath (Join-Path $repoRoot $relative))) {
        $errors.Add("Missing required path: $relative")
    }
}

$catalog = $null
try {
    $catalog = Get-AiveoCatalog -Root $repoRoot
    if ($catalog.schema_version -ne 1) { $errors.Add('registry/catalog.json schema_version must be 1') }
    $ids = @($catalog.entries | ForEach-Object { $_.id })
    $duplicateIds = @($ids | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name)
    foreach ($id in $duplicateIds) { $errors.Add("Duplicate registry id: $id") }
    foreach ($entry in @($catalog.entries)) {
        if ($entry.status -in @('active', 'approved')) {
            $target = Join-Path $repoRoot ($entry.path -replace '/', '\')
            if (-not (Test-Path -LiteralPath $target)) {
                $errors.Add("Registry path does not exist for $($entry.id): $($entry.path)")
            }
        }
    }
}
catch {
    $errors.Add("Invalid registry/catalog.json: $($_.Exception.Message)")
}

$skillFiles = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'skills') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $candidate = Join-Path $_.FullName 'SKILL.md'
    if (Test-Path -LiteralPath $candidate) { Get-Item -LiteralPath $candidate }
})
foreach ($skillFile in $skillFiles) {
    $content = Read-AiveoUtf8 -Path $skillFile.FullName
    $frontmatter = [regex]::Match($content, '(?s)\A---\r?\n(?<yaml>.*?)\r?\n---')
    if (-not $frontmatter.Success) {
        $errors.Add("Missing YAML frontmatter: $($skillFile.FullName)")
        continue
    }
    $yaml = $frontmatter.Groups['yaml'].Value
    $nameMatch = [regex]::Match($yaml, '(?m)^name:\s*(?<value>[^\r\n]+)')
    $descriptionMatch = [regex]::Match($yaml, '(?m)^description:\s*(?<value>.*)')
    if (-not $nameMatch.Success) { $errors.Add("Missing skill name: $($skillFile.FullName)") }
    if (-not $descriptionMatch.Success) { $errors.Add("Missing skill description: $($skillFile.FullName)") }
    if ($nameMatch.Success) {
        $declared = $nameMatch.Groups['value'].Value.Trim(' ', '"', "'")
        if ($declared -ne $skillFile.Directory.Name) {
            $errors.Add("Skill directory/name mismatch: $($skillFile.Directory.Name) != $declared")
        }
        if ($declared -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$') {
            $errors.Add("Skill name is not lowercase kebab-case: $declared")
        }
    }
}

$parseTargets = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'scripts') -Filter '*.ps1' -File)
foreach ($scriptFile in $parseTargets) {
    $tokens = $null
    $parseErrors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($scriptFile.FullName, [ref]$tokens, [ref]$parseErrors)
    foreach ($parseError in @($parseErrors)) {
        $errors.Add("PowerShell parse error in $($scriptFile.Name): $($parseError.Message)")
    }
}

try {
    $branch = Get-AiveoBranch -Root $repoRoot
    if ($branch -eq 'main') {
        $pendingFiles = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'intake') -Recurse -File -ErrorAction SilentlyContinue)
        if ($pendingFiles.Count -gt 0) {
            $errors.Add('Pending intake files must not exist on main')
        }
    }
}
catch {
    $errors.Add("Git branch check failed: $($_.Exception.Message)")
    $branch = '<unknown>'
}

try {
    Invoke-AiveoGit -Root $repoRoot -Arguments @('diff', '--check')
}
catch {
    $errors.Add($_.Exception.Message)
}

$result = [ordered]@{
    ok = ($errors.Count -eq 0)
    root = $repoRoot
    branch = $branch
    skills_checked = $skillFiles.Count
    registry_entries = if ($catalog) { @($catalog.entries).Count } else { 0 }
    errors = @($errors)
    warnings = @($warnings)
}

if ($AsJson) {
    $result | ConvertTo-Json -Depth 8
}
else {
    "AIVEO workspace validation: $(if ($result.ok) { 'PASS' } else { 'FAIL' })"
    "Root: $repoRoot"
    "Branch: $branch"
    "Skills checked: $($result.skills_checked)"
    "Registry entries: $($result.registry_entries)"
    foreach ($message in $errors) { "ERROR: $message" }
    foreach ($message in $warnings) { "WARNING: $message" }
}

if (-not $result.ok) {
    throw 'AIVEO workspace validation failed.'
}
