#!/usr/bin/env bash
# smoke_statusline.sh — fixtures + invariants check para statusline/tokenometro.sh
# Local-only, no side-effects, no network.

set -u

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/statusline/tokenometro.sh"
FIXTURES="$(cd "$(dirname "$0")" && pwd)/fixtures/statusline"
FAIL=0
PASS=0

if [ ! -x "$SCRIPT" ]; then
  echo "FAIL: script not executable or missing: $SCRIPT"
  exit 1
fi

check() {
  local name="$1"
  local cond="$2"
  if eval "$cond"; then
    echo "  ✓ $name"
    PASS=$((PASS+1))
  else
    echo "  ✗ $name"
    FAIL=$((FAIL+1))
  fi
}

echo "[smoke_statusline] running"

# Test 1-3: each fixture produces non-empty output containing '%'
for f in "$FIXTURES"/low_context.json "$FIXTURES"/mid_context.json "$FIXTURES"/high_context.json; do
  name=$(basename "$f" .json)
  out=$("$SCRIPT" < "$f" 2>&1) || { echo "  ✗ $name (script exit non-zero)"; FAIL=$((FAIL+1)); continue; }
  check "$name produces non-empty output" "[ -n \"\$out\" ]"
  check "$name output contains '%'"        "echo \"\$out\" | grep -q '%'"
  check "$name default branding is Tokenômetro" "echo \"\$out\" | grep -q 'Tokenômetro'"
  check "$name default does NOT contain LUMINA OS V3.0" "! echo \"\$out\" | grep -q 'LUMINA OS V3.0'"
done

# Test 4: theme=lumina opt-in shows the alternative header
echo "[smoke_statusline] theme opt-in"
out=$(TOKENOMETRO_THEME=lumina "$SCRIPT" < "$FIXTURES"/mid_context.json 2>&1)
check "theme=lumina shows LUMINA OS V3.0" "echo \"\$out\" | grep -q 'LUMINA OS V3.0'"
check "theme=lumina does NOT show 'Tokenômetro' default header" "! echo \"\$out\" | head -1 | grep -qE '^Tokenômetro '"

# Test 5: minimal/empty JSON does not crash the script
echo "[smoke_statusline] resilience (minimal JSON)"
out=$(echo '{}' | "$SCRIPT" 2>&1) || true
check "minimal JSON ({}) produces non-empty output" "[ -n \"\$out\" ]"
check "minimal JSON output contains 0%" "echo \"\$out\" | grep -q '0%'"

# Test 6: economy mode triggers on high context when threshold matched
echo "[smoke_statusline] economy mode"
out=$(TOKENOMETRO_ECONOMY_MODE=on TOKENOMETRO_ECONOMY_THRESHOLD=60 "$SCRIPT" < "$FIXTURES"/high_context.json 2>&1)
check "economy_mode=on with threshold 60 on 75% ctx shows ⚠ compactar" "echo \"\$out\" | grep -q 'compactar'"

echo ""
echo "[smoke_statusline] result: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -gt 0 ] && exit 1 || exit 0
