#!/usr/bin/env bash
# Tokenômetro — Claude Code statusLine HUD
# Repo:    https://github.com/eacp1991/tokenometro
# License: MIT
# Version: 1.0.0
#
# Reads the statusLine JSON payload from Claude Code on stdin and renders a
# single-line HUD with 5h/weekly rate-limit, context window pressure, ETA reset,
# token total and cache hit ratio.
#
# Local-only. No remote calls. No telemetry. No update checks.
#
# Configuration is via env vars and an optional persistent config file:
#   ~/.tokenometro/config   (sourced if present, shell-style: KEY="value")
#
# Env vars (with defaults):
#   TOKENOMETRO_TZ                — timezone for reset ETA  (default: detect via `date +%Z`)
#   TOKENOMETRO_THEME             — "default" (neutral) or "lumina" (opt-in branded preset)
#   TOKENOMETRO_ECONOMY_MODE      — "on" / "off"          (default: off)
#   TOKENOMETRO_ECONOMY_THRESHOLD — int 0-100, context %  (default: 60)
#   TOKENOMETRO_DEBUG_PAYLOAD     — "1" persists last payload to ~/.tokenometro/last_payload.json

set -u
export LC_NUMERIC=C

# === Load persistent config if present ===
[ -f "$HOME/.tokenometro/config" ] && source "$HOME/.tokenometro/config"

# === Resolve env vars with defaults ===
# Detect the IANA zone name (e.g. "America/Sao_Paulo") rather than a numeric
# offset abbreviation. macOS 14+ and some Linux distros return "-03" from
# `date +%Z`, and exporting TZ="-03" triggers POSIX reverse interpretation
# (the libc treats it as UTC+3, displaying times 6 hours off in Brazil).
# Using the symlink target is robust across recent macOS and most Linux.
detect_tz() {
  local zone
  zone=$(readlink /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||')
  if [ -n "$zone" ]; then
    echo "$zone"
    return
  fi
  # Fall back to whatever date prints, but reject pure numeric offsets
  # (they break BSD date when re-exported via TZ).
  zone=$(date +%Z 2>/dev/null)
  case "$zone" in
    [+-][0-9]*|"") echo "UTC" ;;
    *)             echo "$zone" ;;
  esac
}
TZ_DETECTED=$(detect_tz)
export TZ="${TOKENOMETRO_TZ:-${TZ:-$TZ_DETECTED}}"
THEME="${TOKENOMETRO_THEME:-default}"
ECONOMY_MODE="${TOKENOMETRO_ECONOMY_MODE:-off}"
ECONOMY_THRESHOLD="${TOKENOMETRO_ECONOMY_THRESHOLD:-60}"
DEBUG_PAYLOAD="${TOKENOMETRO_DEBUG_PAYLOAD:-0}"

# === Theme header (opt-in branding) ===
case "$THEME" in
  lumina) HEADER="⚡LUMINA OS V3.0" ;;
  *)      HEADER="Tokenômetro"     ;;
esac

# === Input ===
input=$(cat)
if [ "$DEBUG_PAYLOAD" = "1" ]; then
  mkdir -p "$HOME/.tokenometro" 2>/dev/null
  printf '%s' "$input" > "$HOME/.tokenometro/last_payload.json" 2>/dev/null
fi

# === Parse Claude payload ===
TOTAL=$(echo "$input" | jq -r '(.context_window.total_input_tokens // 0) + (.context_window.total_output_tokens // 0)' 2>/dev/null)
CTX_PCT=$(echo "$input" | jq -r '.context_window.used_percentage // 0' 2>/dev/null | cut -d. -f1)
RATE_5H=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // 0' 2>/dev/null | cut -d. -f1)
RESET_EPOCH=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // ""' 2>/dev/null)
RATE_WK=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // 0' 2>/dev/null | cut -d. -f1)

# Defensives (handle "null" / empty / non-numeric)
[ "${TOTAL:-null}" = "null" ] || [ -z "$TOTAL" ] && TOTAL=0
[ "${CTX_PCT:-null}" = "null" ] || [ -z "$CTX_PCT" ] && CTX_PCT=0
[ "${RATE_5H:-null}" = "null" ] || [ -z "$RATE_5H" ] && RATE_5H=0
[ "${RATE_WK:-null}" = "null" ] || [ -z "$RATE_WK" ] && RATE_WK=0

# === Reset ETA ===
if [ -n "$RESET_EPOCH" ] && [ "$RESET_EPOCH" != "null" ]; then
  RESET_H=$(date -r "$RESET_EPOCH" '+%H:%M' 2>/dev/null || date -d "@$RESET_EPOCH" '+%H:%M' 2>/dev/null || echo "--:--")
else
  RESET_H="--:--"
fi

# === Cache hit % ===
CACHE_R=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0' 2>/dev/null)
CACHE_W=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0' 2>/dev/null)
[ -z "$CACHE_R" ] && CACHE_R=0
[ -z "$CACHE_W" ] && CACHE_W=0
CACHE_TOTAL=$((CACHE_R + CACHE_W))
[ "$CACHE_TOTAL" -gt 0 ] && CACHE_PCT=$((CACHE_R * 100 / CACHE_TOTAL)) || CACHE_PCT=0

# === Token formatting ===
if [ "$TOTAL" -ge 1000000 ]; then
  TOK_FMT="$(printf '%.1f' "$(echo "$TOTAL/1000000" | bc -l 2>/dev/null || echo 0)")M"
elif [ "$TOTAL" -ge 1000 ]; then
  TOK_FMT="$(printf '%.0f' "$(echo "$TOTAL/1000" | bc -l 2>/dev/null || echo 0)")K"
else
  TOK_FMT="${TOTAL}"
fi

# === Bar (20 chars wide) ===
FILLED=$((RATE_5H / 5))
[ "$FILLED" -gt 20 ] && FILLED=20
[ "$FILLED" -lt 0 ] && FILLED=0
EMPTY=$((20 - FILLED))
BAR=""
i=0; while [ "$i" -lt "$FILLED" ]; do BAR="${BAR}█"; i=$((i+1)); done
i=0; while [ "$i" -lt "$EMPTY"  ]; do BAR="${BAR}░"; i=$((i+1)); done

# === Color by 5h rate ===
if   [ "$RATE_5H" -ge 80 ]; then C="\033[31m"; DOT="🔴"
elif [ "$RATE_5H" -ge 60 ]; then C="\033[33m"; DOT="🟠"
elif [ "$RATE_5H" -ge 40 ]; then C="\033[33m"; DOT="🟡"
else                              C="\033[32m"; DOT="🟢"; fi
R="\033[0m"

# === Economy mode tag ===
ECONOMY_TAG=""
if [ "$ECONOMY_MODE" = "on" ] && [ "$CTX_PCT" -ge "$ECONOMY_THRESHOLD" ]; then
  ECONOMY_TAG=" \033[33m⚠ compactar\033[0m"
fi

# === Output ===
LINE="${HEADER} ${DOT} ${C}${BAR}${R} ${RATE_5H}% 5h →${RESET_H}"
[ "$RATE_WK" -gt 0 ] && LINE="${LINE} | wk ${RATE_WK}%"
LINE="${LINE} | window ${CTX_PCT}%${ECONOMY_TAG}"
LINE="${LINE} | ${TOK_FMT} tok"
[ "$CACHE_PCT" -gt 0 ] && LINE="${LINE} | cache ${CACHE_PCT}%"

printf "%b\n" "$LINE"
