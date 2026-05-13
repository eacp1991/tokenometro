# Tokenômetro

> **Tokenômetro helps Claude Code users see context pressure, preserve RTK savings, and avoid dangerous shell rewrites.**

Status: **v0 scaffold** — recipiente, não produto. Implementação real em CP2+.

---

## What it does (planned for v1.0)

- **Real-time HUD** — statusLine que mostra rate-limit 5h/weekly, context window, ETA reset
- **Savings Adapter** — adapta o RTK preservando savings em comandos comuns
- **Safety bypass** — bloqueia 4 padrões shell que historicamente causaram corrupção (`head | mv`, `head > file`, `ls -la <single>`, `find -exec`)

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

## Roadmap

Ver [docs/roadmap.md](docs/roadmap.md). Sem datas, sem promessas. Issues + reactions guiam priorização.

## License

MIT — ver [LICENSE](LICENSE).

## Author

Built in Brazil by [@enricopiovaccari](https://github.com/eacp1991).
