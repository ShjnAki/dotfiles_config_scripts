export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME=""
plugins=(
  git
  zsh-autosuggestions
  zsh-syntax-highlighting
  sudo
  history
  dirhistory
  colored-man-pages
  command-not-found
)
source $ZSH/oh-my-zsh.sh
# Fonction pour obtenir la branche Git
git_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null
}

# Fonction pour vérifier si on est dans un repo git
is_git_repo() {
  git rev-parse --git-dir 2>/dev/null
}

# Fonction pour vérifier s'il y a des changements non committée
git_status() {
  if [ -n "$(is_git_repo)" ]; then
    local branch=$(git_branch)
    local dirty=""
    if git status --porcelain 2>/dev/null | grep -q .; then
      dirty=" ✗"
    fi
    echo "($branch)$dirty"
  fi
}
# Prompt custom avec branche Git et statut
autoload -U colors && colors
PROMPT='%{$fg[red]%}%n%{$reset_color%}:%{$fg[yellow]%}%~%{$reset_color%}%{$fg[cyan]%}$(git_status)%{$reset_color%}%%'
# Sauvegarder et restaurer le répertoire courant
setopt AUTO_PUSHD
DIRSTACKSIZE=20
export LAST_DIR_FILE="$HOME/.last_zsh_dir"

# Sauvegarder le répertoire courant à chaque changement
chpwd() {
  pwd > "$LAST_DIR_FILE"
}

# Restaurer le répertoire au démarrage du shell
if [ -f "$LAST_DIR_FILE" ]; then
  cd "$(cat "$LAST_DIR_FILE")" 2>/dev/null
fi

export PATH="$HOME/.rbenv/bin:$PATH"
eval "$("$HOME/.rbenv/bin/rbenv" init - zsh)"
export EDITOR='nano'
export LANG='fr_FR.UTF-8'
export LC_ALL='fr_FR.UTF-8'
export PATH="$HOME/.local/bin:$PATH"
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"

# Aliases
alias ..='cd ..'
alias ...='cd ../..'
alias ll='ls -lah'
alias la='ls -A'
alias update='sudo apt update && sudo apt upgrade -y'
alias clean='sudo apt autoremove -y && sudo apt autoclean'
alias reload='source ~/.zshrc'
alias ports='ss -tulnp'
alias myip='curl -s ifconfig.me'
#alias git
alias gs='git status'
alias ga='git add .'
alias gc='git commit -m'
alias gp='git push'
alias gl='git log --oneline --graph --decorate'
#alias rails
alias rc='rails console'
alias rs='rails server'
alias rdb='rails db:migrate'
alias rdbs='rails db:seed'
alias bi='bundle install'
#alias nav
alias home='cd ~'
alias dev='cd ~/repo/'
alias work='cd ~/repo/private/'
alias pcc='cd ~/projects_claude'
