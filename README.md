# Tokenômetro

> **Tokenômetro helps Claude Code users see context pressure, preserve RTK savings, and avoid dangerous shell rewrites.**

Status: **v0 scaffold** — recipiente, não produto. Implementação real em CP2+.

---

## What it does

- **Real-time HUD** (`statusline/tokenometro.sh`) — statusLine que mostra rate-limit 5h/weekly, context window, ETA reset, total de tokens e cache hit %.
- **SafeRTK Adapter** (`savings/smart_hook.sh`) — wrapper defensivo do RTK hook. Detecta 4 padrões de shell que **não** podem ser reescritos sem risco e bypassa pra eles. Comandos seguros continuam economizando via RTK normal.
- **Safety bypass** — os 4 padrões protegidos:
  - `head|tail ... | (mv|cp|tee|sponge|rsync|dd)` — pipe destrutivo
  - `head|tail > file` — redirect com risco de truncate
  - `ls -l/-la <single-dir>` — over-compression que esconde conteúdo
  - `find ... -exec ...` — reescrita incorreta de action arguments

### Requirements

- **RTK pre-installed and on PATH** — SafeRTK não substitui o RTK; só adiciona uma camada defensiva antes dele. Instale o RTK upstream primeiro (`rtk --version` precisa funcionar).
- **bash 4+** e **jq** — para o statusLine.
- **python3** — usado pelo SafeRTK pra extrair o comando do payload JSON.

### Configuration

Persistent config opcional em `~/.tokenometro/config` (formato shell `KEY="value"`).

Env vars suportadas pelo statusLine:

| Var | Default | Efeito |
|---|---|---|
| `TOKENOMETRO_TZ` | detecta via `date +%Z` | timezone do reset ETA |
| `TOKENOMETRO_THEME` | `default` (neutral) | `lumina` é um preset opt-in com header alternativo |
| `TOKENOMETRO_ECONOMY_MODE` | `off` | `on` ativa alerta visual ⚠ quando context window ≥ threshold |
| `TOKENOMETRO_ECONOMY_THRESHOLD` | `60` | percentual do context window pra disparar o alerta |
| `TOKENOMETRO_DEBUG_PAYLOAD` | `0` | `1` persiste o último payload em `~/.tokenometro/last_payload.json` |

Env vars suportadas pelo SafeRTK:

| Var | Default | Efeito |
|---|---|---|
| `SAFERTK_DRY_RUN` | `0` | `1` imprime a decisão (BYPASS/DELEGATE) sem executar |

## Installation

Tokenômetro v1.0 já tem instalador real e reversível. **Roda localmente, sem chamadas remotas.**

```bash
# Dentro do clone do repo:
bash install.sh --dry-run    # mostra o plano sem alterar nada
bash install.sh              # instala
```

O `install.sh` faz:

1. Cria `~/.tokenometro/{bin,backups,logs}` (modo `700`).
2. Copia `statusline/tokenometro.sh` → `~/.tokenometro/bin/tokenometro.sh`.
3. Copia `savings/smart_hook.sh` → `~/.tokenometro/bin/safertk_hook.sh`.
4. Faz **backup atômico** de `~/.claude/settings.json` → `~/.tokenometro/backups/settings.json.<timestamp>.bak`.
5. Edita `~/.claude/settings.json` via Python stdlib (write em tempfile → validate JSON → `mv` atômico). Adiciona o `statusLine` e injeta o hook SafeRTK em posição 0 do `hooks.PreToolUse[Bash]`. Hooks existentes (ex: `pre_codex_call.sh`) são preservados.
6. Se a validação JSON falhar pós-edit, faz **auto-rollback** a partir do backup.

> **Importante:** hooks e statusLine no Claude Code só carregam no boot da sessão. Após instalar, abra uma **nova sessão Claude Code** pra ver o efeito.

## Uninstall / Rollback

Confiança antes de magia — o `uninstall.sh` é tão cuidadoso quanto o `install.sh`.

```bash
bash uninstall.sh --dry-run                          # mostra plano
bash uninstall.sh                                    # restaura backup mais recente
bash uninstall.sh --backup <path-to-.bak>            # restaura um backup específico
```

O `uninstall.sh`:

1. Descobre o backup mais recente em `~/.tokenometro/backups/` (ou usa `--backup` se você especificar).
2. Valida o backup com `python3 -m json.tool` **antes** de copiar.
3. Restaura `~/.claude/settings.json` atomicamente.
4. Remove apenas os binários em `~/.tokenometro/bin/`. Backups e logs ficam preservados.
5. É **idempotente**: rodar duas vezes não erra.

### Rollback de emergência (manual)

Se algo der errado e o `uninstall.sh` não rodar, restauração manual é trivial:

```bash
LATEST_BAK=$(ls -t ~/.tokenometro/backups/settings.json.*.bak | head -1)
cp "$LATEST_BAK" ~/.claude/settings.json
```

E abrir uma nova sessão Claude Code.

## Dogfood status

v1.0 está em **dogfood local** (autor instala em si mesmo antes de envolver outros). Relatório atual: [`DOGFOOD_LOCAL_20260513.md`](DOGFOOD_LOCAL_20260513.md).

Template em branco em [`docs/dogfood-report-template.md`](docs/dogfood-report-template.md) — abra um issue colando o relatório se for testar e quiser contribuir feedback.

## Security & Privacy

Compromissos públicos:

- **Local-only.** Tokenômetro **não faz** chamadas a serviços remotos. Nenhuma.
- **No telemetry.** Não coleta uso, instalações, errors, nada.
- **No remote calls.** Não baixa updates automaticamente. Você atualiza manualmente quando quiser.
- **Filesystem footprint mínimo:** `~/.tokenometro/` (logs próprios) + 1 entrada em `~/.claude/settings.json`. Backup automático antes de modificar `settings.json`.

Auditável em qualquer commit — sem deps externos no runtime path.

## Rollback procedure

Se algo quebrar:

1. **Primeiro caminho:** `bash uninstall.sh` (mais rápido, reverte settings.json + remove namespace)
2. **Fallback manual:**
   - Editar `~/.claude/settings.json` removendo a key `statusLine` e o hook PreToolUse criado pelo Tokenômetro
   - `rm -rf ~/.tokenometro/`
3. **Backup** está em `~/.tokenometro/backups/settings.json.pre-tokenometro.<timestamp>` (criado pelo install.sh)

## Testing

Suíte local reproduzível em `tests/`:

```bash
bash tests/smoke.sh
```

Rodadas:
- `tests/smoke_statusline.sh` — alimenta 3 fixtures (low/mid/high context) ao `statusline/tokenometro.sh` e checa invariants (header default = `Tokenômetro`, header alternativo aparece só com `TOKENOMETRO_THEME=lumina`, JSON mínimo `{}` não crasha, economy mode ativa `⚠ compactar` quando configurado).
- `tests/smoke_safertk.sh` — cria um **mock RTK** dentro de `mktemp -d` e força `HOME=$TMPDIR` pra não tocar o ambiente real. Roda 8 fixtures (3 safe + 5 danger): safe delega pro mock RTK (sentinel `MOCK_RTK_CALLED` no stdout), danger bypassa (stdout vazio + log line `BYPASS reason=...`). Cleanup via `trap` no exit.
- `tests/audit_no_private_strings.sh` — grep contra lista fixa de strings privadas/internas. Zero matches obrigatório, exceto theme opt-in autorizado.

CI matrix em `.github/workflows/ci.yml` roda `ubuntu-latest` + `macos-latest`. **Não instala RTK real no runner** — o teste é da lógica do SafeRTK Adapter, não do RTK upstream. O mock está dentro do próprio `smoke_safertk.sh`.

## Roadmap

Ver [docs/roadmap.md](docs/roadmap.md). Sem datas, sem promessas. Issues + reactions guiam priorização.

## License

MIT — ver [LICENSE](LICENSE).

## Author

Built by Enrico Piovaccari.

- GitHub: [@enricopiovaccari](https://github.com/eacp1991)
- Instagram: https://www.instagram.com/enricoacp/
- LinkedIn: https://www.linkedin.com/in/enrico-piovaccari/
