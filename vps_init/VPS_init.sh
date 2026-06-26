#################################################################################
# 
set -e  # Exit on error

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
# 1. SYSTEM UPDATE
#################################################################################

log "1/7 — Updating system..."
sudo apt update && sudo apt upgrade -y
sudo apt autoremove -y && sudo apt autoclean -y

success "System up to date"

#################################################################################
# 2. ESSENTIAL TOOLS
#################################################################################

log "2/7 — Installing essential tools..."
sudo apt install -y \
    curl wget git vim htop tree unzip tar rsync ssh \
    ufw fail2ban net-tools dnsutils tmux \
    zsh python3 python3-pip \
    ca-certificates gnupg lsb-release

success "Essential tools installed"

#################################################################################
# 3. ZSH + OH MY ZSH
#################################################################################

log "3/7 — Configuring ZSH..."

# Install Oh My Zsh if not already installed
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
    success "Oh My Zsh installed"
else
    success "Oh My Zsh already present"
fi

# Install plugins
git clone -q https://github.com/zsh-users/zsh-autosuggestions \
    ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-autosuggestions 2>/dev/null || true

git clone -q https://github.com/zsh-users/zsh-syntax-highlighting \
    ${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/zsh-syntax-highlighting 2>/dev/null || true

# .zshrc config
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="" # leave empty to use the custom prompt defined below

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

# Custom prompt
autoload -U colors && colors
PROMPT="%{$fg[red]%}%n%{$reset_color%}:%{$fg[yellow]%}%~%{$reset_color%}%% "

export PATH="$HOME/.rbenv/bin:$PATH"
eval "$("$HOME/.rbenv/bin/rbenv" init - zsh)"
export EDITOR='nano'
export LANG=''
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

# Git aliases
alias gs='git status'
alias ga='git add .'
alias gc='git commit -m'
alias gp='git push'
alias gl='git log --oneline --graph --decorate'

# Navigation aliases
alias home='cd ~'
alias projects='cd ~/home/projects'  # adapt this path

# Docker aliases
alias dps='docker ps'
alias dpsa='docker ps -a'
alias dimg='docker images'
alias dlog='docker logs -f'
alias dstop='docker stop'
alias drm='docker rm'

success "ZSH configured"

#################################################################################
# 4. DOCKER
#################################################################################

log "4/7 — Installing Docker..."

sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | \
    sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg 2>/dev/null
sudo chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/debian \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt update && sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Allow user to run docker without sudo
sudo usermod -aG docker root

success "Docker installed"

#################################################################################
# 5. PORTAINER
#################################################################################

log "5/7 — Starting Portainer..."

docker volume create portainer_data 2>/dev/null || true

docker run -d \
    --name portainer \
    --restart=always \
    -p 8000:8000 \
    -p 9443:9443 \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v portainer_data:/data \
    portainer/portainer-ce:latest
# Port 9443 is also used by default by Tailscale. Change it here and in the access URL if needed.
success "Portainer started (https://[VPS_IP]:9443 via Tailscale)"

#################################################################################
# 6. TAILSCALE
#################################################################################

log "6/7 — Installing Tailscale..."

curl -fsSL https://tailscale.com/install.sh | sh 2>/dev/null

# Start Tailscale (you will need to validate the auth URL)
sudo systemctl start tailscaled

# Display auth URL
echo ""
warn "Tailscale — Authentication URL:"
echo ""
sudo tailscale up --qr=false 2>/dev/null || echo "Run: sudo tailscale up"
echo ""

success "Tailscale ready (validate the URL above)"

#################################################################################
# 7. SSH KEY AUTHORIZED
#################################################################################

log "7/7 — Configuring SSH key..."
echo "→ On your local machine, generate an SSH key if needed: ssh-keygen -t ed25519 -C 'comment'"
echo "→ Get your public key with: cat ~/.ssh/id_ed25519.pub"
echo "→ Copy that key into the SSH_KEY variable before running this script"

mkdir -p ~/.ssh
echo "$SSH_KEY" >> ~/.ssh/authorized_keys
chmod 700 ~/.ssh
chmod 600 ~/.ssh/authorized_keys

success "SSH key authorized"

#################################################################################
# DONE
#################################################################################

echo ""
echo "=================================="
echo "  ✓ VPS setup complete"
echo "=================================="
echo ""
echo "Next steps:"
echo "1. Validate the Tailscale URL (run: sudo tailscale up if not done)"
echo "2. Wait 5 min, then SSH from your machine: ssh -i ~/.ssh/id_ed25519 root@[VPS_IP]"
echo "3. Change your root password: passwd"
echo "→ Step 3: Change your root password now (command: passwd)"
echo "   Choose a strong password, save it in your password manager"
echo "4. Launch Portainer: https://[TAILSCALE_IP]:9443"
echo ""
echo "Useful commands:"
echo "  - Tailscale IP: tailscale ip"
echo "  - Status: sudo tailscale status"
echo "  - Docker: docker ps / docker logs -f portainer"
echo ""
echo ""
echo "Security — Sensitive variables:"
echo "→ Create a ~/.env file with your API keys, tokens, passwords"
echo "   Example: echo 'ANTHROPIC_API_KEY=sk-...' >> ~/.env"
echo "→ Load it in your shell: source ~/.env  (or add it to .zshrc)"
echo "→ NEVER commit this file — add .env to your .gitignore"