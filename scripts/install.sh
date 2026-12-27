#!/usr/bin/env bash
# Instala o ai-workspace nas ferramentas de IA desta maquina (Linux e WSL).
# Uso: bash scripts/install.sh [--force]   (pode rodar de novo sempre que quiser)
#
# Convive com outras ferramentas:
# - Em CLAUDE.md / AGENTS.md so mexe no bloco <!-- ai-workspace:begin/end -->; o resto do arquivo e preservado.
# - Se o bloco tiver sido editado fora do repositorio, para e mostra a diferenca em vez de sobrescrever.
#   --force sobrescreve mesmo assim (com backup).
# - Em ~/.claude/{skills,agents,commands} so cria links para os itens do repositorio; o que for de terceiros fica intacto.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
BEGIN="<!-- ai-workspace:begin -->"
END="<!-- ai-workspace:end -->"
V1_MARKER="<!-- gerado por ai-workspace/scripts/install -->"
FORCE=0
DRIFT=0
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    *) echo "Opcao desconhecida: $arg (use --force)"; exit 2 ;;
  esac
done

if [[ "$REPO_DIR" == "$HOME/"* ]]; then
  REPO_REF="~/${REPO_DIR#"$HOME"/}"
else
  REPO_REF="$REPO_DIR"
fi

# Remove um bloco <!-- nome:begin --> ... <!-- nome:end --> do texto vindo do stdin
strip_block() {
  awk -v b="<!-- $1:begin -->" -v e="<!-- $1:end -->" '
    { line = $0; sub(/\r$/, "", line) }
    line == b { skip = 1; next }
    line == e { skip = 0; next }
    !skip { print line }'
}

# Nome livre para um backup (nunca sobrescreve um backup anterior)
backup_path() {
  local p="$1.backup-$STAMP" n=2
  while [ -e "$p" ] || [ -L "$p" ]; do p="$1.backup-$STAMP-$n"; n=$((n + 1)); done
  printf '%s' "$p"
}

# Imprime as linhas de dentro do bloco ai-workspace (texto vindo do stdin)
extract_block() {
  awk -v b="$BEGIN" -v e="$END" '
    { line = $0; sub(/\r$/, "", line) }
    line == e { inside = 0 }
    inside { print line }
    line == b { inside = 1 }'
}

hash_text() {
  sha256sum | cut -d' ' -f1
}

# Tira linhas em branco do inicio e do fim
trim_blank() {
  awk 'NF { found = 1 } found { buf[++n] = $0 } END { while (n > 0 && buf[n] ~ /^[ \t]*$/) n--; for (i = 1; i <= n; i++) print buf[i] }'
}

# Grava o bloco ai-workspace no topo de um arquivo de instrucoes, preservando o resto
write_instructions() {
  local file="$1" body="$2"; shift 2
  local current="" had_file=0

  if [ -L "$file" ]; then
    # Instalacao antiga: o arquivo era um link para o repositorio. Remove so o link.
    rm "$file"
    echo "removido  link antigo $file"
  elif [ -f "$file" ]; then
    current="$(cat "$file")"
    had_file=1
  fi

  # Protecao: se alguem editou o bloco depois da ultima instalacao, nao sobrescreve
  local old_block recorded edited_body
  old_block="$(printf '%s\n' "$current" | extract_block)"
  recorded="$(printf '%s\n' "$old_block" | sed -n '1s/^<!-- ai-workspace:hash=\([0-9a-f]*\) -->$/\1/p')"
  if [ -n "$recorded" ] && [ "$FORCE" != 1 ]; then
    edited_body="$(printf '%s\n' "$old_block" | sed '1d')"
    if [ "$(printf '%s\n' "$edited_body" | hash_text)" != "$recorded" ]; then
      echo "PARADO    $file"
      echo "          O bloco ai-workspace foi editado fora do repositorio (por voce ou por outra ferramenta)."
      echo "          Nada foi sobrescrito. Diferencas (- repositorio / + editado no arquivo):"
      diff <(printf '%s\n' "$body") <(printf '%s\n' "$edited_body") | sed -n 's/^</          -/p; s/^>/          +/p' || true
      echo "          Leve o que vale a pena para o repositorio e rode de novo com --force."
      DRIFT=1
      return 0
    fi
  fi

  local rest="$current"
  if [[ "$rest" == "$V1_MARKER"* ]]; then rest=""; fi
  for name in ai-workspace "$@"; do
    rest="$(printf '%s\n' "$rest" | strip_block "$name")"
  done
  rest="$(printf '%s\n' "$rest" | trim_blank)"

  local hash
  hash="$(printf '%s\n' "$body" | hash_text)"
  local new="$BEGIN"$'\n'"<!-- ai-workspace:hash=$hash -->"$'\n'"$body"$'\n'"$END"
  if [ -n "$rest" ]; then new="$new"$'\n\n'"$rest"; fi

  if [ "$current" = "$new" ]; then
    echo "ok        $file"
    return 0
  fi
  if [ "$had_file" = 1 ]; then
    local bk; bk="$(backup_path "$file")"
    cp -p "$file" "$bk"
    echo "backup    $file -> $(basename "$bk")"
  fi
  printf '%s\n' "$new" > "$file"
  echo "atualizado $file"
}

link_item() {
  local src="$1" dst="$2"
  if [ -L "$dst" ] && [ "$(readlink -f "$dst")" = "$(readlink -f "$src")" ]; then
    echo "ok        $dst"
    return 0
  fi
  if [ -e "$dst" ] || [ -L "$dst" ]; then
    local bk; bk="$(backup_path "$dst")"
    mv "$dst" "$bk"
    echo "backup    $dst -> $(basename "$bk")"
  fi
  ln -s "$src" "$dst"
  echo "ligado    $dst"
}

# Liga cada item de src_dir dentro de ~/.claude/<nome>, que continua uma pasta normal
setup_dir() {
  local name="$1" src_dir="$2"
  local dst="$CLAUDE_DIR/$name"

  if [ -L "$dst" ]; then
    # Instalacao antiga: a pasta inteira era um link. Remove o link e devolve o backup mais recente.
    rm "$dst"
    echo "removido  link antigo $dst"
    local latest
    latest="$(ls -d "$dst".backup-* 2>/dev/null | sort | tail -n 1 || true)"
    if [ -n "$latest" ] && [ -d "$latest" ]; then
      mv "$latest" "$dst"
      echo "restaurado $dst (de $(basename "$latest"))"
    fi
  fi
  mkdir -p "$dst"

  # Limpa links que apontavam para itens apagados do repositorio
  local item
  for item in "$dst"/* "$dst"/.[!.]*; do
    if [ -L "$item" ] && [ ! -e "$item" ] && [[ "$(readlink "$item")" == "$REPO_DIR/"* ]]; then
      rm "$item"
      echo "removido  $item (nao existe mais no repositorio)"
    fi
  done

  for item in "$src_dir"/*; do
    [ -e "$item" ] || continue
    case "$(basename "$item")" in README.md|.gitkeep) continue ;; esac
    link_item "$item" "$dst/$(basename "$item")"
  done
}

skills_index() {
  local f
  for f in "$REPO_DIR"/skills/*/SKILL.md; do
    [ -f "$f" ] || continue
    local name desc
    name="$(basename "$(dirname "$f")")"
    desc="$(sed -n 's/^description:[[:space:]]*//p' "$f" | head -n 1)"
    printf -- '- `%s`: %s\n  Arquivo: %s\n' "$name" "$desc" "$f"
  done
}

# ---------- Claude Code ----------
CLAUDE_DIR="$HOME/.claude"
mkdir -p "$CLAUDE_DIR"

write_instructions "$CLAUDE_DIR/CLAUDE.md" "<!-- Nao edite este bloco: edite os arquivos do repositorio $REPO_REF -->
@$REPO_REF/AGENTS.md
@$REPO_REF/context/sobre-mim.md
@$REPO_REF/adapters/claude/CLAUDE.md
@~/.claude/local.md"

setup_dir agents   "$REPO_DIR/adapters/claude/agents"
setup_dir commands "$REPO_DIR/adapters/claude/commands"
setup_dir skills   "$REPO_DIR/skills"
# Skills de terceiros no estado "ativa" (geradas por scripts/terceiros.mjs; ver terceiros/README.md)
setup_dir skills   "$REPO_DIR/terceiros/ativas"

if [ ! -f "$CLAUDE_DIR/local.md" ]; then
  cp "$REPO_DIR/local.md.example" "$CLAUDE_DIR/local.md"
  echo "criado    $CLAUDE_DIR/local.md (edite com os dados desta maquina)"
fi

# Plugins (adapters/claude/plugins.json) e MCPs (mcp/servers.json): instala o que falta, nunca remove nada.
# Cada sistema baixa a propria copia pelo CLI, com os caminhos certos. Segredos vem de variaveis de ambiente
# e vao pelo stdin do `claude mcp add-json` (nunca por argumento).
sync_claude_extras() {
  if ! command -v claude >/dev/null 2>&1; then echo "pulado    plugins/MCPs (claude nao esta no PATH)"; return 0; fi
  if ! command -v python3 >/dev/null 2>&1; then echo "pulado    plugins/MCPs (precisa de python3)"; return 0; fi
  python3 - "$REPO_DIR" "$CLAUDE_DIR" <<'PY'
import json, os, re, subprocess, sys
repo, claude_dir = sys.argv[1], sys.argv[2]

def cli(*args, stdin=None):
    return subprocess.run(["claude", *args], input=stdin, capture_output=True, text=True)

def listed(*args, key):
    r = cli(*args, "--json")
    return {item[key] for item in json.loads(r.stdout)} if r.returncode == 0 else None

wanted = json.load(open(f"{repo}/adapters/claude/plugins.json"))
known = listed("plugin", "marketplace", "list", key="name")
installed = listed("plugin", "list", key="id")
if known is None or installed is None:
    print("pulado    plugins (falha ao listar pelo CLI)")
else:
    for name, repo_ref in wanted["marketplaces"].items():
        if name in known:
            print(f"ok        marketplace {name}")
            continue
        r = cli("plugin", "marketplace", "add", repo_ref)
        print(f"{'adicionado' if r.returncode == 0 else 'FALHOU   '} marketplace {name}" + ("" if r.returncode == 0 else f": {r.stderr.strip()}"))
    for pid in wanted["plugins"]:
        if pid in installed:
            print(f"ok        plugin {pid}")
            continue
        r = cli("plugin", "install", pid, "--scope", "user")
        print(f"{'instalado' if r.returncode == 0 else 'FALHOU   '} plugin {pid}" + ("" if r.returncode == 0 else f": {r.stderr.strip()}"))
    # @builtin vem do app e @synced da conta claude.ai: aparecem sozinhos nos dois lados
    for pid in sorted(i for i in installed - set(wanted["plugins"]) if not i.endswith(("@builtin", "@synced"))):
        print(f"fora do repo  plugin {pid} (adicione em adapters/claude/plugins.json se quiser nos dois lados)")

servers = json.load(open(f"{repo}/mcp/servers.json"))
try:
    registered = set((json.load(open(os.path.expanduser("~/.claude.json"))).get("mcpServers") or {}))
except FileNotFoundError:
    registered = set()
# O CLI recusa `add-json -` dentro de uma sessao do Claude Code (o prompt de permissao nao mostraria o servidor)
in_session = bool(os.environ.get("CLAUDECODE"))
for name, conf in servers.items():
    if name not in registered and in_session:
        print(f"pulado    mcp {name} (rode o instalador num terminal, fora do Claude Code)")
        continue
    if name in registered:
        print(f"ok        mcp {name}")
        continue
    text = json.dumps(conf)
    missing = sorted({v for v in re.findall(r"\$\{(\w+)\}", text) if not os.environ.get(v)})
    if missing:
        print(f"pulado    mcp {name} (defina {', '.join(missing)} e rode de novo)")
        continue
    text = re.sub(r"\$\{(\w+)\}", lambda m: json.dumps(os.environ[m.group(1)])[1:-1], text)
    r = cli("mcp", "add-json", "--scope", "user", name, "-", stdin=text)
    print(f"{'cadastrado' if r.returncode == 0 else 'FALHOU   '} mcp {name}")
for name in sorted(registered - set(servers)):
    print(f"fora do repo  mcp {name} (adicione em mcp/servers.json se quiser nos dois lados)")
PY
}
sync_claude_extras || echo "AVISO     a sincronizacao de plugins/MCPs falhou (veja acima); o resto continua"

# ---------- Codex (so se estiver instalado) ----------
# O Codex nao tem import: o conteudo e copiado para o bloco. Rode o instalador de novo depois de mudar o repositorio.
if [ -d "$HOME/.codex" ]; then
  CODEX_BODY="<!-- Gerado a partir de $REPO_DIR. Edite o repositorio e rode o instalador de novo. -->

$(cat "$REPO_DIR/AGENTS.md")

$(cat "$REPO_DIR/context/sobre-mim.md")

$(cat "$REPO_DIR/adapters/codex/AGENTS.md")

## Skills do ai-workspace
Antes de agir num destes assuntos, leia o SKILL.md correspondente:
$(skills_index)"
  write_instructions "$HOME/.codex/AGENTS.md" "$CODEX_BODY"
else
  echo "pulado    Codex (~/.codex nao existe)"
fi

echo
if [ "$DRIFT" = 1 ]; then
  echo "ATENCAO: algum arquivo ficou PARADO (veja acima). O resto foi instalado. Repositorio: $REPO_DIR"
  exit 1
fi
echo "Pronto. Repositorio: $REPO_DIR"
