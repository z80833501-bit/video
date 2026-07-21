[CmdletBinding()]
param(
    [ValidateSet('aiveo', 'aigc', 'shared')][string]$Domain,
    [ValidateSet('prompt', 'workflow', 'skill', 'asset')][string]$Kind,
    [string]$Category,
    [ValidateSet('active', 'approved', 'retired')][string]$Status,
    [string]$Root,
    [switch]$AsJson
)

. (Join-Path $PSScriptRoot 'Aiveo.Common.ps1')
$repoRoot = Get-AiveoRoot -Root $Root
Assert-AiveoRepository -Root $repoRoot
$entries = @((Get-AiveoCatalog -Root $repoRoot).entries)

if ($Domain) { $entries = @($entries | Where-Object { $_.domain -eq $Domain -or $_.domain -eq 'shared' }) }
if ($Kind) { $entries = @($entries | Where-Object { $_.kind -eq $Kind }) }
if ($Category) { $entries = @($entries | Where-Object { $_.category -eq $Category }) }
if ($Status) { $entries = @($entries | Where-Object { $_.status -eq $Status }) }
if (-not $Status) { $entries = @($entries | Where-Object { $_.status -in @('active', 'approved') }) }

$result = @($entries | Sort-Object kind, domain, category, name | ForEach-Object {
    [pscustomobject]@{
        kind = $_.kind
        domain = $_.domain
        category = $_.category
        name = $_.name
        status = $_.status
        path = $_.path
        absolute_path = Join-Path $repoRoot ($_.path -replace '/', '\')
    }
})

if ($AsJson) {
    $result | ConvertTo-Json -Depth 6
}
else {
    $result | Format-Table kind, domain, category, name, status, path -AutoSize
}

