#!/usr/bin/env bash
#
# deploy.sh — single idempotent deploy script for this dotfiles repo (Debian / WSL2).
#
#   ./deploy.sh --help       every option
#   ./deploy.sh --dry-run    exact plan, zero mutations
#   ./deploy.sh --check      verify deployed state
#   ./deploy.sh              interactive apply
#
# Design:
#   * zsh/ and snippets/ are read in place via ZDOTDIR; only marker-delimited
#     pointer blocks are written to ~/.zshenv and (opt-in) /etc/zsh/zshenv.
#   * All other tracked config is symlinked from this repo so `git pull` is live.
#   * Every filesystem and privileged mutation goes through run()/run_sh():
#     --dry-run swaps execution for a structured plan and cannot mutate.
#   * Backups and created links are journalled for --rollback.
#   * Privileged steps are opt-in; --yes alone never grants them.

set -euo pipefail

# ---------------------------------------------------------------------------
# Constants & runtime state
# ---------------------------------------------------------------------------
readonly REPO_URLS=(
  "https://gitlab.com/scudzy/dotfiles-wsl.git"
  "https://github.com/scudzy/.dotfiles.git"
)
readonly MARKER_BEGIN="# >>> dotfiles deploy.sh >>>"
readonly MARKER_END="# <<< dotfiles deploy.sh <<<"

DOTFILES="${DOTFILES:-}"
BACKUP_ROOT=""
RUN_BACKUP=""
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
TOOL_CHECKSUMS="${DOTFILES%/}/etc/tool-checksums.sha256"
LOGFILE=""
PHASE="startup"

DRY_RUN=0 CHECK_ONLY=0 PLAN_JSON=0 ROLLBACK=0 ASSUME_YES=0 VERBOSE=0 QUIET=0
SKIP_PKGS=0 NO_TOOLS=0
OPT_REPO_UPDATE=0 OPT_SYSTEM_ZSHENV=0 OPT_CHSH=0 OPT_PASSWORDLESS=0
PROFILE="" RANK=0
APT_UPDATED=0 BACKUP_INIT=0
TMP_WORK=""

declare -a PLAN=() LINKED=() SKIPPED=() FAILED=() MANUAL=() BACKUPS=() CREATED=() UNAVAILABLE=()

if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_RED=$'\033[31m'; C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'
  C_BLUE=$'\033[34m'; C_MAGENTA=$'\033[35m'; C_CYAN=$'\033[36m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_RED=""; C_GREEN=""
  C_YELLOW=""; C_BLUE=""; C_MAGENTA=""; C_CYAN=""
fi

# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------
emit() {
  printf '%s\n' "$*"
  [[ -n "$LOGFILE" ]] && printf '%s\n' "$*" >> "$LOGFILE"
  return 0
}
phase() { PHASE="$*"; if (( ! QUIET && ! PLAN_JSON )); then emit ""; emit "${C_CYAN}${C_BOLD}▸ $*${C_RESET}"; fi; }
ok()    { (( QUIET || PLAN_JSON )) || emit "  ${C_GREEN}✔${C_RESET} $*"; }
step()  { (( QUIET || PLAN_JSON )) || emit "  ${C_CYAN}•${C_RESET} $*"; }
note()  { (( QUIET || PLAN_JSON )) || emit "  ${C_DIM}$*${C_RESET}"; }
verb()  { (( VERBOSE && ! QUIET && ! PLAN_JSON )) && emit "  ${C_DIM}$*${C_RESET}"; return 0; }
warn()  { (( PLAN_JSON )) || emit "  ${C_YELLOW}!${C_RESET} $*" >&2; }
err()   { (( PLAN_JSON )) || emit "  ${C_RED}✘${C_RESET} $*" >&2; }

cleanup() { [[ -n "$TMP_WORK" ]] && rm -rf -- "$TMP_WORK"; return 0; }
trap cleanup EXIT
die() { err "$*"; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------
usage() {
  cat <<'EOF'
deploy.sh — deploy this dotfiles repo to Debian / WSL2

USAGE
  ./deploy.sh [OPTIONS]

MODES
  (none)          Apply interactively; privileged steps are opt-in.
  -n, --dry-run   Print every action and exit without changing anything.
  --plan          Machine-readable JSON dry-run plan on stdout.
  --check         Verify deployed state against the selected profile.
  --rollback      Undo the last apply using the recorded backup journal.

OPTIONS
  -p, --profile NAME     minimal | shell | full               [default: ask]
  -y, --yes              Answer yes to non-privileged prompts; required for
                         unattended use of opt-in privileged flags.
  -v, --verbose          Narrate decisions that lead to no action.
  -q, --quiet            Errors, warnings and summary only.
      --skip-packages    Link config only; skip APT and standalone tools.
      --no-tools         Skip tier-3 standalone tools (still install APT).
      --backup-dir DIR   Override ~/.dotfiles-backup.

OPT-IN PRIVILEGED STEPS
  --update-repo          git pull --ff-only (skipped if worktree is dirty).
  --system-zshenv        Append managed ZDOTDIR block to /etc/zsh/zshenv.
  --chsh                 Set login shell to zsh and add it to /etc/shells.
  --passwordless-sudo    Write /etc/sudoers.d/$USER with NOPASSWD:ALL.
  Each flag is still confirmed interactively unless --yes is also given.
  Without a flag, --yes alone never enables a privileged step.

PROFILES
  minimal   ~/.zshenv pointer, bash entry points (opt-in system steps).
  shell     minimal + APT core/extras, ~/.config symlinks, ~/sh, ~/docker,
            Nerd Fonts, oh-my-posh, uv, rclone, speedtest, volta.
  full      shell + neovim, tmux/TPM, git config, XFCE color schemes,
            full APT package manifest.

PACKAGE POLICY
  Three tiers never fight over the same binary:
    Zinit (GitHub releases, owned by zsh/.zshrc) > APT > standalone tools.
  Zinit-owned names are filtered out before APT sees them:
    bat chroma delta direnv dust eza fastfetch fd fzf gdu gh git-sizer
    glow grex httpstat hyperfine jq procs rg tldr vivid
  Aliases: libtmux->python3-libtmux, gnupg2->gnupg, dnsutils->bind9-dnsutils.

STANDALONE TOOL INTEGRITY
  Optional $DOTFILES/etc/tool-checksums.sha256 pins a SHA-256 per installer
  (<sha256>  <name>.install.sh). Pinned installers are verified before running;
  unpinned ones print a warning. No remote script is verified by default.

ENVIRONMENT
  DOTFILES   repo location                       [default: script dir or ~/.dotfiles]
  NO_COLOR   set to any value to disable ANSI colour

EXAMPLES
  ./deploy.sh --dry-run -p full
  ./deploy.sh --plan -p full | python3 -m json.tool
  ./deploy.sh -p shell --yes --skip-packages
  curl -fsSL '.../deploy.sh' | bash -s -- --yes --profile full
EOF
}

# ---------------------------------------------------------------------------
# Argument parsing
# ---------------------------------------------------------------------------
while (( $# )); do
  case "$1" in
    -p|--profile)         PROFILE="${2:-}"; shift 2 ;;
    -y|--yes)             ASSUME_YES=1; shift ;;
    -n|--dry-run)         DRY_RUN=1; VERBOSE=1; shift ;;
    --plan)               PLAN_JSON=1; DRY_RUN=1; QUIET=1; shift ;;
    --check)              CHECK_ONLY=1; shift ;;
    --rollback)           ROLLBACK=1; shift ;;
    --skip-packages)      SKIP_PKGS=1; NO_TOOLS=1; shift ;;
    --no-tools)           NO_TOOLS=1; shift ;;
    --update-repo)        OPT_REPO_UPDATE=1; shift ;;
    --system-zshenv)      OPT_SYSTEM_ZSHENV=1; shift ;;
    --chsh)               OPT_CHSH=1; shift ;;
    --passwordless-sudo)  OPT_PASSWORDLESS=1; shift ;;
    --backup-dir)         BACKUP_ROOT="${2:-}"; shift 2 ;;
    -v|--verbose)         VERBOSE=1; shift ;;
    -q|--quiet)           QUIET=1; shift ;;
    -h|--help)            usage; exit 0 ;;
    *) die "Unknown option: $1 (try --help)" ;;
  esac
done

if (( CHECK_ONLY + ROLLBACK > 1 )); then
  die "--check, --rollback and --dry-run modes are mutually exclusive (except --rollback --dry-run)"
fi
if [[ -n "$PROFILE" && ! "$PROFILE" =~ ^(minimal|shell|full)$ ]]; then
  die "Invalid profile '$PROFILE' (minimal|shell|full)"
fi

if [[ -z "$DOTFILES" ]]; then
  if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    DOTFILES="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  else
    DOTFILES="$HOME/.dotfiles"
  fi
fi
DOTFILES="${DOTFILES%/}"
TOOL_CHECKSUMS="$DOTFILES/etc/tool-checksums.sha256"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/.dotfiles-backup}"
RUN_BACKUP="$BACKUP_ROOT/$(date +%Y%m%d-%H%M%S)-$$"

_rank() {
  case "$1" in minimal) echo 1 ;; shell) echo 2 ;; full) echo 3 ;; *) echo 2 ;; esac
}
choose_profile() {
  if [[ -n "$PROFILE" ]]; then RANK="$(_rank "$PROFILE")"; return; fi
  if (( ASSUME_YES )) || [[ ! -t 0 ]]; then PROFILE="full"; RANK=3; return; fi
  printf '\n%s\n' "${C_BOLD}Choose a deploy profile${C_RESET}"
  printf '  1) minimal  — shell entry points (system steps are opt-in)\n'
  printf '  2) shell    — + CLI packages, ~/.config symlinks, fonts, tools %s(recommended)%s\n' "$C_DIM" "$C_RESET"
  printf '  3) full     — + neovim, tmux/TPM, git config, full package manifest\n'
  local reply
  read -r -p '  Profile [2]: ' reply || reply=""
  case "${reply:-2}" in
    1|minimal) PROFILE="minimal" ;;
    3|full)    PROFILE="full" ;;
    *)         PROFILE="shell" ;;
  esac
  RANK="$(_rank "$PROFILE")"
}

# ---------------------------------------------------------------------------
# Single mutation gate
#   run  <op> <src> <dest> <command...>    execute array command (or journal)
#   run_sh <op> <src> <dest> <script>      execute shell string (or journal)
# Every mutation in this script must call one of these two functions.
# ---------------------------------------------------------------------------
plan_row() {
  local op="$1" src="$2" dest="$3"; shift 3
  PLAN+=("$PHASE|$op|$src|$dest|$*")
}
run() {
  local op="$1" src="$2" dest="$3"; shift 3
  plan_row "$op" "$src" "$dest" "$@"
  if (( DRY_RUN )); then
    (( QUIET )) || emit "  ${C_CYAN}→ $*${C_RESET}"
    return 0
  fi
  (( VERBOSE )) && emit "  ${C_DIM}\$ $*${C_RESET}"
  "$@"
}
run_sh() {
  local op="$1" src="$2" dest="$3" script="$4"
  plan_row "$op" "$src" "$dest" "$script"
  if (( DRY_RUN )); then
    (( QUIET )) || emit "  ${C_CYAN}→ ${script}${C_RESET}"
    return 0
  fi
  (( VERBOSE )) && emit "  ${C_DIM}\$ ${script}${C_RESET}"
  bash -c "$script"
}
confirm() {
  local prompt="$1" default="${2:-n}" reply hint
  (( ASSUME_YES )) && return 0
  if (( DRY_RUN )); then
    note "would ask: $prompt [$( [[ "$default" == y ]] && echo Y/n || echo y/N )]"
    [[ "$default" == "y" ]]; return
  fi
  if [[ ! -t 0 ]]; then
    warn "non-interactive: declined '$prompt' (pass --yes to approve)"
    return 1
  fi
  hint="y/N"; [[ "$default" == "y" ]] && hint="Y/n"
  read -r -p "  ${C_BOLD}?${C_RESET} $prompt [$hint] " reply || reply=""
  reply="${reply:-$default}"
  [[ "$reply" =~ ^[Yy] ]]
}
# Privileged step: opt-in flag required; interactive prompt defaults to n.
ask_privileged() {
  local opt="$1" prompt="$2"
  (( opt )) && { confirm "$prompt" y; return; }
  (( ASSUME_YES )) && return 1
  [[ -t 0 ]] || return 1
  confirm "$prompt" n
}

# ---------------------------------------------------------------------------
# Declarative deployment manifest
#   rank|source (relative to $DOTFILES)|destination (relative to $HOME)
# ---------------------------------------------------------------------------
FILE_LINKS=(
  "1|.config/bash/.bashrc|.bashrc"
  "1|.config/bash/.profile|.profile"
  "1|.config/bash/.aliases|.aliases"
  "2|.dircolors|.dircolors"
  "2|.editorconfig|.editorconfig"
  "2|.config/.gemrc|.gemrc"
  "2|.pythonrc|.pythonrc"
  "2|.tioconfig|.tioconfig"
  "2|.gdu.yaml|.gdu.yaml"
  "3|.nanorc|.nanorc"
  "3|.config/tmux/tmux.conf|.tmux.conf"
  "3|.config/tmux/tmux.conf.local|.tmux.conf.local"
  "3|.gitconfig|.gitconfig"
)

# rank|source|destination|mode  (dir = symlink the directory, entries = per child)
DIR_LINKS=(
  "2|sh|sh|dir"
  "2|docker|docker|dir"
  "2|.config|.config|entries"
  "3|.local/share/fonts|.local/share/fonts|entries"
  "3|.local/share/xfce4/terminal/colorschemes|.local/share/xfce4/terminal/colorschemes|entries"
  "3|.local/share/gnupg|.local/share/gnupg|entries"
)

# Never link credentials, caches or machine-local state out of the repo.
DENY_NAMES=(
  rclone chezmoi copyq gh gnupg *.gpg *token* *secret* hosts.yml
  .git node_modules .zcompdump .zcompdump.zwc *.zwc *.log *.boltdb
)
DENY_PATHS=(
  .config/copyq/*.dat .config/copyq/copyq.pub .config/pulse
  .config/chezmoi .config/gh/hosts.yml .config/configstore .config/dconf
  .config/mvw .config/navi .config/go/telemetry .config/tmux/plugins/tpm
)
denied() {
  local rel="$1" name="${1##*/}" pat
  for pat in "${DENY_NAMES[@]}"; do
    [[ "$name" == $pat ]] && return 0
  done
  for pat in "${DENY_PATHS[@]}"; do
    [[ "$rel" == $pat ]] && return 0
  done
  return 1
}
is_ignored() {
  local rel="$1"
  [[ -d "$DOTFILES/.git" ]] || return 1
  git -C "$DOTFILES" check-ignore -q -- "$rel" 2>/dev/null
}
entry_list() {
  local src="$1" rel name entry
  local old_null="$(shopt -p nullglob)" old_dot="$(shopt -p dotglob)"
  shopt -s nullglob dotglob
  for entry in "$src"/*; do
    rel="${entry#"$DOTFILES"/}"
    name="${entry##*/}"
    denied "$rel" && { verb "skipped denied: $rel"; continue; }
    is_ignored "$rel" && { verb "skipped gitignored: $rel"; continue; }
    printf '%s\n' "$entry"
  done
  eval "$old_null"; eval "$old_dot"
}

# ---------------------------------------------------------------------------
# Backup & symlink helpers
# ---------------------------------------------------------------------------
backup_path() {
  local target="$1" reason="$2" rel dest
  [[ "$target" == "$HOME"/* ]] || die "refusing to back up outside HOME: $target"
  rel="${target#"$HOME"/}"
  dest="$RUN_BACKUP/$rel"
  if (( ! BACKUP_INIT )); then
    run mkdir "backup root" "$RUN_BACKUP" mkdir -p -- "$RUN_BACKUP"
    BACKUP_INIT=1
  fi
  run mkdir "backup dir" "$(dirname "$dest")" mkdir -p -- "$(dirname "$dest")"
  run backup "$target" "$dest" mv -T -- "$target" "$dest"
  (( DRY_RUN )) || {
    BACKUPS+=("$target|$dest|$reason")
    note "backed up ${target#"$HOME"/} -> ${dest#"$HOME"/}"
  }
}

link_entry() {
  local src="$1" dest="$2" realsrc realdest cur
  [[ -e "$src" || -L "$src" ]] || { warn "source missing: ${src#"$DOTFILES"/}"; SKIPPED+=("$src"); return 0; }
  realsrc="$(realpath -e -- "$src" 2>/dev/null || realpath -m -- "$src" 2>/dev/null || printf '%s' "$src")"
  realdest="$(realpath -m -- "$dest")"

  if [[ -L "$dest" ]]; then
    cur="$(readlink -- "$dest")"
    if [[ "$cur" == "$src" || "$realdest" == "$realsrc" ]]; then
      verb "already linked: ${dest#"$HOME"/}"; return 0
    fi
    note "replacing stale link: ${dest#"$HOME"/}"
    backup_path "$dest" "stale symlink"
  elif [[ -e "$dest" ]]; then
    if [[ "$realdest" == "$realsrc" ]]; then
      verb "already in place: ${dest#"$HOME"/}"; return 0
    fi
    backup_path "$dest" "existing file/dir"
  fi

  run mkdir "parent dir" "$(dirname "$dest")" mkdir -p -- "$(dirname "$dest")"
  if run link "$src" "$dest" ln -sfn -- "$src" "$dest"; then
    (( DRY_RUN )) || { ok "linked ${dest#"$HOME"/} -> ${src#"$DOTFILES"/}"; CREATED+=("$dest|$src"); }
  else
    err "failed to link: $dest"; FAILED+=("link:$dest")
  fi
}

deploy_links() {
  phase "Deploying symlinks"
  local row rank src dest mode realsrc entry name
  for row in "${FILE_LINKS[@]}"; do
    IFS='|' read -r rank src dest <<< "$row"
    (( rank <= RANK )) || continue
    link_entry "$DOTFILES/$src" "$HOME/$dest"
  done
  for row in "${DIR_LINKS[@]}"; do
    IFS='|' read -r rank src dest mode <<< "$row"
    (( rank <= RANK )) || continue
    if [[ "$mode" == "dir" ]]; then
      link_entry "$DOTFILES/$src" "$HOME/$dest"
    else
      [[ -d "$DOTFILES/$src" ]] || { warn "source dir missing: $src"; continue; }
      run mkdir "dir" "$HOME/$dest" mkdir -p -- "$HOME/$dest"
      realsrc="$(realpath -e -- "$DOTFILES/$src" 2>/dev/null || printf '%s' "$DOTFILES/$src")"
      while IFS= read -r entry; do
        name="${entry##*/}"
        link_entry "$entry" "$HOME/$dest/$name"
      done < <(entry_list "$realsrc")
    fi
  done
}

# ---------------------------------------------------------------------------
# Managed pointer blocks (never clobber user content, never follow symlinks)
# ---------------------------------------------------------------------------
zshenv_block() {
  cat <<EOF
$MARKER_BEGIN
# Managed by deploy.sh — safe to delete.
export DOTFILES="\${DOTFILES:-\$HOME/.dotfiles}"
export ZDOTDIR="\${ZDOTDIR:-\$DOTFILES/zsh}"
$MARKER_END
EOF
}
etc_zshenv_block() {
  cat <<EOF
$MARKER_BEGIN
# Managed by deploy.sh — safe to delete.
export DOTFILES="\${DOTFILES:-\$HOME/.dotfiles}"
export ZDOTDIR="\${ZDOTDIR:-\$DOTFILES/zsh}"
$MARKER_END
EOF
}
merge_managed_block() {
  local target="$1" block="$2" out="$3"
  : > "$out"
  if [[ -f "$target" && ! -L "$target" ]]; then cat -- "$target" > "$out"; fi
  if grep -qxF "$MARKER_BEGIN" "$out" && grep -qxF "$MARKER_END" "$out"; then
    awk -v b="$MARKER_BEGIN" -v e="$MARKER_END" -v blk="$block" '
      $0 == b { print blk; skip = 1; next }
      $0 == e { skip = 0; next }
      !skip { print }
    ' "$out" > "$out.new"
    mv -f -- "$out.new" "$out"
  else
    printf '%s\n' "$block" >> "$out"
  fi
}
write_zshenv_pointer() {
  phase "zsh entry point (~/.zshenv -> ZDOTDIR)"
  local target="$HOME/.zshenv" tmp
  if [[ -f "$target" && ! -L "$target" ]] && grep -qxF "$MARKER_BEGIN" "$target" 2>/dev/null \
     && grep -qxF "$MARKER_END" "$target" 2>/dev/null; then
    ok "~/.zshenv already managed"; return 0
  fi
  if (( DRY_RUN )); then
    [[ -e "$target" || -L "$target" ]] && backup_path "$target" "unmanaged ~/.zshenv"
    run write "$target" "managed ZDOTDIR block" true
    return 0
  fi
  tmp="$(mktemp)"
  merge_managed_block "$target" "$(zshenv_block)" "$tmp"
  if ! zsh -n "$tmp" 2>/dev/null; then
    rm -f -- "$tmp"; die "generated ~/.zshenv failed zsh -n"
  fi
  [[ -e "$target" || -L "$target" ]] && backup_path "$target" "unmanaged ~/.zshenv"
  run write "$target" "managed ZDOTDIR block" install -m 0644 -- "$tmp" "$target"
  rm -f -- "$tmp"
  ok "wrote $target"
}
write_etc_zshenv() {
  phase "/etc/zsh/zshenv (opt-in)"
  local target="/etc/zsh/zshenv" tmp existing
  if ! have sudo; then
    MANUAL+=("$target: export ZDOTDIR=\"\$HOME/.dotfiles/zsh\"")
    return 0
  fi
  if ! ask_privileged "$OPT_SYSTEM_ZSHENV" "install managed ZDOTDIR block into $target?"; then
    MANUAL+=("$target: export ZDOTDIR=\"\$HOME/.dotfiles/zsh\"")
    return 0
  fi
  if (( DRY_RUN )); then
    if sudo grep -qxF "$MARKER_BEGIN" "$target" 2>/dev/null \
       && sudo grep -qxF "$MARKER_END" "$target" 2>/dev/null; then
      ok "$target already managed"; return 0
    fi
    run write "$target" "managed ZDOTDIR block" sudo install -m 0644 /dev/stdin "$target"
    return 0
  fi
  tmp="$(mktemp)"; existing="$(mktemp)"
  if sudo test -f "$target" 2>/dev/null; then sudo cat -- "$target" > "$existing"; fi
  if grep -qxF "$MARKER_BEGIN" "$existing" 2>/dev/null \
     && grep -qxF "$MARKER_END" "$existing" 2>/dev/null; then
    ok "$target already managed"; rm -f -- "$tmp" "$existing"; return 0
  fi
  merge_managed_block "$existing" "$(etc_zshenv_block)" "$tmp"
  if ! zsh -n "$tmp" 2>/dev/null; then
    rm -f -- "$tmp" "$existing"; die "generated $target failed zsh -n"
  fi
  run cmd "backup $target" "" sudo cp -a -- "$target" "$target.bak.$(date +%Y%m%d%H%M%S)"
  run write "$target" "managed ZDOTDIR block" sudo install -m 0644 -- "$tmp" "$target"
  rm -f -- "$tmp" "$existing"
  ok "wrote $target"
}
install_chsh() {
  local shell_path
  shell_path="$(command -v zsh || true)"
  [[ -n "$shell_path" ]] || { warn "zsh not on PATH; cannot set login shell"; return 0; }
  [[ "${SHELL:-}" == "$shell_path" ]] && { ok "login shell already zsh"; return 0; }
  if ! ask_privileged "$OPT_CHSH" "set login shell to $shell_path?"; then
    MANUAL+=("chsh -s $shell_path $(id -un)")
    return 0
  fi
  phase "Login shell"
  if ! grep -qx "$shell_path" /etc/shells 2>/dev/null; then
    run cmd "register $shell_path" "" sudo sh -c "printf '%s\n' '$shell_path' >> /etc/shells"
  fi
  if run cmd "chsh -s $shell_path" "" sudo chsh -s "$shell_path" "$(id -un)"; then
    (( DRY_RUN )) || ok "login shell set (takes effect on next login)"
  else
    warn "chsh failed"; MANUAL+=("chsh -s $shell_path $(id -un)")
  fi
}
install_passwordless_sudo() {
  local user target tmp
  user="$(id -un)"; target="/etc/sudoers.d/$user"
  have sudo || { warn "sudo unavailable — skipping passwordless sudo"; return 0; }
  if sudo test -f "$target" 2>/dev/null && sudo grep -q "NOPASSWD" "$target" 2>/dev/null; then
    ok "passwordless sudo already configured"; return 0
  fi
  if ! ask_privileged "$OPT_PASSWORDLESS" "configure passwordless sudo for $user?"; then
    return 0
  fi
  phase "Passwordless sudo (opt-in)"
  if (( DRY_RUN )); then
    run write "$target" "NOPASSWD sudoers drop-in" sudo install -m 0440 /dev/stdin "$target"
    return 0
  fi
  tmp="$(mktemp)"
  printf '%s ALL=(ALL) NOPASSWD:ALL\n' "$user" > "$tmp"
  chmod 0440 "$tmp"
  if ! sudo visudo -cf "$tmp" >/dev/null 2>&1; then
    rm -f -- "$tmp"; err "sudoers syntax check failed — not installing"; FAILED+=("passwordless-sudo"); return 0
  fi
  run write "$target" "NOPASSWD sudoers drop-in" sudo install -m 0440 -- "$tmp" "$target"
  rm -f -- "$tmp"
  ok "passwordless sudo configured ($target)"
}

# ---------------------------------------------------------------------------
# Repository bootstrap
# ---------------------------------------------------------------------------
ensure_repo() {
  phase "Repository"
  if [[ -d "$DOTFILES/.git" ]]; then
    ok "repo present: $DOTFILES"
    if (( OPT_REPO_UPDATE )); then
      if [[ -n "$(git -C "$DOTFILES" status --porcelain 2>/dev/null)" ]]; then
        warn "worktree is dirty — skipping git pull"
      elif confirm "git pull --ff-only?" y; then
        run cmd "git pull" "" git -C "$DOTFILES" pull --ff-only || warn "git pull failed (continuing with local state)"
      fi
    fi
    return 0
  fi
  if [[ -d "$DOTFILES" && -n "$(ls -A "$DOTFILES" 2>/dev/null)" ]]; then
    die "$DOTFILES exists and is not a git repo — move it aside first"
  fi
  local url
  for url in "${REPO_URLS[@]}"; do
    note "cloning $url"
    if (( DRY_RUN )); then
      run cmd "git clone" "" git clone --depth 1 "$url" "$DOTFILES"
      return 0
    fi
    if git clone --depth 1 "$url" "$DOTFILES" 2>/dev/null; then
      ok "cloned from $url"; return 0
    fi
    warn "clone failed from $url, trying next mirror"
  done
  die "could not clone the repository from any configured URL"
}

# ---------------------------------------------------------------------------
# Tier 1/2: APT packages (Zinit-owned binaries are never installed via apt)
# ---------------------------------------------------------------------------
declare -A PKG_ALIAS=(
  [libtmux]="python3-libtmux" [gnupg2]="gnupg" [dnsutils]="bind9-dnsutils"
)
declare -A ZINIT_PROVIDES=(
  [bat]=bat [chroma]=chroma [delta]=delta [direnv]=direnv [dust]=dust [eza]=eza
  [fastfetch]=fastfetch [fd]=fd [fd-find]=fd [fzf]=fzf [gdu]=gdu [gh]=gh
  [git-sizer]=git-sizer [glow]=glow [grex]=grex [httpstat]=httpstat
  [hyperfine]=hyperfine [jq]=jq [procs]=procs [rg]=rg [ripgrep]=rg
  [tealdeer]=tldr [tldr]=tldr [vivid]=vivid
)
CORE_PACKAGES=(
  zsh git curl wget ca-certificates unzip pkg-config make perl
  less pass gnupg fonts-terminus fonts-powerline
)
FULL_PACKAGES=(
  zsh zsh-static git curl wget ca-certificates man-db aptitude inxi hwloc
  dbus-user-session daemonize shellcheck debian-goodies dos2unix patch
  autoconf build-essential pkg-config cmake subversion
  gnupg2 dirmngr apt-transport-https pass pass-otp pass-extension-copyq
  neovim tmux grc tio htop aria2 calc lua5.4 luarocks ffmpeg dnsutils whois
  python3-full python3-pip python3-enchant libtmux
  fontconfig fonts-powerline x11-apps sddm snapd copyq cowsay fortunes fortune-mod
  xsel tree ncdu zip
)
resolve_pkg() { printf '%s' "${PKG_ALIAS[$1]:-$1}"; }
ensure_apt_index() {
  (( APT_UPDATED )) && return 0
  APT_UPDATED=1
  run cmd "apt-get update" "" env DEBIAN_FRONTEND=noninteractive sudo apt-get update -qq || warn "apt-get update had issues"
}
apt_install() {
  local label="$1"; shift
  (( SKIP_PKGS )) && { note "skipped: $label (--skip-packages)"; return 0; }
  phase "$label"
  local p real total=0 present=0 zinit=0
  local -a missing=() unavailable=()
  for p in "$@"; do
    total=$(( total + 1 ))
    if [[ -n "${ZINIT_PROVIDES[$p]:-}" ]]; then
      zinit=$(( zinit + 1 )); verb "⊘ $p — provided by Zinit (${ZINIT_PROVIDES[$p]})"; continue
    fi
    real="$(resolve_pkg "$p")"
    if dpkg -s "$real" >/dev/null 2>&1; then
      present=$(( present + 1 )); verb "✔ $p — installed"; continue
    fi
    unavailable+=("$p")
  done
  if (( ${#unavailable[@]} )); then
    ensure_apt_index
    missing=()
    for p in "${unavailable[@]}"; do
      real="$(resolve_pkg "$p")"
      if apt-cache show "$real" >/dev/null 2>&1; then
        case " ${missing[*]} " in *" $real "*) ;; *) missing+=("$real") ;; esac
      elif [[ "$p" != "$real" ]]; then
        warn "not in any APT repo: $p -> $real"; UNAVAILABLE+=("$p")
      else
        warn "not in any APT repo: $p"; UNAVAILABLE+=("$p")
      fi
    done
  fi
  local zsuffix=""; (( zinit )) && zsuffix=", $zinit via Zinit"
  if (( ${#missing[@]} == 0 )); then
    ok "$label: $present/$total present$zsuffix, nothing to install"; return 0
  fi
  step "installing ${#missing[@]}: ${missing[*]}"
  if run cmd "apt install" "" env DEBIAN_FRONTEND=noninteractive sudo apt-get install -y -qq -- "${missing[@]}"; then
    ok "$label done"
  else
    warn "batch failed; retrying individually"
    local one
    for one in "${missing[@]}"; do
      if ! run cmd "apt install $one" "" env DEBIAN_FRONTEND=noninteractive sudo apt-get install -y -qq -- "$one"; then
        err "could not install: $one"; FAILED+=("apt:$one")
      fi
    done
  fi
}
package_steps() {
  (( SKIP_PKGS )) && { phase "Packages"; note "skipped (--skip-packages)"; return 0; }
  if ! locale -a 2>/dev/null | grep -qiE '^en_US\.utf-?8$'; then
    phase "Locale"
    apt_install "locales" locales
    run cmd "enable en_US.UTF-8" "" sudo sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
    run cmd "locale-gen" "" sudo locale-gen || warn "locale-gen failed"
  fi
  apt_install "Core shell tools" "${CORE_PACKAGES[@]}"
  if (( RANK >= 3 )); then apt_install "Full profile manifest" "${FULL_PACKAGES[@]}"; fi
  return 0
}

# ---------------------------------------------------------------------------
# Tier 3: standalone tools, with optional pinned SHA-256 verification
# ---------------------------------------------------------------------------
tool_install() {
  local name="$1" bin="$2" check_path="$3" url="$4" runner="$5" args="${6:-}" post="${7:-}"
  phase "Tool: $name"
  if have "$bin" || [[ -n "$check_path" && -x "$check_path" ]]; then
    ok "$name already installed"; return 0
  fi
  if (( SKIP_PKGS || NO_TOOLS )); then note "skipped: $name"; return 0; fi
  if ! confirm "install $name from $url?" y; then
    MANUAL+=("install $name manually from $url"); return 0
  fi
  if (( DRY_RUN )); then
    local check="warn if no pinned SHA-256 in $TOOL_CHECKSUMS"
    if [[ -f "$TOOL_CHECKSUMS" ]] && awk -v n="$name.install.sh" '$2 == n' "$TOOL_CHECKSUMS" | grep -q .; then
      check="verify pinned SHA-256 in $TOOL_CHECKSUMS"
    fi
    run_sh tool "$url" "$bin" \
      "curl -fsSL '$url' -o <tmp> && $check && $runner <tmp> $args${post:+ && $post}"
    return 0
  fi
  TMP_WORK="$(mktemp -d)"
  local script_file="$TMP_WORK/$name.install.sh"
  if ! curl -fsSL -- "$url" -o "$script_file"; then
    err "download failed: $url"; FAILED+=("download:$name"); return 0
  fi
  if [[ -f "$TOOL_CHECKSUMS" ]] && awk -v n="$name.install.sh" '$2 == n' "$TOOL_CHECKSUMS" | grep -q .; then
    if ! (cd "$TMP_WORK" && awk -v n="$name.install.sh" '$2 == n' "$TOOL_CHECKSUMS" | sha256sum -c - >/dev/null 2>&1); then
      err "SHA-256 mismatch for $name installer — refusing to run"; FAILED+=("checksum:$name"); return 0
    fi
    ok "$name installer checksum verified"
  else
    warn "$name: no pinned SHA-256 in ${TOOL_CHECKSUMS##*/} (installer unverified)"
  fi
  local script="${runner} '${script_file}'"
  [[ -n "$args" ]] && script="$script $args"
  [[ -n "$post" ]] && script="$script && $post"
  if run_sh tool "$url" "$bin" "$script"; then
    ok "$name installed"
  else
    err "$name install failed"; FAILED+=("tool:$name")
  fi
}
tool_steps() {
  local vb="$HOME/.volta/bin/volta"
  tool_install "oh-my-posh" oh-my-posh "$HOME/.local/bin/oh-my-posh" \
    "https://ohmyposh.dev/install.sh" "bash" "-d '$HOME/.local/bin'"
  tool_install "uv" uv "$HOME/.local/bin/uv" \
    "https://astral.sh/uv/install.sh" "env UV_INSTALL_DIR='$HOME/.local/bin' sh" "--no-modify-path"
  tool_install "rclone" rclone /usr/bin/rclone \
    "https://rclone.org/install.sh" "sudo bash"
  tool_install "speedtest" speedtest /usr/bin/speedtest \
    "https://packagecloud.io/install/repositories/ookla/speedtest-cli/script.deb.sh" "sudo bash" "" \
    "env DEBIAN_FRONTEND=noninteractive sudo apt-get install -y -qq -- speedtest"
  tool_install "volta" volta "$vb" \
    "https://get.volta.sh" "env VOLTA_HOME='$HOME/.volta' bash" "--skip-setup"
}
full_extras() {
  local nvim_plug="$HOME/.local/share/nvim/site/autoload/plug.vim"
  phase "Neovim plugins"
  if [[ -f "$nvim_plug" ]]; then
    ok "vim-plug already installed"
  elif ! (( SKIP_PKGS || NO_TOOLS )); then
    run mkdir "vim-plug dir" "$(dirname "$nvim_plug")" mkdir -p -- "$(dirname "$nvim_plug")"
    run_sh tool "vim-plug" "plug.vim" \
      "curl -fLo '$nvim_plug' --create-dirs https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim" \
      || { err "vim-plug download failed"; FAILED+=("vim-plug"); }
  fi
  MANUAL+=("Open nvim once and run :PlugInstall (plugins.lua also auto-installs)")

  phase "tmux / TPM"
  run mkdir "tmux plugins dir" "$HOME/.tmux/plugins" mkdir -p -- "$HOME/.tmux/plugins"
  if [[ -d "$HOME/.tmux/plugins/tpm" ]]; then
    ok "TPM already installed"
  elif ! (( SKIP_PKGS || NO_TOOLS )); then
    run_sh tool "tpm" "tpm" \
      "git clone --depth 1 https://github.com/tmux-plugins/tpm '$HOME/.tmux/plugins/tpm'" \
      || { err "TPM clone failed"; FAILED+=("tpm"); }
  fi
  MANUAL+=("Inside tmux press prefix + I to install tmux plugins")
  MANUAL+=("WSL: sudo cp $DOTFILES/etc/wsl.conf /etc/wsl.conf && wsl.exe --shutdown")
}

# ---------------------------------------------------------------------------
# Preflight
# ---------------------------------------------------------------------------
preflight() {
  phase "Preflight"
  [[ "$(uname -s)" == "Linux" ]] || die "This deploy targets Linux (Debian/WSL2); found $(uname -s)"
  (( EUID )) || die "Do not run as root — sudo is requested only for opt-in steps"
  if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
    ok "WSL detected"
  else
    note "not WSL — /etc/wsl.conf step will stay manual"
  fi
  if ! have git; then
    if (( ASSUME_YES )); then
      run cmd "install git" "" env DEBIAN_FRONTEND=noninteractive sudo apt-get update -qq \
        || die "git missing and apt bootstrap failed"
      run cmd "install git" "" env DEBIAN_FRONTEND=noninteractive sudo apt-get install -y -qq -- git \
        || die "git missing and apt bootstrap failed"
    else
      die "git is required first (sudo apt install git)"
    fi
  fi
  [[ -r "$DOTFILES/deploy.sh" ]] && ok "deploy.sh at $DOTFILES" || warn "deploy.sh not found at $DOTFILES"
  local secret
  for secret in .config/rclone/rclone.conf .config/pulse/cookie; do
    [[ -f "$DOTFILES/$secret" ]] && warn "tracked credential file (excluded from links): $secret"
  done
}

# ---------------------------------------------------------------------------
# Verification / check / rollback
# ---------------------------------------------------------------------------
check_link() {
  local src="$1" dest="$2" realsrc realdest cur
  [[ -e "$src" || -L "$src" ]] || { err "missing source: ${src#"$DOTFILES"/}"; return 1; }
  realsrc="$(realpath -e -- "$src" 2>/dev/null || realpath -m -- "$src")"
  if [[ -L "$dest" ]]; then
    cur="$(readlink -- "$dest")"
    realdest="$(realpath -m -- "$dest")"
    if [[ "$cur" == "$src" || "$realdest" == "$realsrc" ]]; then
      verb "ok: ${dest#"$HOME"/}"; return 0
    fi
    err "wrong link: ${dest#"$HOME"/} -> $cur"; return 1
  fi
  if [[ -e "$dest" && "$(realpath -m -- "$dest")" == "$realsrc" ]]; then
    verb "in place: ${dest#"$HOME"/}"; return 0
  fi
  err "not deployed: ${dest#"$HOME"/}"; return 1
}
check_syntax() {
  local f bad=0
  for f in "$DOTFILES"/zsh/.zshenv "$DOTFILES"/zsh/.zshrc "$DOTFILES"/zsh/.zprofile \
           "$DOTFILES"/zsh/.zlogin "$DOTFILES"/snippets/*.zsh; do
    [[ -f "$f" ]] || continue
    zsh -n "$f" 2>/dev/null || { warn "zsh syntax issue: ${f#"$DOTFILES"/}"; bad=1; }
  done
  for f in "$DOTFILES"/sh/*.sh "$DOTFILES"/.config/bash/.bashrc \
           "$DOTFILES"/.config/bash/.profile "$DOTFILES"/.config/bash/.aliases; do
    [[ -f "$f" ]] || continue
    bash -n "$f" 2>/dev/null || { warn "bash syntax issue: ${f#"$DOTFILES"/}"; bad=1; }
  done
  (( bad )) && { FAILED+=("syntax"); return 1; }
  ok "shell syntax checks passed"
}
check_state() {
  local bad=0 row rank src dest mode realsrc entry name
  phase "Check: zsh pointer"
  if grep -qxF "$MARKER_BEGIN" "$HOME/.zshenv" 2>/dev/null \
     && grep -qxF "$MARKER_END" "$HOME/.zshenv" 2>/dev/null; then
    ok "~/.zshenv managed"
  else
    err "~/.zshenv missing managed ZDOTDIR block"; bad=1
  fi
  phase "Check: symlinks"
  for row in "${FILE_LINKS[@]}"; do
    IFS='|' read -r rank src dest <<< "$row"
    (( rank <= RANK )) || continue
    check_link "$DOTFILES/$src" "$HOME/$dest" || bad=1
  done
  for row in "${DIR_LINKS[@]}"; do
    IFS='|' read -r rank src dest mode <<< "$row"
    (( rank <= RANK )) || continue
    if [[ "$mode" == "dir" ]]; then
      check_link "$DOTFILES/$src" "$HOME/$dest" || bad=1
    else
      realsrc="$(realpath -e -- "$DOTFILES/$src" 2>/dev/null || printf '%s' "$DOTFILES/$src")"
      while IFS= read -r entry; do
        name="${entry##*/}"
        check_link "$entry" "$HOME/$dest/$name" || bad=1
      done < <(entry_list "$realsrc")
    fi
  done
  phase "Check: syntax"
  check_syntax || bad=1
  (( bad )) && { err "state does not match profile '$PROFILE'"; return 1; }
  ok "deployed state matches profile '$PROFILE'"
}
save_state() {
  (( DRY_RUN )) && return 0
  (( ${#CREATED[@]} || ${#BACKUPS[@]} )) || return 0
  mkdir -p -- "$STATE_DIR"
  local links="$STATE_DIR/last-links.tsv" backups="$STATE_DIR/last-backups.tsv" line
  : > "$links"; : > "$backups"
  for line in "${CREATED[@]}"; do printf '%s\n' "${line//|/$'\t'}" >> "$links"; done
  for line in "${BACKUPS[@]}"; do printf '%s\n' "${line//|/$'\t'}" >> "$backups"; done
  note "state journal: $STATE_DIR"
}
rollback_state() {
  local links="$STATE_DIR/last-links.tsv" backups="$STATE_DIR/last-backups.tsv"
  [[ -f "$links" || -f "$backups" ]] || die "no deploy state found in $STATE_DIR"
  phase "Rollback"
  local dest src bak reason
  if [[ -f "$links" ]]; then
    while IFS=$'\t' read -r dest src; do
      [[ -n "$dest" ]] || continue
      if [[ -L "$dest" && "$(readlink -- "$dest")" == "$src" ]]; then
        run rm "remove link" "$dest" rm -f -- "$dest"
      else
        warn "skipped (changed since deploy): $dest"
      fi
    done < <(tac "$links")
  fi
  if [[ -f "$backups" ]]; then
    while IFS=$'\t' read -r dest bak reason; do
      [[ -n "$dest" ]] || continue
      if [[ ! -e "$bak" && ! -L "$bak" ]]; then
        err "backup missing: $bak"; FAILED+=("missing:$bak"); continue
      fi
      if [[ -e "$dest" || -L "$dest" ]]; then
        # A managed ZDOTDIR stub written by deploy is replaceable; anything else is not.
        if [[ -f "$dest" && ! -L "$dest" ]] \
           && grep -qxF "$MARKER_BEGIN" "$dest" 2>/dev/null \
           && grep -qxF "$MARKER_END" "$dest" 2>/dev/null; then
          run rm "remove managed stub" "$dest" rm -f -- "$dest"
        else
          warn "destination exists, not overwriting: $dest"; FAILED+=("conflict:$dest"); continue
        fi
      fi
      run mkdir "parent dir" "$(dirname "$dest")" mkdir -p -- "$(dirname "$dest")"
      run backup "restore $dest" "$bak" mv -T -- "$bak" "$dest"
      (( DRY_RUN )) || ok "restored ${dest#"$HOME"/}"
    done < <(tac "$backups")
  fi
  if (( ! DRY_RUN )); then
    mv -f -- "$links" "$links.old" 2>/dev/null || true
    mv -f -- "$backups" "$backups.old" 2>/dev/null || true
  fi
}

# ---------------------------------------------------------------------------
# Plan & summary
# ---------------------------------------------------------------------------
json_escape() {
  local s="$1"
  s="${s//\\/\\\\}"; s="${s//\"/\\\"}"
  s="${s//$'\t'/\\t}"; s="${s//$'\n'/\\n}"
  printf '%s' "$s"
}
print_plan_json() {
  local row ph op src dest cmd first=1
  printf '{"profile":"%s","dry_run":true,"total":%d,"actions":[' "$PROFILE" "${#PLAN[@]}"
  for row in "${PLAN[@]}"; do
    IFS='|' read -r ph op src dest cmd <<< "$row"
    (( first )) || printf ','
    first=0
    printf '{"phase":"%s","op":"%s","src":"%s","dest":"%s","command":"%s"}' \
      "$(json_escape "$ph")" "$(json_escape "$op")" "$(json_escape "$src")" \
      "$(json_escape "$dest")" "$(json_escape "$cmd")"
  done
  printf ']}\n'
}
print_plan() {
  local -A counts=()
  local -a order=()
  local row ph total=0
  for row in "${PLAN[@]}"; do
    ph="${row%%|*}"
    if [[ -z "${counts[$ph]+x}" ]]; then order+=("$ph"); counts[$ph]=0; fi
    counts[$ph]=$(( counts[$ph] + 1 )); total=$(( total + 1 ))
  done
  emit ""; emit "${C_MAGENTA}${C_BOLD}════════════════ PLAN ════════════════${C_RESET}"
  if (( total == 0 )); then
    emit "  ${C_DIM}System already matches profile '$PROFILE' — nothing to do.${C_RESET}"
  else
    for ph in "${order[@]}"; do
      emit "  $(printf '%-46s %3d' "$ph" "${counts[$ph]}")  action(s)"
    done
    emit "  ${C_DIM}──────────────────────────────────────${C_RESET}"
    emit "  ${C_BOLD}$total action(s) would run.${C_RESET}"
  fi
  emit ""; emit "  ${C_YELLOW}Nothing was changed.${C_RESET} Re-run without ${C_BOLD}--dry-run${C_RESET} to apply."
}
summary() {
  (( PLAN_JSON )) && { print_plan_json; return 0; }
  if (( DRY_RUN )); then print_plan; return 0; fi
  if (( ${#UNAVAILABLE[@]} )); then
    emit ""; emit "${C_YELLOW}Not available in APT:${C_RESET}"
    local u; for u in "${UNAVAILABLE[@]}"; do emit "  - $u"; done
  fi
  if (( ${#MANUAL[@]} )); then
    emit ""; emit "${C_BOLD}Manual follow-ups${C_RESET}"
    local m; for m in "${MANUAL[@]}"; do emit "  • $m"; done
  fi
  emit ""; emit "${C_BLUE}${C_BOLD}──────── Summary ────────${C_RESET}"
  emit "  links created : ${#CREATED[@]}"
  (( ${#SKIPPED[@]} )) && emit "  skipped       : ${#SKIPPED[@]} (missing sources)"
  (( ${#FAILED[@]} )) && emit "  ${C_RED}failures      : ${#FAILED[@]}${C_RESET}"
  (( ${#BACKUPS[@]} )) && emit "  backup        : $RUN_BACKUP"
  if (( ${#FAILED[@]} )); then
    emit ""; emit "${C_RED}${C_BOLD}Completed with errors:${C_RESET}"
    local f; for f in "${FAILED[@]}"; do emit "  ✘ $f"; done
    return 1
  fi
  emit ""; emit "${C_GREEN}${C_BOLD}Done.${C_RESET}"
  emit "Open a new terminal (or run: exec zsh -l) to load the config."
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
  if (( ! PLAN_JSON )); then
    emit "${C_BOLD}dotfiles deploy${C_RESET} ${C_DIM}· Debian / WSL2${C_RESET}"
    emit "  ${C_DIM}repo    $DOTFILES${C_RESET}"
  fi
  choose_profile
  if (( ! PLAN_JSON )); then
    local mode="apply"
    (( DRY_RUN )) && mode="dry-run — nothing will change"
    (( ROLLBACK )) && mode="rollback"
    (( CHECK_ONLY )) && mode="check"
    emit "  ${C_DIM}profile $PROFILE${C_RESET}"
    emit "  ${C_DIM}mode    $mode${C_RESET}"
    emit ""
  fi
  (( ! DRY_RUN && ! CHECK_ONLY )) && { mkdir -p -- "$STATE_DIR"; LOGFILE="$STATE_DIR/deploy.log"; }

  if (( ROLLBACK )); then rollback_state; summary; return $?; fi
  if (( CHECK_ONLY )); then
    [[ -d "$DOTFILES/.git" ]] || die "repo not found at $DOTFILES"
    check_state; return $?
  fi

  preflight
  ensure_repo
  install_passwordless_sudo
  package_steps
  write_zshenv_pointer
  write_etc_zshenv
  install_chsh
  deploy_links
  if (( RANK >= 2 )); then tool_steps; fi
  if (( RANK >= 3 )); then full_extras; fi
  if (( ! DRY_RUN )); then check_state; fi
  save_state
  summary
}

main "$@"
