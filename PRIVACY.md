# Privacy Policy

Effective date: 2026-08-07

Codex Timeout Fix is a local, skills-only plugin. The publisher does not operate a server for this plugin and does not collect, retain, sell, or transmit user data.

## Local data accessed

When the user requests diagnosis, the plugin may inspect:

- the installed Codex package version;
- whether Codex is running;
- Windows current-user proxy settings and the presence of proxy environment variables;
- whether an approved local proxy port is reachable; and
- aggregated reconnect event counts and timestamps from the local Codex log database.

The bundled log inspector selects only timestamps and aggregate counts. It does not return raw log rows or response bodies.

## Network probes

The diagnostic scripts may make unauthenticated reachability probes to the Codex endpoint at `chatgpt.com`, directly and through a user-approved proxy. Only the HTTP status code and connection timings are retained in diagnostic output. The plugin does not add authentication credentials to these probes.

OpenAI and GitHub services remain governed by their own privacy policies.

## Local changes and backups

The plugin changes settings only after an explicit preview and user approval. It can modify only the current user's `HTTP_PROXY`, `HTTPS_PROXY`, and `NO_PROXY` variables. Before a change, previous values are stored locally in a Windows DPAPI-protected backup under the current user's Codex directory.

No backup is uploaded by the plugin. Users should not share backup files, raw Codex logs, cookies, authorization headers, access tokens, or JWTs in public issue reports.

## Telemetry

The plugin contains no publisher telemetry, analytics SDK, advertising SDK, or remote logging service.

## Contact

For privacy questions, open a private security report or repository issue at https://github.com/Mosen-L/codex-timeout-fix.
