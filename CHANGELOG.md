# Changelog

All notable changes to Tokenômetro are documented here.
Format inspired by [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [1.0.0] — 2026-05-13

### Added

- **StatusLine HUD for Claude Code** (`statusline/tokenometro.sh`)
  - Real-time rate-limit (5h + weekly), context window pressure, ETA reset, total token count, cache hit ratio
  - Color-coded bar (green/yellow/orange/red) by 5h rate usage
  - Theme system: `default` (neutral `Tokenômetro` header) or `lumina` (opt-in alternative)
  - Economy mode opcional: visual `⚠ compactar` warning when context window ≥ configurable threshold
  - Resilient to missing or partial JSON payloads
- **SafeRTK Adapter** (`savings/smart_hook.sh`)
  - Wraps `rtk hook claude` in a `PreToolUse:Bash` hook
  - Detects 4 unsafe rewrite patterns and bypasses to preserve original shell semantics:
    - `head|tail ... | (mv|cp|tee|sponge|rsync|dd)` — destructive pipe
    - `head|tail > file` — redirect-to-file truncation risk
    - `ls -l/-la` (with or without path) — RTK over-compresses single-dir output
    - `find ... -exec ...` — RTK reshapes action arguments
  - Logs each bypass in `~/.tokenometro/safertk.log` with timestamp + reason + truncated cmd
  - Dry-run mode via `SAFERTK_DRY_RUN=1` or `--dry-run` arg
- **`install.sh`** — atomic JSON edit of `~/.claude/settings.json`, auto-rollback on validation failure, paritary `--dry-run` flag, dependency checks (jq, python3), RTK warning if missing on PATH
- **`uninstall.sh`** — idempotent rollback from most-recent backup (or `--backup <path>`), validates backup JSON before restoring, preserves logs and prior backups
- **Tests** — `tests/smoke.sh` umbrella runner; `smoke_statusline.sh` (17 assertions), `smoke_safertk.sh` (23 assertions including a mock RTK), `audit_no_private_strings.sh` (12 hard patterns + 1 soft pattern)
- **CI** — GitHub Actions matrix `ubuntu-latest` + `macos-latest`, runs smoke + audit + install/uninstall dry-run on every push
- **Docs** — `README.md`, `docs/roadmap.md`, `docs/known-issues.md`, `docs/dogfood-report-template.md`, `docs/launch-br.md`, `docs/demo-script.md`
- **Issue templates** — bug report + feature request

### Security & Privacy

- 100% local-only. Zero remote calls beyond the one-time clone.
- No telemetry, no update checker, no email capture.
- No memory scanning. No access to Claude Code transcripts or personal files.
- Filesystem footprint: `~/.tokenometro/{bin,backups,logs}` + 1 modification in `~/.claude/settings.json` (with backup).

### Known limitations (see `docs/known-issues.md`)

- SafeRTK BYPASS is log-only, not block (by design).
- Multi-line commands serialize as a single string in the log.
- Hooks/statusLine may require a new Claude Code session to take effect.
- Detector (b) regex is generic — reason text is intentionally generic to avoid lying.

### Not in v1.0 (intentionally)

- Memory consolidation module (stays out; potential v2.0 experimental, no date).
- Plugin Claude Code marketplace manifest (`plugin.json`) — manual install only for now.
- Skill `/tokenometro` configurator — manual config via env vars or `~/.tokenometro/config`.
- Hacker News launch — held for v1.1 with polish + benchmark methodology.
- Windows support — best-effort, not validated in CI.
