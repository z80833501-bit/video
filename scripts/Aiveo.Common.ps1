Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-AiveoRoot {
    param([string]$Root)

    if (-not [string]::IsNullOrWhiteSpace($Root)) {
        return [System.IO.Path]::GetFullPath($Root)
    }

    if (-not [string]::IsNullOrWhiteSpace($env:AIVEO_HOME)) {
        return [System.IO.Path]::GetFullPath($env:AIVEO_HOME)
    }

    return [System.IO.Path]::GetFullPath((Split-Path -Parent $PSScriptRoot))
}

function Assert-AiveoRepository {
    param([Parameter(Mandatory = $true)][string]$Root)

    foreach ($relative in @('.git', 'AGENTS.md', 'registry/catalog.json')) {
        $path = Join-Path $Root $relative
        if (-not (Test-Path -LiteralPath $path)) {
            throw "AIVEO repository check failed: missing $relative under $Root"
        }
    }
}

function ConvertTo-AiveoSlug {
    param([Parameter(Mandatory = $true)][string]$Value)

    $slug = $Value.ToLowerInvariant()
    $slug = [regex]::Replace($slug, '[^a-z0-9]+', '-')
    $slug = $slug.Trim('-')
    if ([string]::IsNullOrWhiteSpace($slug)) {
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($Value)
        $hash = [System.Security.Cryptography.SHA256]::Create()
        try {
            $digest = ($hash.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
        }
        finally {
            $hash.Dispose()
        }
        $slug = "item-$($digest.Substring(0, 10))"
    }
    return $slug
}

function Write-AiveoUtf8 {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content
    )

    $parent = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

function Read-AiveoUtf8 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
}

function Read-AiveoJson {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Read-AiveoUtf8 -Path $Path) | ConvertFrom-Json
}

function Write-AiveoJson {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]$Value,
        [int]$Depth = 12
    )

    $json = $Value | ConvertTo-Json -Depth $Depth
    Write-AiveoUtf8 -Path $Path -Content ($json + [Environment]::NewLine)
}

function Invoke-AiveoGit {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [int[]]$AllowedExitCodes = @(0),
        [switch]$PassThru
    )

    $gitExe = (Get-Command git.exe -ErrorAction Stop | Select-Object -First 1).Source
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $gitExe -C $Root @Arguments 2>&1)
        $exitCode = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($exitCode -notin $AllowedExitCodes) {
        throw "git $($Arguments -join ' ') failed:`n$($output -join [Environment]::NewLine)"
    }
    if ($PassThru) {
        return $output
    }
}

function Get-AiveoBranch {
    param([Parameter(Mandatory = $true)][string]$Root)
    return ((Invoke-AiveoGit -Root $Root -Arguments @('branch', '--show-current') -PassThru) -join '').Trim()
}

function Assert-AiveoCleanWorktree {
    param([Parameter(Mandatory = $true)][string]$Root)
    $status = @((Invoke-AiveoGit -Root $Root -Arguments @('status', '--porcelain') -PassThru))
    if ($status.Count -gt 0) {
        throw "The repository must be clean before changing branches. Current changes:`n$($status -join [Environment]::NewLine)"
    }
}

function New-AiveoBranch {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Name,
        [string[]]$AllowedSourcePatterns = @('main')
    )

    Assert-AiveoCleanWorktree -Root $Root
    $source = Get-AiveoBranch -Root $Root
    $allowed = $false
    foreach ($pattern in $AllowedSourcePatterns) {
        if ($source -like $pattern) {
            $allowed = $true
            break
        }
    }
    if (-not $allowed) {
        throw "Branch '$source' is not an allowed source for '$Name'. Allowed: $($AllowedSourcePatterns -join ', ')"
    }

    $existing = @((Invoke-AiveoGit -Root $Root -Arguments @('branch', '--list', $Name) -PassThru))
    if ($existing.Count -gt 0 -and -not [string]::IsNullOrWhiteSpace(($existing -join ''))) {
        throw "Branch already exists: $Name"
    }
    Invoke-AiveoGit -Root $Root -Arguments @('switch', '-c', $Name)
    return $Name
}

function Get-AiveoRelativePath {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Path
    )

    $rootFull = [System.IO.Path]::GetFullPath($Root).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $pathFull = [System.IO.Path]::GetFullPath($Path)
    if (-not $pathFull.StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Path is outside the AIVEO repository: $pathFull"
    }
    return $pathFull.Substring($rootFull.Length).Replace('\', '/')
}

function Resolve-AiveoRepositoryPath {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$RelativePath
    )

    if ([string]::IsNullOrWhiteSpace($RelativePath)) {
        throw 'Repository-relative path cannot be empty.'
    }
    if ([System.IO.Path]::IsPathRooted($RelativePath)) {
        throw "Repository path must be relative: $RelativePath"
    }

    $rootFull = [System.IO.Path]::GetFullPath($Root).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
    $pathFull = [System.IO.Path]::GetFullPath((Join-Path $Root ($RelativePath -replace '/', '\')))
    if (-not $pathFull.StartsWith($rootFull, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Repository path escapes the workspace: $RelativePath"
    }
    return $pathFull
}

function Get-AiveoCatalog {
    param([Parameter(Mandatory = $true)][string]$Root)
    return Read-AiveoJson -Path (Join-Path $Root 'registry/catalog.json')
}

function Get-AiveoIndexContent {
    param([Parameter(Mandatory = $true)][string]$Root)

    $catalog = Get-AiveoCatalog -Root $Root
    $lines = @(
        '# Flat Context Index',
        '',
        'Generated from `registry/catalog.json`. Load only entries needed for the current task.',
        '',
        '| Kind | Domain | Category | Name | Status | Path |',
        '|---|---|---|---|---|---|'
    )
    foreach ($entry in @($catalog.entries | Sort-Object kind, domain, category, name)) {
        $lines += "| $($entry.kind) | $($entry.domain) | $($entry.category) | $($entry.name) | $($entry.status) | ``$($entry.path)`` |"
    }
    return (($lines -join [Environment]::NewLine) + [Environment]::NewLine)
}

function Update-AiveoIndex {
    param([Parameter(Mandatory = $true)][string]$Root)

    Write-AiveoUtf8 -Path (Join-Path $Root 'registry/INDEX.md') -Content (Get-AiveoIndexContent -Root $Root)
}
