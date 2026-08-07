# Evidence and decision guide

## Source hierarchy

1. **Current OpenAI Codex source:** the outbound proxy resolver classifies `wss://` as a secure WebSocket and, when environment fallback is used, checks `HTTPS_PROXY`, then `HTTP_PROXY`, then `ALL_PROXY`; `NO_PROXY` is carried with the selected environment route. Source: [OpenAI Codex `outbound_proxy.rs`](https://github.com/openai/codex/blob/main/codex-rs/http-client/src/outbound_proxy.rs).
2. **Current local evidence:** sanitized direct/proxy probes and aggregated events from the user's own Codex log database.
3. **Community corroboration only:** OpenAI Codex issue [#29958](https://github.com/openai/codex/issues/29958) reports a Windows case where HTTPS used the system proxy but WebSocket timed out until `HTTP_PROXY` and `HTTPS_PROXY` were set. An open issue is not a product guarantee or a universal root cause.

Recheck the current source before publishing a long-lived update to this skill because proxy behavior can change between Codex versions.

## Aggregated log signals

The bundled inspector queries only timestamps and counts. It never selects or prints `feedback_log_body`.

| Signal | Exact target | Body match used only inside SQL |
|---|---|---|
| Sampling retry | `codex_core::responses_retry` | `stream disconnected - retrying sampling request` |
| HTTP fallback | `codex_core::client` | `falling back to HTTP` |
| Model WebSocket connect | `codex_api::endpoint::responses_websocket` | `connecting` |
| Model WebSocket success | `codex_api::endpoint::responses_websocket` | `success` or `connected` |
| Model WebSocket failure | `codex_api::endpoint::responses_websocket` | `fail` or `error` |
| Windows socket timeout | `codex_app_server_transport::transport::remote_control::websocket` | `os error 10060` |

Log targets and wording are implementation details. A zero count may mean the wording changed, not that the event never occurred. Pair log evidence with network probes and the observed UI symptom.

## Decision matrix

| Direct probe | Proxy probe | Relevant log errors | User proxy environment | Interpretation | Action |
|---|---|---|---|---|---|
| Fails | Succeeds | Present | Missing/inconsistent | Strong proxy-route mismatch evidence | Preview user-level repair, then request approval |
| Fails | Succeeds | Absent | Missing/inconsistent | Likely network route mismatch, but reproduction window may be wrong | Reproduce once, recheck logs, then decide |
| Succeeds | Succeeds | Present | Any | Proxy is not yet established as the cause | Restart, isolate timing, check app/version/service |
| Fails | Fails | Any | Any | Proxy application, network, DNS, TLS, or service path is unhealthy | Stop; do not apply this repair |
| Succeeds | Succeeds | Absent | Any | No current failure evidence | Do not change settings |

Any fast HTTP response code, including 401/403/404/405, demonstrates TCP/TLS/HTTP reachability for this unauthenticated probe. It does not demonstrate account authentication or successful model use.

## Safe reporting

Report only:

- Codex package version;
- whether proxy variables are present and whether their sanitized host/port agree;
- direct/proxy curl exit code, HTTP status, and timings;
- local proxy listener state;
- aggregated event counts and handshake timings; and
- the classification and next action.

Never report raw log rows, response bodies, request/response headers, cookies, authorization values, or proxy credentials.
