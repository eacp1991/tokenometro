# Dogfood Report — Local (2026-05-13)

> Honesto e parcial. Itens com `[PENDING]` ficaram fora do alcance da sessão atual e estão documentados explicitamente.

## Environment

- OS:                          macOS 14 (Darwin 25.5.0)
- Shell:                       zsh
- jq version:                  preinstalled via Homebrew
- python3 version:             /usr/bin/python3 (system, ≥3.9)
- RTK installed?:              yes — `rtk 0.38.0` at `/opt/homebrew/bin/rtk` (was already active via `~/.claude/hooks/rtk_smart_hook.sh` before install)
- Claude Code version:         current session (Opus 4.7 1M)

## Install

- Ran `bash install.sh --dry-run` first? **yes**
- Dry-run output looked correct? **yes** — plan listed every action precisely, no surprises
- Ran real install? **yes**
- Install exit code: **0**
- Backup file created at:      `~/.tokenometro/backups/settings.json.20260513T120108.bak` (5783 bytes, mode 600)
- `~/.tokenometro/bin/` contents after install:
  - `tokenometro.sh` (4710 bytes, executable)
  - `safertk_hook.sh` (4172 bytes, executable)

## Validation

- `python3 -m json.tool ~/.claude/settings.json` valid? **yes**
- `statusLine` points to `~/.tokenometro/bin/tokenometro.sh`? **yes**
- `hooks.PreToolUse[Bash]` first entry points to `~/.tokenometro/bin/safertk_hook.sh`? **yes** (position 0)
- Other hooks preserved? **yes** — `$HOME/.claude/hooks/pre_codex_call.sh` continua em posição 1
- Any duplicate hook entries left behind? **no** — install removeu o entry anterior `$HOME/.claude/hooks/rtk_smart_hook.sh` e substituiu sem duplicar

### Diff settings.json vs backup (essencial)

```
-    "command": "$HOME/.claude/hooks/rtk_smart_hook.sh"
+    "command": "$HOME/.tokenometro/bin/safertk_hook.sh"

-  "command": "~/.claude/tokenometro.sh",
+  "command": "$HOME/.tokenometro/bin/tokenometro.sh",
```

Plus 1 mudança cosmética detectada: `"português (brasil)"` virou `"português (brasil)"`. Causa: `json.dump()` do Python usa `ensure_ascii=True` por default. Funcionalmente equivalente (Claude Code parseia ambos). **Patch sugerido v1.0.1:** passar `ensure_ascii=False` no `json.dump()` pra preservar bytes UTF-8 originais.

## Sample run do statusline instalado

Alimentando JSON sintético direto:

```
$ echo '{"context_window":{"used_percentage":42},"rate_limits":{"five_hour":{"used_percentage":25,"resets_at":1778219400},"seven_day":{"used_percentage":15,"resets_at":1778594400}}}' | ~/.tokenometro/bin/tokenometro.sh

Tokenômetro 🟢 █████░░░░░░░░░░░░░░░ 25% 5h →08:50 | wk 15% | window 42% | 0 tok
```

Header **Tokenômetro** (default neutro, confirmado ✓). Barra renderiza, cores ANSI funcionam, reset ETA em TZ detectado. **OK.**

## Visual confirmation in a NEW Claude Code session

- Opened new Claude Code session? **[PENDING]** — esta sessão é a que rodou o install. Hooks e statusLine só carregam em boot. **Próxima sessão Claude Code vai validar.**
- statusLine renders correctly? **[PENDING]** — depende do item acima
- Header is `Tokenômetro` by default? **provavelmente yes** (sample run direto confirmou), mas precisa de validação visual em sessão real
- Theme=lumina test? **[NOT TESTED IN THIS SESSION]** — fácil de validar criando `~/.tokenometro/config` com `TOKENOMETRO_THEME="lumina"` e abrindo nova sessão

## SafeRTK active test

- Triggered a benign command and saw normal behavior? **[PENDING]** — esta sessão usa hook antigo em memória; só nova sessão vai rodar o `safertk_hook.sh` instalado
- Triggered a danger pattern? **[PENDING]** — mesma razão
- Log file at `~/.tokenometro/safertk.log`? **[PENDING]** — vai aparecer assim que houver bypass em nova sessão

Smoke tests automatizados (CI-equivalent) confirmaram lógica:

```
smoke_statusline: PASS=17 FAIL=0
smoke_safertk:    PASS=18 FAIL=0
audit:            PASS — no private strings leaked
smoke.sh: ALL GREEN
```

## Confusion points

- **`json.dump()` mexe no encoding unicode** — surpresa cosmética, não funcional. Sugiro `ensure_ascii=False` na v1.0.1.
- **Hooks só carregam em nova sessão** — comportamento do Claude Code, não bug do Tokenômetro, mas o instalador deveria sinalizar isso ainda mais alto. README já avisa, mas o `install.sh` poderia imprimir um aviso final em ANSI yellow.
- **Sample run mostra `0 tok`** quando JSON sintético não tem `total_input_tokens`. Funcionamento esperado, mas considerar renderizar `--` ou ocultar a coluna `tok` quando o valor é 0 e o payload claramente é sintético/parcial.

## Rollback

- Ran `bash uninstall.sh --dry-run`? **yes**
- Plan looked right? **yes** — detectou backup `settings.json.20260513T120108.bak` corretamente, listou remoção dos binaries, preservou backups/logs
- Ran real `bash uninstall.sh`? **NO** — preferência do plano CP4 foi `dry-run + documentar`. Dogfood permanece **ATIVO** pra próxima sessão validar visualmente.
- Will re-test rollback later by:
  1. Opening new Claude Code session (validates install funcional)
  2. Then `bash uninstall.sh` (real rollback)
  3. Open another session (validates rollback funcional)
  4. Then `bash install.sh` again (leaves dogfood active)

## Notes / Suggestions

- **v1.0.1 candidate patches:**
  1. `json.dump(..., ensure_ascii=False)` no install.sh
  2. Big ANSI-yellow warning final no install.sh: "⚠ Open a NEW Claude Code session to activate"
  3. Render `--` em vez de `0` em `tok` quando claramente não houver payload de tokens
- **v1.1 considerations:**
  1. `install.sh` poderia ter flag `--check` que reporta "instalado vs não-instalado" sem mudar nada
  2. `uninstall.sh --list-backups` listando todos pra escolher
- **Anti-pattern não cometido (bom registrar):** install **NÃO** apagou hooks de outras categorias (Stop hook do dream, PreCompact hook do rem). Apenas tocou em `hooks.PreToolUse[Bash]` que é o seu escopo. Bom comportamento.

## Veredito do autor sobre a v1.0

Pronto pra dogfood externo (Lucas/Gabi/Breno) após esta sessão validar visualmente em nova sessão Claude Code. Antes disso, **um único patch (`ensure_ascii=False`)** vale a pena pra evitar pergunta inevitável "por que mexeu no meu `português`?".
