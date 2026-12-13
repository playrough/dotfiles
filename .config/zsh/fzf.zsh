# =========================================================
# fzf
# =========================================================
export FZF_DEFAULT_COMMAND='fd --type f --hidden --strip-cwd-prefix'  # strip-cwd-prefix removes the leading ./ from results

# Ctrl-T uses fd
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"

# UI
export _FZF_BASE_OPTS="
--height=20%
--layout=default
--info=inline
--border=rounded
--highlight-line
--scrollbar='▌'
--gutter=' '
--padding=0
--margin=0 
"

export _FZF_PREVIEW_CMD='bat --color=always --style=plain,numbers --line-range=:500 {}'
export FZF_CTRL_T_OPTS="--preview '$_FZF_PREVIEW_CMD'"
export FZF_CTRL_R_OPTS="--no-preview"

# reload theme
_reload_fzf_theme() {
  local theme="$HOME/.config/fzf/themes/noctalia.sh"
  if [[ -f "$theme" ]]; then
    export FZF_DEFAULT_OPTS="$_FZF_BASE_OPTS"
    source "$theme"
  else
    export FZF_DEFAULT_OPTS="$_FZF_BASE_OPTS"
  fi
}

_reload_fzf_theme 


# reload before fzf open
_fzf_history_dynamic() {
  _reload_fzf_theme
  zle fzf-history-widget
}

_fzf_file_dynamic() {
  _reload_fzf_theme
  zle fzf-file-widget
}

_fzf_file_no_hidden() {
  _reload_fzf_theme
  FZF_CTRL_T_COMMAND="${FZF_DEFAULT_COMMAND/--hidden /}" zle fzf-file-widget
}

zle -N _fzf_history_dynamic
zle -N _fzf_file_dynamic
zle -N _fzf_file_no_hidden


source "$HOME/.config/fzf/themes/noctalia.sh"
