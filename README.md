# 🛠️ .akrista: Cross-Platform Developer Environment & AI Toolbelt

Unified, cross-platform configuration hub and AI agent environment powering developer workflows across **Debian/Ubuntu Linux**, **Android (Termux)**, and **Windows**.

---

## ⚡ Quick Installation

A single polyglot installer (`install.ps1`) automatically bootstraps runtimes, packages, fonts, symlinks, and AI agent skills across operating systems:

### Linux / Termux (Bash)
```bash
curl -fsSL https://raw.githubusercontent.com/akrista/.akrista/master/install.ps1 | bash
```

### Windows (PowerShell)
```powershell
irm https://raw.githubusercontent.com/akrista/.akrista/master/install.ps1 | iex
```

The installer links files instead of copying them, so Windows needs **Developer Mode** (Settings › System › For developers) or an elevated PowerShell. It checks this first and stops with instructions if symlinks cannot be created; pass `--allow-copy` (for example `uak --allow-copy`) to continue with copies that will not follow the repository.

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
│   ├── zed/                     # Zed Editor settings.json template & MCP servers
│   ├── zellij/                  # Zellij terminal workspace multiplexer
│   └── zsh/                     # .zshrc, .zshenv, aliases, prompt, functions (uak)
│
├── slop/                        # Dedicated AI Agent Toolbelt & Skills Hub
│   ├── claude/                  # Claude Code settings (settings.json)
│   ├── opencode/                # OpenCode configuration (opencode.json, opencode.global.dat, tui.json, themes/)
│   ├── maga/                    # Multi-agent harness MCP & plugin manager (settings.toml)
│   ├── skills/                  # 🛠️ Handmade custom skills, one flat folder per skill (Tracked in Git)
│   ├── guidelines/
│   │   └── AGENTS.md            # 🧭 Single global guideline file, symlinked into every tool
│   ├── agy/                     # Antigravity CLI configuration (config.json, hooks.json)
│   ├── pi/                      # Pi Coding Agent configurations
│   └── skills-lock.json         # 🔒 Skills lockfile for custom and community skills
│
└── install.ps1                  # Polyglot Bash/PowerShell cross-platform automated installer
```

---

## 🔒 The Centralized Symlink Template Pattern

To prevent private credentials (API keys, SSH hosts, proxy URLs, database connection strings) from being tracked by Git while keeping everything organized in a single repository:

1. **Templates in Git**: Clean `.example` files (`.env.local.example`, `config.local.example`, `opencode.json.example`, `config.json.example`, `hooks.json.example`) are tracked in Git.
2. **Local Active Files**: Real working files (`settings.json`, `.env.local`, `config.local`, `opencode.json`, `opencode.global.dat`, `config.json`, `hooks.json`) live directly inside `.akrista/config/` and `.akrista/slop/` but are **ignored by `.gitignore`**.
3. **OS Symlinks**: System target paths (`~/.config/maga/settings.toml`, `~/.config/opencode/tui.json`, `~/.config/opencode/themes`, `~/.gemini/config/hooks.json`, `~/.env.local`, `~/.ssh/config.local`) are symlinked directly to their centralized `.akrista` paths.
   **App-owned settings are seeded, never linked**: `~/.config/zed/settings.json`, `~/.config/opencode/opencode.json`, `~/.claude/settings.json` and `~/.gemini/config/config.json` are rewritten by their apps (which replaces a symlink with a regular file), so the installer only copies the `.example` template when the file is missing and never overwrites it. Claude's `~/.claude/settings.json` additionally gets the shared keys of `slop/claude/settings.base.json` merged in on each run (a timestamped backup is taken only when something changes); `env`, plugins and any other key stay per-device. Any backup it takes of a linked file is timestamped (`.bak-YYYYmmddHHMMSS`).

---

## 🤖 AI Agent Toolbelt (`slop/`)

The `slop/` module centralizes configurations for terminal-native and autonomous AI coding agents:

* **Claude Code (`slop/claude/`)**: Configured with custom marketplaces (`wakatime`, `ponytail`, `last30days-skill`), an optional custom `ANTHROPIC_BASE_URL` proxy, and dark fullscreen TUI.
* **OpenCode (`slop/opencode/`)**: Configured with the gruvbox-transparent theme (`themes/`, selected in `tui.json`) and custom provider options.
* **Maga (`slop/maga/`)**: General TUI and harness sync configuration (`settings.toml`, portable; `maga` keeps `settings.local.toml`, `.env.local` and `secrets/` local and git-ignored) for `maga`, which centrally manages MCP servers (`mcp.toml`) and plugins (`plugins.toml`) across Antigravity, Claude Code, Copilot, Grok, and OpenCode.
* **Pi Coding Agent (`slop/pi/`)**: Terminal-native coding agent configurations.
* **Antigravity CLI (`slop/agy/`)**: Configured with user settings (`config.json`) and safe lifecycle hooks (`hooks.json`).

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

The canonical `slop/guidelines/AGENTS.md` is linked into each agent's documented global
instruction location. For GitHub Copilot CLI, that location is
`~/.copilot/copilot-instructions.md`; the legacy `~/.copilot/AGENTS.md` link is retained
for compatibility.
