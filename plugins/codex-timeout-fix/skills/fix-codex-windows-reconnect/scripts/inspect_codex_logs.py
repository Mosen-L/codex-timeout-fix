#!/usr/bin/env python3
"""Aggregate Codex reconnect signals without returning log message bodies."""

from __future__ import annotations

import argparse
import json
import sqlite3
import time
from pathlib import Path
from typing import Iterable


MODEL_WS_TARGET = "codex_api::endpoint::responses_websocket"
RETRY_TARGET = "codex_core::responses_retry"
CLIENT_TARGET = "codex_core::client"
REMOTE_WS_TARGET = "codex_app_server_transport::transport::remote_control::websocket"


def find_database(explicit: str | None) -> Path:
    if explicit:
        path = Path(explicit).expanduser().resolve()
        if not path.is_file():
            raise FileNotFoundError(f"Log database not found: {path}")
        return path

    codex_home = Path.home() / ".codex"
    candidates = [p for p in codex_home.glob("logs*.sqlite") if p.is_file()]
    if not candidates:
        raise FileNotFoundError(f"No logs*.sqlite database found under {codex_home}")
    return max(candidates, key=lambda p: p.stat().st_mtime)


def connect_read_only(path: Path) -> sqlite3.Connection:
    uri = path.as_uri() + "?mode=ro"
    conn = sqlite3.connect(uri, uri=True)
    columns = {row[1] for row in conn.execute("PRAGMA table_info(logs)")}
    required = {"ts", "ts_nanos", "target", "feedback_log_body"}
    if not required.issubset(columns):
        missing = ", ".join(sorted(required - columns))
        raise RuntimeError(f"Unsupported Codex log schema; missing columns: {missing}")
    return conn


def count_like(
    conn: sqlite3.Connection,
    since_epoch: int,
    target: str,
    patterns: Iterable[str],
) -> int:
    clauses = " OR ".join("LOWER(feedback_log_body) LIKE ?" for _ in patterns)
    params = [since_epoch, target, *(p.lower() for p in patterns)]
    query = f"SELECT COUNT(*) FROM logs WHERE ts >= ? AND target = ? AND ({clauses})"
    return int(conn.execute(query, params).fetchone()[0])


def timestamps_like(
    conn: sqlite3.Connection,
    since_epoch: int,
    target: str,
    patterns: Iterable[str],
) -> list[float]:
    clauses = " OR ".join("LOWER(feedback_log_body) LIKE ?" for _ in patterns)
    params = [since_epoch, target, *(p.lower() for p in patterns)]
    query = (
        "SELECT ts, ts_nanos FROM logs "
        f"WHERE ts >= ? AND target = ? AND ({clauses}) ORDER BY ts, ts_nanos"
    )
    return [float(ts) + float(nanos) / 1_000_000_000 for ts, nanos in conn.execute(query, params)]


def pair_handshakes(connects: list[float], successes: list[float]) -> list[float]:
    durations: list[float] = []
    connect_index = 0
    pending: list[float] = []
    for success in successes:
        while connect_index < len(connects) and connects[connect_index] <= success:
            pending.append(connects[connect_index])
            connect_index += 1
        if pending:
            start = pending.pop()
            duration = success - start
            if 0 <= duration <= 120:
                durations.append(round(duration, 3))
    return durations


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Return reconnect event counts and timings without exposing Codex log bodies."
    )
    parser.add_argument("--db", help="Optional path to a Codex logs*.sqlite database.")
    parser.add_argument("--since-minutes", type=float, default=30.0)
    parser.add_argument("--since-epoch", type=int)
    parser.add_argument("--pretty", action="store_true")
    args = parser.parse_args()

    if args.since_minutes <= 0:
        parser.error("--since-minutes must be greater than zero")

    since_epoch = args.since_epoch or int(time.time() - args.since_minutes * 60)
    db_path = find_database(args.db)
    conn = connect_read_only(db_path)
    try:
        retry_count = count_like(
            conn,
            since_epoch,
            RETRY_TARGET,
            ["%stream disconnected - retrying sampling request%"],
        )
        fallback_count = count_like(
            conn, since_epoch, CLIENT_TARGET, ["%falling back to http%"]
        )
        connects = timestamps_like(
            conn, since_epoch, MODEL_WS_TARGET, ["%connecting%"]
        )
        successes = timestamps_like(
            conn, since_epoch, MODEL_WS_TARGET, ["%success%", "%connected%"]
        )
        failures = timestamps_like(
            conn, since_epoch, MODEL_WS_TARGET, ["%fail%", "%error%"]
        )
        remote_10060 = count_like(
            conn, since_epoch, REMOTE_WS_TARGET, ["%os error 10060%"]
        )
    finally:
        conn.close()

    handshake_seconds = pair_handshakes(connects, successes)
    if successes and not failures and retry_count == 0 and fallback_count == 0:
        classification = "healthy_in_window"
    elif failures or retry_count or fallback_count or remote_10060:
        classification = "reconnect_evidence_present"
    else:
        classification = "no_relevant_events_in_window"

    result = {
        "schema_version": 1,
        "database": db_path.name,
        "window": {
            "since_epoch": since_epoch,
            "since_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(since_epoch)),
        },
        "counts": {
            "model_retry": retry_count,
            "http_fallback": fallback_count,
            "model_ws_connect": len(connects),
            "model_ws_success": len(successes),
            "model_ws_failure": len(failures),
            "remote_ws_os_error_10060": remote_10060,
        },
        "model_ws_handshake_seconds": handshake_seconds,
        "classification": classification,
        "privacy": "Aggregated counts/timestamps only; no log bodies were selected or printed.",
    }
    print(json.dumps(result, indent=2 if args.pretty else None, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
