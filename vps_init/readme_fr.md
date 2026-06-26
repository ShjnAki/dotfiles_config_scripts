################################################################################
@                               # Pre-requis                                   @
################################################################################
- "Prérequis avant de lancer ce script :"
- "→ Sur ta machine locale : ssh-keygen -t ed25519 -C 'commentaire'"
- "→ Récupère ta clé : cat ~/.ssh/id_ed25519.pub"
- "→ Puis lance : SSH_KEY='ta-clé-publique' bash vps_init.sh"
################################################################################
                               # VPS INIT SCRIPT                              
################################################################################
# Setup complet : Debian + Docker + Portainer + Tailscale + ZSH + Oh My Zsh
- sudo chmod +x vps_init.sh
- Exécution : bash vps_init.sh
################################################################################
- ZSH: Shell plus sécurisé et utile.
- Adapter la config Oh my Zsh selon vos besoins
- Docker & Portainer : Utile pour isoler des applis/ donner des accès restreints.
- Tailscale : Si vous désirez avoir votre réseaux de machines connectées sans ouvrir de ports. (Pensez à configurer un exit node)
################################################################################

Oh my ZSH Git:

source $ZSH/oh-my-zsh.sh
# Fonction pour obtenir la branche Git
git_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null
}

# Fonction pour vérifier si on est dans un repo git
is_git_repo() {
  git rev-parse --git-dir 2>/dev/null
}

# Fonction pour vérifier s'il y a des changements non commit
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

################################################################################