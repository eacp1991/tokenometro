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

## Install

> Não implementado ainda. CP1 entrega scaffold apenas.

```bash
# Reservado para CP2+:
curl -fsSL https://raw.githubusercontent.com/eacp1991/tokenometro/main/install.sh | bash
```

## Uninstall

Tokenômetro mexe no `~/.claude/settings.json` (statusLine + PreToolUse hook). Por isso `uninstall.sh` é paritário com `install.sh`. Confiança antes de magia.

```bash
# Reservado para CP2+:
curl -fsSL https://raw.githubusercontent.com/eacp1991/tokenometro/main/uninstall.sh | bash
```

`uninstall.sh` é idempotente — rodar 2x não erra. Restaura `settings.json` a partir de backup criado no install. Remove o namespace `~/.tokenometro/` por inteiro.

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
