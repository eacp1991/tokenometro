#!/usr/bin/env bash
# smoke.sh — umbrella runner for Tokenômetro tests.
# Runs statusLine + SafeRTK smoke suites and the private-strings audit.

set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
FAIL=0

run_step() {
  local label="$1"; shift
  echo ""
  echo "============================================================"
  echo " $label"
  echo "============================================================"
  if /bin/bash "$@"; then
    echo "  [$label] OK"
  else
    echo "  [$label] FAILED"
    FAIL=1
  fi
}

run_step "smoke_statusline" "$HERE/smoke_statusline.sh"
run_step "smoke_safertk"    "$HERE/smoke_safertk.sh"
run_step "smoke_native"     "$HERE/smoke_native.sh"
run_step "audit_no_private_strings" "$HERE/audit_no_private_strings.sh"

echo ""
echo "============================================================"
if [ "$FAIL" -eq 0 ]; then
  echo "smoke.sh: ALL GREEN"
  exit 0
else
  echo "smoke.sh: AT LEAST ONE STEP FAILED"
  exit 1
fi
