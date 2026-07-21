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

& (Join-Path $PSScriptRoot 'Approve-Intake.ps1') @PSBoundParameters
