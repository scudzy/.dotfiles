# ---------------------------------------------------------------------------
# keybindings.zsh
# ---------------------------------------------------------------------------

# Emacs-style editing keymap. Must come first, before any other bindkey.
bindkey -e

# Word jumping stops at / . and - instead of skipping over them
WORDCHARS=${WORDCHARS//[\/.-]/}


# ---------------------------------------------------------------------------
# Application mode
# Makes the terminal send the same key codes that terminfo describes,
# but only while the line editor is active.
# ---------------------------------------------------------------------------
if (( ${+terminfo[smkx]} && ${+terminfo[rmkx]} )); then
  autoload -Uz add-zle-hook-widget
  _zle_app_mode_on()  { echoti smkx; }
  _zle_app_mode_off() { echoti rmkx; }
  add-zle-hook-widget -Uz zle-line-init   _zle_app_mode_on
  add-zle-hook-widget -Uz zle-line-finish _zle_app_mode_off
fi


# ---------------------------------------------------------------------------
# Navigation keys (terminfo first, common codes as fallback)
# Fallbacks keep these working inside tmux or over SSH.
# ---------------------------------------------------------------------------
typeset -g -A key
key=(
  Home    "${terminfo[khome]}"
  End     "${terminfo[kend]}"
  Delete  "${terminfo[kdch1]}"
  Up      "${terminfo[kcuu1]}"
  Down    "${terminfo[kcud1]}"
)

[[ -n ${key[Home]}   ]] && bindkey "${key[Home]}"   beginning-of-line
[[ -n ${key[End]}    ]] && bindkey "${key[End]}"    end-of-line
[[ -n ${key[Delete]} ]] && bindkey "${key[Delete]}" delete-char

bindkey '^[[H'  beginning-of-line   # Home
bindkey '^[OH'  beginning-of-line
bindkey '^[[1~' beginning-of-line
bindkey '^[[F'  end-of-line         # End
bindkey '^[OF'  end-of-line
bindkey '^[[4~' end-of-line
bindkey '^[[3~' delete-char         # Delete


# ---------------------------------------------------------------------------
# Word and line editing
# ---------------------------------------------------------------------------
bindkey '^[[1;5C' forward-word        # Ctrl + Right
bindkey '^[[1;5D' backward-word       # Ctrl + Left
bindkey '^H'      backward-kill-word  # Ctrl + Backspace (Windows Terminal)
bindkey '^[[3;5~' kill-word           # Ctrl + Delete
bindkey '^U'      backward-kill-line  # Ctrl + U: delete to start of line
bindkey '^[[Z'    reverse-menu-complete  # Shift + Tab: previous completion
bindkey ' '       magic-space         # Expand !! and friends on space


# ---------------------------------------------------------------------------
# Alias expansion: Ctrl-X a expands the alias under the cursor
# ---------------------------------------------------------------------------
zle -C alias-expansion complete-word _generic
bindkey '^Xa' alias-expansion
zstyle ':completion:alias-expansion:*' completer _expand_alias


# ---------------------------------------------------------------------------
# lf: Ctrl-O opens lf and cd's to where you quit
# push-input saves whatever is already typed and restores it afterward.
# ---------------------------------------------------------------------------
_lfcd_widget() {
  zle push-input
  BUFFER='lfcd'
  zle accept-line
}
zle -N _lfcd_widget
bindkey '^o' _lfcd_widget


# ---------------------------------------------------------------------------
# Not bound here
# Up/Down history-substring-search keys are bound in .zshrc (atload of the
# plugin), because the widgets don't exist until the plugin has loaded.
# They can reuse ${key[Up]} and ${key[Down]} from this file.
# ---------------------------------------------------------------------------
