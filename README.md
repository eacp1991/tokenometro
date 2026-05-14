# Tokenômetro

> **Tokenômetro helps Claude Code users see context pressure, preserve RTK savings, and avoid dangerous shell rewrites.**

v1.0 — open source, MIT, local-only.

---

## What it does

Tokenômetro tem duas peças que se complementam:

- **HUD em tempo real** (`statusline/tokenometro.sh`) — substitui o statusLine do Claude Code com uma linha que mostra rate-limit 5h/weekly, % do context window, ETA do reset, total de tokens e cache hit %.
- **SafeRTK Adapter** (`savings/smart_hook.sh`) — wrapper defensivo do RTK hook. Detecta 4 padrões de shell que **não** podem ser reescritos sem risco e bypassa pra eles. Comandos seguros continuam economizando tokens via RTK normal.

## Features

- Real-time rate-limit + context window HUD via `statusLine` do Claude Code
- Color-coded bar (verde/amarelo/laranja/vermelho conforme uso 5h)
- Theme `default` (neutro) ou `lumina` (opt-in via env var)
- Economy mode opcional — destaque visual quando context window passa de um threshold
- SafeRTK bypassa 4 padrões shell historicamente perigosos:
  - `head|tail ... | (mv|cp|tee|sponge|rsync|dd)` — pipe destrutivo
  - `head|tail > file` — redirect com risco de truncate
  - `ls -l/-la` (com ou sem path) — RTK over-compresses
  - `find ... -exec ...` — RTK reescreve action incorretamente
- `--dry-run` em install/uninstall + SafeRTK
- Atomic edit + auto-rollback de `~/.claude/settings.json`
- Sandbox dedicado em `~/.tokenometro/{bin,backups,logs}`

## Installation

```bash
git clone https://github.com/eacp1991/tokenometro.git
cd tokenometro
bash install.sh --dry-run     # preview, escreve nada
bash install.sh               # instala
```

O `install.sh`:

1. Cria `~/.tokenometro/{bin,backups,logs}` (mode `700`).
2. Copia `statusline/tokenometro.sh` → `~/.tokenometro/bin/tokenometro.sh` (executável).
3. Copia `savings/smart_hook.sh` → `~/.tokenometro/bin/safertk_hook.sh` (executável).
4. **Backup atômico** de `~/.claude/settings.json` → `~/.tokenometro/backups/settings.json.<timestamp>.bak`.
5. Edita `~/.claude/settings.json` via Python stdlib (write em tempfile → validate JSON → `mv` atômico):
   - Adiciona o `statusLine` apontando pra `~/.tokenometro/bin/tokenometro.sh`.
   - Injeta o hook `safertk_hook.sh` em posição 0 do `hooks.PreToolUse[Bash]`.
   - Hooks existentes (outros) são preservados.
6. **Auto-rollback** se a validação JSON do resultado falhar.

> **Importante:** hooks e statusLine do Claude Code podem requerer uma **nova sessão** pra carregar. Se o efeito não aparecer imediatamente, feche e abra o Claude Code.

## Uninstall / Rollback

```bash
bash uninstall.sh --dry-run                          # preview
bash uninstall.sh                                    # restaura backup mais recente
bash uninstall.sh --backup <path-to-.bak>            # backup específico
```

O `uninstall.sh`:

1. Descobre o backup mais recente em `~/.tokenometro/backups/`.
2. Valida o backup com `python3 -m json.tool` **antes** de restaurar.
3. Restaura `~/.claude/settings.json` atomicamente.
4. Remove apenas binários em `~/.tokenometro/bin/`. Backups e logs ficam preservados.
5. É **idempotente**: rodar 2× não erra.

### Rollback de emergência (manual)

```bash
LATEST_BAK=$(ls -t ~/.tokenometro/backups/settings.json.*.bak | head -1)
cp "$LATEST_BAK" ~/.claude/settings.json
```

E abrir uma nova sessão Claude Code.

## Testing

Suíte local reproduzível:

```bash
bash tests/smoke.sh
```

Rodadas:

- `tests/smoke_statusline.sh` — 3 fixtures (low/mid/high context) + invariants (header default, theme opt-in, JSON mínimo, economy mode).
- `tests/smoke_safertk.sh` — mock RTK self-contained dentro de `mktemp -d`, 10 fixtures (3 safe + 7 danger). Safe delega, danger bypassa, log file populado.
- `tests/audit_no_private_strings.sh` — grep contra 12 strings privadas. Zero matches obrigatório.

CI matrix em `.github/workflows/ci.yml` roda `ubuntu-latest` + `macos-latest`. **CI não instala RTK real** — usa mock self-contained.

## Security & Privacy

Compromissos públicos:

- **Local-only.** Tokenômetro **não faz** chamadas a serviços remotos. Nenhuma.
- **No telemetry.** Não coleta uso, instalações, errors, nada.
- **No remote calls.** Não baixa updates automaticamente. Você atualiza manualmente.
- **No memory scanning.** Não lê suas conversas, sessions, ou arquivos pessoais. Não acessa Claude Code transcripts.
- **No email capture.** Sem signup, sem analytics, sem newsletter.
- **Filesystem footprint mínimo:** `~/.tokenometro/` (logs próprios) + 1 entrada em `~/.claude/settings.json` (com backup automático).

Auditável em qualquer commit — sem deps externos no runtime path.

## Requirements

- **bash 4+**
- **jq** — usado pelo statusLine pra parsear JSON
- **python3** — usado pelo SafeRTK pra extrair command do hook payload, e pelo install.sh pra edit seguro de `settings.json`
- **RTK** instalado e no PATH — SafeRTK delega comandos seguros pro RTK upstream. SafeRTK **não substitui** o RTK; só adiciona uma camada defensiva antes dele.

### Configuration

Persistent config opcional em `~/.tokenometro/config` (formato shell `KEY="value"`):

```bash
TOKENOMETRO_THEME="lumina"
TOKENOMETRO_ECONOMY_MODE="on"
TOKENOMETRO_ECONOMY_THRESHOLD="60"
```

Env vars suportadas:

| Var | Default | Efeito |
|---|---|---|
| `TOKENOMETRO_TZ` | detecta via `date +%Z` | timezone do reset ETA |
| `TOKENOMETRO_THEME` | `default` (neutro) | `lumina` é um preset opt-in com header alternativo |
| `TOKENOMETRO_ECONOMY_MODE` | `off` | `on` ativa alerta visual ⚠ quando context window ≥ threshold |
| `TOKENOMETRO_ECONOMY_THRESHOLD` | `60` | percentual do context window pra disparar o alerta |
| `TOKENOMETRO_DEBUG_PAYLOAD` | `0` | `1` persiste o último payload em `~/.tokenometro/last_payload.json` |
| `SAFERTK_DRY_RUN` | `0` | `1` imprime a decisão (BYPASS/DELEGATE) do hook sem executar |

## Known limitations

- **SafeRTK BYPASS é log-only, não block.** O wrapper detecta padrões perigosos e **bypassa** a reescrita do RTK pra preservar semântica original — mas não bloqueia o comando. A decisão de design é não travar workflow. Se você quiser block, pode envelopar o hook com sua própria lógica (issue em aberto pra v1.1).
- **Multi-line commands no log viram cmd único.** O JSON que o Claude Code envia ao hook serializa multi-line shell em uma string só. Forensic funciona; parsing automático por linha precisaria splittar por `\n`.
- **Hooks/statusLine podem requerer nova sessão.** Claude Code carrega `settings.json` no boot. Em alguns casos recarrega automaticamente após `install.sh`; em outros precisa de nova sessão. Se não vir efeito, reabra o Claude Code.
- **Detector (b) regex é genérico.** O regex `\b(head|tail)\b[^|]*>[^|]` pode disparar em comando composto multi-line onde `head/tail` aparece em outra parte da string. O reason text é genérico (`redirect-to-file (truncation risk)`) pra não mentir sobre comando.

## Experimental Native Savings Engine

Um caminho de economia de tokens **sem depender do RTK** está em prototype desde CP6.

- **Off-by-default.** A v1.0 atual não ativa a engine nativa em nenhum cenário.
- **Modes:** `off` (default, código presente mas inerte), `observe` (classifica + loga, sem alterar comando), `active` (WRAP comandos read-only seguros via `savings/tokenosh.py`).
- **Conservador por design.** Anything composto (pipe, redirect, heredoc, `;`/`&&`/`||`), anything destrutivo (`rm`/`mv`/`cp`/`tee`/`sed -i`/`find -exec`/`xargs`), anything unknown → BYPASS.
- **RTK-free.** Sem deps externos no runtime — Python stdlib only.
- **Auditável.** Cada decisão logada em `~/.tokenometro/logs/native.log` com `rule_id` + hash do comando (sem expor o comando por default).

Documentação técnica + filosofia em [docs/native-savings-engine.md](docs/native-savings-engine.md).

**Status:** experimental, sem promessa de migração default. SafeRTK Adapter continua sendo o caminho padrão da v1.0. Migration real (se acontecer) é gradual: observe → active → default substitution.

## Roadmap

Ver [docs/roadmap.md](docs/roadmap.md). Sem datas, sem promessas. Issues + reactions guiam priorização.

## Changelog

Ver [CHANGELOG.md](CHANGELOG.md).

## Author

Built by Enrico Piovaccari.

- GitHub: [@enricopiovaccari](https://github.com/eacp1991)
- Instagram: https://www.instagram.com/enricoacp/
- LinkedIn: https://www.linkedin.com/in/enrico-piovaccari/

## License

MIT — ver [LICENSE](LICENSE).
