# 📐 Dotfiles Architecture & Installer Specification

> **Target System:** Debian GNU/Linux 13 (Trixie) running under **Windows Subsystem for Linux 2 (WSL2)** on Windows 11.  
> **Repository Root:** `~/.dotfiles` (`$HOME/.dotfiles`)  
> **Core Shell:** Zsh 5.9+ with Zinit, Oh My Posh, and Neovim.

---

## 1. 🏛️ System Overview & Design Principles

This repository provides an automated, idempotent environment for Debian on WSL2. It is built around four fundamental principles:

1. **In-Place Execution over Symlink Forests**: Zsh is configured to run directly out of the cloned repository via `ZDOTDIR`. There is no symlinked `~/.zshrc`.
2. **Strict Package Ownership Isolation**: System tools are partitioned between the APT package manager and Zinit's GitHub release downloader. The two managers never manage or collide on the same binary.
3. **Guaranteed Dry-Run Accuracy**: The installer journals all planned mutations into a grouped, readable Plan without executing them or emitting false completion notices.
4. **Zero Data Loss**: Any pre-existing file or directory displaced during installation is safely relocated to a timestamped backup directory (`~/.dotfiles-backup/<timestamp>/`).

---

## 2. 🗂️ Filesystem Layout & Roles

The repository layout mirrors `$HOME`, ensuring transparent 1:1 mapping between git-tracked files and destination paths:

| Path | Role | Deployment Method |
|---|---|---|
| `zsh/` | ZDOTDIR root (`.zshenv`, `.zshrc`, `.zprofile`, `.zlogin`, `functions/`, `completions/`) | **In-place source** (read directly by Zsh via `ZDOTDIR`) |
| `snippets/` | Modular shell scripts sourced by `.zshrc` (`options`, `aliases`, `history`, `fzf`, `xdg`, `completion`) | Sourced directly from `$DOTFILES/snippets` |
| `sh/` | Standalone CLI utility scripts | Symlinked to `~/sh` and placed on `PATH` via `zsh/.zshenv` |
| `.config/` | XDG configurations (`nvim`, `tmux`, `fastfetch`, `bat`, `delta`, `eza`, `uv`, etc.) | Per-entry symlinking into `~/.config/` |
| `.local/share/` | Font families (Terminess Nerd Font, Powerline) and terminal themes | Per-entry symlinking into `~/.local/share/` |
| `etc/` | WSL and system templates (`wsl.conf`, `resolv.conf`, `zsh/zshenv`) | Manually copied or privileged install |
| `deploy.sh` | Single idempotent deploy script | Declarative links, opt-in privileges, dry-run/JSON plan, `--check`, `--rollback` |

---

## 3. 🐚 The In-Place `ZDOTDIR` Shell Architecture

The core shell configuration does **not** rely on symlinking `~/.zshrc`. 

### Bootstrapping Sequence
1. When Zsh launches, it evaluates `/etc/zsh/zshenv` and `~/.zshenv`.
2. `deploy.sh` writes a marker-delimited pointer block into `~/.zshenv` (preserving any user content outside the markers):
   ```sh
   # >>> dotfiles deploy.sh >>>
   # Managed by deploy.sh — safe to delete.
   export DOTFILES="${DOTFILES:-$HOME/.dotfiles}"
   export ZDOTDIR="${ZDOTDIR:-$DOTFILES/zsh}"
   # <<< dotfiles deploy.sh <<<
   ```
3. Zsh sets its configuration directory (`ZDOTDIR`) to `~/.dotfiles/zsh`.
4. All subsequent startup files (`.zshrc`, `.zprofile`, `.zlogin`) are read **in place** directly from the repository.
5. `/etc/zsh/zshenv` receives the identical block only with the explicit `--system-zshenv` opt-in: the existing system file (including Debian's `PATH` setup) is preserved, staged through a temp file, validated with `zsh -n`, and backed up before install.

### Benefits
* No broken symlinks if files are added or renamed in `zsh/`.
* Running `git pull` updates the live shell configuration immediately.
* `$HOME` remains clean and uncluttered.

---

## 4. 📦 Three-Tier Package & Tool Orchestration

To avoid PATH conflicts, version drift, and package manager contention, tools are strictly segregated into three distinct management tiers:

```
┌─────────────────────────────────────────────────────────────┐
│                 Tooling Orchestration Model                 │
├──────────────────────────────┬──────────────────────────────┤
│ Tier 1: Zinit Owned Binaries │ GitHub release binaries      │
│                              │ (fastfetch, eza, fzf, etc.)  │
├──────────────────────────────┼──────────────────────────────┤
│ Tier 2: APT System Packages  │ Base OS & development tools  │
│                              │ (build-essential, git, etc.) │
├──────────────────────────────┼──────────────────────────────┤
│ Tier 3: Standalone Toolchain │ Upstream bootstrap scripts   │
│                              │ (oh-my-posh, uv, volta, etc) │
└──────────────────────────────┴──────────────────────────────┘
```

### Tier 1: Zinit Owned Binaries
Binaries installed by Zinit via GitHub releases are cataloged in `ZINIT_PROVIDES`:
```text
bat, chroma, delta, direnv, dust, eza, fastfetch, fd, fzf, gdu,
gh, git-sizer, glow, grex, httpstat, hyperfine, jq, procs, rg, tldr, vivid
```
`pkg_install()` filters out any package matching this list before invoking `apt-get`, guaranteeing that APT and Zinit never maintain competing copies of the same binary.

### Tier 2: APT System Manifest
System packages are installed through APT with defensive safeguards:
* **Pre-check**: Each package is checked using `dpkg -s`. Only missing packages trigger an `apt-get install` batch.
* **Debian 13 (Trixie) Package Translation**: Aliases reconcile distribution-specific names:
  * `libtmux` $\rightarrow$ `python3-libtmux`
  * `gnupg2` $\rightarrow$ `gnupg`
  * `dnsutils` $\rightarrow$ `bind9-dnsutils`
* **Isolated Batch Retries**: If a batch installation fails, `deploy.sh` falls back to package-by-package installation so that an unavailable or conflicting package never blocks the remaining set.

### Tier 3: Standalone Toolchain Engine
Tools that require upstream installers are managed via a centralized helper function `tool_install`:

```bash
tool_install "name" "binary_name" "fallback_binary_path" "url" "runner" "args" "post"
```

Each tool follows an identical idempotent lifecycle:
1. **Verification**: Checks if `have <bin>` succeeds or if the fallback binary path is executable.
2. **Flag Enforcement**: Skips installation if `--skip-packages` or `--no-tools` is passed.
3. **Interactive Confirmation**: Prompts the user (defaults to `y`; auto-accepts under `-y`/`--yes`); non-interactive runs without `--yes` decline.
4. **Download & Optional Integrity Check**: Fetches the installer to a temp directory; if a SHA-256 is pinned in `$DOTFILES/etc/tool-checksums.sha256`, verifies it with `sha256sum -c` and refuses mismatches, otherwise warns.
5. **Execution & Failure Tracking**: Runs through `run_sh` for dry-run plan logging and records errors in `FAILED`.

#### Integrated Standalone Tools:
* **Oh My Posh**: Installed directly to `$HOME/.local/bin/oh-my-posh` without requiring root permissions.
* **Astral uv**: Installed via `curl -LsSf https://astral.sh/uv/install.sh | sh` for fast Python dependency management.
* **Rclone**: Upstream release installed via `curl -fsSL https://rclone.org/install.sh | sudo bash`.
* **Ookla Speedtest**: Official binary installed through the PackageCloud repository script and `apt-get`.
* **Volta**: Fast JavaScript runtime and package manager installed via `curl -fsSL https://get.volta.sh | bash`.

---

## 5. 🛡️ System Privileges & Security Architecture

### 1. Passwordless Sudo Drop-in (`/etc/sudoers.d/$USER`)
To prevent repeated sudo password prompts during long provisioning runs, `install_passwordless_sudo` provisions a secure drop-in configuration:
* Checks if `/etc/sudoers.d/$(id -un)` already exists and grants `NOPASSWD`.
* When installing, writes `$(id -un) ALL=(ALL) NOPASSWD:ALL` with mode `0440`.
* **Safety Verification**: Runs `sudo visudo -cf "$target"`. If syntax validation fails, the file is immediately removed to prevent locking the user out of `sudo`.

### 2. Sensitive Configs Filtering
A single `DENY` filter (`DENY_NAMES` + `DENY_PATHS`) in `deploy.sh` prohibits linking credentials, caches or local state out of the repository; `.gitignore` is also honoured via `git check-ignore`. Names matching `rclone`, `chezmoi`, `copyq`, `gh`, `gnupg`, `pulse`, `*.gpg`, `*token*`, `*secret*`, `hosts.yml` and specific paths such as `.config/pulse`, `.config/copyq/*.dat`, `.config/gh/hosts.yml` are skipped before linking, and reported by preflight when tracked in git.

---

## 6. 🎯 Profile Hierarchy & Matrix

`deploy.sh` supports both **piped remote bootstrapping** (for fresh, unattended machine setup) and **local interactive execution**:

```bash
# ⚡ Remote unattended bootstrap (clones repo and provisions full profile)
curl -fsSL 'https://gitlab.com/scudzy/dotfiles-wsl/-/raw/main/deploy.sh' | bash -s -- --yes --profile full

# 🛠️ Local interactive execution
./deploy.sh --dry-run -p full   # Preview plan without modifications
./deploy.sh                     # Interactive profile picker
```

### Profile Progression
```text
[minimal] ────► [shell] ────► [full]
```

Privileged steps are **opt-in** in every profile via `--update-repo`, `--system-zshenv`, `--chsh`, and `--passwordless-sudo` (each still confirmed interactively unless `--yes` is also given).

| Component | `minimal` | `shell` | `full` |
|---|:---:|:---:|:---:|
| Passwordless sudo (`--passwordless-sudo`) | opt-in | opt-in | opt-in |
| Zsh Entry Point (`~/.zshenv`) | ✅ | ✅ | ✅ |
| System ZDOTDIR (`--system-zshenv`) | opt-in | opt-in | opt-in |
| Login Shell Switch (`--chsh`) | opt-in | opt-in | opt-in |
| Core Shell Tools (`curl`, `git`, `unzip`, etc.) | — | ✅ | ✅ |
| Shell Extras (`pass`, `make`, build headers) | — | ✅ | ✅ |
| XDG Configs (`~/.config/*`) | — | ✅ | ✅ |
| Home Dotfiles (`.dircolors`, `.editorconfig`) | — | ✅ | ✅ |
| Helper Scripts (`~/sh`) | — | ✅ | ✅ |
| Fonts (Powerline & Terminess) | — | ✅ | ✅ |
| Standalone Tools (`omp`, `uv`, `rclone`, `speedtest`, `volta`) | — | ✅ | ✅ |
| Full APT Package Manifest (53 packages) | — | — | ✅ |
| Neovim + vim-plug (`stdpath('data')`) | — | — | ✅ |
| tmux + TPM (Tmux Plugin Manager) | — | — | ✅ |
| Git global config (`~/.gitconfig`) | — | — | ✅ |
| Terminal Color Schemes (XFCE) | — | — | ✅ |

---

## 7. 🔄 Execution Engine & Dry-Run Planning

Every filesystem or privileged mutation is funnelled through one abstraction layer:

* **`run <op> <src> <dest> <command...>`**: Executes an array command, or only records it.
* **`run_sh <op> <src> <dest> <script>`**: Executes a shell string via `bash -c`, or only records it.

### The Action Journal
Every modifying step appends `<phase>|<op>|<src>|<dest>|<command>` to `PLAN`. In `--dry-run` / `--plan` mode:
* Execution is replaced by plan-only recording; no mutation can bypass the gate.
* No false success messages (such as `✔ linked` or `✔ wrote`) are emitted.
* At completion, `print_plan()` renders a grouped breakdown by phase, while `--plan` emits the same journal as JSON.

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

## 8. 💾 Symlink & Backup Subsystem

### Per-Entry Linking
The declarative `DIR_LINKS` / `FILE_LINKS` tables drive `link_entry`. For `entries` mode, `deploy.sh` iterates the contents of source directories rather than linking the top-level directory. For example, `~/.config/bat` is symlinked to `~/.dotfiles/.config/bat`, while `~/.config` remains a physical directory. This allows other tools to write to `~/.config` without dirtying or breaking the git repository.

### Circular Reference & Stale Link Safeguards
* **Canonical Path Resolution**: `realpath` verifies source and destination. If a destination already resolves to the source, the link is confirmed and left untouched.
* **Never Follow Symlinks on Backup**: `backup_path` only moves `$dest` itself, never its resolved target; any path outside `$HOME` is refused.
* **Non-Destructive Backups**: When a target already exists as a regular file or non-symlinked directory, it is moved to `$HOME/.dotfiles-backup/<timestamp>-<pid>/` before the link is created.

### State Journal & Rollback
Created links and backups are recorded in `$XDG_STATE_HOME/dotfiles/last-links.tsv` and `last-backups.tsv`. `--rollback` removes only links still pointing at their recorded source and restores backups, refusing to overwrite anything the user changed since deploy (except a managed ZDOTDIR stub written by `deploy.sh`).

---

## 9. ✅ Health & Verification Subsystem

`check_state()` (run automatically after apply and standalone via `--check`) validates system state against the selected profile:

1. **Managed ZDOTDIR Block**: `~/.zshenv` contains both `MARKER_BEGIN` and `MARKER_END`.
2. **Declared Link Verification**: Every entry in `FILE_LINKS` and `DIR_LINKS` up to the chosen profile rank resolves to the expected repo source; wrong links, missing links and stale targets are reported.
3. **Syntax Compilation**: Runs `zsh -n` on `zsh/` and `snippets/*.zsh`, and `bash -n` on `sh/*.sh` and `.config/bash/*`.
4. **Summary & Error Reporting**: Accumulates failed operations in `FAILED`, exits with status code `1` on failure, and prints a consolidated list of errors plus manual follow-ups.
