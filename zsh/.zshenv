# ~/.zshenv - Loaded for all Zsh instances (interactive & non-interactive)
export DOTFILES="${DOTFILES:-$HOME/.dotfiles}"
export ZDOTDIR="${ZDOTDIR:-$DOTFILES/zsh}"

# Golang environment (defined before PATH inclusion)
export GOROOT="/usr/local/go"
export GOPATH="$HOME/go"
export GOBIN="$HOME/go/bin"
export GOSUMDB="sum.golang.org"
export GOPROXY='https://proxy.golang.org,direct'

# Volta
export VOLTA_HOME="${VOLTA_HOME:-$HOME/.volta}"
export PATH="$VOLTA_HOME/bin:$PATH"

# Core PATH assembly (deduplicated automatically)
typeset -U path
export PATH="$HOME/.cargo/bin:$HOME/.local/bin:$DOTFILES/sh:$GOROOT/bin:$GOBIN:$VOLTA_HOME/bin:/c/Windows/System32:$PATH"

# XDG Base Directory Specification
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export XDG_CONFIG_DIRS="/etc/xdg"
export XDG_DATA_DIRS="/usr/local/share:/usr/share:/usr/share/gnome"
export XDG_DOTS="$DOTFILES"
export XDG_SESSION_CLASS=user

# User Dirs
if [[ "$OSTYPE" == linux-gnu ]]; then
  export XDG_DESKTOP_DIR="$HOME/Users/Desktop"
  export XDG_DOCUMENTS_DIR="$HOME/Users/Documents"
  export XDG_DOWNLOAD_DIR="$HOME/Users/Downloads"
  export XDG_MUSIC_DIR="$HOME/Users/Music"
  export XDG_PICTURES_DIR="$HOME/Users/Pictures"
  export XDG_VIDEOS_DIR="$HOME/Users/Videos"
fi

# Display & GUI (GWSL / X11)
export DISPLAY="127.0.0.1:0.0"
export GALLIUM_DRIVER=d3d12
export LIBVA_DRIVER_NAME=d3d12
export QT_QPA_PLATFORM="wayland;xcb"
export NO_AT_BRIDGE=1

# Authority & Session
export ICEAUTHORITY="${XDG_RUNTIME_DIR}/ICEauthority"
export XAUTHORITY="${XDG_RUNTIME_DIR}/Xauthority"
export SCREENDIR="${XDG_RUNTIME_DIR}/screen"

# Tmux
export TMUX_TMPDIR="${XDG_RUNTIME_DIR}/tmux"
export ZSH_TMUX_CONFIG="${XDG_CONFIG_HOME}/tmux/tmux.conf"

# Pager & Documentation
export PAGER="bat"
export BAT_PAGER="less -R -F -+X --mouse"
export BAT_CONFIG_PATH="$XDG_CONFIG_HOME/bat/config"
export BAT_CONFIG_DIR="$XDG_CONFIG_HOME/bat"
export BAT_THEME="Dracula"
export MANPAGER="less -R --use-color -Dd+r -Du+g -S"
export MANPATH="/usr/share/man:$HOME/.local/share/zinit/polaris/man:$HOME/.local/share/zinit/plugins/tj---git-extras/man:${MANPATH:-}"

# Python
export PYTHONPATH="$HOME/.local/lib/python3.13/site-packages"
export PYTHONSTARTUP="$DOTFILES/.pythonrc"

# Pass & Rclone
export PASSWORD_STORE_DIR="$HOME/.password-store"
export PASSWORD_STORE_CLIP_TIME=30
export PASSWORD_STORE_ENABLE_EXTENSIONS="true"
export PASSWORD_STORE_EXTENSIONS_DIR="$HOME/.password-store/.extensions"
export PASSWORD_STORE_GENERATED_LENGTH="20"
export RCLONE_PASSWORD_COMMAND="pass scudzyDB/garbage/wsl2/rclone-deb12"

# Zsh History File & Sizes
export HISTFILE="$XDG_STATE_HOME/zsh/.zsh_history"
export HISTSIZE=100000        # Lines kept in active memory
export SAVEHIST=100000        # Lines saved to the history file on disk
export HISTORY_IGNORE="(ls|cd|pwd|exit|sudo reboot|history|cd -|cd ..)"

# Locale & Language
export LANG="en_US.UTF-8"
export LC_ALL="en_US.UTF-8"

# Less flags
export LESS="-F -i -J -M -R -W -x4 -X -z-4"

# Default Applications
export EDITOR="nvim"
export VISUAL="subl"
export BROWSER="chromium"
export NAVI_FZF_OVERRIDES_VAR='--height 3'

# Ripgrep
export RG_PREFIX="rg --column --line-number --no-heading --color=always --smart-case"

# gem
export GEM_HOME="$HOME/.local/share/gem/ruby/3.3.0"
export PATH="$GEM_HOME/bin:$PATH"

# Other Tools
export EZA_CONFIG_DIR="$XDG_CONFIG_HOME/eza"
export ZSH_COLORIZE_TOOL="chroma"

# Forgit
# Default for other forgit commands
export FORGIT_FZF_DEFAULT_OPTS="--preview-window=down:80%:wrap"

# Specific override for forgit add (ga)
# export FORGIT_ADD_FZF_OPTS="--preview-window=down:50%:wrap --ansi"

# Keep delta's internal side-by-side columns aligned 50/50 inside the bottom pane
export FORGIT_PAGER='delta --side-by-side --width=${FZF_PREVIEW_COLUMNS:-$COLUMNS} --wrap-max-lines=2 --wrap-left-symbol="↩" --wrap-right-symbol="↪"'
# export FORGIT_PAGER='delta --side-by-side --width=${FZF_PREVIEW_COLUMNS:-$COLUMNS}'

# export FORGIT_ADD_FZF_OPTS="--preview-window=right:70%:wrap --ansi"
# export FORGIT_DIFF_FZF_OPTS="--preview-window=right:70%:wrap --ansi"
# export FORGIT_DIFF_PAGER="delta --syntax-theme=TwoDark"
# export FORGIT_PREVIEW_PAGER="delta --paging=never --syntax-theme=TwoDark"
# export FORGIT_FZF_DEFAULT_OPTS="--preview-window=down:80%:wrap"
# export FORGIT_DIFF_DEFAULT_OPTS="--preview-window=right:50%:wrap"
# export FORGIT_FZF_DEFAULT_OPTS="--preview-window=right:75%:wrap"
# export FORGIT_PAGER='delta side-by-side --width=${FZF_PREVIEW_COLUMNS:-$COLUMNS}'

# z.lua
export _ZL_DATA="$HOME/.zlua"

# Modern GPG setup
export GPG_TTY=$TTY
export SSH_AUTH_SOCK=$(gpgconf --list-dirs agent-ssh-socket)

# FZF completion trigger
# export FZF_COMPLETION_TRIGGER='**'

# Safer library path
export LD_LIBRARY_PATH="/usr/lib/wsl/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# Correct pnpm block (using Zsh native unique path array)
export PNPM_HOME="$HOME/.local/share/pnpm"
typeset -U path PATH
path=("$PNPM_HOME/bin" $path)
