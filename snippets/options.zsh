# Shell options. History options live in history.zsh.
setopt autocd               # change directory just by typing its name
unsetopt correct            # no "did you mean ...?" prompts (DISABLE_CORRECTION did nothing here)
# setopt correct_all        # autocorrect every word, not just commands
setopt auto_list            # automatically list choices on ambiguous completion
setopt auto_menu            # automatically use menu completion
setopt always_to_end        # move cursor to end if word had one match
setopt interactivecomments  # allow comments in interactive mode
setopt magicequalsubst      # enable filename expansion for arguments of the form 'anything=expression'
# setopt nonomatch          # removed: it made `rm *.bak` run on a literal "*.bak" when nothing matched
setopt notify               # report the status of background jobs immediately
setopt numericglobsort      # sort filenames numerically when it makes sense
setopt nohup                # do not kill background jobs when the shell exits (same as unsetopt hup)
