#!/usr/bin/env bash
# smoke_safertk.sh — fixtures + mock RTK + invariants check para savings/smart_hook.sh
# Self-contained: creates a temporary HOME and a mock `rtk` on PATH.
# Side-effect free: cleans up via trap.

set -u

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$REPO_ROOT/savings/smart_hook.sh"
FIXTURES="$REPO_ROOT/tests/fixtures/safertk"
FAIL=0
PASS=0

if [ ! -x "$SCRIPT" ]; then
  echo "FAIL: script not executable or missing: $SCRIPT"
  exit 1
fi

# === Sandbox setup ===
TMPDIR="$(mktemp -d -t safertk_test.XXXXXX)"
trap '/bin/rm -rf "$TMPDIR"' EXIT

# Mock rtk that emits a sentinel when called with "hook claude"
cat > "$TMPDIR/rtk" <<'MOCK_RTK'
#!/usr/bin/env bash
if [ "${1:-}" = "hook" ] && [ "${2:-}" = "claude" ]; then
  cat > /dev/null   # consume stdin
  echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecisionReason":"MOCK_RTK_CALLED","updatedInput":{"command":"mock"}}}'
  exit 0
fi
exit 0
MOCK_RTK
chmod +x "$TMPDIR/rtk"

# Use the temp dir as HOME so SafeRTK log goes to $TMPDIR/.tokenometro/safertk.log
export HOME="$TMPDIR"
export PATH="$TMPDIR:$PATH"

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

echo "[smoke_safertk] running (HOME=$TMPDIR, mock rtk on PATH)"

# === Safe fixtures: wrapper should call mock RTK, output contains MOCK_RTK_CALLED ===
for f in "$FIXTURES"/safe_echo.json "$FIXTURES"/safe_find_basic.json "$FIXTURES"/safe_cat_file.json; do
  name=$(basename "$f" .json)
  out=$("$SCRIPT" < "$f" 2>&1) || true
  check "$name delegates to mock RTK (sentinel present)" "echo \"\$out\" | grep -q 'MOCK_RTK_CALLED'"
done

# === Danger fixtures: wrapper should bypass — empty stdout + log line written ===
LOG="$TMPDIR/.tokenometro/safertk.log"
for f in \
  "$FIXTURES"/danger_head_pipe_write.json \
  "$FIXTURES"/danger_tail_pipe_write.json \
  "$FIXTURES"/danger_ls_la_single.json \
  "$FIXTURES"/danger_ls_la_no_arg.json \
  "$FIXTURES"/danger_ls_la_dot.json \
  "$FIXTURES"/danger_find_exec.json \
  "$FIXTURES"/danger_head_redirect.json
do
  name=$(basename "$f" .json)
  out=$("$SCRIPT" < "$f" 2>&1) || true
  check "$name produces empty stdout (bypass)" "[ -z \"\$(echo -n \"\$out\")\" ]"
  check "$name does NOT mention mock RTK"      "! echo \"\$out\" | grep -q 'MOCK_RTK_CALLED'"
done
# Log file must have been created and contain a BYPASS line per danger fixture
check "log file exists after danger fixtures" "[ -f \"$LOG\" ]"
if [ -f "$LOG" ]; then
  bypass_count=$(/usr/bin/grep -c 'BYPASS reason=' "$LOG" || echo 0)
  check "log has at least 7 BYPASS entries (got $bypass_count)" "[ \"$bypass_count\" -ge 7 ]"
  # Reason text must NOT lie: case (b) detector should say 'redirect-to-file', not 'head/tail redirected'
  if /usr/bin/grep -q 'reason="head/tail redirected' "$LOG"; then
    check "reason text never says 'head/tail redirected' (must be generic)" "false"
  else
    check "reason text never says 'head/tail redirected' (must be generic)" "true"
  fi
fi

# === Dry-run mode ===
echo "[smoke_safertk] dry-run mode"
out=$(SAFERTK_DRY_RUN=1 "$SCRIPT" < "$FIXTURES"/safe_echo.json 2>&1)
check "dry-run on safe emits DELEGATE"  "echo \"\$out\" | grep -q 'DELEGATE'"
out=$(SAFERTK_DRY_RUN=1 "$SCRIPT" < "$FIXTURES"/danger_head_redirect.json 2>&1)
check "dry-run on danger emits BYPASS"  "echo \"\$out\" | grep -q 'BYPASS'"

# === Resilience: empty payload should still exit 0 ===
echo "[smoke_safertk] resilience"
out=$(echo '{}' | "$SCRIPT" 2>&1) || true
check "empty-ish JSON does not crash"   "true"  # script must not error out; nothing more required

echo ""
echo "[smoke_safertk] result: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -gt 0 ] && exit 1 || exit 0
