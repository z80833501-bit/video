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

    $entries = @($catalog.entries)
    $ids = @($entries | ForEach-Object { $_.id })
    foreach ($id in @($ids | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name)) {
        $errors.Add("Duplicate registry id: $id")
    }
    foreach ($path in @($entries | Group-Object path | Where-Object Count -gt 1 | ForEach-Object Name)) {
        $errors.Add("Duplicate registry path: $path")
    }

    $validKinds = @('prompt', 'workflow', 'skill', 'asset')
    $validDomains = @('aiveo', 'aigc', 'shared')
    $validStatuses = @('active', 'approved', 'retired')
    foreach ($entry in $entries) {
        foreach ($field in @('id', 'kind', 'domain', 'category', 'name', 'status', 'path')) {
            if ($field -notin $entry.PSObject.Properties.Name -or [string]::IsNullOrWhiteSpace([string]$entry.$field)) {
                $errors.Add("Registry entry '$($entry.id)' is missing $field")
            }
        }
        if ($entry.kind -notin $validKinds) { $errors.Add("Invalid registry kind for $($entry.id): $($entry.kind)") }
        if ($entry.domain -notin $validDomains) { $errors.Add("Invalid registry domain for $($entry.id): $($entry.domain)") }
        if ($entry.status -notin $validStatuses) { $errors.Add("Invalid registry status for $($entry.id): $($entry.status)") }
        if ([string]$entry.path -match '\\') { $errors.Add("Registry paths must use forward slashes for $($entry.id): $($entry.path)") }

        try {
            $target = Resolve-AiveoRepositoryPath -Root $repoRoot -RelativePath ([string]$entry.path)
            if ($entry.status -in $validStatuses -and -not (Test-Path -LiteralPath $target -PathType Leaf)) {
                $errors.Add("Registry path does not exist for $($entry.id): $($entry.path)")
            }
        }
        catch {
            $errors.Add("Invalid registry path for $($entry.id): $($_.Exception.Message)")
        }
    }

    $currentIndex = Read-AiveoUtf8 -Path (Join-Path $repoRoot 'registry/INDEX.md')
    $expectedIndex = Get-AiveoIndexContent -Root $repoRoot
    $normalizeNewlines = { param([string]$Value) $Value -replace "`r`n", "`n" }
    if ((& $normalizeNewlines $currentIndex) -ne (& $normalizeNewlines $expectedIndex)) {
        $errors.Add('registry/INDEX.md is stale; regenerate it from registry/catalog.json')
    }
}
catch {
    $errors.Add("Invalid registry/catalog.json: $($_.Exception.Message)")
}

$skillFiles = @(Get-ChildItem -LiteralPath (Join-Path $repoRoot 'skills') -Directory -ErrorAction SilentlyContinue | ForEach-Object {
    $candidate = Join-Path $_.FullName 'SKILL.md'
    if (Test-Path -LiteralPath $candidate) { Get-Item -LiteralPath $candidate }
})
$declaredSkills = @{}
foreach ($skillFile in $skillFiles) {
    $content = Read-AiveoUtf8 -Path $skillFile.FullName
    $frontmatter = [regex]::Match($content, '(?s)\A---\r?\n(?<yaml>.*?)\r?\n---')
    if (-not $frontmatter.Success) {
        $errors.Add("Missing YAML frontmatter: $($skillFile.FullName)")
        continue
    }

    $yaml = $frontmatter.Groups['yaml'].Value
    $nameMatch = [regex]::Match($yaml, '(?m)^name:\s*(?<value>[^\r\n]+)')
    $descriptionMatch = [regex]::Match($yaml, '(?m)^description:\s*(?<value>[^\r\n]*)')
    if (-not $nameMatch.Success) { $errors.Add("Missing skill name: $($skillFile.FullName)") }
    if (-not $descriptionMatch.Success -or [string]::IsNullOrWhiteSpace($descriptionMatch.Groups['value'].Value)) {
        $errors.Add("Missing skill description: $($skillFile.FullName)")
    }

    if ($nameMatch.Success) {
        $declared = $nameMatch.Groups['value'].Value.Trim(' ', '"', "'")
        $declaredSkills[$declared] = $skillFile
        if ($declared -ne $skillFile.Directory.Name) {
            $errors.Add("Skill directory/name mismatch: $($skillFile.Directory.Name) != $declared")
        }
        if ($declared -notmatch '^[a-z0-9]+(?:-[a-z0-9]+)*$') {
            $errors.Add("Skill name is not lowercase kebab-case: $declared")
        }

        if ($catalog) {
            $expectedPath = "skills/$declared/SKILL.md"
            $registryMatches = @($catalog.entries | Where-Object {
                $_.kind -eq 'skill' -and $_.status -eq 'active' -and $_.name -eq $declared -and $_.path -eq $expectedPath
            })
            if ($registryMatches.Count -ne 1) {
                $errors.Add("Active Skill must have exactly one matching registry entry: $declared")
            }
        }

        $evalPath = Join-Path $skillFile.Directory.FullName 'evals/evals.json'
        if (-not (Test-Path -LiteralPath $evalPath -PathType Leaf)) {
            $errors.Add("Active Skill is missing evals/evals.json: $declared")
        }
        else {
            try {
                $evalSet = Read-AiveoJson -Path $evalPath
                if ($evalSet.skill_name -ne $declared) { $errors.Add("Eval skill_name mismatch for $declared") }
                $evals = @($evalSet.evals)
                if ($evals.Count -eq 0) { $errors.Add("Eval set is empty for $declared") }
                foreach ($duplicateId in @($evals | Group-Object id | Where-Object Count -gt 1 | ForEach-Object Name)) {
                    $errors.Add("Duplicate eval id for ${declared}: $duplicateId")
                }
                foreach ($eval in $evals) {
                    if ([string]::IsNullOrWhiteSpace([string]$eval.prompt)) { $errors.Add("Eval $($eval.id) has no prompt for $declared") }
                    if ([string]::IsNullOrWhiteSpace([string]$eval.expected_output)) { $errors.Add("Eval $($eval.id) has no expected_output for $declared") }
                }
            }
            catch {
                $errors.Add("Invalid evals/evals.json for ${declared}: $($_.Exception.Message)")
            }
        }
    }

    foreach ($link in [regex]::Matches($content, '\]\((?<path>references/[^)#\s]+)')) {
        $referencePath = Join-Path $skillFile.Directory.FullName ($link.Groups['path'].Value -replace '/', '\')
        if (-not (Test-Path -LiteralPath $referencePath -PathType Leaf)) {
            $errors.Add("Missing Skill reference for $($skillFile.Directory.Name): $($link.Groups['path'].Value)")
        }
    }
}

if ($catalog) {
    foreach ($entry in @($catalog.entries | Where-Object { $_.kind -eq 'skill' -and $_.status -eq 'active' })) {
        if (-not $declaredSkills.ContainsKey([string]$entry.name)) {
            $errors.Add("Active registry Skill is missing from skills/: $($entry.name)")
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
        if ($pendingFiles.Count -gt 0) { $errors.Add('Pending intake files must not exist on main') }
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

if (-not $result.ok) { throw 'AIVEO workspace validation failed.' }
