[CmdletBinding()]
param(
    [string]$Root,
    [string]$CodexHome,
    [switch]$RegisterScheduledTask,
    [string]$TaskTime = '03:10'
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
$repoRoot = Get-AiveoRoot -Root $Root
Assert-AiveoRepository -Root $repoRoot
if ([string]::IsNullOrWhiteSpace($CodexHome)) {
    $CodexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $env:USERPROFILE '.codex' }
}
$CodexHome = [System.IO.Path]::GetFullPath($CodexHome)
$skillSource = Join-Path $repoRoot 'skills/aiveo-aigc-neat-freak'
$skillTarget = Join-Path $CodexHome 'skills/aiveo-aigc-neat-freak'
if (-not (Test-Path -LiteralPath (Join-Path $skillSource 'SKILL.md'))) {
    throw "Skill source is missing: $skillSource"
}

New-Item -ItemType Directory -Path (Split-Path -Parent $skillTarget) -Force | Out-Null
if (Test-Path -LiteralPath $skillTarget) {
    $existing = Get-Item -LiteralPath $skillTarget -Force
    $targetValues = @($existing.Target)
    $sameTarget = @($targetValues | Where-Object { $_ -and ([System.IO.Path]::GetFullPath($_) -eq [System.IO.Path]::GetFullPath($skillSource)) }).Count -gt 0
    if (-not $sameTarget) {
        throw "Codex skill target already exists and is not the managed junction: $skillTarget"
    }
}
else {
    New-Item -ItemType Junction -Path $skillTarget -Target $skillSource | Out-Null
}

[Environment]::SetEnvironmentVariable('AIVEO_HOME', $repoRoot, 'User')
$env:AIVEO_HOME = $repoRoot

$globalAgents = Join-Path $CodexHome 'AGENTS.md'
$existingAgents = if (Test-Path -LiteralPath $globalAgents) { Read-AiveoUtf8 -Path $globalAgents } else { '' }
$startMarker = '<!-- AIVEO-AIGC-MANAGED:START -->'
$endMarker = '<!-- AIVEO-AIGC-MANAGED:END -->'
$agentsPath = Join-Path $repoRoot 'AGENTS.md'
$indexPath = Join-Path $repoRoot 'registry/INDEX.md'
$routerPath = Join-Path $repoRoot 'aiveo.cmd'
$managedBlock = @'
{0}
# AIVEO / AIGC Default Routing

For AIVEO, AIGC, video generation, cinematic workflow, prompt-library, asset-planning, or related Skill lifecycle work, first read `{1}` and then `{2}`. Load only indexed files relevant to the task. Record new reusable content through `{3} intake`; never promote content or delete a Skill without explicit user approval in the current conversation.
{4}
'@ -f $startMarker, $agentsPath, $indexPath, $routerPath, $endMarker
$pattern = '(?s)' + [regex]::Escape($startMarker) + '.*?' + [regex]::Escape($endMarker)
if ($existingAgents -match $pattern) {
    $updatedAgents = [regex]::Replace($existingAgents, $pattern, $managedBlock.Trim())
}
else {
    $updatedAgents = ($existingAgents.TrimEnd() + [Environment]::NewLine + [Environment]::NewLine + $managedBlock.Trim()).TrimStart()
}
Write-AiveoUtf8 -Path $globalAgents -Content ($updatedAgents.TrimEnd() + [Environment]::NewLine)

$configPath = Join-Path $CodexHome 'config.toml'
if (Test-Path -LiteralPath $configPath) {
    $config = Read-AiveoUtf8 -Path $configPath
    $tomlProjectPath = $repoRoot.Replace('\', '/').ToLowerInvariant()
    $projectHeader = "[projects.'$tomlProjectPath']"
    if ($config -notmatch [regex]::Escape($projectHeader)) {
        $addition = "$projectHeader$([Environment]::NewLine)trust_level = `"trusted`""
        Write-AiveoUtf8 -Path $configPath -Content ($config.TrimEnd() + [Environment]::NewLine + [Environment]::NewLine + $addition + [Environment]::NewLine)
    }
}

$taskStatus = 'not-requested'
if ($RegisterScheduledTask) {
    $parsedTime = [DateTime]::ParseExact($TaskTime, 'HH:mm', [System.Globalization.CultureInfo]::InvariantCulture)
    $taskName = 'AIVEO-AIGC Workspace Sync'
    $maintenanceScript = Join-Path $repoRoot 'scripts/Invoke-AiveoMaintenance.ps1'
    $actionArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$maintenanceScript`" -Mode Scheduled -Root `"$repoRoot`""
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $actionArgs
    $trigger = New-ScheduledTaskTrigger -Daily -At $parsedTime
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    $principal = New-ScheduledTaskPrincipal -UserId $identity -LogonType Interactive -RunLevel Limited
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $principal -Description 'Fast-forward, validate, and report the AIVEO/AIGC workspace. Never commits, pushes, approves, merges, or deletes.' -Force | Out-Null
    $taskStatus = "registered-daily-$TaskTime"
}

[pscustomobject]@{
    root = $repoRoot
    codex_skill = $skillTarget
    global_agents = $globalAgents
    environment = 'AIVEO_HOME'
    scheduled_task = $taskStatus
} | Format-List
