[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BackupPath,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This rollback is Windows-only.' }
if (-not (Test-Path -LiteralPath $BackupPath -PathType Leaf)) { throw 'Backup file not found.' }

$backup = Get-Content -LiteralPath $BackupPath -Raw | ConvertFrom-Json
if ($backup.schema_version -ne 1 -or $backup.protection -ne 'Windows DPAPI, current user' -or -not $backup.protected_payload) {
    throw 'Unsupported or invalid backup format.'
}

$secure = ConvertTo-SecureString $backup.protected_payload
$credential = [PSCredential]::new('rollback', $secure)
$payloadJson = $credential.GetNetworkCredential().Password
$payload = $payloadJson | ConvertFrom-Json
$allowedNames = @('HTTP_PROXY', 'HTTPS_PROXY', 'NO_PROXY')

$preview = [ordered]@{}
foreach ($name in $allowedNames) {
    $entry = $payload.variables.$name
    if ($null -eq $entry) { throw "Backup is missing $name." }
    $preview[$name] = if ($entry.present) { 'restore_previous_value' } else { 'remove_user_value' }
}

if (-not $Apply) {
    [ordered]@{
        mode = 'preview_only'
        backup_path = (Resolve-Path -LiteralPath $BackupPath).Path
        planned_actions = $preview
        message = 'No settings were changed. Obtain explicit user approval before rerunning with -Apply.'
    } | ConvertTo-Json -Depth 5
    exit 0
}

foreach ($name in $allowedNames) {
    $entry = $payload.variables.$name
    $value = if ($entry.present) { [string]$entry.value } else { $null }
    [Environment]::SetEnvironmentVariable($name, $value, 'User')
}

[ordered]@{
    mode = 'restored'
    scope = 'Current user only'
    restart_required = $true
    message = 'The three user proxy variables were restored from the protected backup. Fully exit and restart Codex.'
} | ConvertTo-Json -Depth 4
