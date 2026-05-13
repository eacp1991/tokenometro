# Roadmap

Current version: **v0 scaffold** (recipient prepared, no implementation yet).

Target for v1.0: HUD + Savings Adapter (described in [README](../README.md)).

---

## Status board

| Item | Status |
|---|---|
| v0 scaffold (this checkpoint) | in progress |
| v1.0 HUD + Savings Adapter | not started |

---

## Under consideration (no ETA, no promises)

- **v1.1 polish** — sharable presets (economy/aggressive/quiet), screenshots, optional local-only stats history
- **v2.0 experimental — Memory Mode** — local-only session consolidation with regex packs. Explicit privacy gate, opt-in path scan, redact PII. Will be developed in a separate `memory-experimental` branch and merged only after public dogfooding of v1.0 indicates demand. **Status: dragon on the map. No date.**

Issues and reactions on this repository guide priority. We do not pre-announce delivery dates.

---

## What is intentionally NOT planned

- Remote telemetry or analytics (ever)
- Update checks against remote servers
- Email capture or user accounts
- Codex CLI / Cursor support in v1.0 (may come in v2.x if there is demand)
- Replacing RTK — Tokenômetro is an adapter, not a fork

---

## How to influence the roadmap

Open an issue describing:
- The pain you have today
- What you tried
- What a fix would look like for you

PRs welcome on documented items. Discuss design first before large changes.
