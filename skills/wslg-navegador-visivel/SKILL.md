---
name: wslg-navegador-visivel
description: Abrir ou recuperar um navegador visível no Windows a partir do WSL (WSLg) para login manual ou acompanhamento de validação com browser-harness via CDP. Use quando eu precisar autenticar num site, quando a janela do Chromium não aparecer, ou quando o WSLg mostrar COPY MODE / use_gfxredir = 0.
---

# Navegador visível no Windows a partir do WSL

## Regras
- Reutilize uma sessão visível controlável por browser-harness. O navegador integrado do app não é a mesma sessão do Chromium via CDP.
- Nunca peça senha no chat nem em arquivo de ambiente. Login, MFA e consentimento são feitos por mim, na janela.
- Não mate processos de outros para liberar portas. Não use `--no-sandbox` como solução gráfica.
- Não exiba cookies, valores de formulário, URLs autenticadas nem endpoints WebSocket de depuração.

## 1. Antes de abrir outra instância
- Confira a instância existente, a porta CDP e o processo dono dela.
- Verifique IPv4 e IPv6 separadamente: a mesma porta pode ser de outro processo em `127.0.0.1` e do Chromium em `::1`.
- No WSLg, confira `DISPLAY`, `WAYLAND_DISPLAY`, o socket Wayland/X11 e só as linhas relevantes de `/mnt/wslg/weston.log`.
- CDP respondendo, screenshot ou ícone na barra de tarefas **não** provam que a janela está visível. Confirme comigo antes de pedir login.

## 2. Diagnóstico: falha do compositor do WSLg
Sintomas no `weston.log`: `[WARN:COPY MODE]`, `use_gfxredir = 0` e `rdp_allocate_shared_memory` com `Input/output error`.
- É falha do compositor/virtiofs do WSLg. Flags de GPU/Ozone não resolvem, e montar `/mnt/shared_memory` na minha distribuição não é correção comprovada.
- Se chamar um `.exe` pelo WSL der `Exec format error`, é a interoperabilidade (binfmt). Não repita lançamentos nem afirme que o programa abriu; peça só a execução indispensável no Windows, explicando por quê.

## 3. Recuperação (reiniciar só o Weston)
1. Avise que todas as janelas gráficas Linux vão fechar e peça confirmação se houver trabalho não salvo.
2. No PowerShell do Windows (confira o nome da distribuição com `wsl -l -v`):
   ```powershell
   wsl.exe -d SUA_DISTRIBUICAO --system -- sh -c 'kill $(pgrep -x weston)'
   ```
3. Nunca use `wsl --shutdown` ou `--terminate` como rotina para abrir navegador.
4. Confira no log novo: `use_gfxredir = 1`.

## 4. Abrir o navegador
- Uma única instância visível, com perfil dedicado e reutilizável, porta CDP livre em loopback e a URL pedida.
- `--ozone-platform=wayland` só se o backend Wayland estiver disponível (é escolha de backend, não conserta COPY MODE).
- Para uma porta diferente da padrão, informe `BU_CDP_URL` e `BU_NAME` estáveis ao browser-harness, com `NO_PROXY=localhost,127.0.0.1,::1`.
- Depois do login manual, preserve o mesmo perfil e a mesma sessão.

## Histórico
- 2026-10-22, WSLg 1.0.73.2: COPY MODE com falha EIO. Reiniciar o Weston resolveu (`use_gfxredir = 1`); Chromium com `--ozone-platform=wayland` e CDP em porta própria funcionou com login manual. Portas e perfis daquela sessão não são valores obrigatórios. A recuperação não corrige o bug de origem.
- Referências: microsoft/wslg#1456, microsoft/openvmm#4274, microsoft/weston-mirror#171.
