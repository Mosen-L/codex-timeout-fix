# Codex Timeout Fix

**English** | [简体中文](README.zh-CN.md)

A Windows-only Codex plugin for diagnosing slow reconnect loops and repairing proxy-related transport timeouts safely.

## What it does

- Diagnoses repeated `Reconnecting 2/5...` loops with read-only checks first.
- Compares direct and approved-proxy connectivity instead of guessing.
- Inspects recent Codex logs as aggregate counts and timings—never raw secrets.
- Previews any proposed repair and requires explicit approval before writing.
- Backs up current-user proxy values with Windows DPAPI and supports rollback.

The plugin changes only current-user `HTTP_PROXY`, `HTTPS_PROXY`, and `NO_PROXY` values. It does not modify the Windows system proxy, DNS, firewall, certificates, or proxy application settings.

## Install

```text
codex plugin marketplace add Mosen-L/codex-timeout-fix
codex plugin add codex-timeout-fix@codex-timeout-fix
```

Restart Codex or the ChatGPT desktop app if the plugin does not appear immediately.

## Use

Ask Codex:

```text
Use $fix-codex-windows-reconnect to diagnose repeated reconnects on Windows. Start with read-only checks and do not change settings without my approval.
```

You can also request a recent-log-only diagnosis, a repair preview, or rollback from the protected backup.

## Requirements

- Windows 10 or Windows 11
- Codex or the ChatGPT desktop app with Codex
- PowerShell 5.1+
- Python 3.10+ for aggregated SQLite log inspection
- `curl.exe` for direct/proxy reachability tests

## Scope

This is an evidence-driven repair workflow, not a universal timeout fix. It stops when evidence points to authentication, service availability, DNS, TLS interception, a closed proxy listener, enterprise policy, or a generally broken network path.

## Documentation

- [Chinese diagnostic and repair procedure](docs/Codex-Windows-重连诊断与修复流程.md)
- [Privacy](PRIVACY.md) · [Terms](TERMS.md) · [Support](SUPPORT.md)
- [OpenAI Codex outbound proxy resolver](https://github.com/openai/codex/blob/main/codex-rs/http-client/src/outbound_proxy.rs)

## License

[MIT](LICENSE). Independent community project; not affiliated with or endorsed by OpenAI.
