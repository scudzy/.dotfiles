# History. Everything is set explicitly here, so the Oh My Zsh history
# library (OMZL::history.zsh) cannot change it behind your back.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000        # Lines kept in memory
SAVEHIST=100000        # Lines saved to the history file

setopt EXTENDED_HISTORY        # store timestamps
setopt SHARE_HISTORY           # share history between terminals (implies incremental append)
setopt HIST_IGNORE_ALL_DUPS    # delete older duplicates, keep only the latest
setopt HIST_SAVE_NO_DUPS       # do not write duplicates to disk
setopt HIST_REDUCE_BLANKS      # remove extra blanks
setopt HIST_IGNORE_SPACE       # do not record commands that start with a space
setopt HIST_VERIFY             # show the result of history expansion before running it
unsetopt HIST_EXPIRE_DUPS_FIRST HIST_IGNORE_DUPS   # leftovers from OMZ

# Never save these bare commands (zsh's version of HISTIGNORE).
# zsh passes the command as $1 with a trailing newline; return 1 = do not save.
# A case statement is used because it works under any glob option.
autoload -Uz add-zsh-hook
_history_filter() {
  case ${1%%$'\n'} in
    ls|ll|la|bg|fg|exit|clear) return 1 ;;
  esac
  return 0
}
add-zsh-hook zshaddhistory _history_filter

# Show the whole history by default; flags like -i still work.
unalias history 2>/dev/null
history() {
  if (( $# )); then builtin fc -l "$@"; else builtin fc -l 1; fi
}
