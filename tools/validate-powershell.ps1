[CmdletBinding()]
param(
    [string]$RepoRoot
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($RepoRoot)) {
    $RepoRoot = Split-Path -Parent $PSScriptRoot
}
$parseErrors = @()
$scripts = @(Get-ChildItem -LiteralPath $RepoRoot -Recurse -Filter '*.ps1' -File)
foreach ($script in $scripts) {
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile(
        $script.FullName,
        [ref]$tokens,
        [ref]$errors
    ) | Out-Null
    if ($errors) {
        $parseErrors += $errors
    }
}

if ($parseErrors.Count -gt 0) {
    $parseErrors | Format-List
    throw "PowerShell parsing failed with $($parseErrors.Count) error(s)."
}

Write-Output "PowerShell syntax validation passed for $($scripts.Count) script(s)."
