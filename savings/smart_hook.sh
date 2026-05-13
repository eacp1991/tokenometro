#!/usr/bin/env bash
# SafeRTK Adapter — defensive wrapper for RTK in Claude Code
# Repo:    https://github.com/eacp1991/tokenometro
# License: MIT
# Version: 1.0.0
#
# Why this exists:
#   RTK (Rust Token Killer) rewrites every Bash command via `rtk hook claude`.
#   In the vast majority of cases this preserves shell semantics while removing
#   a lot of irrelevant output before it reaches the assistant context.
#   However, a small set of shell patterns are unsafe to rewrite blindly:
#     - `head|tail ... | <destructive-write>` — pipe semantics collapse, can corrupt files
#     - `head/tail > file` — same risk via redirect
#     - `ls -l/-la <single-dir>` — over-compression can hide directory contents
#     - `find ... -exec ...` — action arguments can be reshaped incorrectly
#   This wrapper detects those patterns BEFORE handing the input to RTK and
#   bypasses the rewrite for the matched command. All other commands are
#   delegated to `rtk hook claude` as usual, so savings are preserved on the
#   safe majority.
#
# Local-only. No remote calls. No telemetry.
#
# Requirements (runtime):
#   - RTK must be installed and on PATH (`rtk --version` works).
#   - python3 (used to extract the command from the hook JSON; ~30ms cold start).
#
# Claude Code PreToolUse hook protocol:
#   stdin:  {"tool_name":"Bash","tool_input":{"command":"..."}}
#   stdout: JSON with hookSpecificOutput.updatedInput.command  (rewrite)
#           OR empty + exit 0                                  (no rewrite)
#
# Dry-run:
#   SAFERTK_DRY_RUN=1  or  passing `--dry-run` as the only arg
#   prints the decision (BYPASS / DELEGATE) instead of acting.
#
# Logs:
#   ~/.tokenometro/safertk.log   (one line per bypass, truncated to 200 chars)

set -uo pipefail

LOG="$HOME/.tokenometro/safertk.log"
mkdir -p "$(dirname "$LOG")" 2>/dev/null
chmod 700 "$(dirname "$LOG")" 2>/dev/null || true

# === Dry-run flag ===
DRY_RUN="${SAFERTK_DRY_RUN:-0}"
if [ "${1:-}" = "--dry-run" ]; then
  DRY_RUN=1
fi

# === Read stdin once (hook payload is small JSON) ===
INPUT="$(cat)"

# === Extract command via python3 ===
CMD="$(printf '%s' "$INPUT" | /usr/bin/python3 -c '
import json, sys
try:
    d = json.load(sys.stdin)
    print(d.get("tool_input", {}).get("command", ""), end="")
except Exception:
    pass
' 2>/dev/null)"

# If no command extracted, fall through to RTK normally
if [ -z "$CMD" ]; then
  if [ "$DRY_RUN" = "1" ]; then
    echo "DELEGATE: empty command payload"
    exit 0
  fi
  printf '%s' "$INPUT" | rtk hook claude
  exit $?
fi

# === Danger heuristics (match → bypass, preserves original semantics) ===
DANGER_REASON=""

# (a) head/tail piped into a destructive writer (mv, cp, tee, sponge, rsync, dd)
if printf '%s' "$CMD" | /usr/bin/grep -qE '\b(head|tail)\b[^|]*\|[^|]*\b(mv|cp|tee|sponge|rsync|dd)\b'; then
  DANGER_REASON="head/tail piped into destructive write"

# (b) head/tail redirected to a file (truncation risk on overlap)
# Note: regex captures head/tail before a redirect, but the heuristic is by design
# generic about which command triggered it. Keep the reason text generic too —
# saying "head/tail" when the firing command was something else is dishonest.
elif printf '%s' "$CMD" | /usr/bin/grep -qE '\b(head|tail)\b[^|]*>[^|]'; then
  DANGER_REASON="redirect-to-file (truncation risk)"

# (c) ls -l/-la, with or without an explicit path, no pipe.
# RTK over-compresses ls output (single dir → looks empty). The path is optional
# so plain `ls -la` (defaults to cwd) is also covered.
elif printf '%s' "$CMD" | /usr/bin/grep -qE '^\s*ls\s+-l?[Aa]?l?(\s+[^|;&]+)?\s*$' && \
     ! printf '%s' "$CMD" | /usr/bin/grep -qE '[|;&]'; then
  DANGER_REASON="ls -l/-la (RTK over-compresses)"

# (d) find ... -exec ... (RTK may reshape the action arguments)
elif printf '%s' "$CMD" | /usr/bin/grep -qE '\bfind\b.*-exec\s+'; then
  DANGER_REASON="find -exec (RTK rewrites action)"
fi

# === Decision ===
if [ -n "$DANGER_REASON" ]; then
  TS="$(/bin/date '+%Y-%m-%dT%H:%M:%S%z')"
  CMD_TRUNC="${CMD:0:200}"
  if [ "$DRY_RUN" = "1" ]; then
    echo "BYPASS reason=\"$DANGER_REASON\" cmd=\"$CMD_TRUNC\""
    exit 0
  fi
  printf '[%s] BYPASS reason="%s" cmd="%s"\n' "$TS" "$DANGER_REASON" "$CMD_TRUNC" >> "$LOG"
  # Empty stdout + exit 0 = Claude Code runs the original command unmodified
  exit 0
fi

# === Safe path: delegate to RTK ===
if [ "$DRY_RUN" = "1" ]; then
  echo "DELEGATE: command does not match any danger pattern"
  exit 0
fi
printf '%s' "$INPUT" | rtk hook claude
exit $?
