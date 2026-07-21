[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$Command = 'help',
    [Parameter(ValueFromRemainingArguments = $true)][object[]]$CommandArguments
)

$commands = [ordered]@{
    context = 'Get-Context.ps1'
    intake = 'New-PromptIntake.ps1'
    approve = 'Approve-Intake.ps1'
    'skill-change' = 'New-SkillChange.ps1'
    sync = 'Invoke-AiveoMaintenance.ps1'
    validate = 'Test-Workspace.ps1'
    install = 'Install-LocalIntegration.ps1'
}

if ($Command -in @('help', '--help', '-h', '/?')) {
    @'
AIVEO / AIGC command router

Usage:
  aiveo.cmd context      [-Domain aiveo|aigc|shared] [-Kind prompt|workflow|skill|asset]
  aiveo.cmd intake       -SourcePath <file> -Title <title> [-Kind prompt|workflow|skill|asset] [-Domain ...]
  aiveo.cmd approve      -Id <id> [-Domain ...] [-Category <category>] -UserApproved
  aiveo.cmd skill-change -Name <skill> -Action create|modify|delete -Reason <text>
  aiveo.cmd sync         [-Mode Manual|Scheduled|DryRun]
  aiveo.cmd validate
  aiveo.cmd install      [-RegisterScheduledTask]

Run a command with -? for its detailed parameters.
'@
    exit 0
}

if (-not $commands.Contains($Command)) {
    throw "Unknown AIVEO command '$Command'. Run 'aiveo.cmd help'."
}

$scriptPath = Join-Path $PSScriptRoot $commands[$Command]
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $scriptPath @CommandArguments
exit $LASTEXITCODE
