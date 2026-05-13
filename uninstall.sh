#!/usr/bin/env bash
# Tokenômetro — uninstaller
# Repo:    https://github.com/eacp1991/tokenometro
# License: MIT
# Version: 1.0.0
#
# Reverts the install:
#   - Restores ~/.claude/settings.json from the most recent backup (or one chosen via --backup).
#   - Removes the installed binaries in ~/.tokenometro/bin/.
#   - Keeps backups and logs intact (deletion is the user's call).
#
# Idempotent: running twice in a row does not error.
#
# Usage:
#   bash uninstall.sh                            # restore most recent backup
#   bash uninstall.sh --backup <path-to-bak>     # restore a specific backup
#   bash uninstall.sh --dry-run                  # show plan, write nothing

set -uo pipefail

TOKENOMETRO_HOME="$HOME/.tokenometro"
BIN_DIR="$TOKENOMETRO_HOME/bin"
BACKUP_DIR="$TOKENOMETRO_HOME/backups"
SETTINGS="$HOME/.claude/settings.json"

DRY_RUN=0
CHOSEN_BACKUP=""

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1; shift ;;
    --backup)  CHOSEN_BACKUP="${2:-}"; shift 2 ;;
    -h|--help)
      cat <<EOF
Tokenômetro uninstaller

Usage:
  bash uninstall.sh                          restore most recent backup
  bash uninstall.sh --backup <path-to-bak>   restore a specific backup
  bash uninstall.sh --dry-run                show plan, write nothing
EOF
      exit 0 ;;
    *) echo "Unknown arg: $1"; exit 2 ;;
  esac
done

prefix() { [ "$DRY_RUN" = "1" ] && echo "[dry-run] " || echo "          "; }

echo "Tokenômetro uninstaller"
echo "======================="
echo "Mode: $([ "$DRY_RUN" = "1" ] && echo dry-run || echo REAL)"
echo ""

# === Discover backup to restore ===
if [ -n "$CHOSEN_BACKUP" ]; then
  if [ ! -f "$CHOSEN_BACKUP" ]; then
    echo "ERROR: --backup file not found: $CHOSEN_BACKUP"
    exit 1
  fi
  BACKUP="$CHOSEN_BACKUP"
else
  # Most recent settings.json.*.bak (lexicographic = chronological for our TS format)
  BACKUP="$(/usr/bin/find "$BACKUP_DIR" -maxdepth 1 -type f -name 'settings.json.*.bak' 2>/dev/null | /usr/bin/sort | /usr/bin/tail -1)"
fi

if [ -z "$BACKUP" ] || [ ! -f "$BACKUP" ]; then
  echo "$(prefix)No backup found in $BACKUP_DIR. Settings.json will NOT be restored."
  echo "$(prefix)Continuing with binaries-only removal."
  BACKUP=""
else
  if ! python3 -m json.tool "$BACKUP" >/dev/null 2>&1; then
    echo "ERROR: chosen backup is not valid JSON: $BACKUP"
    echo "       Refusing to restore a corrupt backup. Use --backup with a different file."
    exit 1
  fi
  echo "$(prefix)Will restore $SETTINGS from: $BACKUP"
fi

# === Plan ===
if [ -d "$BIN_DIR" ] && [ -n "$(/usr/bin/find "$BIN_DIR" -mindepth 1 -maxdepth 1 -print -quit 2>/dev/null)" ]; then
  echo "$(prefix)Will remove contents of $BIN_DIR (kept backups + logs)"
else
  echo "$(prefix)No binaries to remove ($BIN_DIR empty or missing)"
fi

echo ""

if [ "$DRY_RUN" = "1" ]; then
  echo "[dry-run] No changes made. Exit 0."
  exit 0
fi

# === Real uninstall ===
if [ -n "$BACKUP" ]; then
  # Validate currently-installed settings is JSON (informational only)
  if [ -f "$SETTINGS" ]; then
    python3 -m json.tool "$SETTINGS" >/dev/null 2>&1 || \
      echo "          NOTE: current settings.json is not valid JSON; will be replaced."
  fi
  TMP="${SETTINGS}.uninstall.tmp.$$"
  cp "$BACKUP" "$TMP"
  if ! python3 -m json.tool "$TMP" >/dev/null 2>&1; then
    echo "ERROR: copy of backup failed validation. Aborting without changes."
    rm -f "$TMP"
    exit 1
  fi
  mv "$TMP" "$SETTINGS"
  echo "          restored $SETTINGS from backup"
fi

if [ -d "$BIN_DIR" ]; then
  /bin/rm -f "$BIN_DIR"/*.sh 2>/dev/null || true
  echo "          removed installed binaries from $BIN_DIR"
fi

echo ""
echo "✓ Tokenômetro uninstalled."
echo ""
echo "Preserved (your call to delete):"
echo "  - Backups in $BACKUP_DIR"
echo "  - Logs in $TOKENOMETRO_HOME/logs"
echo "  - Optional config at $TOKENOMETRO_HOME/config"
echo ""
echo "Open a new Claude Code session for the original hook configuration to take effect."
