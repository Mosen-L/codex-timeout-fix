#!/usr/bin/env python3
"""Validate the public Codex Timeout Fix repository without executing repairs."""

from __future__ import annotations

import ast
import json
import re
from pathlib import Path

import yaml


ROOT = Path(__file__).resolve().parents[1]
PLUGIN = ROOT / "plugins" / "codex-timeout-fix"
SKILL = PLUGIN / "skills" / "fix-codex-windows-reconnect"


def require(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)


def load_frontmatter(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    match = re.match(r"\A---\s*\n(.*?)\n---\s*\n", text, re.DOTALL)
    require(match is not None, f"Missing YAML frontmatter: {path}")
    return yaml.safe_load(match.group(1))


def main() -> int:
    manifest_path = PLUGIN / ".codex-plugin" / "plugin.json"
    marketplace_path = ROOT / ".agents" / "plugins" / "marketplace.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    marketplace = json.loads(marketplace_path.read_text(encoding="utf-8"))

    require(manifest["name"] == "codex-timeout-fix", "Unexpected plugin name")
    require(re.fullmatch(r"\d+\.\d+\.\d+", manifest["version"]) is not None, "Version is not strict semver")
    require(manifest["author"]["name"] == "Mosen-L", "Publisher is not set")
    require(manifest["skills"] == "./skills/", "Skills path is incorrect")
    require(manifest["interface"]["displayName"] == "Codex Timeout Fix", "Display name mismatch")
    require(1 <= len(manifest["interface"]["defaultPrompt"]) <= 3, "Expected one to three starter prompts")
    for field in ("websiteURL", "privacyPolicyURL", "termsOfServiceURL"):
        require(manifest["interface"][field].startswith("https://"), f"{field} must be HTTPS")
    for field in ("composerIcon", "logo"):
        asset = PLUGIN / manifest["interface"][field].removeprefix("./")
        require(asset.is_file(), f"Missing declared asset: {asset}")

    require(marketplace["name"] == "codex-timeout-fix", "Marketplace name mismatch")
    entries = marketplace["plugins"]
    require(len(entries) == 1, "Marketplace should contain exactly one plugin")
    entry = entries[0]
    require(entry["name"] == manifest["name"], "Marketplace/plugin name mismatch")
    require(entry["source"]["path"] == "./plugins/codex-timeout-fix", "Marketplace source path mismatch")
    require(entry["policy"]["installation"] == "AVAILABLE", "Installation policy mismatch")
    require(entry["policy"]["authentication"] in {"ON_INSTALL", "ON_USE"}, "Authentication policy mismatch")

    metadata = load_frontmatter(SKILL / "SKILL.md")
    require(metadata["name"] == "fix-codex-windows-reconnect", "Skill technical name mismatch")
    require(bool(metadata.get("description")), "Skill description is empty")
    agent = yaml.safe_load((SKILL / "agents" / "openai.yaml").read_text(encoding="utf-8"))
    require(agent["interface"]["display_name"] == "Codex Timeout Fix", "Skill display name mismatch")
    require("$fix-codex-windows-reconnect" in agent["interface"]["default_prompt"], "Default prompt must invoke the skill")

    required_scripts = {
        "apply_user_proxy.ps1",
        "diagnose_windows_proxy.ps1",
        "inspect_codex_logs.py",
        "restore_user_proxy.ps1",
    }
    actual_scripts = {path.name for path in (SKILL / "scripts").iterdir() if path.is_file()}
    require(required_scripts.issubset(actual_scripts), "A required repair script is missing")

    for path in ROOT.rglob("*.py"):
        ast.parse(path.read_text(encoding="utf-8"), filename=str(path))

    forbidden_files = [*ROOT.rglob("*.sqlite"), *ROOT.rglob("*.sqlite3")]
    require(not forbidden_files, "SQLite/log databases must not be published")
    for path in ROOT.rglob("*"):
        if path.is_file() and path.suffix.lower() in {".md", ".json", ".yaml", ".yml", ".py", ".ps1"}:
            text = path.read_text(encoding="utf-8")
            placeholder_marker = "[TO" + "DO:"
            personal_path_marker = "C:\\" + "Users\\Liam"
            require(placeholder_marker not in text, f"Placeholder found in {path}")
            require(personal_path_marker not in text, f"Personal absolute path found in {path}")

    for required in ("README.md", "LICENSE", "PRIVACY.md", "TERMS.md", "SUPPORT.md"):
        require((ROOT / required).is_file(), f"Missing public repository file: {required}")

    print("Repository validation passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
