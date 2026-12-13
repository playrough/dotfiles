# =========================================================
# fzf
# =========================================================

export FZF_DEFAULT_COMMAND='fd --type f --hidden --strip-cwd-prefix'  # strip-cwd-prefix removes the leading ./ from results

# Ctrl-T uses fd
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"

# UI
export FZF_DEFAULT_OPTS='
--height=20%
--layout=default
--info=inline
--border=rounded
--margin=0 
--padding=0
'

export _FZF_PREVIEW_CMD='bat --color=always --style=plain,numbers --line-range=:500 {}'
export FZF_CTRL_T_OPTS="--preview '$_FZF_PREVIEW_CMD'"
export FZF_CTRL_R_OPTS="--no-preview"

# Ctrl+F: file picker excluding hidden files
_fzf_file_no_hidden() {
  FZF_CTRL_T_COMMAND="${FZF_DEFAULT_COMMAND/--hidden /}" zle fzf-file-widget
}

zle -N _fzf_file_no_hidden


source "$HOME/.config/fzf/themes/noctalia.sh"
