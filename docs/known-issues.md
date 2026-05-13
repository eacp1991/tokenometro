# Known Issues — Tokenômetro v1.0

> Lista honesta de limitações conhecidas no momento do release.
> Issues abertas no GitHub são bem-vindas pra refinamento.

## v1.0.0 (2026-05-13)

### KI-1: SafeRTK BYPASS é log-only, não block

**Descrição:** quando o SafeRTK Adapter detecta um padrão perigoso (head pipe destrutivo, redirect-to-file, etc), ele **bypassa** a reescrita do RTK e deixa o comando original rodar. Não bloqueia o comando.

**Status:** by design. A intenção é preservar semântica de shell, não trair o workflow do usuário.

**Mitigação:** Bypass é logado em `~/.tokenometro/safertk.log` com timestamp + reason + cmd. Quem quiser auditar uso periódico pode `tail`/`grep` o log.

**Possível patch v1.1:** flag opt-in `SAFERTK_MODE=block` que retorna stdout vazio + `permissionDecision=deny` em vez de só bypassar.

---

### KI-2: Multi-line commands no log viram cmd único

**Descrição:** o JSON que o Claude Code envia ao hook serializa multi-line shell em uma string única com `\n` literais. O SafeRTK trunca pra 200 chars antes de gravar no log — então comandos compostos longos aparecem cortados.

**Status:** limitação do formato JSON do Claude Code, não do hook.

**Mitigação:** se você precisar inspecionar o comando exato, suba o truncate limit editando `CMD_TRUNC="${CMD:0:200}"` no `~/.tokenometro/bin/safertk_hook.sh` localmente.

---

### KI-3: Hooks/statusLine podem requerer nova sessão pra carregar

**Descrição:** Claude Code lê `settings.json` no boot da sessão. Em alguns casos o `install.sh` aciona um reload automático (observado empiricamente durante dogfood), mas isso não é garantido. Se você não vir o `Tokenômetro` aparecer no topo do terminal logo após `bash install.sh`, feche e reabra o Claude Code.

**Status:** comportamento do Claude Code, não do Tokenômetro.

**Mitigação:** mensagem final do `install.sh` instrui explicitamente a abrir nova sessão. O `uninstall.sh` faz o mesmo aviso.

---

### KI-4: Detector (b) regex é genérico

**Descrição:** o regex do detector de "redirect-to-file (truncation risk)" é `\b(head|tail)\b[^|]*>[^|]`. Em comandos compostos multi-line, o `head/tail` pode aparecer em uma parte da string e o `>` em outra parte, disparando o detector mesmo quando o comando que efetivamente redireciona não é `head` nem `tail`.

**Status:** intencional. Reason text é genérico (`redirect-to-file (truncation risk)`) pra não mentir sobre o comando específico que disparou.

**Mitigação:** o BYPASS é seguro mesmo quando o detector é genérico — preferimos falso-positivos (algumas linhas seguras passam cru) a falso-negativos (alguma reescrita destrutiva).

**Possível patch v1.1:** regex multi-detector que separe `head/tail` redirect de `cat > heredoc` etc, com reason texts específicos por padrão.

---

### KI-5: macOS bash 3.2 vs Linux bash 5+

**Descrição:** scripts são escritos pra ser POSIX-friendly o quanto possível, mas há syntactic-sugar bashism (`${var:-default}`, `[[ ]]`) que requer bash 4+. macOS sistema padrão é bash 3.2.

**Status:** mitigado — usamos `#!/usr/bin/env bash` que pega a versão correta se você instalou bash 4+ via Homebrew. CI roda ambos macOS-latest (que tem bash 5+) e Ubuntu-latest.

**Mitigação:** se você está em macOS com bash 3.2 puro e ver erro de sintaxe, instale `brew install bash`.

---

## Reportar nova issue

https://github.com/eacp1991/tokenometro/issues/new/choose
