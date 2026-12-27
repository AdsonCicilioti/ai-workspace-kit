# ai-workspace-kit

*[Read in English](README.md)*

Um repositório Git para suas instruções, seu contexto e suas skills de IA, ligado ao **Claude Code** e ao **Codex** no **Windows**, no **Linux** e no **WSL**.

Você edita uma regra uma vez, faz commit, e todas as ferramentas em todas as máquinas usam a mesma versão.

## Por que existe

Cada ferramenta de IA lê o próprio arquivo de instruções, na própria pasta, em cada sistema. As cópias se desencontram, e às vezes a própria ferramenta edita esses arquivos. Este kit guarda a fonte no Git e cuida dos arquivos instalados:

- **Nunca toma conta de um arquivo.** Só escreve entre `<!-- ai-workspace:begin -->` e `<!-- ai-workspace:end -->`. O que está fora do bloco é preservado.
- **Nunca sobrescreve suas edições sem avisar.** O bloco leva uma impressão digital. Se alguém o editou depois da última instalação, o instalador para, mostra a diferença e não mexe no arquivo até você rodar com `--force`.
- **Faz backup antes.** Antes de mudar um arquivo que já existe, guarda uma cópia `*.backup-DATA`.
- **Pode rodar de novo quando quiser.**

## Instalar

Antes de começar: o kit é feito para ser editado, e `context/sobre-mim.md` é sobre você. Mantenha a sua cópia em um repositório **privado**.

**Linux / WSL** (no WSL, clone dentro do sistema de arquivos do Linux, não em `/mnt/c`)

```bash
git clone https://github.com/AdsonCicilioti/ai-workspace-kit.git ~/ai-workspace-kit
cd ~/ai-workspace-kit
bash scripts/install.sh
```

**Windows (PowerShell)**

```powershell
git clone https://github.com/AdsonCicilioti/ai-workspace-kit.git "$HOME\ai-workspace-kit"
cd "$HOME\ai-workspace-kit"
powershell -ExecutionPolicy Bypass -File scripts\install.ps1
```

Requisitos: Git. No Linux, Python 3 só para sincronizar plugins e MCPs. Node.js só para skills de terceiros.

## O que fica onde

| Caminho | O que guarda | Vale para |
|---|---|---|
| `AGENTS.md` | Instruções gerais para agentes | Todas as ferramentas |
| `context/sobre-mim.md` | Quem você é e como trabalha (modelo em branco) | Todas |
| `skills/` | Suas skills, uma pasta com `SKILL.md` para cada | Todas |
| `prompts/` | Prompts reutilizáveis para colar em qualquer chat | Você |
| `mcp/servers.json` | Servidores MCP, com `${VAR}` no lugar das chaves | Claude Code |
| `adapters/claude/` | Instruções, agentes, comandos e plugins só do Claude | Claude Code |
| `adapters/codex/` | Instruções só do Codex | Codex |
| `terceiros/` | Skills de terceiros, fixadas em um commit revisado | Claude Code |

## O que o instalador faz

- **Claude Code:** acrescenta em `~/.claude/CLAUDE.md` um bloco que importa os arquivos acima e cria links para cada skill, agente e comando em `~/.claude`. Suas outras skills continuam lá.
- **Codex:** se `~/.codex` existir, copia as instruções para um bloco em `~/.codex/AGENTS.md`. O Codex não tem import, então rode o instalador de novo depois de mudar algo.
- **Plugins e MCPs:** acrescenta o que está em `adapters/claude/plugins.json` e `mcp/servers.json` pelo CLI `claude`. Só adiciona o que falta, nunca remove. Servidor sem a chave no ambiente é pulado.

## Skills de terceiros

`scripts/terceiros.mjs` monta as skills de terceiros que você adotou a partir de um lock fixado em um commit, com o seu veredito, as suas exclusões e as suas notas. O original nunca é editado. Veja [terceiros/README.md](terceiros/README.md).

## Testes

```bash
node --test scripts/terceiros.test.mjs
```

Eles cobrem a montagem das skills de terceiros. Os instaladores ainda não têm testes automáticos, e ajuda com isso é bem-vinda.

## Segurança

Nunca faça commit de chaves de API, tokens ou senhas. As chaves vêm de variáveis de ambiente na hora da instalação e vão para o CLI pelo stdin, não como argumento.

## Licença

[MIT](LICENSE)
