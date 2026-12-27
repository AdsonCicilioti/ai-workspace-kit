# ai-workspace-kit

*[Leia em português](README.pt-BR.md)*

One Git repository for your AI coding instructions, context and skills, linked into **Claude Code** and **Codex** on **Windows**, **Linux** and **WSL**.

Edit a rule once, commit it, and every tool on every machine gets the same version.

> The installer messages, comments and starter templates are in Brazilian Portuguese. Replace the templates with your own text in any language.

## Why

Each AI tool reads its own instruction file, in its own folder, on each system. Copies drift apart, and tools sometimes edit those files themselves. This kit keeps the source in Git and treats the installed files with care:

- **It never takes over a file.** It only writes between `<!-- ai-workspace:begin -->` and `<!-- ai-workspace:end -->`. Anything outside that block is kept.
- **It never silently overwrites your edits.** The block carries a hash. If you or a tool changed the block after the last install, the installer stops, shows the difference and leaves the file alone until you run it with `--force`.
- **It backs up first.** Before changing an existing file it saves a `*.backup-DATE` copy.
- **You can run it again at any time.**

## Install

Before you start: the kit is meant to be edited, and `context/sobre-mim.md` is about you. Keep your own copy in a **private** repository.

**Linux / WSL** (inside WSL, clone into the Linux file system, not `/mnt/c`)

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

Requirements: Git. Python 3 is needed on Linux only to sync plugins and MCP servers. Node.js is needed only for third-party skills.

## What goes where

| Path | What it holds | Used by |
|---|---|---|
| `AGENTS.md` | General instructions for agents | All tools |
| `context/sobre-mim.md` | Who you are and how you work (blank template) | All tools |
| `skills/` | Your skills, one folder with a `SKILL.md` each | All tools |
| `prompts/` | Reusable prompts to paste into any chat | You |
| `mcp/servers.json` | MCP servers, with `${VAR}` in place of keys | Claude Code |
| `adapters/claude/` | Claude-only instructions, agents, commands and plugins | Claude Code |
| `adapters/codex/` | Codex-only instructions | Codex |
| `terceiros/` | Third-party skills, pinned to a reviewed commit | Claude Code |

## What the installer does

- **Claude Code:** adds a block to `~/.claude/CLAUDE.md` that imports the files above, and links each skill, agent and command into `~/.claude`. Your other skills stay where they are.
- **Codex:** if `~/.codex` exists, copies the instructions into a block in `~/.codex/AGENTS.md`. Codex has no import, so run the installer again after you change something.
- **Plugins and MCP servers:** adds what is listed in `adapters/claude/plugins.json` and `mcp/servers.json` through the `claude` CLI. It only adds what is missing and never removes anything. A server whose key is not set in the environment is skipped.

## Third-party skills

`scripts/terceiros.mjs` builds the third-party skills you adopted from a lock file pinned to a commit, with your review verdict, your exclusions and your own notes. The original is never edited. See [terceiros/README.md](terceiros/README.md) (in Portuguese).

## Tests

```bash
node --test scripts/terceiros.test.mjs
```

These cover the third-party skill builder. The installers have no automated tests yet, and help with that is welcome.

## Security

Never commit API keys, tokens or passwords. Keys come from environment variables at install time and go to the CLI through stdin, not as command arguments.

## License

[MIT](LICENSE)
