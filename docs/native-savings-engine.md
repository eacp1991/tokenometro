# Tokenômetro Native Savings Engine (TNS Engine)

> **Status:** experimental prototype (CP6), v0.1.0
> Off-by-default. Opt-in apenas. Não substitui a v1.0 release.

## Why this exists

O SafeRTK Adapter (que ship com v1.0) é um **curativo** sobre o RTK: bypassa 4 padrões shell que o RTK não devia reescrever, e delega o resto. Isso funciona, mas mantém o Tokenômetro dependente de um rewriter externo que altera semântica de shell de forma agressiva.

A Native Savings Engine é a **perna própria** — um caminho de economia de tokens que não depende do RTK.

## Phrase central

> **Token savings are only useful if the command still means what the user meant.**

Economia que muda semântica não é economia — é dívida silenciosa. A Native Engine prioriza preservação semântica antes de economia de bytes.

## Architectural difference vs RTK

| Aspecto | RTK | Native Engine |
|---|---|---|
| Tipo | Rewriter externo (binary Rust) | Wrapper auditável (Python stdlib) |
| Semântica de pipe/redirect | Pode ser alterada | Comandos com pipe/redirect → BYPASS |
| Dependência | Sim, externa | Não, parte do Tokenômetro |
| Auditoria de decisão | Opaca | log com `rule_id` + `cmd_hash` |
| Filosofia | Economia máxima | Semântica > economia |
| Cobertura de shell | Vasta | Conservadora (extensível) |

## Components

### `savings/native_hook.py`

PreToolUse hook compatível com Claude Code. Lê JSON do stdin, classifica o comando, decide:

- **BYPASS** — exit 0 + stdout vazio (Claude executa original sem modificação)
- **WRAP** — devolve JSON com `updatedInput.command` apontando pra `tokenosh.py <base64-do-cmd>`
- **BLOCK** — reservado pra futuras versões, não ativo

Algoritmo de classificação:

1. Carrega `rules.json`
2. Resolve `TOKENOMETRO_NATIVE_MODE` (default: `observe`)
3. Se `off` → BYPASS sempre
4. Se `observe` → classifica + loga + BYPASS sempre (fase de validação passiva)
5. Se `active`:
   - Checa `dangerous_patterns` PRIMEIRO. Match → BYPASS.
   - Checa se primeiro token está em `safe_read_commands`. Sim → WRAP.
   - Caso contrário → BYPASS (comando desconhecido = não otimizar).

### `savings/tokenosh.py`

Executor controlado de comandos read-only. Recebe base64 do comando, roda via `/bin/bash -lc`, captura stdout/stderr/exit, aplica compactação determinística.

Compactação preserva:
- Primeiras N linhas (default 80)
- Últimas N linhas (default 40)
- Marcador `[X lines omitted]` no meio
- Header com `total_lines`, `total_bytes`, `kept_head`, `kept_tail`, `dropped`
- Footer com instrução de override (`TOKENOMETRO_NATIVE_MAX_LINES=...`)

Exit code do subprocess é propagado byte-a-byte. Stderr é repassado com label `[tokenometro stderr]`.

### `savings/rules.json`

JSON simples (sem DSL). Duas listas:

- `safe_read_commands` — primeiros tokens que qualificam pra WRAP em mode=active (`ls`, `find`, `grep`, `cat`, `head`, `tail`, `wc`, `git status`, etc.)
- `dangerous_patterns` — regex patterns que disparam BYPASS imediato (redirects, pipes, heredocs, `rm`/`mv`/`cp`/`tee`, `sed -i`, `find -exec`, `xargs`, etc.)

## Modes

Configurado via env var `TOKENOMETRO_NATIVE_MODE`:

| Valor | Comportamento |
|---|---|
| `off` | Engine totalmente desabilitada. BYPASS sempre. |
| `observe` (default) | Classifica + loga decisão. BYPASS sempre. Fase de validação passiva. |
| `active` | WRAP em comandos safe_read. BYPASS em dangerous ou unknown. |

## Logging

Default log path: `~/.tokenometro/logs/native.log`. Override via `TOKENOMETRO_NATIVE_LOG`.

Cada linha (formato shell-greppable):

```
[2026-05-14T04:19:17+0000] v=0.1.0 decision=WRAP rule_id=safe:ls cmd_hash=a32c850bee3a cmd_len=11
```

Por padrão, **o comando completo NÃO é logado**. Hash SHA256 truncado (12 chars) identifica o comando deterministicamente sem expor conteúdo.

Pra debug forense (opt-in explícito):

```bash
export TOKENOMETRO_NATIVE_LOG_COMMANDS=1
```

Comando é então logado **sanitizado** (args sensíveis tipo `--token=X`, `--password=Y`, `--api-key=Z` viram `--REDACTED`) e truncado a 200 chars.

## Tuning

Env vars de compactação:

| Var | Default | Função |
|---|---|---|
| `TOKENOMETRO_NATIVE_MAX_LINES` | 200 | acima disso, compacta |
| `TOKENOMETRO_NATIVE_HEAD_LINES` | 80 | linhas preservadas no início |
| `TOKENOMETRO_NATIVE_TAIL_LINES` | 40 | linhas preservadas no fim |
| `TOKENOMETRO_NATIVE_MAX_BYTES` | 120000 | acima disso, compacta |

Pra desativar compactação em comando específico: `TOKENOMETRO_NATIVE_MAX_LINES=999999 <cmd>`.

## Security & Privacy

- **Stdlib only.** Sem deps externos no runtime.
- **Local-only.** Nenhuma chamada remota. Engine roda 100% offline.
- **No telemetry.** Nada fora do `~/.tokenometro/logs/native.log` local.
- **No memory scanning.** Não lê arquivos por conta própria além do que o comando solicitado faz.
- **Conservative by design.** Anything unknown ou potencialmente perigoso → BYPASS, mantém comportamento padrão do shell.
- **Secret redaction** automática quando logging opt-in está ativo.

## Installation

**CP6 não modifica o install padrão.** A engine fica em código + testes + docs, mas o `install.sh` continua wirando apenas o SafeRTK no `~/.claude/settings.json`.

Pra testar manualmente (opt-in experimental):

```bash
# Editar ~/.claude/settings.json e trocar o command do hook PreToolUse[Bash][0]
# de:    "/Users/<seu-user>/.tokenometro/bin/safertk_hook.sh"
# pra:   "/usr/bin/python3 /caminho/pro/repo/savings/native_hook.py"
# E definir TOKENOMETRO_NATIVE_MODE=observe no shell antes de abrir Claude Code.
```

Migration real fica pra **CP7 — Dogfood Native Engine em observe mode**.

## Testing

```bash
bash tests/smoke_native.sh
```

Testa:
- Mode off/observe/active behavior across 14 fixtures (6 safe + 8 danger)
- Default logging policy (no command leaks)
- Opt-in command logging + secret redaction
- tokenosh.py: small output passthrough, large output compaction, exit code preservation, stderr labeling
- Resilience: malformed JSON fails open to BYPASS

66 assertions na suite atual.

## Known limitations (v0.1.0)

1. **rules.json é regex puro** — não cobre toda variabilidade de shell. Comando como `'rm' /tmp/foo` (com aspas) ainda é dangerous porque o regex `\brm\b` pega. Mas `\rm /tmp/foo` (com backslash) também é dangerous corretamente. Tokenization completa de shell exigiria parser real — fora de escopo CP6.
2. **Compactação por linhas, não por estrutura.** `ls -la` em diretório grande compacta lendo as primeiras + últimas linhas. Não preserva, por exemplo, o cabeçalho "total NNNN" especificamente. Aceitável pra prototype.
3. **`git diff` e `git log` em diff/log grandes podem perder contexto crítico no meio.** Workaround: aumentar `TOKENOMETRO_NATIVE_MAX_LINES` ou rodar com mode=off.
4. **Sem fallback pra RTK.** Se um comando é classificado como `unknown_command`, vai BYPASS — mas o RTK ainda poderia ter algo a ganhar ali (no SafeRTK Adapter). CP7+ pode adicionar fallback chain.
5. **Performance:** ~30-50ms overhead por hook (Python startup + classify). Aceitável pra mode=observe; vigilar em mode=active com volume alto de comandos.

## Migration philosophy

> CP6 não é "matar o RTK". É provar que a gente consegue substituir o RTK sem virar o RTK.

Sequência prevista:

1. **CP6 (este):** classifica. Engine existe, mode=observe é capaz de logar decisões sem alterar nada. SafeRTK continua ativo.
2. **CP7:** dogfood Native em observe mode no ambiente do autor. Validar que classificação reflete uso real.
3. **CP8:** dogfood Native em active mode opt-in. SafeRTK ainda ativo como fallback.
4. **CP9+:** migration real. SafeRTK move pra modo legado/opcional. README atualiza pra apontar Native como caminho default.

Cada degrau exige validação empírica. Velocidade economizada > economia rápida.
