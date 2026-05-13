#!/usr/bin/env bash
# Tokenometro — uninstaller
# Repo: https://github.com/eacp1991/tokenometro
# License: MIT
#
# Status: CP1 scaffold — implementation deferred to CP2/CP3.
# Pairs with install.sh. Designed before installation logic exists.
#
# Principle: "uninstall has to be more beautiful than install."
# Trust before magic.

set -euo pipefail

cat <<'EOF'
Tokenômetro uninstaller (v0 scaffold)
=====================================

Implementation is NOT yet shipped. Nothing to uninstall in v0.

When implemented (CP2/CP3), this will:
  - Read backup from ~/.tokenometro/backups/settings.json.pre-tokenometro.<ts>
  - Restore ~/.claude/settings.json byte-for-byte
  - Remove ~/.tokenometro/ namespace
  - Verify final state: `diff` shows zero changes vs pre-install baseline
  - Print clear confirmation

Idempotency contract:
  - Running uninstall.sh twice must not error.
  - Running uninstall.sh after a failed install must succeed and leave the
    system in a state indistinguishable from pre-install.

Manual fallback (if this script ever fails — log issue):
  1. Edit ~/.claude/settings.json, remove "statusLine" key
  2. Edit ~/.claude/settings.json, remove the Tokenometro PreToolUse hook
  3. rm -rf ~/.tokenometro/

See README.md "Rollback procedure".
EOF

exit 0
