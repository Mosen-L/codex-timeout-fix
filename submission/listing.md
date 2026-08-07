# Public listing draft

## Identity

- Plugin name: Codex Timeout Fix
- Plugin ID: `codex-timeout-fix`
- Publisher: Mosen-L
- Category: Developer Tools
- Version: 0.1.0
- Website: https://github.com/Mosen-L/codex-timeout-fix
- Support: https://github.com/Mosen-L/codex-timeout-fix/issues
- Privacy: https://github.com/Mosen-L/codex-timeout-fix/blob/main/PRIVACY.md
- Terms: https://github.com/Mosen-L/codex-timeout-fix/blob/main/TERMS.md

## Short description

Safely diagnose and fix Codex reconnect loops on Windows.

## Long description

Codex Timeout Fix provides evidence-first diagnostics for repeated Codex reconnects on Windows, including model WebSocket timeouts, HTTP fallback, socket error 10060, and mismatches between a working Windows proxy and the environment inherited by Codex. Diagnosis is read-only by default. Proposed changes are previewed, current-user scoped, backed up with Windows DPAPI, and reversible.

## Starter prompts

1. Diagnose repeated Codex reconnects on Windows without changing settings.
2. Check whether my Windows proxy is causing Codex WebSocket timeouts.
3. Preview a reversible fix for Codex reconnect loops on Windows.

## Initial release notes

Initial public preview of a Windows-only, skills-only Codex plugin for safe reconnect diagnosis, user-approved proxy environment repair, aggregated log verification, and rollback.
