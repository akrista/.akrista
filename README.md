# 🛠️ .akrista: Cross-Platform Developer Environment & AI Toolbelt

Unified, cross-platform configuration hub and AI agent environment powering developer workflows across **Debian/Ubuntu Linux**, **Android (Termux)**, and **Windows**.

---

## ⚡ Quick Installation

A single polyglot installer (`install.ps1`) bootstraps runtimes, packages, fonts, symlinks, app settings, and AI agent skills across operating systems:

### Linux / Termux (Bash)
```bash
curl -fsSL https://raw.githubusercontent.com/akrista/.akrista/master/install.ps1 | bash
```

### Windows (PowerShell)
```powershell
irm https://raw.githubusercontent.com/akrista/.akrista/master/install.ps1 | iex
```

The installer links files instead of copying them, so Windows needs **Developer Mode** (Settings › System › For developers) or an elevated PowerShell. It checks this first and stops with instructions if symlinks cannot be created; pass `--allow-copy` (for example `uak --allow-copy`) to continue with copies that will not follow the repository.

### Components and preview

With a terminal the installer shows a checklist before doing anything (arrows move, space ticks, Enter applies; everything except `ssh-login` starts ticked). Without one it applies the same default.

| Component    | Covers                                                                            |
| ------------ | --------------------------------------------------------------------------------- |
| `packages`   | System packages, runtimes, fonts, CLI agents and tools                            |
| `shell`      | Shell, git, terminal, editor (Neovim, Zed) configuration                          |
| `guidelines` | The shared block in every agent's global guideline file                           |
| `agents`     | Claude Code, OpenCode, Antigravity and maga settings                              |
| `skills`     | Skills lockfile and agent skills                                                  |
| `system`     | SSH, Docker, oxker, containers (on Debian/Fedora also `environment.d`)   |
| `firefox`    | Firefox `user.js` and theme, cloned to `~/.local/share/firefox-mod`               |
| `ssh-login`  | Debian/Fedora only, never applied unless picked: key-only SSH logins for all users |

```bash
./install.ps1 --only guidelines,agents    # Linux / Termux
./install.ps1 --dry-run                   # list the files that would change, write nothing
```
```powershell
.\install.ps1 -Only guidelines,agents    # Windows (--only works too)
.\install.ps1 -DryRun                    # or --dry-run
```

A dry run needs an existing `~/.akrista` checkout, does not pull it, and does not preview package or skill installs. `--force` only reinstalls or updates tools; it never overwrites a configuration.

---

## 🏛️ Repository Architecture

```
~/.akrista/
├── config/                      # Traditional tools & shell configurations
│   ├── alacritty/               # Terminal emulator (MesloLGS NF, Monokai Pro / Gruvbox)
│   ├── bash/                    # 1:1 synchronized .bashrc with Zsh
│   ├── docker/                  # daemon.json log-rotation and live-restore
│   ├── enhancer-for-youtube/    # Custom browser player settings & theme
│   ├── env/                     # .env.local machine-specific environment overrides
│   ├── ghostty/                 # Ghostty terminal configuration
│   ├── git/                     # Base .gitconfig + .gitconfig.local
│   ├── mise/                    # Mise polyglot tool version manager config.toml
│   ├── omp/                     # Oh My Posh lambdageneration theme
│   ├── oxker/                   # Docker/Podman TUI container manager
│   ├── pwsh/                    # PowerShell profile and Windows tool setup (profile is symlinked)
│   ├── sqlite/                  # .sqliterc prompt & column formatting
│   ├── ssh/                     # Modular OpenSSH Include configuration + config.local
│   ├── sshd/                    # 99-hardening.conf server daemon security
│   ├── termux/                  # Android Termux customizations
│   ├── tmux/                    # .tmux.conf + TPM plugins
│   ├── zed/                     # Zed shared settings and keymap
│   ├── zellij/                  # Zellij terminal workspace multiplexer
│   └── zsh/                     # .zshrc, .zshenv, aliases, prompt, functions (uak)
│
├── slop/                        # Dedicated AI Agent Toolbelt & Skills Hub
│   ├── claude/                  # Claude Code shared settings
│   ├── opencode/                # OpenCode configuration (opencode.base.json, cli.base.json, themes/)
│   ├── maga/                    # Multi-agent harness MCP & plugin manager (settings.toml)
│   ├── skills/                  # 🛠️ Handmade custom skills, one flat folder per skill (Tracked in Git)
│   ├── guidelines/
│   │   └── AGENTS.md            # 🧭 Shared guidelines, written as a block into every tool
│   ├── agy/                     # Antigravity CLI configuration (config.base.json)
│   ├── pi/                      # Pi Coding Agent configurations
│   └── skills-lock.json         # 🔒 Skills lockfile for custom and community skills
│
└── install.ps1                  # Polyglot Bash/PowerShell cross-platform automated installer
```

---

## 🔒 What Gets Linked, Merged, or Seeded

* **Linked**: files only you edit (shell, git, tmux, maga, themes, keymaps, ...). An existing file is moved to a timestamped `.bak-YYYYmmddHHMMSS` first.
* **Machine-local**: `config/git/.gitconfig.local`, `config/env/.env.local` and `config/ssh/config.local` are git-ignored, created once (from your existing file or the `.example`) and linked.
* **Merged**: apps rewrite their own settings, so these receive only the keys of a small `*.base.json` file. Repo keys win, lists gain the missing entries, every other key stays per device, and a backup is taken only when something changes.
  * `~/.claude/settings.json`
  * `~/.gemini/config/config.json` and `~/.gemini/antigravity-cli/config.json`
  * `~/.config/opencode/opencode.json` (or `.jsonc`) and `~/.config/opencode/cli.json`
  * Zed `settings.json`

  JSONC is accepted. Comments are not kept when a file is rewritten (they remain in the backup), and a file that cannot be parsed is left untouched. The Bash installer needs `jq` for this.
* **Guideline files** (`CLAUDE.md`, `AGENTS.md`, `GEMINI.md`, Copilot instructions) are real files. Only the text between `<!-- akrista:start -->` and `<!-- akrista:end -->` is rewritten, so other tools can keep their own blocks. Symlinks from older installs are converted.
* **Create-only**: Docker `daemon.json`, the oxker config and `~/.ssh/config` are created when missing. An existing SSH config only gains the two `Include` lines, after a backup.

---

## 🤖 AI Agent Toolbelt (`slop/`)

The `slop/` module centralizes configurations for terminal-native and autonomous AI coding agents:

* **Claude Code (`slop/claude/`)**: Configured with custom marketplaces (`wakatime`, `ponytail`, `last30days-skill`), an optional custom `ANTHROPIC_BASE_URL` proxy, and dark fullscreen TUI.
* **OpenCode (`slop/opencode/`)**: Configured with the gruvbox-transparent theme (`themes/`, selected in the OpenCode v2 `cli.json`).
* **Maga (`slop/maga/`)**: General TUI and harness sync configuration (`settings.toml`, portable; `maga` keeps `settings.local.toml`, `.env.local` and `secrets/` local and git-ignored) for `maga`, which centrally manages MCP servers (`mcp.toml`) and plugins (`plugins.toml`) across Antigravity, Claude Code, Copilot, Grok, and OpenCode.
* **Pi Coding Agent (`slop/pi/`)**: Terminal-native coding agent configurations.
* **Antigravity CLI (`slop/agy/`)**: Shared user settings (`config.base.json`); lifecycle hooks are documented in `slop/agy/README.md`.

---

## 🧠 Agent Skills Architecture

There is a single mechanism for every skill, custom or community: the [`skills`](https://skills.sh) CLI and `slop/skills-lock.json`. There is no separate hand-symlinked path for skills you wrote yourself.

1. **Custom Skills (published from Rockery)**:
   Your own skills live in the [`akrista/rockery`](https://github.com/akrista/rockery) repo under `content/skills/`, so the LLM wiki and its agents see them as part of the vault. They are registered in `slop/skills-lock.json` like any community skill (`source: "akrista/rockery"`). Nothing hand-authored is tracked in this repo.
2. **Community Skills**:
   `~/skills-lock.json` is symlinked to `~/.akrista/slop/skills-lock.json`. To add a new skill globally across all agents:
   ```bash
   cd ~ && bunx skills add <author/repo>
   ```
   To add one of this repo's own custom skills into an unrelated project:
   ```bash
   bunx skills add akrista/rockery -s <skill-name> -a <agent>
   ```
   Installed skills are locked in `slop/skills-lock.json`.
3. **Universal Deployment**:
   `install.ps1` runs `bunx skills experimental_install`, which restores every locked skill (custom and community alike) to:
   * **Universal Agent Skills**: `~/.agents/skills/` (read by Antigravity, OpenCode, Codex, Cursor)
   * **Claude Code Skills**: `~/.claude/skills/`

The canonical `slop/guidelines/AGENTS.md` is written as a managed block into each agent's global
instruction file. For GitHub Copilot CLI, that file is
`~/.copilot/copilot-instructions.md`; the legacy `~/.copilot/AGENTS.md` is kept for compatibility.
