# 🚀 dotfiles

Personal dotfiles optimized for **Windows 11 + WSL2** running **Debian GNU/Linux 13 (Trixie)**.

[![WSL2](https://img.shields.io/badge/WSL-WSL2-blue.svg?logo=windows&logoColor=white)](https://learn.microsoft.com/en-us/windows/wsl/)
[![Debian](https://img.shields.io/badge/Debian-13%20(Trixie)-D70A53.svg?logo=debian&logoColor=white)](https://www.debian.org/)
[![Shell](https://img.shields.io/badge/Shell-Zsh-green.svg?logo=gnu-bash&logoColor=white)](https://www.zsh.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## ✨ Features & What's Included

* 🐚 **Zsh + [Zinit](https://github.com/zdharma-continuum/zinit)** — In-place `ZDOTDIR` architecture with modular `snippets/` and fast, lazy-loaded GitHub release binaries.
* 💅 **Terminal & Prompt** — [Oh My Posh](https://ohmyposh.dev/) prompt theme, [Fastfetch](https://github.com/fastfetch-cli/fastfetch) ASCII greeting, and rich color palettes for `bat`, `eza`, and `fzf`.
* 📝 **Editor (Neovim)** — Lua-configured Neovim with automated `vim-plug` bootstrapping under `stdpath('data')`. *(Legacy Vim is intentionally purged).*
* 🪟 **Multiplexer (tmux)** — Based on `oh-my-tmux` with TPM (Tmux Plugin Manager) and custom overrides in `.tmux.conf.local`.
* 🐍 **Modern Python Tooling** — Superfast package and project management via Astral's [uv](https://astral.sh/uv).
* ⚡ **JavaScript Toolchain** — Seamless Node, npm, pnpm, and yarn version switching powered by [Volta](https://volta.sh/).
* 🌐 **Cloud & Networking** — Upstream [Rclone](https://rclone.org/) integration, official [Ookla Speedtest](https://www.speedtest.net/apps/cli) CLI, and network diagnostics.
* 🔤 **Typography & Fonts** — Powerline and Terminess Nerd Font families pre-configured in `~/.local/share/fonts`.
* 🛡️ **Automated Provisioning** — One elegant, idempotent [`deploy.sh`](deploy.sh) with profiles, true read-only dry-run/JSON plan, `--check`, `--rollback`, and strictly opt-in privileged steps.

---

## 📂 Repository Layout

The repository mirrors `$HOME` so files map 1:1 onto where they live:

```text
~/.dotfiles/
├── 🚀 deploy.sh              # Single deploy script (plan, check, rollback, apply)
├── 📖 README.md              # Main documentation
├── 📐 ANALYSIS.md            # Technical architecture & design specification
├── 🐚 zsh/                   # ZDOTDIR target (.zshenv, .zshrc, .zprofile, .zlogin)
│   ├── functions/            # Autoloaded custom zsh functions
│   └── completions/          # Custom completions (volta, etc.)
├── 🧩 snippets/              # Modular zsh sources (aliases, options, fzf, xdg, ...)
├── 📜 sh/                    # Helper scripts (placed on PATH via .zshenv)
├── ⚙️ .config/               # XDG configurations
│   ├── bash/                 # Modular bash (.bashrc, .profile, .aliases)
│   ├── nvim/                 # Neovim configuration & lua plugins
│   ├── tmux/                 # tmux.conf & tmux.conf.local
│   ├── fastfetch/            # System fetch themes & configurations
│   └── ...                   # bat, eza, delta, uv, etc.
├── 🎨 .local/share/          # Fonts, terminal color schemes
└── 🏛️ etc/                   # WSL & system configs (wsl.conf, resolv.conf, zsh/zshenv)
```

---

## ⚡ Core Shell Architecture

> [!IMPORTANT]
> **Zsh is NOT symlinked to `~/.zshrc`.**

Instead of creating fragile symlinks in `$HOME`, `zsh/.zshenv` exports:

```zsh
export DOTFILES="${DOTFILES:-$HOME/.dotfiles}"
export ZDOTDIR="${ZDOTDIR:-$DOTFILES/zsh}"
```

Zsh reads `~/.dotfiles/zsh/.zshrc` **directly in place**.
* The only bootstrap pointer file needed in `$HOME` is a tiny `~/.zshenv`.
* `/etc/zsh/zshenv` provides the identical pointer system-wide for non-login shells and root.
* All configuration changes are live instantly upon `git pull`.

---

## 🚀 Quick Start

### ⚡ One-Line Automated Install
Bootstrap a fresh Debian/WSL environment unattended with a single command:

```bash
curl -fsSL 'https://gitlab.com/scudzy/dotfiles-wsl/-/raw/main/deploy.sh' | bash -s -- --yes --profile full

curl -fsSL 'https://raw.githubusercontent.com/scudzy/.dotfiles/main/deploy.sh' | bash -s -- --yes --profile full
```

> [!NOTE]
> Privileged steps (`/etc/zsh/zshenv`, `chsh`, passwordless sudo, `git pull`) are **never** enabled by `--yes` alone; pass their opt-in flags explicitly.

### 🛠️ Interactive / Manual Install
Clone the repository manually to inspect options or run a dry-run first:

```bash
git clone git@gitlab.com:scudzy/dotfiles-wsl.git ~/.dotfiles
cd ~/.dotfiles

# 1. Preview every action without touching the system
./deploy.sh --dry-run -p full

# 2. Run interactive deployment (prompts for profile & opt-in steps)
./deploy.sh
```

### 🎯 Deploy Profiles

| Profile | Description | What Gets Configured |
|---|---|---|
| `minimal` | Shell entry points & core tools | `~/.zshenv`, `.config/bash/*`, core APT tools (system steps opt-in) |
| `shell` *(recommended)* | Complete CLI workstation | `minimal` + `.config/*`, `~/sh`, `~/docker`, fonts, Oh My Posh, uv, Rclone, Speedtest, Volta |
| `full` | Complete development suite | `shell` + Neovim, tmux + TPM, Git/XFCE/GNUpg configs, full package manifest |

For automated or unattended provisioning:
```bash
./deploy.sh --profile full --yes
```

---

## 🛠️ Deploy Options & Modes

| Mode / Flag | Description |
|---|---|
| `-p, --profile NAME` | Select profile: `minimal`, `shell`, or `full` |
| `-n, --dry-run` | True read-only plan; every mutation goes through a no-op backend |
| `--plan` | Machine-readable JSON dry-run plan on stdout |
| `--check` | Verify declared links, managed ZDOTDIR block, and shell syntax |
| `--rollback` | Undo the last apply using the recorded backup/link journal |
| `-y, --yes` | Answer "yes" to non-privileged prompts (defaults profile to `full`) |
| `-v, --verbose` | Narrate decisions that lead to no action |
| `-q, --quiet` | Progress, warnings, errors, and summary only |
| `--skip-packages` | Link configs only; skip APT and standalone tools |
| `--no-tools` | Skip tier-3 standalone tools (still install APT) |
| `--backup-dir DIR` | Override `~/.dotfiles-backup` |
| `-h, --help` | Display command usage and profile reference |

### 🔐 Opt-In Privileged Steps

| Flag | Effect |
|---|---|
| `--update-repo` | `git pull --ff-only` (refuses a dirty worktree) |
| `--system-zshenv` | Append/update managed ZDOTDIR block in `/etc/zsh/zshenv` (preserves existing content) |
| `--chsh` | Register zsh in `/etc/shells` and set login shell |
| `--passwordless-sudo` | Write `/etc/sudoers.d/$USER` with `NOPASSWD:ALL`, validated via `visudo -cf` |

Each flag is still confirmed interactively unless `--yes` is also given; none is enabled implicitly.

### 🔍 Grouped Dry-Run Planning

Every command that *would* run is journalled by phase and rendered into a summary:

```text
════════════════ PLAN ════════════════
  Deploying symlinks                               275  action(s)
  Core shell tools                                   1  action(s)
  zsh entry point (~/.zshenv -> ZDOTDIR)             1  action(s)
  ──────────────────────────────────────
  278 action(s) would run.

  Nothing was changed. Re-run without --dry-run to apply.
```

---

## 📦 Package & Tooling Architecture

### 1. Zinit Ownership Isolation
APT never installs tools managed directly by Zinit from GitHub releases. `deploy.sh` enforces this centrally via `ZINIT_PROVIDES` before querying APT:

```text
bat  chroma  delta  direnv  dust  eza  fastfetch  fd  fzf  gdu  gh
git-sizer  glow  grex  httpstat  hyperfine  jq  procs  rg  tldr  vivid
```

This prevents version drift and dual-binary `PATH` conflicts.

### 2. Standalone Modern Toolchain
Fast standalone CLI tools are checked before installation and provisioned cleanly:

* 💅    **[Oh My Posh](https://ohmyposh.dev/)** — Installed to `~/.local/bin/oh-my-posh` without root dependencies.
* 🐍    **[Astral uv](https://astral.sh/uv)** — Fast Python package manager installed via `astral.sh/uv/install.sh`.
* ☁️    **[Rclone](https://rclone.org/)** — Latest upstream release installed via `rclone.org/install.sh`.
* 📶    **[Ookla Speedtest](https://www.speedtest.net/apps/cli)** — Official Ookla repository setup via PackageCloud.
* ⚡     **[Volta](https://volta.sh/)** — JavaScript runtime manager installed via `get.volta.sh`.

### 3. Supply-Chain Verification
Upstream installers are downloaded to a temp directory rather than piped straight into a shell. Pin a SHA-256 per installer in `$DOTFILES/etc/tool-checksums.sha256` (`<sha256>  <name>.install.sh`) and `deploy.sh` will refuse to run any that fails verification; unpinned installers emit a warning.

### 4. Passwordless Sudo
Opt in with `--passwordless-sudo` (and `--yes` for unattended runs) to write `/etc/sudoers.d/$(id -un)` with `0440` permissions, validated with `sudo visudo -cf` before activating.

---

## 📋 Post-Installation Checklist

After running `deploy.sh`, complete these quick manual follow-ups:

1. **Neovim Plugins** 📝: Open `nvim` and run `:PlugInstall` (auto-bootstraps on first start).
2. **tmux Plugins** 🪟: Launch `tmux` and press <kbd>prefix</kbd> + <kbd>I</kbd> (Shift + i) to fetch TPM plugins.
3. **WSL Configuration** 🏛️: Apply custom performance and automount settings:
   ```bash
   sudo cp ~/.dotfiles/etc/wsl.conf /etc/wsl.conf
   ```
   Then restart WSL from PowerShell: `wsl.exe --shutdown`.
4. **Zinit Initial Sync** 🐚: The first time `zsh` starts, Zinit will automatically pull its configured plugins and binary shims.

---

## 🔒 Security & Secrets

> [!WARNING]
> Credential-bearing files are intentionally excluded from version control and will **never** be symlinked by `deploy.sh` (the `DENY` filter also honours `.gitignore`):

| File / Pattern | Purpose |
|---|---|
| `.config/rclone/rclone.conf` | Remote cloud credentials |
| `.config/copyq/*.dat` | Plaintext clipboard history |
| `.config/chezmoi/` | Machine-local state |
| `.config/gh/hosts.yml` | GitHub OAuth access tokens |
| `~/.env`, `*.gpg`, `.ssh/`, `.gnupg/` | Private keys and environment secrets |

---

## 👤 Author

* **scudzy** — [@scudzy](https://github.com/scudzy)

## 📄 License

This repository is licensed under the [MIT License](LICENSE).
