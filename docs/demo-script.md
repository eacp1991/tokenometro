# Demo Script — gif/asciinema 30s (3 cenas)

> Roteiro pra gravação do gif demo que vai no topo do README.
> Ferramentas: `asciinema rec` + `agg` (asciinema → gif).
> Duração alvo: 30s. Speed: 1.5x na conversão.

## Setup pré-gravação

```bash
# Janela do terminal: 100 colunas x 30 linhas
# Tema: dark (monokai funciona bem com `agg --theme monokai`)
# Limpar histórico do shell antes pra prompt limpo
clear
```

Garantir que:
- `~/.tokenometro/bin/tokenometro.sh` está instalado (post-CP4)
- Status line está visível no topo do terminal

## Cena 1 (0-10s) — HUD em tempo real

**Ações:**
1. Abrir nova sessão Claude Code.
2. Pausar 2s pra statusLine aparecer no topo.
3. Comentar (digitação humana): `# HUD shows rate-limit + context window in real time`
4. Pausar 2s.

**Visual esperado:**
- statusLine no topo: `Tokenômetro 🟢 ███░░░░░░░░░░░░░░░░░ 15% 5h →21:50 | wk 5% | window 12% | 156K tok | cache 95%`
- Cores ANSI funcionando (dot verde + barra colorida)

## Cena 2 (10-20s) — RTK savings preservado

**Ações:**
1. Digitar: `cat README.md | grep -i license`
2. Executar.
3. Comentar: `# safe commands → RTK delegated → tokens saved`

**Visual esperado:**
- Comando roda normal, mostra output filtrado pelo RTK.
- No statusLine, contador de tokens não dispara grande (RTK comprimiu).

## Cena 3 (20-30s) — SafeRTK bypass

**Ações:**
1. Preparar sandbox temp: `mkdir -p /tmp/tokenometro-demo && cd /tmp/tokenometro-demo`
2. Criar arquivo: `printf "a\nb\nc\n" > input.txt`
3. Demonstrar o pattern perigoso: `head -1 input.txt > input.txt.bak`
4. Verificar arquivo escapou ileso: `cat input.txt && echo "---" && cat input.txt.bak`
5. Mostrar o log da decisão: `tail -1 ~/.tokenometro/safertk.log`
6. Comentar: `# danger pattern → SafeRTK bypass → original semantics preserved`

**Visual esperado:**
- Arquivo `input.txt` intacto (`a\nb\nc`)
- Arquivo `input.txt.bak` contém apenas `a`
- Log mostra: `[<ts>] BYPASS reason="redirect-to-file (truncation risk)" cmd="head -1 ..."`

## Comandos de captura

```bash
# Record
asciinema rec docs/demo.cast --max-time 35 --title "Tokenômetro v1.0 — 30s demo"

# Convert (instalar agg via `brew install agg` se não tiver)
agg --speed 1.5 --theme monokai docs/demo.cast docs/demo.gif

# Validate size + visual
du -h docs/demo.gif
open docs/demo.gif
```

Target: `docs/demo.gif` < 2MB, legível, loop fluído.

## Cleanup

```bash
rm docs/demo.cast       # cast file não vai pro repo
rm -rf /tmp/tokenometro-demo  # sandbox da gravação
```

## Anti-padrões durante a gravação

- Não mostrar paths absolutos `/Users/<seu-user>/` (use `~/` ou cwd relativo).
- Não digitar comandos como `cat ~/.env` ou similar que pode vazar secret.
- Não rolar histórico do shell antes (limpa com `clear`).
- Não acelerar mais que 1.5x — fica ilegível.
- Não passar de 30s — atenção do dev quebra após isso.
