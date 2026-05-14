# Native Engine — Dogfood Report (Observe Mode)

> **Status:** validação parcial (shared-session). Validação independente em nova sessão Claude Code = `[PENDING]`.
> **Date:** 2026-05-14
> **Engine version:** Tokenometro Native Savings Engine v0.1.0 (CP6 prototype)

---

## 1. Environment

- **OS:** macOS 14 (Darwin 25.5.0)
- **Shell:** zsh
- **jq version:** preinstalled (Homebrew)
- **python3 version:** /usr/bin/python3 (system)
- **Claude Code:** Opus 4.7 1M, current session
- **Repo commit:** `d368beb CP6 add native savings engine prototype`
- **Native mode:** `observe` (TOKENOMETRO_NATIVE_MODE=observe, set inline no command do hook)
- **SafeRTK ainda ativo?** Sim — preservado em posição [1] do PreToolUse Bash, intacto.

## 2. Settings change

- **Backup path:** `~/.tokenometro/backups/settings.json.pre-native-observe.20260514T012750.bak` (5836 bytes, mode 600)
- **Validação JSON antes:** ✓
- **Validação JSON depois:** ✓
- **Hooks PreToolUse Bash antes:**
  - `[0]` `~/.tokenometro/bin/safertk_hook.sh`
  - `[1]` `$HOME/.claude/hooks/pre_codex_call.sh`
- **Hooks PreToolUse Bash depois:**
  - `[0]` `TOKENOMETRO_NATIVE_MODE=observe TOKENOMETRO_NATIVE_LOG="$HOME/.tokenometro/logs/native.log" /usr/bin/python3 $HOME/Desktop/_PROJETOS/tokenometro/savings/native_hook.py`
  - `[1]` `~/.tokenometro/bin/safertk_hook.sh`
  - `[2]` `$HOME/.claude/hooks/pre_codex_call.sh`
- **statusLine intacto.** Stop hook intacto. PreCompact hook intacto.

### Rollback command (testado conceptualmente, não executado)

```bash
cp ~/.tokenometro/backups/settings.json.pre-native-observe.20260514T012750.bak ~/.claude/settings.json
python3 -m json.tool ~/.claude/settings.json >/dev/null
```

E abrir nova sessão Claude Code.

## 3. Runtime sample

**`CONFLITO DE INTERESSE`:** captura abaixo é da MESMA sessão Claude Code que rodou o install do CP6 e a edição do settings.json. Não é amostra independente. R10 caminho (c) aplicado: checklist fixo + baixa confiança.

**Evidência empírica de que native_hook foi carregado nesta sessão (apesar de hooks normalmente carregarem só em boot):**

Entries em `~/.tokenometro/logs/native.log` posteriores à edição do settings (12:27:50 BRT):

```
[2026-05-14T04:28:07+0000] v=0.1.0 decision=BYPASS rule_id=dangerous:> cmd_hash=f0ab6ccd2ff0 cmd_len=440
```

Esse cmd_hash corresponde a um comando Bash desta sessão (`ls /tmp | head -3 > /dev/null` ou similar com redirect). native_hook detectou pattern dangerous `>` e BYPASSou corretamente.

Pattern observado é consistente com a descoberta do CP4.6: Claude Code recarrega settings.json em algum trigger durante a sessão (não exige novo boot). Mas isso NÃO substitui validação independente — comportamento de reload pode variar.

## 4. Classification summary

Total decisions em `native.log` (3 entries):

| timestamp | decision | rule_id | cmd_hash | cmd_len |
|---|---|---|---|---|
| 2026-05-14T04:19:17 | WRAP | safe:ls | a32c850bee3a | 11 |
| 2026-05-14T04:19:17 | BYPASS | dangerous:\\brm\\b | 93dcf6ae0552 | 15 |
| 2026-05-14T04:28:07 | BYPASS | dangerous:> | f0ab6ccd2ff0 | 440 |

Observações:
- Primeira entry (`WRAP safe:ls`) é do smoke quick lá no início — não dogfood real.
- Segunda entry (`BYPASS dangerous:rm`) idem — teste deliberado.
- Terceira entry (`BYPASS dangerous:>`) é runtime real desta sessão pós-edit.
- **Amostra runtime real: n=1.** Insuficiente pra conclusão sobre classificação.

**`[PENDING — new session]`** Auditoria completa do log após múltiplas sessões de trabalho real é necessária pra:
- contagem WRAP vs BYPASS em volume
- top rule_id frequência
- gaps óbvios (comando seguro classificado como unknown)

## 5. Gaps encontrados

**`[PENDING — new session]`** — sem amostra suficiente nesta sessão pra identificar gaps de classificação reais.

Hipóteses a verificar em nova sessão:
- `ps aux`, `lsof`, `netstat`, `sort`, `uniq`, `tar tf` provavelmente vão aparecer como `unknown_command` no log. Candidatos a expansão de safe_read_commands.
- Comandos com aspas esquisitas podem escapar dangerous_patterns. Vigilar.
- Overhead percebido subjetivamente: nenhum nesta sessão. Mas Python startup ~30-50ms × hooks = pode somar em workflows de alto volume. `[estimativa, não medida sistematicamente]`.

## 6. Recomendação

**Continuar observe.** Não escalar pra active mode ainda. CP8 active mode em sandbox depende de:

1. **Amostra runtime real >= 50 entries** em native.log em sessões variadas de trabalho do user.
2. **Zero command quebrado** documentado em nova sessão.
3. **Auditoria de gaps em rules.json** com pelo menos 1 patch quando algum comando comum aparecer como `unknown_command` repetidamente.
4. **2ª passagem hostil externa** sobre o código native (R10 caminho a) por outra sessão Claude OU pelo Filósofo direto.

`[PENDING]`: itens 1-3 acontecem em uso real, não em validação de uma sessão isolada.

## 7. Rollback

**Testado apenas conceptualmente nesta sessão.** Não executado pra preservar o dogfood ativo conforme spec do CP7.

Comando exato pra restaurar:

```bash
cp ~/.tokenometro/backups/settings.json.pre-native-observe.20260514T012750.bak ~/.claude/settings.json
python3 -m json.tool ~/.claude/settings.json >/dev/null && echo "JSON valid"
grep -n "native_hook\|safertk_hook\|tokenometro.sh" ~/.claude/settings.json
```

Esperado pós-rollback:
- `safertk_hook.sh` em posição [0] do PreToolUse Bash
- `pre_codex_call.sh` em posição [1]
- statusLine intacto
- Sem referências a `native_hook.py`

Abrir nova sessão Claude Code pra confirmar carregamento sem native hook.

---

## Sinal de maturação (compasso v0.2.1)

Este é execução de decisão + corte arquitetural em settings.json real do user. 3 dos 4 riscos disparam:

- **Risco de elegância:** mínimo nesta execução — patch JSON é cirúrgico, não há texto floreador.
- **Auto-revisão:** sim — código native foi escrito por mim no CP6, agora testado por mim no CP7, mesma sessão. R10 caminho (c) aplicado.
- **Cenário inventado:** não — settings.json real, log real, comando real executado capturado em log.
- **Falta de fonte:** sim — Claude Code reload behavior (recarregou settings sem boot novo) é empírico pra este caso, não documentado oficialmente. Marcação aplicada no item 3.

**Limitação fundamental do CP7 nesta sessão:** sou a mesma instância Claude Code que produziu o native_hook + adicionou ao settings + agora testa. Não há blindagem epistêmica. Critérios de pronto #4 ("Nova sessão validada"), #5 ("native.log com decisões reais"), #6 ("safertk.log ainda funcionando"), #9 ("Nenhum comando quebrado") **só fecham empiricamente em nova sessão**.

Reportar isso aberto > forçar conclusão. P16 anti-mentira operacional.
