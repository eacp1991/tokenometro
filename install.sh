#!/usr/bin/env bash
# Tokenômetro — installer
# Repo:    https://github.com/eacp1991/tokenometro
# License: MIT
# Version: 1.0.0
#
# Installs the public scripts into ~/.tokenometro/bin and wires
# ~/.claude/settings.json to use them.
#
# Local-only. No remote calls. No telemetry. No update checks.
# Backup-first. Atomic edit of settings.json. Auto-rollback on validation failure.
#
# Usage:
#   bash install.sh             # real install
#   bash install.sh --dry-run   # show planned actions, write nothing

set -uo pipefail

# === Resolve paths ===
REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC_STATUSLINE="$REPO_ROOT/statusline/tokenometro.sh"
SRC_SAFERTK="$REPO_ROOT/savings/smart_hook.sh"

TOKENOMETRO_HOME="$HOME/.tokenometro"
BIN_DIR="$TOKENOMETRO_HOME/bin"
BACKUP_DIR="$TOKENOMETRO_HOME/backups"
LOG_DIR="$TOKENOMETRO_HOME/logs"

DEST_STATUSLINE="$BIN_DIR/tokenometro.sh"
DEST_SAFERTK="$BIN_DIR/safertk_hook.sh"

CLAUDE_DIR="$HOME/.claude"
SETTINGS="$CLAUDE_DIR/settings.json"
TS="$(date '+%Y%m%dT%H%M%S')"
BACKUP_FILE="$BACKUP_DIR/settings.json.${TS}.bak"

# === Args ===
DRY_RUN=0
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    -h|--help)
      cat <<EOF
Tokenômetro installer

Usage:
  bash install.sh             real install
  bash install.sh --dry-run   show plan, write nothing
EOF
      exit 0 ;;
    *) echo "Unknown arg: $arg"; exit 2 ;;
  esac
done

prefix() { [ "$DRY_RUN" = "1" ] && echo "[dry-run] " || echo "          "; }

# === Pre-flight ===
echo "Tokenômetro installer"
echo "====================="
echo "Mode: $([ "$DRY_RUN" = "1" ] && echo dry-run || echo REAL)"
echo ""

# Check sources
for f in "$SRC_STATUSLINE" "$SRC_SAFERTK"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: source missing: $f"
    exit 1
  fi
done

# Check deps
for bin in jq python3; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    echo "ERROR: required dependency missing on PATH: $bin"
    exit 1
  fi
done

# Verify RTK present (warn only — install can still proceed)
if ! command -v rtk >/dev/null 2>&1; then
  echo "WARNING: rtk binary not found on PATH."
  echo "         SafeRTK Adapter delegates to RTK for safe commands; install RTK first or"
  echo "         the hook will pass commands through unchanged for the safe path."
  echo ""
fi

# Validate existing settings.json (must be valid JSON if present)
if [ -f "$SETTINGS" ]; then
  if ! python3 -m json.tool "$SETTINGS" >/dev/null 2>&1; then
    echo "ERROR: existing $SETTINGS is not valid JSON. Refusing to proceed."
    echo "       Fix it manually and re-run install."
    exit 1
  fi
fi

echo "$(prefix)Plan:"
echo "$(prefix)  mkdir -p $BIN_DIR"
echo "$(prefix)  mkdir -p $BACKUP_DIR"
echo "$(prefix)  mkdir -p $LOG_DIR"
echo "$(prefix)  cp $SRC_STATUSLINE → $DEST_STATUSLINE"
echo "$(prefix)  cp $SRC_SAFERTK   → $DEST_SAFERTK"
echo "$(prefix)  chmod +x destinations"
if [ -f "$SETTINGS" ]; then
  echo "$(prefix)  cp $SETTINGS → $BACKUP_FILE"
else
  echo "$(prefix)  (no existing settings.json — will create a fresh one)"
fi
echo "$(prefix)  edit settings.json:"
echo "$(prefix)    set    .statusLine = { command: $DEST_STATUSLINE, refreshInterval: 10 }"
echo "$(prefix)    ensure .hooks.PreToolUse[Bash].hooks[] has command=$DEST_SAFERTK at position 0"
echo "$(prefix)    remove any prior entry whose command contains 'rtk hook claude', 'rtk_smart_hook', or 'safertk' to avoid duplicates"
echo "$(prefix)  validate new settings.json; auto-rollback on failure"
echo ""

if [ "$DRY_RUN" = "1" ]; then
  echo "[dry-run] No changes made. Exit 0."
  exit 0
fi

# === Real install ===
mkdir -p "$BIN_DIR" "$BACKUP_DIR" "$LOG_DIR"
chmod 700 "$TOKENOMETRO_HOME" "$BACKUP_DIR" "$LOG_DIR" 2>/dev/null || true

cp "$SRC_STATUSLINE" "$DEST_STATUSLINE"
cp "$SRC_SAFERTK"   "$DEST_SAFERTK"
chmod +x "$DEST_STATUSLINE" "$DEST_SAFERTK"
echo "          copied scripts → $BIN_DIR"

mkdir -p "$CLAUDE_DIR"

# Backup existing settings
if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$BACKUP_FILE"
  chmod 600 "$BACKUP_FILE"
  echo "          backup → $BACKUP_FILE"
fi

# Atomic edit via python3
TMP_SETTINGS="${SETTINGS}.tmp.$$"
python3 - "$SETTINGS" "$TMP_SETTINGS" "$DEST_STATUSLINE" "$DEST_SAFERTK" <<'PYEOF'
import json, os, sys

src, dst, statusline_cmd, safertk_cmd = sys.argv[1:5]

if os.path.exists(src):
    with open(src) as f:
        d = json.load(f)
else:
    d = {}

# statusLine
d["statusLine"] = {
    "type": "command",
    "command": statusline_cmd,
    "refreshInterval": 10,
}

# hooks.PreToolUse[Bash matcher]
hooks = d.setdefault("hooks", {})
pretool = hooks.setdefault("PreToolUse", [])

bash_block = None
for blk in pretool:
    if isinstance(blk, dict) and blk.get("matcher") == "Bash":
        bash_block = blk
        break
if bash_block is None:
    bash_block = {"matcher": "Bash", "hooks": []}
    pretool.append(bash_block)

# Remove any prior tokenometro/rtk hook entries (avoid dupes)
keep = []
for h in bash_block.get("hooks", []):
    cmd = (h.get("command", "") or "")
    if ("rtk hook claude" in cmd
        or "rtk_smart_hook" in cmd
        or "safertk" in cmd
        or "tokenometro" in cmd):
        continue
    keep.append(h)

# Insert SafeRTK hook at position 0 (must run before any downstream Bash hook)
keep.insert(0, {"type": "command", "command": safertk_cmd})
bash_block["hooks"] = keep

with open(dst, "w") as f:
    json.dump(d, f, indent=2)
PYEOF

if ! python3 -m json.tool "$TMP_SETTINGS" >/dev/null 2>&1; then
  echo "ERROR: produced settings.json is invalid. Auto-rollback in progress."
  rm -f "$TMP_SETTINGS"
  if [ -f "$BACKUP_FILE" ]; then
    cp "$BACKUP_FILE" "$SETTINGS"
    echo "          restored from $BACKUP_FILE"
  fi
  exit 1
fi

mv "$TMP_SETTINGS" "$SETTINGS"
echo "          settings.json updated atomically"
echo ""
echo "✓ Tokenômetro installed."
echo ""
echo "Next steps:"
echo "  1. Open a NEW Claude Code session — hooks and statusLine only load at session boot."
echo "  2. Confirm visually: statusLine shows 'Tokenômetro' (or your theme) at the top."
echo "  3. To rollback at any time: bash $(cd "$(dirname "$0")" && pwd)/uninstall.sh"
echo ""
echo "Optional config: create $HOME/.tokenometro/config with shell-style KEY=\"value\""
echo "  TOKENOMETRO_THEME=\"lumina\"          # opt-in alternative header"
echo "  TOKENOMETRO_ECONOMY_MODE=\"on\""
echo "  TOKENOMETRO_ECONOMY_THRESHOLD=\"60\""
