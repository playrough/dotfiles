# =========================================================
# Keybindings
# =========================================================

# Cursor shape per vi mode
ZVM_CURSOR_STYLE_ENABLED=false

# Disable command mode line highlight
ZVM_VI_HIGHLIGHT_BACKGROUND=none
ZVM_VI_HIGHLIGHT_FOREGROUND=none
ZVM_VI_HIGHLIGHT_EXTRASTYLE=none

# zsh-vi-mode resets all bindings on init, so custom bindings
# must be registered via this hook to survive.
zvm_after_init() {

   # Only overwrite fzf bindings if fzf is installed and its widgets are loaded
   if zle -l | grep -q fzf-history-widget; then
     bindkey -M viins '^R' _fzf_history_dynamic
     bindkey -M viins '^T' _fzf_file_dynamic
     bindkey -M viins '^F' _fzf_file_no_hidden
   fi
   
   # Ctrl+\ -> toggle autosuggestions (useful for screen recordings)
   bindkey '^\' autosuggest-toggle
   
   # Up/Down -> history search by substring (^[[A/^[[B are up/down arrow escape codes)
   bindkey '^[[A' history-substring-search-up
   bindkey '^[[B' history-substring-search-down
   
   # Edit current line in full text editor
   bindkey -M vicmd 'v' edit-command-line
}
