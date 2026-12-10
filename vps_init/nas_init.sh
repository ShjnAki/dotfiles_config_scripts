#!/usr/bin/env bash
################################################################################
# NAS INIT — Debian 13 sans interface graphique (laptop transformé en NAS)
# Adapté de VPS_init.sh
#
# Usage (avec ton utilisateur normal : PAS en root, PAS de sudo devant) :
#   bash nas_init.sh
#   SSH_KEY='ssh-ed25519 AAAA... commentaire' bash nas_init.sh
#
# Options (variables d'environnement, toutes facultatives) :
#   SSH_KEY=...        clé publique à autoriser pour la connexion SSH
#   HARDEN_SSH=1       désactive la connexion SSH par mot de passe
#                      (exige une clé déjà autorisée ou SSH_KEY)
#   WITH_DOCKER=1      installe Docker (désactivé par défaut)
#   WITH_TAILSCALE=0   n'installe pas Tailscale (activé par défaut)
#   NAS_DIR=/srv/nas   dossier partagé en Samba
#   SHARE_NAME=nas     nom du partage Samba
#
# Ce qui change par rapport à VPS_init.sh :
#   - ta config zsh est CONSERVÉE et écrite dans ~/.zshrc (sauvegarde de
#     l'ancien fichier s'il est différent), zsh devient ton shell par défaut
#   - Docker : optionnel, et le groupe docker vise ton utilisateur (pas root)
#   - Portainer : retiré (inutile sur un NAS, il expose docker.sock)
#   - Samba : partage protégé par mot de passe
#   - ufw activé : SSH et Samba uniquement depuis le réseau local + Tailscale
#   - Tailscale : l'URL d'authentification est enfin visible
#   - réglages portable-serveur : capot fermé, veille désactivée, TRIM,
#     extinction de l'écran de la console, surveillance SMART,
#     mises à jour de sécurité automatiques
#   - la clé SSH n'est plus ajoutée en double, ni si elle est vide
################################################################################

set -Eeuo pipefail

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log()     { echo -e "${BLUE}→${NC} $1"; }
success() { echo -e "${GREEN}✓${NC} $1"; }
warn()    { echo -e "${YELLOW}⚠${NC} $1"; }
error()   { echo -e "${RED}✗${NC} $1"; }

trap 'error "Erreur à la ligne $LINENO : arrêt du script."' ERR

# Réglages (modifiables par variables d'environnement)
SSH_KEY="${SSH_KEY:-}"
HARDEN_SSH="${HARDEN_SSH:-0}"
WITH_DOCKER="${WITH_DOCKER:-0}"
WITH_TAILSCALE="${WITH_TAILSCALE:-1}"
NAS_DIR="${NAS_DIR:-/srv/nas}"
SHARE_NAME="${SHARE_NAME:-nas}"
NAS_USER="${USER:-$(id -un)}"
LAN_RANGES=("10.0.0.0/8" "172.16.0.0/12" "192.168.0.0/16")
APT_GET=(sudo env DEBIAN_FRONTEND=noninteractive apt-get -y -o "Dpkg::Options::=--force-confold")

#################################################################################
# 0. VÉRIFICATIONS
#################################################################################

if [ "$(id -u)" -eq 0 ]; then
    error "Lance ce script avec ton utilisateur normal, pas en root et sans sudo devant."
    exit 1
fi

if ! command -v sudo >/dev/null 2>&1; then
    error "sudo est introuvable : ton utilisateur doit avoir les droits sudo."
    exit 1
fi

# shellcheck disable=SC1091
. /etc/os-release
if [ "${ID:-}" != "debian" ]; then
    warn "Ce script est prévu pour Debian (système détecté : ${PRETTY_NAME:-inconnu})."
fi

log "Authentification sudo (mot de passe de ${NAS_USER})..."
sudo -v

# Garde le ticket sudo actif pendant tout le script (les installations sont longues)
(
    trap - ERR
    while true; do
        sudo -n true 2>/dev/null || true
        sleep 50
        kill -0 "$$" 2>/dev/null || exit 0
    done
) &
SUDO_KEEPALIVE_PID=$!
trap 'kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || true' EXIT

#################################################################################
# 1. MISE À JOUR SYSTÈME
#################################################################################

log "1/10 — Mise à jour du système..."
sudo apt-get update
"${APT_GET[@]}" upgrade
"${APT_GET[@]}" autoremove
sudo apt-get autoclean

success "Système à jour"

#################################################################################
# 2. OUTILS ESSENTIELS
#################################################################################

log "2/10 — Installation des outils essentiels..."
"${APT_GET[@]}" install \
    curl wget git vim nano htop tree unzip tar rsync ssh \
    ufw fail2ban net-tools dnsutils tmux ncdu \
    zsh python3 python3-pip \
    ca-certificates gnupg lsb-release \
    samba smartmontools lm-sensors unattended-upgrades

success "Outils essentiels installés"

#################################################################################
# 3. RÉGLAGES PORTABLE-SERVEUR
#################################################################################

log "3/10 — Réglages portable-serveur (capot, veille, TRIM, écran)..."

# Capot fermé : ne rien faire (même fichier que celui donné dans le chat)
sudo mkdir -p /etc/systemd/logind.conf.d
sudo tee /etc/systemd/logind.conf.d/capot.conf >/dev/null <<'EOF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF
sudo systemctl kill -s HUP systemd-logind 2>/dev/null || true

# Jamais de veille ni d'hibernation
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target >/dev/null 2>&1

# TRIM hebdomadaire du SSD
sudo systemctl enable --now fstrim.timer >/dev/null 2>&1

# Écran de la console éteint après 60 s (pris en compte au prochain redémarrage)
sudo mkdir -p /etc/default/grub.d
sudo tee /etc/default/grub.d/nas-consoleblank.cfg >/dev/null <<'EOF'
GRUB_CMDLINE_LINUX_DEFAULT="${GRUB_CMDLINE_LINUX_DEFAULT} consoleblank=60"
EOF
if sudo update-grub >/dev/null 2>&1; then
    success "Réglages portable-serveur appliqués (redémarrage conseillé à la fin)"
else
    warn "update-grub a échoué : l'extinction de l'écran ne sera pas active (le reste est appliqué)"
fi

#################################################################################
# 4. MISES À JOUR AUTOMATIQUES + SURVEILLANCE DU DISQUE
#################################################################################

log "4/10 — Mises à jour de sécurité automatiques et SMART..."

sudo tee /etc/apt/apt.conf.d/20auto-upgrades >/dev/null <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF

sudo systemctl enable --now smartmontools >/dev/null 2>&1 || warn "smartmontools n'a pas pu être activé"

success "Mises à jour automatiques et SMART actifs"

#################################################################################
# 5. ZSH + OH MY ZSH (config conservée, écrite dans ~/.zshrc)
#################################################################################

log "5/10 — Configuration ZSH..."

# Contenu de ~/.zshrc : ta config de VPS_init.sh, inchangée, puis un petit bloc NAS
zshrc_content() {
    cat <<'ZSHRC_MAIN'
# ~/.zshrc : config conservée de VPS_init.sh (écrite par nas_init.sh)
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

export EDITOR='nano'
# NAS : si les accents s'affichent mal dans ls, remplace par 'fr_FR.UTF-8'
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
ZSHRC_MAIN
    cat <<ZSHRC_NAS

# NAS aliases
alias disks='lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINT,LABEL,MODEL'
alias temps='sensors'
alias nasdf='df -h ${NAS_DIR}'
ZSHRC_NAS
}

# Oh My Zsh (sans toucher à ~/.zshrc ni au shell : on s'en occupe nous-mêmes)
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    omz_installer="$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
    if [ -z "$omz_installer" ]; then
        error "Impossible de télécharger l'installateur d'Oh My Zsh."
        exit 1
    fi
    RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c "$omz_installer" "" --unattended
    success "Oh My Zsh installé"
else
    success "Oh My Zsh déjà présent"
fi

# Plugins
ZSH_CUSTOM_DIR="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    if [ ! -d "$ZSH_CUSTOM_DIR/plugins/$plugin" ]; then
        git clone -q "https://github.com/zsh-users/$plugin" "$ZSH_CUSTOM_DIR/plugins/$plugin" \
            || warn "Plugin $plugin non installé"
    fi
done

# Écriture de ~/.zshrc (sauvegarde si un fichier différent existe déjà)
zshrc_tmp="$(mktemp)"
zshrc_content > "$zshrc_tmp"
if [ -f "$HOME/.zshrc" ] && ! cmp -s "$zshrc_tmp" "$HOME/.zshrc"; then
    zshrc_backup="$HOME/.zshrc.bak-$(date +%Y%m%d-%H%M%S)"
    cp "$HOME/.zshrc" "$zshrc_backup"
    warn "Ancien ~/.zshrc sauvegardé dans $zshrc_backup"
fi
install -m 644 "$zshrc_tmp" "$HOME/.zshrc"
rm -f "$zshrc_tmp"

# zsh comme shell par défaut
zsh_path="$(command -v zsh)"
if [ "$(getent passwd "$NAS_USER" | cut -d: -f7)" != "$zsh_path" ]; then
    sudo chsh -s "$zsh_path" "$NAS_USER"
fi

success "ZSH configuré (~/.zshrc écrit, zsh par défaut à la prochaine connexion)"

#################################################################################
# 6. SSH
#################################################################################

log "6/10 — Configuration SSH..."

if [ -n "$SSH_KEY" ]; then
    case "$SSH_KEY" in
        ssh-*|ecdsa-*|sk-*)
            mkdir -p "$HOME/.ssh"
            touch "$HOME/.ssh/authorized_keys"
            if ! grep -qxF "$SSH_KEY" "$HOME/.ssh/authorized_keys"; then
                printf '%s\n' "$SSH_KEY" >> "$HOME/.ssh/authorized_keys"
                success "Clé SSH ajoutée"
            else
                success "Clé SSH déjà autorisée"
            fi
            ;;
        *)
            warn "SSH_KEY ne ressemble pas à une clé publique : ignorée."
            ;;
    esac
else
    warn "Pas de SSH_KEY fournie : connexion SSH par mot de passe uniquement."
    echo "   Sur ton PC : ssh-keygen -t ed25519 puis cat ~/.ssh/id_ed25519.pub"
fi

if [ -d "$HOME/.ssh" ]; then
    chmod 700 "$HOME/.ssh"
    [ ! -f "$HOME/.ssh/authorized_keys" ] || chmod 600 "$HOME/.ssh/authorized_keys"
fi

if [ "$HARDEN_SSH" = "1" ]; then
    if [ -s "$HOME/.ssh/authorized_keys" ] && grep -qE '^(ssh-|ecdsa-|sk-)' "$HOME/.ssh/authorized_keys"; then
        sudo tee /etc/ssh/sshd_config.d/10-nas.conf >/dev/null <<'EOF'
PasswordAuthentication no
PermitRootLogin no
EOF
        if sudo sshd -t; then
            sudo systemctl reload ssh
            success "SSH durci : connexion par clé uniquement, root interdit"
        else
            sudo rm -f /etc/ssh/sshd_config.d/10-nas.conf
            warn "Configuration SSH invalide : durcissement annulé"
        fi
    else
        warn "HARDEN_SSH=1 ignoré : aucune clé SSH autorisée (tu te serais enfermé dehors)."
    fi
fi

#################################################################################
# 7. SAMBA (partage réseau)
#################################################################################

log "7/10 — Configuration Samba..."

sudo mkdir -p "$NAS_DIR"
sudo chown "${NAS_USER}:" "$NAS_DIR"
sudo chmod 2775 "$NAS_DIR"

SMB_CONF=/etc/samba/smb.conf
if [ ! -f "${SMB_CONF}.bak-nas" ]; then
    sudo cp "$SMB_CONF" "${SMB_CONF}.bak-nas"
fi

if ! sudo grep -q "^\[${SHARE_NAME}\]" "$SMB_CONF"; then
    sudo tee -a "$SMB_CONF" >/dev/null <<EOF

[${SHARE_NAME}]
   comment = NAS
   path = ${NAS_DIR}
   browseable = yes
   read only = no
   valid users = ${NAS_USER}
   create mask = 0664
   directory mask = 0775
EOF
fi

if ! sudo testparm -s "$SMB_CONF" >/dev/null 2>&1; then
    sudo cp "${SMB_CONF}.bak-nas" "$SMB_CONF"
    error "smb.conf invalide : ancienne configuration restaurée, Samba non configuré."
    exit 1
fi

# Seul le port 445 est ouvert : le service de noms NetBIOS (nmbd) est inutile
sudo systemctl disable --now nmbd >/dev/null 2>&1 || true
sudo systemctl enable smbd >/dev/null 2>&1
sudo systemctl restart smbd

if [ -t 0 ]; then
    if ! sudo pdbedit -L 2>/dev/null | grep -q "^${NAS_USER}:"; then
        warn "Choisis le mot de passe Samba de ${NAS_USER} (il peut être différent du mot de passe SSH) :"
        sudo smbpasswd -a "$NAS_USER"
    fi
else
    warn "Pas de terminal : lance ensuite  sudo smbpasswd -a ${NAS_USER}"
fi

success "Samba prêt : partage « ${SHARE_NAME} » → ${NAS_DIR}"

#################################################################################
# 8. PARE-FEU + FAIL2BAN
#################################################################################

log "8/10 — Pare-feu (ufw) et fail2ban..."

# SSH (22) et Samba (445) uniquement depuis les réseaux privés et Tailscale.
# Si ton PC est sur un autre type de réseau, tu perdras l'accès : l'écran du
# laptop reste le moyen de secours.
sudo ufw default deny incoming >/dev/null
sudo ufw default allow outgoing >/dev/null
for range in "${LAN_RANGES[@]}"; do
    sudo ufw allow from "$range" to any port 22 proto tcp >/dev/null
    sudo ufw allow from "$range" to any port 445 proto tcp >/dev/null
done
sudo ufw allow in on tailscale0 >/dev/null
sudo ufw --force enable >/dev/null

sudo systemctl enable --now fail2ban >/dev/null 2>&1 || warn "fail2ban n'a pas pu être activé"

success "Pare-feu actif (SSH et Samba : réseau local + Tailscale)"

#################################################################################
# 9. TAILSCALE
#################################################################################

if [ "$WITH_TAILSCALE" = "1" ]; then
    log "9/10 — Installation Tailscale..."

    if ! command -v tailscale >/dev/null 2>&1; then
        curl -fsSL https://tailscale.com/install.sh | sh
    fi
    sudo systemctl enable --now tailscaled >/dev/null 2>&1

    if sudo tailscale ip -4 >/dev/null 2>&1; then
        success "Tailscale déjà connecté"
    elif [ -t 0 ]; then
        warn "Tailscale : ouvre l'URL affichée ci-dessous dans un navigateur pour connecter le NAS :"
        sudo tailscale up --qr=false || warn "tailscale up a échoué : relance  sudo tailscale up"
        success "Tailscale connecté"
    else
        warn "Pas de terminal : lance ensuite  sudo tailscale up"
    fi
else
    log "9/10 — Tailscale ignoré (WITH_TAILSCALE=0)"
fi

#################################################################################
# 10. DOCKER (optionnel : WITH_DOCKER=1)
#################################################################################

if [ "$WITH_DOCKER" = "1" ]; then
    log "10/10 — Installation Docker..."

    sudo install -m 0755 -d /etc/apt/keyrings
    curl -fsSL https://download.docker.com/linux/debian/gpg | \
        sudo gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
    sudo chmod a+r /etc/apt/keyrings/docker.gpg

    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
      https://download.docker.com/linux/debian \
      ${VERSION_CODENAME:-trixie} stable" | \
      sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

    sudo apt-get update
    "${APT_GET[@]}" install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # Ton utilisateur (et non root) pourra lancer docker sans sudo après reconnexion
    sudo usermod -aG docker "$NAS_USER"

    success "Docker installé (reconnecte-toi pour utiliser docker sans sudo)"
    warn "Les ports publiés par Docker contournent ufw : ne publie que ce dont tu as besoin."
else
    log "10/10 — Docker ignoré (relance avec WITH_DOCKER=1 pour l'installer)"
fi

#################################################################################
# TERMINÉ
#################################################################################

NAS_IPS="$(ip -4 -o addr show scope global | awk '{print $4}' | cut -d/ -f1 | paste -sd' ' -)"

echo ""
echo "=================================="
echo "  ✓ Setup NAS terminé"
echo "=================================="
echo ""
echo "Adresse(s) IP du NAS : ${NAS_IPS:-aucune (branche un câble Ethernet)}"
echo ""
echo "Prochaines étapes :"
echo "1. Redémarre le NAS (capot, écran et zsh seront pris en compte) : sudo reboot"
echo "2. Dans ta box, réserve cette IP au NAS (bail DHCP statique)"
printf '3. Depuis ton PC Windows : \\\\IP_DU_NAS\\%s  (identifiant : %s)\n' "$SHARE_NAME" "$NAS_USER"
echo "4. Si tu as fourni une clé SSH, teste la connexion par clé, puis relance avec HARDEN_SSH=1"
echo "5. Plus tard, monte l'ancien HDD sur ${NAS_DIR} (ou change le « path » dans /etc/samba/smb.conf)"
echo ""
echo "Commandes utiles :"
echo "  - disks / temps / nasdf   (alias NAS)"
echo "  - sudo smartctl -a /dev/sda   (santé du disque)"
echo "  - sudo ufw status         (pare-feu)"
echo "  - tailscale ip            (IP Tailscale)"
echo ""
echo "Sécurité — variables sensibles :"
echo "→ Crée un fichier ~/.env avec tes clés API, tokens, mots de passe"
echo "→ Charge-le dans ton shell : source ~/.env  (ou ajoute-le dans .zshrc)"
echo "→ Ne commit JAMAIS ce fichier : ajoute .env à ton .gitignore"