[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProxyUrl,
    [switch]$Apply,
    [switch]$AllowRemoteProxy,
    [switch]$SkipConnectivityCheck,
    [ValidateRange(2, 60)]
    [int]$TimeoutSeconds = 8
)

$ErrorActionPreference = 'Stop'

function Get-ValidatedProxyUri {
    param([string]$Value)
    $uri = $null
    if (-not [Uri]::TryCreate($Value, [UriKind]::Absolute, [ref]$uri)) {
        throw 'ProxyUrl must be an absolute URL such as http://127.0.0.1:7897.'
    }
    if ($uri.Scheme -notin @('http', 'https') -or [string]::IsNullOrWhiteSpace($uri.Host) -or $uri.Port -le 0) {
        throw 'Only an HTTP or HTTPS proxy URL with a valid host and port is accepted.'
    }
    return $uri
}

function Get-SanitizedProxyUrl {
    param([Uri]$Uri)
    return ([UriBuilder]::new($Uri.Scheme, $Uri.Host, $Uri.Port)).Uri.AbsoluteUri.TrimEnd('/')
}

function Merge-NoProxy {
    param([string]$Existing)
    $items = [System.Collections.Generic.List[string]]::new()
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($item in (($Existing -split '[,;]') + @('localhost', '127.0.0.1', '::1'))) {
        $trimmed = "$item".Trim()
        if ($trimmed -and $seen.Add($trimmed)) { $items.Add($trimmed) }
    }
    return $items -join ','
}

function Test-ProxyReachability {
    param([string]$Value)
    if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) { return $false }
    $format = '%{http_code}'
    $raw = & curl.exe --silent --output NUL --max-time $TimeoutSeconds --connect-timeout $TimeoutSeconds --write-out $format --proxy $Value --request GET 'https://chatgpt.com/backend-api/codex/responses' 2>$null
    return ($LASTEXITCODE -eq 0 -and "$raw" -ne '000')
}

if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) { throw 'This repair is Windows-only.' }

$proxyUri = Get-ValidatedProxyUri $ProxyUrl
$safeProxyUrl = Get-SanitizedProxyUrl $proxyUri
$isLoopback = $proxyUri.IsLoopback -or $proxyUri.Host -in @('localhost', '127.0.0.1', '::1')
if (-not $isLoopback -and -not $AllowRemoteProxy) {
    throw 'Remote proxy URLs require -AllowRemoteProxy after the proxy owner and policy are verified.'
}

if ($isLoopback) {
    $listener = $false
    try {
        $listener = Test-NetConnection -ComputerName $proxyUri.Host -Port $proxyUri.Port -InformationLevel Quiet -WarningAction SilentlyContinue
    } catch {}
    if (-not $listener) { throw 'The local proxy port is not listening. Start or repair the proxy application first.' }
}

if (-not $SkipConnectivityCheck -and -not (Test-ProxyReachability $ProxyUrl)) {
    throw 'The proxy did not produce a reachable HTTP response. No settings were changed.'
}

$existingNoProxy = [Environment]::GetEnvironmentVariable('NO_PROXY', 'User')
$mergedNoProxy = Merge-NoProxy $existingNoProxy
$plan = [ordered]@{
    scope = 'Current user only'
    HTTP_PROXY = $safeProxyUrl
    HTTPS_PROXY = $safeProxyUrl
    NO_PROXY = $mergedNoProxy
    apply_requested = [bool]$Apply
}

if (-not $Apply) {
    [ordered]@{
        mode = 'preview_only'
        planned_change = $plan
        message = 'No settings were changed. Obtain explicit user approval before rerunning with -Apply.'
    } | ConvertTo-Json -Depth 6
    exit 0
}

$variables = [ordered]@{}
foreach ($name in @('HTTP_PROXY', 'HTTPS_PROXY', 'NO_PROXY')) {
    $current = [Environment]::GetEnvironmentVariable($name, 'User')
    $variables[$name] = [ordered]@{
        present = $null -ne $current
        value = $current
    }
}
$payloadJson = ([ordered]@{ variables = $variables } | ConvertTo-Json -Depth 6 -Compress)
$protectedPayload = ConvertFrom-SecureString (ConvertTo-SecureString $payloadJson -AsPlainText -Force)
$backupDirectory = Join-Path $env:USERPROFILE '.codex\reconnect-fix-backups'
New-Item -ItemType Directory -Path $backupDirectory -Force | Out-Null
$backupPath = Join-Path $backupDirectory ("proxy-env-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
[ordered]@{
    schema_version = 1
    created_utc = (Get-Date).ToUniversalTime().ToString('o')
    protection = 'Windows DPAPI, current user'
    protected_payload = $protectedPayload
} | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $backupPath -Encoding UTF8

[Environment]::SetEnvironmentVariable('HTTP_PROXY', $ProxyUrl, 'User')
[Environment]::SetEnvironmentVariable('HTTPS_PROXY', $ProxyUrl, 'User')
[Environment]::SetEnvironmentVariable('NO_PROXY', $mergedNoProxy, 'User')

[ordered]@{
    mode = 'applied'
    scope = 'Current user only'
    sanitized_proxy = $safeProxyUrl
    backup_path = $backupPath
    restart_required = $true
    message = 'Fully exit and restart Codex, reproduce the switch action, then inspect a fresh log window.'
} | ConvertTo-Json -Depth 5
