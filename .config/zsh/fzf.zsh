# =========================================================
# fzf
# =========================================================
export FZF_DEFAULT_COMMAND='fd --type f --hidden --strip-cwd-prefix'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"

# UI
export _FZF_BASE_OPTS="
--layout=default
--height=20
--padding=0
--margin=0

--highlight-line
--info='inline: '

--pointer='┃'
--marker=' '
--gutter=' '
--scrollbar='┃'
--separator=''
--ellipsis='…'
"

# Prompt mặc định (fallback)
export _FZF_DEFAULT_PROMPT="∷ "

# Prompt riêng cho từng keybind
export _FZF_PROMPT_HISTORY=" "   # history
export _FZF_PROMPT_FILE="󰈔 "     # file
export _FZF_PROMPT_DIR="󰉋 "      # directory

# Preview
export _FZF_PREVIEW_CMD='bat --color=always --style=plain,numbers --line-range=:500 {}'
export _FZF_DIR_PREVIEW_CMD='eza --tree --level=2 --color=always --icons=always --group-directories-first {}'

export FZF_CTRL_T_OPTS="--preview '$_FZF_PREVIEW_CMD'"
export FZF_CTRL_R_OPTS="--no-preview"

# Theme
_reload_fzf_theme() {
  local theme="$HOME/.config/fzf/themes/matugen.sh"
  export FZF_DEFAULT_OPTS="$_FZF_BASE_OPTS"
  [[ -f "$theme" ]] && source "$theme"
}
_reload_fzf_theme

# Widgets
_fzf_history_dynamic() {
  _reload_fzf_theme
  FZF_DEFAULT_OPTS="$FZF_DEFAULT_OPTS --prompt='$_FZF_PROMPT_HISTORY'" \
  zle fzf-history-widget
}

_fzf_file_dynamic() {
  _reload_fzf_theme
  FZF_DEFAULT_OPTS="$FZF_DEFAULT_OPTS --prompt='$_FZF_PROMPT_FILE'" \
  zle fzf-file-widget
}

_fzf_dir_dynamic() {
  _reload_fzf_theme
  FZF_CTRL_T_COMMAND="${FZF_DEFAULT_COMMAND/--type f/--type d}" \
  FZF_CTRL_T_OPTS="--preview '$_FZF_DIR_PREVIEW_CMD'" \
  FZF_DEFAULT_OPTS="$FZF_DEFAULT_OPTS --prompt='$_FZF_PROMPT_DIR'" \
  zle fzf-file-widget
}

zle -N _fzf_history_dynamic
zle -N _fzf_file_dynamic
zle -N _fzf_dir_dynamic
