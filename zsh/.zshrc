# ~/.zshrc - Interactive Zsh Configuration
zmodload zsh/datetime
zmodload zsh/stat
# Load Profiler (Uncomment for performance debugging)
# zmodload zsh/zprof

# Capture start time in milliseconds using pure Zsh float arithmetic
ZSH_START_TIME=$(( ${EPOCHREALTIME} * 1000 ))

# Paths & environment references
export DOTFILES="${DOTFILES:-$HOME/.dotfiles}"
export ZDOTDIR="${ZDOTDIR:-$DOTFILES/zsh}"
export SNIPPETS="$DOTFILES/snippets"
export FZF_BASE="$HOME/.local/share/zinit/plugins/junegunn---fzf"
export PATH="$FZF_BASE:$PATH"
export _ZL_FZF="fzf"
export _ZL_MATCH_MODE=1
export _ZL_FZF_FLAG="--height 40% --reverse --border --ansi"

# Ensure custom functions and completions are added to fpath BEFORE compinit
typeset -gU fpath path cdpath manpath
fpath=( "$ZDOTDIR/functions" "$ZDOTDIR/completions" $fpath )
fpath+=~/.zfunc

# Autoload custom functions from $ZDOTDIR/functions
autoload -Uz $ZDOTDIR/functions/*(.:t)

# Fast compinit initialization with 24-hour cache validation (pure Zsh, zero forks)
ZINIT_COMPINIT_SKIP=1
autoload -Uz compinit
local zcompdump="${ZDOTDIR:-$HOME}/.zcompdump"

if [[ -s "$zcompdump" && $(( EPOCHSECONDS - $(zstat +mtime "$zcompdump") )) -lt 86400 ]]; then
 compinit -C -d "$zcompdump"
else
 compinit -d "$zcompdump"
fi

# Background compile zcompdump if missing or outdated
if [[ -s "$zcompdump" && ! "$zcompdump.zwc" -nt "$zcompdump" ]]; then
  zcompile "$zcompdump" &!
fi

_comp_options+=(globdots)

# translate-shell completion
compdef _gnu_generic trans

# Load Zinit Plugin Manager
if [[ ! -f $HOME/.local/share/zinit/zinit.git/zinit.zsh ]]; then
    print -P "%F{33} %F{220}Installing %F{33}ZDHARMA-CONTINUUM%F{220} Initiative Plugin Manager (%F{33}zdharma-continuum/zinit%F{220})…%f"
    command mkdir -p "$HOME/.local/share/zinit" && command chmod g-rwX "$HOME/.local/share/zinit"
    command git clone https://github.com/zdharma-continuum/zinit "$HOME/.local/share/zinit/zinit.git" && \
    print -P "%F{33} %F{34}Installation successful.%f%b" || \
    print -P "%F{160} The clone has failed.%f%b"
fi
source "$HOME/.local/share/zinit/zinit.git/zinit.zsh"

# --- Core UI & Highlighting Plugins ---
# FZF-Tab
zinit ice wait'0a' lucid
zinit light Aloxaf/fzf-tab

zinit ice wait'0b' lucid
zinit light zsh-users/zsh-autosuggestions

zinit ice wait'0c' lucid
zinit light zdharma-continuum/fast-syntax-highlighting

# Zinit annex modules
zinit light-mode for \
  zdharma-continuum/zinit-annex-{'readurl','bin-gem-node','patch-dl','rust'}

# Heavy plugins (Turbo Mode)
zinit wait'1' lucid for \
    zdharma-continuum/history-search-multi-word \
    zsh-users/zsh-history-substring-search

# diff-so-fancy
zinit ice wait"1" lucid as"program" pick"bin/git-dsf"
zinit load zdharma-continuum/zsh-diff-so-fancy

# Sourced snippets
zinit ice wait"0a" lucid; zinit snippet "$SNIPPETS/completion.zsh"
zinit ice wait"0a" lucid; zinit snippet "$SNIPPETS/options.zsh"
zinit ice wait"0a" lucid; zinit snippet "$SNIPPETS/history.zsh"
zinit ice wait"0a" lucid; zinit snippet "$SNIPPETS/keybindings.zsh"
zinit ice wait"0a" lucid; zinit snippet "$SNIPPETS/env.zsh"
zinit ice wait"0a" lucid; zinit snippet "$SNIPPETS/functions.zsh"

# Extra completions (Turbo Mode)
zinit ice wait'0' lucid blockf atpull'zinit creinstall -q .'
zinit light zsh-users/zsh-completions

# Oh My Zsh core libraries
zinit wait"!" lucid for \
    OMZL::directories.zsh \
    OMZL::clipboard.zsh \
    OMZL::git.zsh

# Oh My Zsh plugins
zinit wait"1" lucid for \
    OMZP::sudo \
    OMZP::colorize \
    OMZP::colored-man-pages \
    atload"unalias grv" OMZP::git \
    OMZP::python

# Fast standalone binaries from GitHub Releases
zinit wait"2" lucid from"gh-r" as"null" for \
    sbin"**/fd"                @sharkdp/fd \
    sbin"**/vivid"             @sharkdp/vivid \
    sbin"**/bat"               @sharkdp/bat \
    sbin"**/h*e -> hyperfine"  @sharkdp/hyperfine \
    sbin"**/delta -> delta"    dandavison/delta \
    sbin"**/procs -> procs"    dalance/procs \
    sbin"**/glow"              charmbracelet/glow \
    sbin"**/gh"                cli/cli \
    sbin"* -> jq"              @jqlang/jq \
    sbin"**/grex"              pemistahl/grex \
    sbin"git-sizer"            @github/git-sizer

# LS_COLORS profile
zinit ice lucid atclone"dircolors -b LS_COLORS > clrs.zsh" \
        atpull'%atclone' pick"clrs.zsh" nocompile'!' \
        atload'zstyle ":completion:*:default" list-colors "${(s.:.)LS_COLORS}";'
zinit light trapd00r/LS_COLORS

# direnv
zi for \
    as"program" \
    atclone'./direnv hook zsh > zhook.zsh' \
    from"gh-r" \
    light-mode \
    mv"direnv* -> direnv" \
    src'zhook.zsh' \
  direnv/direnv

# eza
zinit ice wait"1" lucid from"gh-r" as"program" \
        dl="https://raw.githubusercontent.com/eza-community/eza/refs/heads/main/completions/zsh/_eza" \
        multisrc''
zinit light eza-community/eza

# ripgrep
zinit ice lucid as"command" from"gh-r" mv"ripgrep* -> rg" pick"rg/rg" \
        atclone"mv -vf rg/doc/rg.1 ${ZINIT[MAN_DIR]}/man1"
zinit light BurntSushi/ripgrep

# Fastfetch
zinit ice wait"3" lucid from"gh-r" as"command" bpick"*linux-amd64.tar.gz" \
    mv"fastfetch*/usr/bin/fastfetch -> fastfetch" \
    atclone'mv -vf fastfetch*/usr/share/man/man1/fastfetch.1 ${ZINIT[MAN_DIR]}/man1'
zinit light fastfetch-cli/fastfetch

# z.lua
zinit ice wait lucid atload'source ~/.dotfiles/snippets/zlua.zsh'
zinit light skywind3000/z.lua

# ziggity
zinit ice lucid wait'!0' from'gh-r' as'command' bpick'*x86_64-linux-musl.tar.gz' pick'ziggity'
zinit light simoarpe/ziggity

# httpstat
zinit ice lucid wait as"program" pick"httpstat"
zinit light b4b4r07/httpstat

# tealdeer
zinit ice lucid wait from"gh-r" as"command" bpick"tealdeer-linux-x86_64-musl" pick"tldr" \
        mv"tealdeer* -> tldr" \
        dl="https://raw.githubusercontent.com/tealdeer-rs/tealdeer/refs/heads/main/completion/zsh_tealdeer -> _tldr"
zinit light tealdeer-rs/tealdeer

# gdu
zinit ice lucid wait from"gh-r" as"command" bpick"gdu_linux_amd64.tgz" mv"gdu_* -> gdu" \
       pick"gdu" dl="https://raw.githubusercontent.com/dundee/gdu/master/gdu.1" \
       atclone"mv -vf gdu.1 ${ZINIT[MAN_DIR]}/man1"
zinit light dundee/gdu

# dust
zinit ice lucid wait as"command" from"gh-r" mv"dust*x86_64*linux-gnu/dust -> dust" bpick"dust*x86_64*linux-gnu*" pick"dust" \
        dl="https://raw.githubusercontent.com/bootandy/dust/master/completions/_dust;
        https://raw.githubusercontent.com/bootandy/dust/master/man-page/dust.1" \
        atclone"
        mv -vf *.1 ${ZINIT[MAN_DIR]}/man1
        rm -rfv dust-*"
zinit light bootandy/dust

# Git-extras
zinit ice as"program" atclone"make PREFIX=$ZPFX install" \
        src"$HOME/.local/share/zinit/plugins/tj---git-extras/etc/git-extras-completion.zsh"
zinit light tj/git-extras

# Chroma
zinit ice lucid wait as"program" from"gh-r" bpick"chroma-*-linux-amd64.*"
zinit light alecthomas/chroma

# fzf binary, completion & key bindings
zinit for \
        as'command' \
        dl="https://raw.githubusercontent.com/junegunn/fzf/master/shell/key-bindings.zsh;
        https://raw.githubusercontent.com/junegunn/fzf/master/shell/completion.zsh -> _fzf;
        https://raw.githubusercontent.com/junegunn/fzf/master/man/man1/fzf.1;
        https://raw.githubusercontent.com/junegunn/fzf/master/man/man1/fzf-tmux.1" \
        from'gh-r' \
        null \
        pick'fzf' \
        src'key-bindings.zsh' \
        atclone"
        mv -vf *.1 ${ZINIT[MAN_DIR]}/man1" \
      @junegunn/fzf

# Load all FZF variables, functions, and zstyles
zinit ice wait"2b" lucid
zinit snippet "$SNIPPETS/fzf.zsh"

# Lazygit
zinit ice lucid wait from"gh-r" as"program" pick"lazygit"
zinit light jesseduffield/lazygit

# forgit (its `grc` alias would shadow the grc command used below)
zinit ice wait"1" lucid atload'unalias grc gp gss gd 2>/dev/null'
zinit light 'wfxr/forgit'

# Aliases: their own snippet line, loaded after OMZ git / forgit so ours win
zinit ice wait"2" lucid; zinit snippet "$SNIPPETS/aliases.zsh"

# nvim
zinit ice lucid wait as"command" from"gh-r" bpick"*linux-x86_64.tar.gz" \
      pick"nvim-linux-x86_64/bin/nvim" \
      multisrc"$SNIPPETS/xdg.zsh $HOME/.cargo/env"
zinit light neovim/neovim

# oxipng and snippets
zinit ice wait"0b" lucid from"gh-r" \
        mv"oxipng-*x86_64-unknown-linux-gnu* -> oxipng"
zinit light oxipng/oxipng

# Dynamic aliases for grc
if (( $+commands[grc] )) && [[ -d /usr/share/grc ]]; then
    for conf in /usr/share/grc/conf.*; do
        cmd="${conf##*conf.}"
        (( $+commands[$cmd] )) && alias "$cmd"="grc --colour=auto $cmd"
    done
fi

# --- Terminal ----------------------------------------------------------------
# Only force a 256-colour TERM when nothing better is set, so kitty, WezTerm,
# tmux etc. keep their own value.
if [[ -z $TMUX && ( -z $TERM || $TERM == dumb || $TERM == xterm ) ]]; then
    export TERM="xterm-256color"
fi

# Bathelp
# Colourised --help:  help <command>
alias bathelp='bat --plain --language=help'
help() {
    "$@" --help 2>&1 | bathelp
}

# Fzf pass helper
_fzf_complete_pass() {
  _fzf_complete +m -- "$@" < <(
    local prefix
    prefix="${PASSWORD_STORE_DIR:-$HOME/.password-store}"
    command find -L "$prefix" \
      -name "*.gpg" -type f | \
      sed -e "s#${prefix}/\{0,1\}##" -e 's#\.gpg##' -e 's#\\#\\\\#' | sort
  )
}

# --- GnuPG agent -------------------------------------------------------------
# GnuPG 2.1+ finds the agent by itself; GPG_AGENT_INFO / DIRMNGR_INFO are obsolete.
export GPG_TTY=$TTY
for _gsock in "${XDG_RUNTIME_DIR:-/run/user/$UID}/gnupg/S.gpg-agent.ssh" "$HOME/.gnupg/S.gpg-agent.ssh"; do
    if [[ -S $_gsock ]]; then
        export SSH_AUTH_SOCK=$_gsock
        unset SSH_AGENT_PID
        break
    fi
done
unset _gsock

# # Fastfetch greeting
# if [[ -o Login ]]; then
#     fastfetch #-c ~/.config/fastfetch/archey.jsonc
# else
#     fastfetch -c ~/.config/fastfetch/examples/8.jsonc
# fi

# # Prompt: Oh-My-Posh
# eval "$(oh-my-posh init zsh --config $HOME/.cache/oh-my-posh/themes/iterm2.omp.json)"

# --- Greeting ----------------------------------------------------------------
# Set ZSH_NO_FETCH=1 to skip it (for example in benchmarks).
if (( $+commands[fastfetch] )) && [[ -z ${ZSH_NO_FETCH:-} ]]; then
    if [[ -o login ]]; then
        fastfetch
    else
        fastfetch -c ~/.config/fastfetch/examples/8.jsonc
    fi
fi

# --- Prompt: oh-my-posh ------------------------------------------------------
# The init script is cached instead of generated on every start. It is rebuilt
# when the theme file or the oh-my-posh binary is newer than the cache.
if (( $+commands[oh-my-posh] )); then
    _omp_theme="$HOME/.cache/oh-my-posh/themes/iterm2.omp.json"
    _omp_cache="${XDG_CACHE_HOME:-$HOME/.cache}/oh-my-posh/init.zsh"
    if [[ ! -s $_omp_cache || $_omp_theme -nt $_omp_cache || $commands[oh-my-posh] -nt $_omp_cache ]]; then
        mkdir -p "${_omp_cache:h}"
        oh-my-posh init zsh --config "$_omp_theme" >| "$_omp_cache"
    fi
    source "$_omp_cache"
    unset _omp_theme _omp_cache
fi

[[ -f "$HOME/.local/bin/env" ]] && . "$HOME/.local/bin/env"

# # Safer library path
# export LD_LIBRARY_PATH=/usr/lib/wsl/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}

# # Correct pnpm block
# export PNPM_HOME="$HOME/.local/share/pnpm"
# case ":$PATH:" in
#   *":$PNPM_HOME/bin:"*) ;;
#   *) export PATH="$PNPM_HOME/bin:$PATH" ;;
# esac

# bind tab and double tab
bindkey '^I' expand-or-complete   # Tab: normal completion
bindkey '^[^I' fzf-tab-complete   # Alt + Tab: fzf popup

# Calculate and display shell startup time
_print_shell_load_time() {
    local zsh_end_time=$(( ${EPOCHREALTIME} * 1000 ))
    local zsh_load_ms=$(( zsh_end_time - ZSH_START_TIME ))
    local zsh_load_sec=$(printf "%.3f" $(( zsh_load_ms / 1000.0 )))
    printf "\n\e[1m🚀 Shell loaded in \e[32m%s\e[0m \e[1mseconds\e[0m\n\n\n" "$zsh_load_sec"
    add-zsh-hook -d precmd _print_shell_load_time
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _print_shell_load_time
# sudo mount -a
