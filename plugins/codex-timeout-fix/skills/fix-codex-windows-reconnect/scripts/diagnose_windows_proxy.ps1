[CmdletBinding()]
param(
    [string]$ProxyUrl,
    [ValidateRange(2, 60)]
    [int]$TimeoutSeconds = 8,
    [ValidateRange(1, 1440)]
    [int]$LogSinceMinutes = 30,
    [switch]$SkipNetworkTests,
    [switch]$SkipLogInspection
)

$ErrorActionPreference = 'Stop'

function ConvertTo-SafeProxyUrl {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $candidate = $Value.Trim()
    if ($candidate -notmatch '^[a-zA-Z][a-zA-Z0-9+.-]*://') {
        $candidate = "http://$candidate"
    }
    $uri = $null
    if (-not [Uri]::TryCreate($candidate, [UriKind]::Absolute, [ref]$uri)) { return $null }
    $builder = [UriBuilder]::new($uri.Scheme, $uri.Host, $uri.Port)
    return $builder.Uri.AbsoluteUri.TrimEnd('/')
}

function ConvertFrom-WindowsProxyServer {
    param([string]$Value)
    if ([string]::IsNullOrWhiteSpace($Value)) { return $null }
    $entries = $Value.Split(';', [StringSplitOptions]::RemoveEmptyEntries)
    $selected = $null
    foreach ($prefix in @('https=', 'http=')) {
        $selected = $entries | Where-Object { $_.Trim().ToLowerInvariant().StartsWith($prefix) } | Select-Object -First 1
        if ($selected) {
            $selected = $selected.Substring($selected.IndexOf('=') + 1)
            break
        }
    }
    if (-not $selected) { $selected = $entries[0] }
    return ConvertTo-SafeProxyUrl $selected
}

function Get-UserEnvironmentSummary {
    $result = [ordered]@{}
    foreach ($name in @('HTTP_PROXY', 'HTTPS_PROXY', 'ALL_PROXY', 'NO_PROXY')) {
        $value = [Environment]::GetEnvironmentVariable($name, 'User')
        if ($name -eq 'NO_PROXY') {
            $result[$name] = [ordered]@{ configured = -not [string]::IsNullOrWhiteSpace($value) }
        } else {
            $result[$name] = [ordered]@{
                configured = -not [string]::IsNullOrWhiteSpace($value)
                sanitized = ConvertTo-SafeProxyUrl $value
            }
        }
    }
    return $result
}

function Invoke-SafeProbe {
    param(
        [ValidateSet('direct', 'proxy')]
        [string]$Mode,
        [string]$TargetProxy
    )
    if (-not (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
        return [ordered]@{ executed = $false; reachable = $false; reason = 'curl.exe_not_found' }
    }
    $format = '%{http_code}|%{time_connect}|%{time_starttransfer}|%{time_total}'
    $arguments = @(
        '--silent', '--output', 'NUL', '--max-time', "$TimeoutSeconds",
        '--connect-timeout', "$TimeoutSeconds", '--write-out', $format,
        '--request', 'GET'
    )
    if ($Mode -eq 'direct') {
        $arguments += @('--noproxy', '*')
    } else {
        $arguments += @('--proxy', $TargetProxy)
    }
    $arguments += 'https://chatgpt.com/backend-api/codex/responses'
    $raw = & curl.exe @arguments 2>$null
    $exitCode = $LASTEXITCODE
    $parts = if ($raw) { "$raw".Split('|') } else { @() }
    $status = if ($parts.Count -ge 1) { $parts[0] } else { '000' }
    return [ordered]@{
        executed = $true
        reachable = ($exitCode -eq 0 -and $status -ne '000')
        curl_exit_code = $exitCode
        http_status = $status
        connect_seconds = if ($parts.Count -ge 2) { $parts[1] } else { $null }
        first_byte_seconds = if ($parts.Count -ge 3) { $parts[2] } else { $null }
        total_seconds = if ($parts.Count -ge 4) { $parts[3] } else { $null }
    }
}

$isWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT
if (-not $isWindows) { throw 'This diagnostic is Windows-only.' }

$internetSettings = $null
try {
    $internetSettings = Get-ItemProperty -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
} catch {}

$systemProxyEnabled = ($null -ne $internetSettings -and [int]$internetSettings.ProxyEnable -eq 1)
$detectedProxy = if ($systemProxyEnabled) { ConvertFrom-WindowsProxyServer $internetSettings.ProxyServer } else { $null }
$candidateProxy = if ($ProxyUrl) { ConvertTo-SafeProxyUrl $ProxyUrl } else { $detectedProxy }
if ($ProxyUrl -and -not $candidateProxy) { throw 'ProxyUrl is not a valid absolute HTTP/HTTPS proxy URL.' }

$package = $null
try { $package = Get-AppxPackage -Name 'OpenAI.Codex' -ErrorAction Stop | Select-Object -First 1 } catch {}
$processes = @(Get-Process -Name 'Codex' -ErrorAction SilentlyContinue)
$userEnvironment = Get-UserEnvironmentSummary

$listener = [ordered]@{ checked = $false; reachable = $null }
if ($candidateProxy) {
    $proxyUri = [Uri]$candidateProxy
    $isLoopback = $proxyUri.IsLoopback -or $proxyUri.Host -in @('localhost', '127.0.0.1', '::1')
    if ($isLoopback) {
        $listener.checked = $true
        try {
            $listener.reachable = Test-NetConnection -ComputerName $proxyUri.Host -Port $proxyUri.Port -InformationLevel Quiet -WarningAction SilentlyContinue
        } catch {
            $listener.reachable = $false
        }
    }
}

$network = [ordered]@{
    skipped = [bool]$SkipNetworkTests
    direct = $null
    proxy = $null
}
if (-not $SkipNetworkTests) {
    $network.direct = Invoke-SafeProbe -Mode direct
    if ($candidateProxy) {
        $network.proxy = Invoke-SafeProbe -Mode proxy -TargetProxy $candidateProxy
    }
}

$logSummary = $null
if (-not $SkipLogInspection) {
    $python = Get-Command python -ErrorAction SilentlyContinue
    $inspector = Join-Path $PSScriptRoot 'inspect_codex_logs.py'
    if ($python -and (Test-Path -LiteralPath $inspector)) {
        try {
            $json = & $python.Source $inspector --since-minutes $LogSinceMinutes
            if ($LASTEXITCODE -eq 0) { $logSummary = $json | ConvertFrom-Json }
        } catch {}
    }
}

$classification = 'needs_more_evidence'
$nextAction = 'Review the sanitized evidence and reproduce the symptom in a clean time window.'
if (-not $SkipNetworkTests -and $network.direct -and $network.proxy) {
    $missingProxyEnvironment = -not $userEnvironment.HTTPS_PROXY.configured -or -not $userEnvironment.HTTP_PROXY.configured
    if (-not $network.direct.reachable -and $network.proxy.reachable -and $missingProxyEnvironment) {
        $classification = 'probable_proxy_route_gap'
        $nextAction = 'Preview apply_user_proxy.ps1 with the candidate proxy, then request explicit approval.'
    } elseif (-not $network.direct.reachable -and $network.proxy.reachable -and -not $missingProxyEnvironment) {
        if ($logSummary.classification -eq 'healthy_in_window') {
            $classification = 'proxy_route_configured_and_healthy'
            $nextAction = 'Keep the current settings and verify with several project/task switches.'
        } else {
            $classification = 'proxy_configured_but_retries_present'
            $nextAction = 'Do not rewrite the same values. Reproduce in a fresh window, restart Codex if needed, and investigate remaining retries.'
        }
    } elseif (-not $network.direct.reachable -and -not $network.proxy.reachable) {
        $classification = 'network_or_proxy_unhealthy'
        $nextAction = 'Stop. Repair the proxy/network path before changing Codex environment variables.'
    } elseif ($network.direct.reachable -and $network.proxy.reachable -and $logSummary.classification -eq 'healthy_in_window') {
        $classification = 'healthy_in_window'
        $nextAction = 'Do not change settings unless the original symptom is reproduced again.'
    }
}

$result = [ordered]@{
    schema_version = 1
    platform = 'Windows'
    codex = [ordered]@{
        package_version = if ($package) { "$($package.Version)" } else { $null }
        running_process_count = $processes.Count
    }
    windows_system_proxy = [ordered]@{
        enabled = $systemProxyEnabled
        detected_sanitized = $detectedProxy
    }
    candidate_proxy_sanitized = $candidateProxy
    user_environment = $userEnvironment
    local_proxy_listener = $listener
    network_probes = $network
    recent_log_summary = $logSummary
    classification = $classification
    recommended_next_action = $nextAction
    privacy = 'No response bodies, headers, cookies, tokens, proxy credentials, or raw log rows were emitted.'
}

$result | ConvertTo-Json -Depth 10
