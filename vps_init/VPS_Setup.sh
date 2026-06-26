set -e  # Exit on error
# 
# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Log functions
log() {
    echo -e "${BLUE}→${NC} $1"
}

success() {
    echo -e "${GREEN}✓${NC} $1"
}

warn() {
    echo -e "${YELLOW}⚠${NC} $1"
}

error() {
    echo -e "${RED}✗${NC} $1"
}

#################################################################################
# 1. MISE À JOUR SYSTÈME
#################################################################################

log "1/7 — Mise à jour du système..."
sudo apt update && sudo apt upgrade -y
sudo apt autoremove -y && sudo apt autoclean -y

success "Système à jour"

#################################################################################
# 2. APPLICATIONS ESSENTIELLES
#################################################################################

log "2/7 — Installation des outils essentiels..."
sudo apt install -y \
    curl wget git vim htop tree unzip tar rsync ssh \
    ufw fail2ban net-tools dnsutils tmux \
    zsh python3 python3-pip \
    ca-certificates gnupg lsb-release

success "Outils essentiels installés"

#################################################################################
# 3. ZSH + OH MY ZSH
#################################################################################

log "3/7 — Configuration ZSH..."

# Installer Oh My Zsh si pas déjà fait
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    success "Oh My Zsh installé"
else
    success "Oh My Zsh déjà présent"
fi

# Installer plugins
git clone -q https://github.com/zsh-users/zsh-autosuggestions \
    ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions 2>/dev/null || true

git clone -q https://github.com/zsh-users/zsh-syntax-highlighting \
    ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting 2>/dev/null || true

# Config .zshrc
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="" #si tu laisses vides, ce sera le prompt custom défini plus bas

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

# Prompt custom
autoload -U colors && colors
PROMPT="%{$fg[red]%}%n%{$reset_color%}:%{$fg[yellow]%}%~%{$reset_color%}%% "

export PATH="$HOME/.rbenv/bin:$PATH"
eval "$("$HOME/.rbenv/bin/rbenv" init - zsh)"
export EDITOR='nano'
export LANG='fr_FR.UTF-8'
#export LC_ALL='fr_FR.UTF-8' enleve ce commentaire si tu veux forcer la locale, mais parfois ça peut causer des problèmes avec certaines applications
export PATH="$HOME/.local/bin:$PATH"
#Si y'a un problème avec la langue, tu peux lancer :
#sudo locale-gen fr_FR.UTF-8
#sudo update-locale LANG=fr_FR.UTF-8 LC_ALL=fr_FR.UTF-8
#sudo dpkg-reconfigure locales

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

#alias nav
alias home='cd ~'
alias projects='cd ~/home/projects'  # adapte le chemin

# Docker
alias dps='docker ps'
alias dpsa='docker ps -a'
alias dimg='docker images'
alias dlog='docker logs -f'
alias dstop='docker stop'
alias drm='docker rm'

success "ZSH configuré"

#################################################################################
# 4. DOCKER
#################################################################################

log "4/7 — Installation Docker..."

sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | \
    sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg 2>/dev/null
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/debian \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update &&sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Permettre user sans sudo
sudo usermod -aG docker root

success "Docker installé"

#################################################################################
# 5. PORTAINER
#################################################################################

log "5/7 — Lancement Portainer..."

docker volume create portainer_data 2>/dev/null || true

docker run -d \
    --name portainer \
    --restart=always \
    -p 8000:8000 \
    -p 9443:9443 \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v portainer_data:/data \
    portainer/portainer-ce:latest
 # Le port 9443 est utilisé par défaut par Tailscale. Si tu veux utiliser un autre port, change-le ici et dans l'URL d'accès.
success "Portainer lancé (https://[VPS_IP]:9443 via Tailscale)"

#################################################################################
# 6. TAILSCALE
#################################################################################

log "6/7 — Installation Tailscale..."

curl -fsSL https://tailscale.com/install.sh | sh 2>/dev/null

# Lancer Tailscale (tu devras valider l'URL d'auth)
sudo systemctl start tailscaled

# Afficher l'URL d'auth
echo ""
warn "Tailscale — URL d'authentification :"
echo ""
sudo tailscale up --qr=false 2>/dev/null || echo "Exécute : sudo tailscale up"
echo ""

success "Tailscale prêt (valide l'URL ci-dessus)"

#################################################################################
# 7. SSH KEY AUTHORIZED
#################################################################################

log "7/7 — Configuration SSH key..."
echo "→ Sur ta machine locale, génère une clé SSH si besoin : ssh-keygen -t ed25519 -C 'commentaire'"
echo "→ Récupère ta clé publique avec : cat ~/.ssh/id_ed25519.pub"
echo "→ Copie cette clé dans la variable SSH_KEY avant de lancer ce script"

mkdir -p ~/.ssh
echo "$SSH_KEY" >> ~/.ssh/authorized_keys
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys

success "SSH key autorisée"

#################################################################################
# DONE
#################################################################################

echo ""
echo "=================================="
echo "  ✓ Setup VPS terminé"
echo "=================================="
echo ""
echo "Prochaines étapes :"
echo "1. Valide l'URL Tailscale (sudo tailscale up si pas fait)"
echo "2. Attends 5 min, puis SSH depuis ta machine : ssh -i ~/.ssh/id_ed25519 root@207.180.249.222"
echo "3. Change ton root password : passwd"
echo "→ Étape 3 : Change ton mot de passe root maintenant (commande : passwd)"
echo " Choisis un mot de passe fort, note-le dans ton gestionnaire de mots de passe"
echo "4. Lance Portainer : https://[TAILSCALE_IP]:9443"
echo ""
echo "Commandes utiles :"
echo "  - IP Tailscale : tailscale ip"
echo "  - Status : sudo tailscale status"
echo "  - Docker : docker ps / docker logs -f portainer"
echo ""
echo ""
echo "Sécurité — Variables sensibles :"
echo "→ Crée un fichier ~/.env avec tes clés API, tokens, mots de passe"
echo "   Exemple : echo 'ANTHROPIC_API_KEY=sk-...' >> ~/.env"
echo "→ Charge-le dans ton shell : source ~/.env  (ou ajoute-le dans .zshrc)"
echo "→ Ne commit JAMAIS ce fichier — ajoute .env à ton .gitignore"

