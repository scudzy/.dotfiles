# z.lua + fzf integration
unalias z 2>/dev/null

z() {
  if [ $# -gt 0 ]; then
    _zlua "$@"
  else
    local dir
    dir=$(_zlua -l 2>/dev/null \
      | fzf --height 40% --nth 2.. --reverse --inline-info +s --tac \
      | sed 's/^[0-9,.]* *//')
    [ -n "$dir" ] && cd -- "$dir"
  fi
}
