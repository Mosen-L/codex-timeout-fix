---
name: fix-codex-windows-reconnect
description: Diagnose and safely repair repeated Codex desktop reconnects on Windows when switching projects or tasks, especially WebSocket timeouts, retry loops, HTTP fallback, Windows error 10060, or a mismatch between a working Windows system proxy and missing HTTP_PROXY/HTTPS_PROXY user environment variables. Use for evidence-first proxy routing checks, reversible user-level proxy changes, post-restart verification, and rollback. Do not use for macOS/Linux, authentication failures, service outages, or cases where both direct and proxy probes fail.
---

# Fix Codex Windows Reconnect

Use an evidence-first workflow. Keep diagnosis read-only. Never change proxy settings until the user sees the evidence, the exact proposed values, and explicitly approves the change.

## Safety contract

- Run only on Windows.
- Treat logs as sensitive. Never print `feedback_log_body`, headers, cookies, access tokens, JWTs, or full HTTP response bodies.
- Probe only the unauthenticated Codex endpoint and retain only status code and timing.
- Redact proxy credentials from every displayed URL.
- Back up the three user variables before writing: `HTTP_PROXY`, `HTTPS_PROXY`, and `NO_PROXY`.
- Merge loopback entries into `NO_PROXY`; do not replace unrelated existing entries.
- Write user-scoped variables only. Do not change machine variables, registry system-proxy settings, firewall rules, DNS, certificates, or the proxy application.
- Stop if the evidence does not match the proxy-routing pattern.

## Workflow

### 1. Confirm the symptom

Ask when the reconnect occurs and whether it is reproducible after switching a project or task. Record the current Codex version, Windows version, proxy/VPN application, and the approximate test time.

Do not assume every reconnect is the same bug. Authentication errors, an unavailable service, TLS interception, a closed proxy listener, and unstable Wi-Fi need different handling.

### 2. Run read-only diagnosis

From this skill directory, run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\diagnose_windows_proxy.ps1
```

If automatic proxy discovery is ambiguous, supply the proxy explicitly:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\diagnose_windows_proxy.ps1 -ProxyUrl "http://127.0.0.1:7897"
```

The script reports sanitized JSON only. It compares a forced-direct probe with a proxy probe, checks whether the local proxy port is listening, inspects the user-scoped proxy variables, and aggregates recent Codex log events without returning log text.

Load [references/evidence-patterns.md](references/evidence-patterns.md) when interpreting the result.

### 3. Decide whether this repair applies

Recommend the repair only when the evidence is coherent:

- repeated WebSocket failure/retry or HTTP fallback appears in the recent window;
- direct access fails or times out;
- the candidate proxy succeeds;
- the proxy listener is reachable when the proxy is local; and
- `HTTP_PROXY`/`HTTPS_PROXY` are absent, inconsistent, or not inherited by the app.

If direct and proxy both work, first restart Codex and reproduce in a clean time window. If both fail, stop and investigate the network or proxy application. If the endpoint returns an HTTP status such as 401, 403, 404, or 405 quickly, count that as network reachability rather than an authenticated application success.

### 4. Show the proposed change and request approval

Run the repair script without `-Apply` first:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\apply_user_proxy.ps1 -ProxyUrl "http://127.0.0.1:7897"
```

Explain that the planned change is user-scoped and reversible. Show the sanitized proxy host/port, the merged `NO_PROXY` result, and the backup location policy. Ask the user to approve this exact change.

### 5. Apply only after explicit approval

After approval, run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\apply_user_proxy.ps1 -ProxyUrl "http://127.0.0.1:7897" -Apply
```

The script creates a current-user DPAPI-protected backup under `%USERPROFILE%\.codex\reconnect-fix-backups`, then sets:

- `HTTP_PROXY` to the approved URL;
- `HTTPS_PROXY` to the approved URL; and
- `NO_PROXY` to the existing list plus `localhost`, `127.0.0.1`, and `::1`.

Do not set `ALL_PROXY` unless separate evidence requires it. Fully exit and restart Codex so the new process inherits the variables.

### 6. Verify after restart

Reproduce the original switch action several times, then run:

```powershell
python .\scripts\inspect_codex_logs.py --since-minutes 15 --pretty
```

A healthy verification window has successful model WebSocket connections, no model WebSocket failure, no sampling retry, and no HTTP fallback. Report handshake times when present, but do not claim success from one UI observation alone.

If failures persist, rerun the read-only diagnosis. Do not stack additional network changes.

### 7. Roll back when needed

Preview rollback:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\restore_user_proxy.ps1 -BackupPath "<backup-file>"
```

After approval, apply rollback:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\restore_user_proxy.ps1 -BackupPath "<backup-file>" -Apply
```

Restart Codex again after rollback.

## Escalation boundaries

Stop and explain the next diagnostic branch instead of applying this repair when any of these are true:

- the platform is not Windows;
- the proxy URL is unknown or supplied by an untrusted party;
- the local proxy port is closed;
- direct and proxy probes both fail;
- the problem is primarily sign-in, entitlement, account, certificate, DNS, or service availability;
- managed enterprise policy controls proxy settings; or
- the user does not approve the exact proposed values.
