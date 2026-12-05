HISTFILE="$HOME/.zsh_history"
HISTSIZE=100000
SAVEHIST=100000
setopt AUTO_CD AUTO_PUSHD PUSHD_IGNORE_DUPS
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE EXTENDED_HISTORY INC_APPEND_HISTORY
setopt INTERACTIVE_COMMENTS
unsetopt BEEP FLOW_CONTROL
bindkey -e

[ -r /etc/nezha/proxy.sh ] && . /etc/nezha/proxy.sh

mkdir -p "$HOME/.cache"
autoload -Uz compinit
compinit -C -d "$HOME/.cache/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "$HOME/.cache/zcompcache"
[ -n "${LS_COLORS:-}" ] && zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

[ -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ] && . /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
[ -r /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ] && . /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh

PROMPT='%F{196}%B哪吒%f%b%F{244}@%m%f %F{220}%~%f %(?..%F{196}✘%?%f )%F{51}❯%f '
RPROMPT='%F{240}%D{%H:%M}%f'

alias ll='ls -lah --color=auto'
alias la='ls -A --color=auto'
alias ..='cd ..'
alias ...='cd ../..'
alias g='git'
alias gs='git status -sb'
alias gl='git log --oneline --decorate -12'
alias ports='ss -tulpn'
