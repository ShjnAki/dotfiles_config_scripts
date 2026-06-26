################################################################################
#                              # Prerequisites                                 #
################################################################################
- "Prerequisites before running this script:"
- "→ On your local machine: ssh-keygen -t ed25519 -C 'comment'"
- "→ Get your public key: cat ~/.ssh/id_ed25519.pub"
- "→ Then run: SSH_KEY='your-public-key' bash vps_init.sh"
################################################################################
#                              # VPS INIT SCRIPT                               #
################################################################################
# Full setup: Debian + Docker + Portainer + Tailscale + ZSH + Oh My Zsh
- sudo chmod +x vps_init.sh
- Run: bash vps_init.sh
################################################################################
- ZSH: More secure and feature-rich shell.
- Customize Oh My Zsh config to your needs
- Docker & Portainer: Useful for isolating apps / granting restricted access.
- Tailscale: If you want a mesh network across your machines without opening ports. (Consider setting up an exit node)
################################################################################

Oh My ZSH Git:

source $ZSH/oh-my-zsh.sh
# Function to get Git branch
git_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null
}

# Function to check if inside a git repo
is_git_repo() {
  git rev-parse --git-dir 2>/dev/null
}

# Function to check for uncommitted changes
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
# Custom prompt with Git branch and status
autoload -U colors && colors
PROMPT='%{$fg[red]%}%n%{$reset_color%}:%{$fg[yellow]%}%~%{$reset_color%}%{$fg[cyan]%}$(git_status)%{$reset_color%}%%'
# Save and restore current directory
setopt AUTO_PUSHD
DIRSTACKSIZE=20
export LAST_DIR_FILE="$HOME/.last_zsh_dir"

# Save current directory on every change
chpwd() {
  pwd > "$LAST_DIR_FILE"
}

# Restore directory on shell startup
if [ -f "$LAST_DIR_FILE" ]; then
  cd "$(cat "$LAST_DIR_FILE")" 2>/dev/null
fi

################################################################################