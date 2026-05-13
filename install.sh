#!/usr/bin/env bash
# Tokenometro — installer
# Repo: https://github.com/eacp1991/tokenometro
# License: MIT
#
# Status: CP1 scaffold — implementation deferred to CP2/CP3.
# This stub exists only to reserve the entry point and document the public contract.

set -euo pipefail

cat <<'EOF'
Tokenômetro installer (v0 scaffold)
===================================

Implementation is NOT yet shipped. Current state: scaffold only.

The real install will:
  - Detect OS (Darwin/Linux) and install jq via brew/apt/dnf
  - Backup ~/.claude/settings.json to ~/.tokenometro/backups/
  - Install statusline/tokenometro.sh + savings/smart_hook.sh
  - Merge JSON config into ~/.claude/settings.json
  - Print clear next-steps

Public contract (do not break in future revisions):
  - Local-only. Never any remote call beyond fetching this script.
  - Backup-first. Never modify settings.json without backup.
  - Idempotent. Re-running must not corrupt state.
  - Reversible. Pair with uninstall.sh that restores backup cleanly.

Wait for CP2/CP3 to land. See README.md for status.
EOF

exit 0
