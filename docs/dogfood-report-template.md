# Dogfood Report Template

> Copy this file, rename to `dogfood-report-<date>.md`, fill in every field.
> Honesty over polish — a "no" or "didn't test" is more useful than a polished lie.

## Environment

- OS:                          (e.g. macOS 14.5 / Ubuntu 24.04)
- Shell:                       (e.g. zsh 5.9, bash 5.2)
- jq version:                  `jq --version`
- python3 version:             `python3 --version`
- RTK installed?:              (yes/no + `rtk --version` if yes)
- Claude Code version:         (from `claude --version` or settings)

## Install

- Ran `bash install.sh --dry-run` first? (yes/no)
- Dry-run output looked correct? (yes/no — describe surprises)
- Ran real install? (yes/no)
- Install exit code:
- Backup file created at:      (`~/.tokenometro/backups/settings.json.<ts>.bak`)
- `~/.tokenometro/bin/` contents after install:

## Validation

- `python3 -m json.tool ~/.claude/settings.json` valid? (yes/no)
- `statusLine` points to `~/.tokenometro/bin/tokenometro.sh`? (yes/no)
- `hooks.PreToolUse[Bash]` first entry points to `~/.tokenometro/bin/safertk_hook.sh`? (yes/no)
- Any duplicate hook entries left behind? (yes/no — describe)

## Visual confirmation in a NEW Claude Code session

> Hooks and statusLine only load at session boot. The session that ran the install will not show changes.

- Opened new Claude Code session? (yes/no)
- statusLine renders correctly? (yes/no — paste line if helpful)
- Header is `Tokenômetro` by default? (yes/no)
- Set `TOKENOMETRO_THEME=lumina` and confirmed alternative header? (yes/no/skipped)

## SafeRTK active test

- Triggered a benign command (e.g. `git status`) and saw normal behavior? (yes/no)
- Triggered a danger pattern (`head -1 /tmp/foo > /tmp/foo.bak`) and confirmed it ran unmodified? (yes/no)
- Log file at `~/.tokenometro/logs/` populated? Or at `~/.tokenometro/safertk.log`?
- Sample log line (if comfortable sharing):

## Confusion points

- README sections that felt unclear:
- Error messages that were vague:
- Defaults you didn't expect:
- Anything you almost gave up on:

## Rollback

- Ran `bash uninstall.sh --dry-run`? (yes/no)
- Plan looked right? (yes/no)
- Ran real `bash uninstall.sh`? (yes/no)
- After uninstall:
  - `~/.claude/settings.json` restored? (yes/no — diff against backup is identity)
  - `~/.tokenometro/bin/` empty? (yes/no)
  - `~/.tokenometro/backups/` preserved? (yes/no)
- Reinstalled after rollback test? (yes/no — to leave dogfood active)

## Notes / Suggestions

(Free text. Anything you want to surface.)
