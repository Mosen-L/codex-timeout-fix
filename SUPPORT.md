# Support and safe issue reporting

Use GitHub Issues for reproducible bugs and feature requests:

https://github.com/Mosen-L/codex-timeout-fix/issues

## Include

- Windows version
- Codex package version
- whether the problem occurs when switching a project, switching a task, or sending a prompt
- approximate test time and time zone
- proxy type (local or managed), without credentials
- sanitized diagnostic classification
- direct/proxy status codes and timings
- aggregated reconnect counts from `inspect_codex_logs.py`

## Never include

- raw `logs*.sqlite` databases
- raw `feedback_log_body` values
- cookies or `Set-Cookie` headers
- `Authorization` headers
- access, refresh, or identity tokens
- JWTs
- proxy usernames or passwords
- DPAPI-protected backup files

If a report may contain a security vulnerability or secret, use GitHub private vulnerability reporting instead of a public issue.
