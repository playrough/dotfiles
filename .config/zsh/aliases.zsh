# Better ls
alias ls='eza -s Name --icons=auto'

# Detailed listing
alias ll='eza -lh -s Name --icons=auto --git'

# Detailed listing including hidden files
alias la='eza -lah -s Name --icons=auto --git'

# Tree view
alias tree='eza --tree -s Name --icons=auto'

# Reuse ls completions for eza (avoids defining a separate completion function)
compdef eza=ls

# Better cat
alias cat='bat -p'

# =========================================================
# Core utilities
# =========================================================

alias grep='rg --color=auto'
alias diff='diff --color=auto'
alias df='df -h'

# =========================================================
# Navigation
# =========================================================

alias -- -='cd -'  # -- prevents - being parsed as a flag; cd - jumps to previous directory

# =========================================================
# Editor
# =========================================================

alias nv='nvim'

# =========================================================
# Git
# =========================================================
alias dot='git --git-dir=$HOME/.dotfiles --work-tree=$HOME'


alias dlog="dot log --graph --pretty=format:'%C(magenta)%h%Creset %C(bold blue)[%an]%Creset %Cgreen(%cr)%Creset %s %C(auto)%d%Creset' --abbrev-commit"

alias dlg="lazygit -w ~ -g .dotfiles"

# =========================================================
# Paru
# =========================================================

alias p='paru'
alias el='elio'

# =========================================================
# Yazi
# =========================================================

alias yz='yazi'

# =========================================================
# Wget
# =========================================================

alias wget="wget --hsts-file=$XDG_DATA_HOME/wget-hsts"

# =========================================================
# Unimatrix
# =========================================================
alias uni="unimatrix -l k -s 95"


# =========================================================
# Music
# =========================================================
music() {
  case "$1" in
    search)
      shift
      rmpc searchyt -i -l 5 "$@"
      ;;
    add)
      shift
      rmpc addyt "$@"
      ;;
    queue)
      shift
      local selected
      selected=$(
        rmpc queue |
          jq -r '.[] | "\(.metadata.pos)\t\(.metadata.title) — \(.metadata.artist)"' |
          awk -F '\t' '{printf "\033[1;32m%-4s\033[0m %s\n", $1, $2}' |
          fzf --ansi --prompt="Music > "
        )

        [[ -n "$selected" ]] && rmpc play "$(awk '{print $1}' <<< "$selected" | sed 's/\x1b\[[0-9;]*m//g')"
        ;;
      *)
        rmpc "$@"
        ;;
    esac
}


# =========================================================
# Opencode
# =========================================================
alias op="opencode"


# =========================================================
# Tmux
# =========================================================
alias ill="tmux new -s illusion"
alias ail="tmux attach -t illusion"
alias kil="tmux kill-session -t illusion"


# =========================================================
# Clear
# =========================================================
fastfetch() {
    command clear
    command fastfetch "$@"
}
