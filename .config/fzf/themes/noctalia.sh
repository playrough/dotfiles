fzf_theme_opts="\
--color=bg+:#1a1c20
--color=bg:#111318
--color=spinner:#ddbce0
--color=fg:#e2e2e9
--color=fg+:#e2e2e9
--color=hl:#ffb4ab
--color=header:#ffb4ab
--color=info:#abc7ff
--color=pointer:#abc7ff
--color=marker:#c4c6d0
--color=prompt:#abc7ff
--color=hl+:#ffb4ab
--color=selected-bg:#abc7ff
--color=border:#283041
--color=label:#e2e2e9"

export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS
}$fzf_theme_opts"


