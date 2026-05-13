#!/usr/bin/env bash
# Tokenometro — installer
# Repo: https://github.com/eacp1991/tokenometro
# License: MIT
#
# Status: CP1 scaffold — implementation deferred to CP2/CP3.
# This stub exists only to reserve the entry point and document the public contract.

set -euo pipefail

cat <<'EOF'
Tokenômetro installer (v0.2 — scripts extracted, install logic pending)
=======================================================================

The two real scripts are now in this repo:
  - statusline/tokenometro.sh
  - savings/smart_hook.sh

What the real install will do (NOT yet implemented):
  - Verify dependencies (jq, python3, and RTK on PATH for SafeRTK)
  - Backup ~/.claude/settings.json to ~/.tokenometro/backups/
  - Copy statusline/tokenometro.sh and savings/smart_hook.sh to ~/.tokenometro/
  - Merge JSON config into ~/.claude/settings.json:
      * statusLine pointing to ~/.tokenometro/tokenometro.sh
      * PreToolUse Bash hook pointing to ~/.tokenometro/smart_hook.sh
  - Print clear next-steps

Public contract (will not change):
  - Local-only. Never any remote call beyond fetching this script.
  - Backup-first. Never modify settings.json without backup.
  - Idempotent. Re-running must not corrupt state.
  - Reversible. Pair with uninstall.sh that restores backup cleanly.

Until install lands, you can:
  - Read statusline/tokenometro.sh and pipe a sample JSON to it to preview.
  - Read savings/smart_hook.sh and run it with --dry-run to test heuristics.

See README.md for status.
EOF

exit 0
