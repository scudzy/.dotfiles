### Function for pkglist
# List apt packages by prefix; -i shows installed only
pkglist() {
  local installed=()
  if [[ $1 == -i || $1 == --installed ]]; then
    installed=(--installed)
    shift
  fi
  [ -z "$1" ] && { echo "usage: pkglist [-i] <prefix> [regex]" >&2; return 1; }
  apt list "${installed[@]}" "$1*" 2>/dev/null \
    | tail -n +2 \
    | rg -n --no-heading --color=always -e "${2:-^[^/]+}" \
    | less -RFX
}

# passmenu: pick an entry with rofi, copy it, show a Windows popup
passmenu() {
  emulate -L zsh
  local store="${PASSWORD_STORE_DIR:-$HOME/.password-store}"
  local selection

  selection=$(
    find "$store" -type f -name '*.gpg' -printf '%P\n' 2>/dev/null \
      | sed 's/\.gpg$//' \
      | sort \
      | GDK_BACKEND=x11 rofi -dmenu -i -p "Pass" -m -2 -no-grab -normal-window 2>/dev/null
  )

  [[ -z $selection ]] && return 0

  if pass show -c -- "$selection"; then
    # Double any single quotes so the name can't break out of the PowerShell string
    local safe=${selection//\'/\'\'}
    powershell.exe -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.MessageBox]::Show('Copied: $safe', 'Passmenu')" &>/dev/null &!
  else
    echo "passmenu: failed to copy '$selection'" >&2
    return 1
  fi
}

# Benchmark zsh startup time (10 runs)
zbench() {
  local i
  for i in {1..10}; do
    time LAZY_PROMPT=false zsh -i -c exit
  done
}

# Max out all CPU cores with background "yes" processes
stresscpu() {
  local i
  for i in $(seq "$(getconf _NPROCESSORS_ONLN)"); do
    yes > /dev/null &
  done
}

# Show an OTP (one-time password) setup QR code from the pass store
sh-otp() {
  pass otp uri -q "$1" | qrencode -t utf8
}

# Print each entry of a path-like array on its own line
path()    { print -l $path }
manpath() { print -l $manpath }
fpath()   { print -l $fpath }

# man: unchanged, already a function
man() {
  local width=$(tput cols)
  [ $width -gt 100 ] && export MANWIDTH=100 || export MANWIDTH=$width
  command man -P "less -RS" "$@"
}

# lfcd
lfcd () {
    # `command` is needed in case `lfcd` is aliased to `lf`
    cd "$(command lf -print-last-dir "$@")"
}

# Function to translate Malay to English using translate-shell
tme() {
    if [[ -z "$1" ]]; then
        echo "Usage: tme 'text to translate' or tme word"
        return 1
    fi
    trans ms:en "$@"
}

