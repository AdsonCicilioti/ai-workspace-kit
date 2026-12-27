# Skills de terceiros

Padrão para adotar uma skill que não foi escrita aqui. Nada de terceiro entra em `skills/`, que é só o que é seu.

## Peças

| Arquivo | Quem escreve | O que guarda |
|---|---|---|
| `skills-lock.json` | CLI `skills` (skills.sh) | Origem, commit e hash de cada skill |
| `adocao.json` | Você | Estado, veredito da revisão, exclusões e capa; e a versão fixada do CLI |
| `capas/<nome>.md` | Você | Como você usa a skill; vai junto dela como `CAPA.md` |
| `.agents/skills/` | CLI (fora do Git) | O original, intacto |
| `pronto/` | `scripts/terceiros.mjs` (fora do Git) | Skills do leque, já sem o que foi excluído |
| `ativas/` | `scripts/terceiros.mjs` (fora do Git) | Skills ativas; o instalador liga cada uma em `~/.claude/skills` |

O original nunca é editado. Todo ajuste é uma linha em `adocao.json` ou uma capa.

## Estados

| Estado | Significa |
|---|---|
| `ativa` | Ligada em `~/.claude/skills` |
| `leque` | Fica em `pronto/`, lida pelo caminho só quando é chamada |
| `pendente` | Registrada, mas ainda não liberada |
| `referencia` | Não é baixada; `consultar` aponta o link |

## Adotar uma skill

1. Revise a skill pelo checklist abaixo e anote o commit revisado.
2. Dentro de `terceiros/`, com `DO_NOT_TRACK=1`:
   `npx -y skills@1.10.1 add <dono>/<repo>#<commit> -s <skill> -a universal --copy -y --no-gitignore`
3. Registre em `adocao.json`:
   ```json
   "nome-da-skill": {
     "estado": "ativa",
     "licenca": "MIT",
     "revisado": "2026-01-31",
     "veredito": "aprovada com exclusões",
     "excluir": ["scripts/install.mjs"],
     "capa": "capas/nome-da-skill.md"
   }
   ```
4. Rode `node scripts/terceiros.mjs` na raiz, rode o instalador e faça commit do lock, do registro e da capa.

Em outra máquina, ou depois de um `git pull`, rode `node scripts/terceiros.mjs`: ele baixa cada skill no commit
do lock, confere o hash e monta `pronto/` e `ativas/`. Com `--offline`, só remonta.

## Checklist de revisão

1. Baixe do repositório do autor original. Estrelas e número de instalações não provam nada.
2. Fixe no SHA do commit. Nunca instale "a última versão".
3. Leia todos os arquivos. Sinais de alerta: binários, base64, Unicode invisível, "não conte ao usuário", `curl | bash`, edição de `AGENTS.md`, `CLAUDE.md` ou hooks, leitura de `.ssh` ou `.env`.
4. Prefira skill só de markdown. Script e hook são lidos linha a linha ou ficam de fora.
5. Scanner automático é teste de fumaça, não aprovação.
6. Confira se a licença permite o seu uso.
7. Registre estado, veredito, exclusões e data em `adocao.json`.

## Atualizar

Rode o `add` de novo com o commit novo, leia o diff de `.agents/skills/<nome>` e revise. Se o autor removeu um
arquivo que estava em `excluir`, a montagem falha de propósito.

## Limites

Skill com instalador próprio, hook, agentes ou binário não cabe inteira aqui: o CLI só copia a pasta da skill.
