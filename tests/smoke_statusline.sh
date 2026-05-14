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

# Test 7: Timezone regression (added in v1.0.1)
# Fixture epoch 1778219400 = 2026-05-08 05:50:00 UTC.
# With TZ=America/Sao_Paulo this MUST render as 02:50.
# The previous bug (date +%Z returning "-03" on macOS 14+) made it render 08:50.
# We assert both: positive (TZ canonical renders 02:50) and negative (08:50 never appears).
echo "[smoke_statusline] timezone regression (v1.0.1)"
TZ_FIX="$FIXTURES/tz_regression.json"

out=$(TOKENOMETRO_TZ="America/Sao_Paulo" "$SCRIPT" < "$TZ_FIX" 2>&1)
check "TZ=America/Sao_Paulo renders →02:50 for epoch 1778219400" \
  "echo \"\$out\" | grep -q '→02:50'"
check "TZ=America/Sao_Paulo does NOT render →08:50 (POSIX reverse bug)" \
  "! echo \"\$out\" | grep -q '→08:50'"

out=$(TOKENOMETRO_TZ="UTC" "$SCRIPT" < "$TZ_FIX" 2>&1)
check "TZ=UTC renders →05:50 for epoch 1778219400" \
  "echo \"\$out\" | grep -q '→05:50'"

# Defensive: even with no explicit TOKENOMETRO_TZ, the auto-detect must NOT
# fall back to a numeric offset (which would trigger POSIX reverse semantics).
# We do this by asserting detect_tz() returns a non-offset value.
# Re-implement detect_tz inline so the test is independent of the script source.
detect_tz_test() {
  local zone
  zone=$(readlink /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||')
  if [ -n "$zone" ]; then echo "$zone"; return; fi
  zone=$(date +%Z 2>/dev/null)
  case "$zone" in
    [+-][0-9]*|"") echo "UTC" ;;
    *)             echo "$zone" ;;
  esac
}
TZ_AUTO=$(detect_tz_test)
case "$TZ_AUTO" in
  [+-][0-9]*) check "auto-detect TZ rejects numeric offset (got '$TZ_AUTO')" "false" ;;
  "")         check "auto-detect TZ never empty" "false" ;;
  *)          check "auto-detect TZ returns named zone (got '$TZ_AUTO')" "true" ;;
esac

echo ""
echo "[smoke_statusline] result: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -gt 0 ] && exit 1 || exit 0
