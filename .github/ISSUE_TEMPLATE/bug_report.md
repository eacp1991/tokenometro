---
name: Bug report
about: Report a bug in Tokenômetro
title: '[bug] '
labels: bug
assignees: ''
---

## Environment

- OS:                          (e.g. macOS 14.5 / Ubuntu 24.04 / Debian 12)
- Shell:                       (e.g. zsh 5.9, bash 5.2)
- jq version:                  output of `jq --version`
- python3 version:             output of `python3 --version`
- RTK version (if using SafeRTK): output of `rtk --version`
- Claude Code version:         output of `claude --version` if available

## Install method

- [ ] Cloned repo + `bash install.sh`
- [ ] Cloned repo + manual cp / settings.json edit
- [ ] Plugin marketplace (future)
- [ ] Other (describe):

## Command that failed

```
<paste the exact command you ran>
```

## Expected behavior

What should have happened.

## Actual behavior

What happened instead.

## Relevant log excerpt

```
<paste from ~/.tokenometro/safertk.log or terminal output — REMOVE any secrets, tokens, or personal paths before pasting>
```

## settings.json relevant snippet (sanitized)

```
<paste the relevant subset of ~/.claude/settings.json, e.g. the statusLine block and the hooks.PreToolUse[Bash] block — REMOVE secrets>
```

## Reproducibility

- [ ] Reproduces every time
- [ ] Reproduces sometimes
- [ ] Reproduced once
- [ ] Cannot reproduce after first sighting

## Additional context

Anything else useful — screenshots, related issues, recent changes to your environment.
