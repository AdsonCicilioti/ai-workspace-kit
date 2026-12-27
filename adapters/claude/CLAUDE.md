# Específico do Claude Code

Complementa o `AGENTS.md` (instruções gerais). Aqui só entra o que é exclusivo do Claude.

- Não rode `claude mcp get` nem `claude mcp list` para diagnóstico: podem mostrar cabeçalhos com chaves.

## Manutenção do workspace
- Minhas instruções ficam no repositório `ai-workspace-kit` (o caminho está nos imports do bloco `ai-workspace` em `~/.claude/CLAUDE.md`).
- Quando eu pedir para lembrar algo ou mudar uma regra, edite os arquivos do repositório, nunca o bloco gerado em `~/.claude/CLAUDE.md`:
  - vale para qualquer IA → `AGENTS.md`
  - sobre mim e meu jeito de trabalhar → `context/sobre-mim.md`
  - procedimento longo, usado só às vezes → uma skill em `skills/<nome>/SKILL.md`
  - só do Claude → `adapters/claude/CLAUDE.md`; só do Codex → `adapters/codex/AGENTS.md`
  - só desta máquina → `~/.claude/local.md` (fora do Git)
- Depois de editar, mostre o que mudou antes de fazer commit.
