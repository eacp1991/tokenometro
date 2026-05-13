#!/usr/bin/env bash
# audit_no_private_strings.sh — fail if any private/internal string leaks into the repo.
# Reusable: run locally and in CI. No network, no side-effects.

set -u

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

# === Hard-fail patterns: must NOT appear anywhere in the repo ===
HARD_PATTERNS=(
  "MEMPALACE"
  "BRIDGE"
  "/Users/enricopiovaccari"
  "MEMORY\\.md"
  "TOKÉMON"
  "\\.codex_current_account"
  "\\.lumina_cx_cache"
  "\\.lumina_cx_plan_sticky"
  "\\.lumina_codex_session_tokens"
  "~/\\.claude/sessions_index/"
  "207M saved"
)

# === Soft pattern: LUMINA OS V3.0 only allowed inside statusline/tokenometro.sh (theme opt-in) ===
SOFT_PATTERN_FILE="LUMINA OS V3.0"
SOFT_ALLOWED_PATH="statusline/tokenometro.sh"

# === Public-author exception (NOT in patterns above — kept for documentation here) ===
# `Enrico Piovaccari` and `@enricopiovaccari` are public MIT authorship in LICENSE/README.
# They are NOT in HARD_PATTERNS, so the grep below ignores them by construction.

FAIL=0

# Exclude tests/ from the scan: test files legitimately contain target strings
# (this auditor itself, smoke runners checking invariants, future fixtures).
# Source files (statusline/, savings/, README, LICENSE, docs/, install/uninstall,
# .github/) are still fully scanned.
GREP_EXCLUDES=(--exclude-dir=.git --exclude-dir=tests)

echo "[audit] hard patterns (zero matches required outside tests/)"
for pat in "${HARD_PATTERNS[@]}"; do
  hits=$(/usr/bin/grep -RIn "${GREP_EXCLUDES[@]}" -E "$pat" . 2>/dev/null || true)
  if [ -n "$hits" ]; then
    echo "  ✗ '$pat' matched:"
    echo "$hits" | /usr/bin/sed 's/^/      /'
    FAIL=1
  else
    echo "  ✓ '$pat' — no matches"
  fi
done

echo "[audit] soft pattern (allowed only in $SOFT_ALLOWED_PATH, outside tests/)"
soft_hits=$(/usr/bin/grep -RIln "${GREP_EXCLUDES[@]}" -F "$SOFT_PATTERN_FILE" . 2>/dev/null || true)
if [ -z "$soft_hits" ]; then
  echo "  ✓ '$SOFT_PATTERN_FILE' — no matches"
else
  unexpected=$(echo "$soft_hits" | /usr/bin/grep -v "^\./$SOFT_ALLOWED_PATH$" || true)
  if [ -n "$unexpected" ]; then
    echo "  ✗ '$SOFT_PATTERN_FILE' found outside $SOFT_ALLOWED_PATH:"
    echo "$unexpected" | /usr/bin/sed 's/^/      /'
    FAIL=1
  else
    echo "  ✓ '$SOFT_PATTERN_FILE' — only in $SOFT_ALLOWED_PATH (theme opt-in, allowed)"
  fi
fi

if [ "$FAIL" -eq 0 ]; then
  echo "[audit] PASS — no private strings leaked"
  exit 0
else
  echo "[audit] FAIL — private strings detected"
  exit 1
fi
