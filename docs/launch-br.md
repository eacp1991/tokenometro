# Launch BR Copy Kit — Tokenômetro v1.0

> Texto pronto pra **publicação manual** pelo Enrico nos canais BR.
> Tom: humilde, técnico, sem coachês, sem "revolucionei".
> **Nada aqui é enviado automaticamente.**

---

## Mensagem-semente (não publicar literal, é a origem dos demais)

> Eu estava gastando token demais no Claude Code e tomando rasteira de hook agressivo (o RTK reescrevia comandos perigosos como `head | mv` e me destruiu um arquivo). Fiz um HUD que mostra rate-limit + context window em tempo real, e uma camada defensiva (SafeRTK) que bypassa os 4 padrões shell que RTK não devia tocar. MIT, local-only, sem telemetria.

---

## Versão WhatsApp / grupos BR de IA (curta)

> Sexta de release.
>
> Tokenômetro v1.0 — HUD pro statusLine do Claude Code (rate-limit 5h/weekly, context window, ETA do reset) + camada defensiva pra um bug famoso do RTK reescrevendo comandos shell perigosos.
>
> Free, MIT, local-only, sem telemetria.
>
> Instala em 30s, desinstala em 30s.
>
> https://github.com/eacp1991/tokenometro
>
> Quem usar, me chama no DM com feedback.

---

## Versão LinkedIn (PT-BR, mais técnica)

> **Tokenômetro v1.0 — open source pro Claude Code**
>
> Eu estava gastando token demais e tomando rasteira de um hook agressivo. Em vez de continuar reclamando, fechei o problema:
>
> – HUD em tempo real no `statusLine` do Claude Code: barra de uso 5h, weekly, % do context window, ETA do reset, cache hit %.
> – Camada defensiva (SafeRTK Adapter) que bypassa 4 padrões shell que o RTK não deveria reescrever (`head | mv`, `head > file`, `ls -la <dir>`, `find -exec`).
> – Local-only. Zero chamada remota. Zero telemetria. Zero captura de email.
> – Backup atômico do `settings.json` no install, auto-rollback se algo falhar, `uninstall.sh` paritário com o `install.sh`.
> – CI matrix em macOS + Ubuntu. 40 assertions verdes.
>
> Construído como dogfood durante uma semana. v1.0 é exatamente o tamanho que precisa ser e nada mais: sem memory scanning, sem analytics, sem update checker.
>
> Repo: https://github.com/eacp1991/tokenometro
>
> MIT. Issues abertas. Quem testar, me manda feedback.

---

## Versão X/Twitter (curta, EN ou PT)

**PT-BR:**

> Tokenômetro v1.0 — HUD pro Claude Code (rate-limit, context window, ETA) + camada defensiva pra um bug famoso do RTK.
>
> Local-only, MIT, zero telemetry.
>
> https://github.com/eacp1991/tokenometro

**EN:**

> Tokenômetro v1.0 — statusLine HUD for Claude Code (rate-limit, context window, ETA) + a defensive adapter for RTK's destructive shell-rewrite patterns.
>
> Local-only. MIT. No telemetry.
>
> https://github.com/eacp1991/tokenometro

---

## Versão técnica seca (pra devs em fórum/issue/PR comment)

> Tokenômetro: small open-source HUD + safety adapter for Claude Code.
>
> - `statusLine/tokenometro.sh`: renders rate-limit + context window + ETA + cache hit ratio from the JSON Claude Code sends to `statusLine` every 10s.
> - `savings/smart_hook.sh`: wraps RTK in a `PreToolUse:Bash` hook. Detects 4 unsafe rewrite patterns (head/tail piped into destructive write, head/tail redirected, `ls -l/-la`, `find -exec`) and bypasses to preserve original semantics. Everything else delegates to `rtk hook claude` normally.
> - `install.sh` / `uninstall.sh`: atomic JSON edit with auto-rollback, idempotent, dry-run flags, no remote calls.
> - CI: matrix macOS + Ubuntu, mock RTK self-contained.
>
> MIT. https://github.com/eacp1991/tokenometro

---

## Sequência sugerida de publicação manual

1. **Validar mais uma vez visualmente** que o statusLine no Claude Code mostra `Tokenômetro` antes de postar (anti-rojão).
2. Postar a versão curta nos 3 grupos prioritários BR primeiro (24h pra detectar issue real ou confusão).
3. Postar versão LinkedIn na sequência (mais formal, perfil principal de autoridade).
4. Postar X/Twitter PT-BR depois (rede menor pro autor, mais experimental).
5. **Não** postar em Hacker News ainda. Deixa pra v1.1 com benchmark + screenshots polidos.
6. **Não** chamar Lucas/Gabi pra testar publicamente até CI passar verde no primeiro push.

---

## Anti-padrões a evitar (pré-publicação)

- Não mencionar paths pessoais, sistemas internos ou nomenclatura privada do stack do autor.
- Não usar "revolucionei", "game-changer", "AI-powered", "next-gen".
- Não citar número absoluto "X tokens saved" sem link pra metodologia.
- Não transformar post em pitch de consultoria.
- Não chamar RoboCopy/serviços agressivamente.
- Não capturar email.
- Não usar emoji em excesso (1-2 max no LinkedIn, zero no Twitter).
