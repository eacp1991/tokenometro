#!/usr/bin/env python3
# Tokenometro Native Savings Engine — PreToolUse hook
# Repo:    https://github.com/eacp1991/tokenometro
# License: MIT
# Version: 0.1.0 (CP6 prototype)
#
# Reads the Claude Code PreToolUse hook JSON from stdin and decides:
#   - BYPASS: exit 0, empty stdout (Claude runs the original command)
#   - WRAP:   stdout JSON updates command to invoke tokenosh.py with the
#             base64-encoded original command, so output can be compacted
#   - BLOCK:  reserved for future modes; not active by default
#
# Conservative by design:
#   - dangerous_patterns are checked FIRST; any match → BYPASS
#   - first token must be in safe_read_commands to qualify for WRAP
#   - anything unknown → BYPASS (don't optimize what you don't recognize)
#
# Modes (env: TOKENOMETRO_NATIVE_MODE):
#   off     — always BYPASS (engine fully disabled)
#   observe — classify + log, but always BYPASS (validation phase)
#   active  — WRAP safe commands, BYPASS anything else
#
# Default mode: observe (no behavior change, full logging for review)
#
# Stdlib only. No remote calls. No telemetry. No secret logging by default.

import base64
import hashlib
import json
import os
import re
import sys
from pathlib import Path
from datetime import datetime, timezone

VERSION = "0.1.0"
SCRIPT_DIR = Path(__file__).resolve().parent
RULES_PATH = SCRIPT_DIR / "rules.json"
TOKENOSH_PATH = SCRIPT_DIR / "tokenosh.py"

DEFAULT_LOG = Path.home() / ".tokenometro" / "logs" / "native.log"


def load_rules():
    with open(RULES_PATH) as f:
        return json.load(f)


def first_token(cmd):
    cmd = cmd.strip()
    if not cmd:
        return ""
    # Handle "git status", "git diff", etc. as two-token safe entries
    parts = cmd.split(None, 2)
    if parts[0] == "git" and len(parts) >= 2:
        return f"git {parts[1]}"
    return parts[0]


def is_dangerous(cmd, dangerous_patterns):
    for pattern in dangerous_patterns:
        try:
            if re.search(pattern, cmd):
                return True, pattern
        except re.error:
            # Bad regex in rules — fail closed (treat as dangerous)
            return True, f"regex_error:{pattern}"
    return False, None


def is_safe_read(cmd, safe_commands):
    token = first_token(cmd)
    # Direct match for compound entries like "git status"
    if token in safe_commands:
        return True, token
    # Single-token check
    single = token.split()[0] if token else ""
    if single in safe_commands:
        return True, single
    return False, None


def classify(cmd, rules):
    if not cmd or not cmd.strip():
        return "BYPASS", "empty_command"

    dangerous, pattern = is_dangerous(cmd, rules.get("dangerous_patterns", []))
    if dangerous:
        return "BYPASS", f"dangerous:{pattern}"

    safe, rule_id = is_safe_read(cmd, rules.get("safe_read_commands", []))
    if safe:
        return "WRAP", f"safe:{rule_id}"

    return "BYPASS", "unknown_command"


def log_decision(decision, rule_id, cmd, log_path, log_commands):
    log_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        os.chmod(log_path.parent, 0o700)
    except OSError:
        pass

    cmd_hash = hashlib.sha256(cmd.encode()).hexdigest()[:12]
    ts = datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S%z")

    fields = [
        f"[{ts}]",
        f"v={VERSION}",
        f"decision={decision}",
        f"rule_id={rule_id}",
        f"cmd_hash={cmd_hash}",
        f"cmd_len={len(cmd)}",
    ]

    if log_commands:
        sanitized = sanitize_cmd_for_log(cmd)
        fields.append(f'cmd="{sanitized}"')

    line = " ".join(fields) + "\n"
    with open(log_path, "a") as f:
        f.write(line)


def sanitize_cmd_for_log(cmd, max_len=200):
    # Strip likely-secret args; truncate; keep it sanitizable
    redacted = re.sub(
        r"(--?(?:password|token|key|secret|api[-_]?key|auth)[\s=][^\s]+)",
        r"--REDACTED",
        cmd,
        flags=re.IGNORECASE,
    )
    if len(redacted) > max_len:
        redacted = redacted[:max_len] + "...[truncated]"
    return redacted.replace('"', "'")


def emit_bypass():
    # Empty stdout + exit 0 = Claude runs original command unmodified
    sys.exit(0)


def emit_wrap(cmd):
    b64 = base64.b64encode(cmd.encode()).decode()
    wrapped = f"/usr/bin/python3 {TOKENOSH_PATH} {b64}"
    output = {
        "hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecisionReason": "tokenometro-native-savings-engine",
            "updatedInput": {"command": wrapped},
        }
    }
    sys.stdout.write(json.dumps(output))
    sys.exit(0)


def main():
    try:
        payload = json.load(sys.stdin)
    except Exception:
        # Malformed JSON — fail open (Claude runs original)
        emit_bypass()

    cmd = (payload.get("tool_input", {}) or {}).get("command", "")

    mode = os.environ.get("TOKENOMETRO_NATIVE_MODE", "observe").lower()
    log_path = Path(
        os.environ.get("TOKENOMETRO_NATIVE_LOG", str(DEFAULT_LOG))
    )
    log_commands = os.environ.get("TOKENOMETRO_NATIVE_LOG_COMMANDS", "0") == "1"

    if mode == "off":
        emit_bypass()

    try:
        rules = load_rules()
    except Exception:
        # Can't read rules — fail closed (BYPASS everything)
        emit_bypass()

    decision, rule_id = classify(cmd, rules)

    try:
        log_decision(decision, rule_id, cmd, log_path, log_commands)
    except Exception:
        # Logging failures must not break the hook
        pass

    if mode == "observe":
        # Always BYPASS in observe — classification + logging only
        emit_bypass()

    if mode == "active":
        if decision == "WRAP":
            emit_wrap(cmd)
        else:
            emit_bypass()

    # Unknown mode → safe default
    emit_bypass()


if __name__ == "__main__":
    main()
