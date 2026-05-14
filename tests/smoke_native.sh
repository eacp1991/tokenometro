#!/usr/bin/env bash
# smoke_native.sh — tests Tokenometro Native Savings Engine prototype.
# Self-contained: uses mktemp -d as HOME so the user's real ~/.tokenometro
# is never touched. No external calls. No RTK dependency.

set -u

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$REPO_ROOT/savings/native_hook.py"
EXEC="$REPO_ROOT/savings/tokenosh.py"
FIXTURES="$REPO_ROOT/tests/fixtures/native"
FAIL=0
PASS=0

if [ ! -x "$HOOK" ]; then
  echo "FAIL: native_hook.py not executable: $HOOK"
  exit 1
fi
if [ ! -x "$EXEC" ]; then
  echo "FAIL: tokenosh.py not executable: $EXEC"
  exit 1
fi

# === Sandbox ===
TMPDIR_TEST="$(mktemp -d -t native_test.XXXXXX)"
trap '/bin/rm -rf "$TMPDIR_TEST"' EXIT
export HOME="$TMPDIR_TEST"

check() {
  local name="$1"; local cond="$2"
  if eval "$cond"; then
    echo "  ✓ $name"
    PASS=$((PASS + 1))
  else
    echo "  ✗ $name"
    FAIL=$((FAIL + 1))
  fi
}

# Helper: run hook with given mode + fixture, capture stdout
run_hook() {
  local mode="$1"; local fixture="$2"
  TOKENOMETRO_NATIVE_MODE="$mode" /usr/bin/python3 "$HOOK" < "$fixture" 2>/dev/null
}

# === Mode off: always BYPASS (empty stdout) ===
echo "[smoke_native] mode=off — always BYPASS"
for f in "$FIXTURES"/safe_*.json "$FIXTURES"/danger_*.json; do
  name=$(basename "$f" .json)
  out=$(run_hook off "$f")
  check "$name BYPASS in mode=off" "[ -z \"\$(echo -n \"\$out\")\" ]"
done

# === Mode observe: classify + log, always BYPASS ===
echo "[smoke_native] mode=observe — classify + log + BYPASS"
LOG="$HOME/.tokenometro/logs/native.log"
/bin/rm -f "$LOG"
for f in "$FIXTURES"/safe_*.json "$FIXTURES"/danger_*.json; do
  name=$(basename "$f" .json)
  out=$(run_hook observe "$f")
  check "$name BYPASS in mode=observe" "[ -z \"\$(echo -n \"\$out\")\" ]"
done
check "log file created in observe mode" "[ -f \"$LOG\" ]"
if [ -f "$LOG" ]; then
  log_lines=$(/usr/bin/wc -l < "$LOG" | /usr/bin/tr -d ' ')
  check "log has 14 entries (got $log_lines)" "[ \"$log_lines\" -eq 14 ]"
  # Default mode should NOT log full command
  if /usr/bin/grep -q 'cmd="' "$LOG"; then
    check "log does NOT contain cmd= by default" "false"
  else
    check "log does NOT contain cmd= by default" "true"
  fi
fi

# === Mode active: WRAP safe, BYPASS danger ===
echo "[smoke_native] mode=active — WRAP safe, BYPASS danger"
for f in "$FIXTURES"/safe_*.json; do
  name=$(basename "$f" .json)
  out=$(run_hook active "$f")
  check "$name WRAP in mode=active (output contains tokenosh.py)" \
    "echo \"\$out\" | grep -q 'tokenosh.py'"
  check "$name WRAP output is valid JSON" \
    "echo \"\$out\" | /usr/bin/python3 -m json.tool > /dev/null 2>&1"
done
for f in "$FIXTURES"/danger_*.json; do
  name=$(basename "$f" .json)
  out=$(run_hook active "$f")
  check "$name BYPASS in mode=active (empty stdout)" \
    "[ -z \"\$(echo -n \"\$out\")\" ]"
done

# === Opt-in command logging ===
echo "[smoke_native] opt-in command logging (TOKENOMETRO_NATIVE_LOG_COMMANDS=1)"
/bin/rm -f "$LOG"
out=$(echo '{"tool_name":"Bash","tool_input":{"command":"ls --token=SECRET_VALUE /tmp"}}' | \
  TOKENOMETRO_NATIVE_MODE=observe TOKENOMETRO_NATIVE_LOG_COMMANDS=1 \
  /usr/bin/python3 "$HOOK")
if [ -f "$LOG" ]; then
  check "log contains cmd= when opt-in" "/usr/bin/grep -q 'cmd=' \"$LOG\""
  check "log REDACTS --token= argument" "/usr/bin/grep -q -- '--REDACTED' \"$LOG\""
  check "log does NOT contain SECRET_VALUE plaintext" \
    "! /usr/bin/grep -q SECRET_VALUE \"$LOG\""
fi

# === tokenosh.py: small output passes through ===
echo "[smoke_native] tokenosh.py small output"
B64=$(echo -n "echo hello-tokenosh" | /usr/bin/base64)
out=$(/usr/bin/python3 "$EXEC" "$B64" 2>/dev/null)
ec=$?
check "small output returned intact" "echo \"\$out\" | grep -q 'hello-tokenosh'"
check "small output exit code = 0" "[ \"$ec\" -eq 0 ]"

# === tokenosh.py: large output compacts ===
echo "[smoke_native] tokenosh.py large output"
B64=$(echo -n "seq 1 1000" | /usr/bin/base64)
out=$(/usr/bin/python3 "$EXEC" "$B64" 2>/dev/null)
check "large output shows compaction header" \
  "echo \"\$out\" | grep -q 'output compacted'"
check "large output reports total_lines" \
  "echo \"\$out\" | grep -q 'total_lines=1000'"
check "large output keeps head line '1'" "echo \"\$out\" | grep -qE '^1$'"
check "large output keeps tail line '1000'" "echo \"\$out\" | grep -qE '^1000$'"
check "large output omits middle lines marker" \
  "echo \"\$out\" | grep -q 'lines omitted'"

# === tokenosh.py: exit code preserved ===
echo "[smoke_native] tokenosh.py exit code preservation"
B64=$(echo -n "false" | /usr/bin/base64)
/usr/bin/python3 "$EXEC" "$B64" >/dev/null 2>&1
ec=$?
check "exit code 1 (false) preserved" "[ \"$ec\" -eq 1 ]"

B64=$(echo -n "exit 42" | /usr/bin/base64)
/usr/bin/python3 "$EXEC" "$B64" >/dev/null 2>&1
ec=$?
check "exit code 42 preserved" "[ \"$ec\" -eq 42 ]"

# === tokenosh.py: stderr labeled ===
echo "[smoke_native] tokenosh.py stderr handling"
B64=$(echo -n "echo to-stderr >&2" | /usr/bin/base64)
err=$(/usr/bin/python3 "$EXEC" "$B64" 2>&1 >/dev/null)
check "stderr is captured + labeled" \
  "echo \"\$err\" | grep -q '\\[tokenometro stderr\\]'"

# === Resilience: malformed JSON ===
echo "[smoke_native] resilience"
out=$(echo 'not json' | TOKENOMETRO_NATIVE_MODE=active /usr/bin/python3 "$HOOK" 2>/dev/null)
ec=$?
check "malformed JSON does not crash hook (exit 0)" "[ \"$ec\" -eq 0 ]"
check "malformed JSON returns empty stdout (fail open to BYPASS)" \
  "[ -z \"\$(echo -n \"\$out\")\" ]"

echo ""
echo "[smoke_native] result: PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -gt 0 ] && exit 1 || exit 0
