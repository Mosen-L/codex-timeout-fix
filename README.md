# Codex Timeout Fix

Codex Timeout Fix is a Windows-only, evidence-first Codex plugin for diagnosing and safely repairing repeated reconnect loops after switching projects or tasks.

It focuses on a specific failure pattern:

- Codex model WebSocket connections time out or repeatedly retry;
- the app falls back to HTTP or reports Windows socket error 10060;
- direct connectivity fails while an approved Windows proxy works; and
- the Codex process is not inheriting consistent `HTTP_PROXY` and `HTTPS_PROXY` user variables.

The plugin does not assume every reconnect has the same cause. It stops when the evidence points to authentication, service availability, DNS, TLS interception, a closed proxy listener, enterprise policy, or a generally broken network path.

## Safety model

- Diagnosis is read-only by default.
- Repair requires an explicit preview followed by user approval.
- Only current-user `HTTP_PROXY`, `HTTPS_PROXY`, and `NO_PROXY` values can be changed.
- Existing `NO_PROXY` entries are preserved.
- Previous values are backed up with Windows DPAPI protection before any write.
- Rollback is built in.
- Log inspection returns only counts and timestamps; it never prints raw log rows, cookies, headers, response bodies, access tokens, or JWTs.
- The plugin does not modify the Windows system proxy, machine-level variables, DNS, firewall, certificates, or proxy application settings.

## Install from GitHub

Add this repository as a plugin marketplace and install the plugin:

```text
codex plugin marketplace add Mosen-L/codex-timeout-fix
codex plugin add codex-timeout-fix@codex-timeout-fix
```

Restart the ChatGPT desktop app or Codex after installation if the plugin does not appear immediately.

## Use

Ask Codex:

```text
Use $fix-codex-windows-reconnect to diagnose repeated reconnects on Windows. Start with read-only checks and do not change settings without my approval.
```

Useful variants:

- “Check whether my Windows proxy is causing Codex WebSocket timeouts.”
- “Inspect only the last 15 minutes of reconnect evidence.”
- “Preview the proposed proxy repair without applying it.”
- “Roll back the previous repair from its protected backup.”

## Requirements

- Windows 10 or Windows 11
- Codex or the ChatGPT desktop app with Codex
- PowerShell 5.1 or newer
- Python 3.10 or newer for aggregated SQLite log inspection
- `curl.exe` for the direct/proxy reachability comparison

## Repository layout

```text
.agents/plugins/marketplace.json
plugins/codex-timeout-fix/
  .codex-plugin/plugin.json
  assets/
  skills/fix-codex-windows-reconnect/
docs/
submission/
tools/
```

The public plugin name is **Codex Timeout Fix**. The narrower technical skill ID remains `fix-codex-windows-reconnect` so Codex does not trigger it for unrelated API, build, or application timeouts.

## Documentation

- [Chinese diagnostic and repair procedure](docs/Codex-Windows-重连诊断与修复流程.md)
- [Privacy](PRIVACY.md)
- [Terms](TERMS.md)
- [Support and safe bug reports](SUPPORT.md)

## Current evidence basis

The workflow is based on current OpenAI Codex proxy-routing source behavior and a reproduced Windows case where direct access timed out while an approved local proxy completed the same endpoint probe quickly. The plugin deliberately rechecks the local environment instead of treating that case as universal.

Related public sources:

- [OpenAI Codex outbound proxy resolver](https://github.com/openai/codex/blob/main/codex-rs/http-client/src/outbound_proxy.rs)
- [OpenAI Codex issue #29958](https://github.com/openai/codex/issues/29958)

## License

MIT. See [LICENSE](LICENSE).

This is an independent community project and is not affiliated with or endorsed by OpenAI.
