#!/usr/bin/env bash
#
# setup-ubuntu.sh
# Fresh-install bootstrap for Ubuntu 26.04 LTS (Resolute Raccoon) desktop.
# Installs: NVM + Node.js/npm, Docker Engine + Docker Compose plugin,
#           Visual Studio Code, Google Chrome.
#
# Usage:  ./setup-ubuntu.sh
# Do NOT run this with sudo — it calls sudo itself where needed.

set -euo pipefail

# ---------- helpers ----------
log()  { printf '\n\033[1;32m==> %s\033[0m\n' "$1"; }
warn() { printf '\n\033[1;33m!! %s\033[0m\n' "$1"; }

if [[ $EUID -eq 0 ]]; then
  warn "Please run this script as your normal user, not root/sudo. Exiting."
  exit 1
fi

NVM_VERSION="v0.40.5"   # latest nvm release as of writing
NODE_LTS="--lts"        # installs latest active LTS Node line

# ---------- 1. base system update + prerequisites ----------
log "Updating package lists and upgrading existing packages"
sudo apt-get update
sudo apt-get upgrade -y

log "Installing prerequisite packages"
sudo apt-get install -y \
  ca-certificates \
  curl \
  wget \
  git \
  gnupg \
  lsb-release \
  filezilla \
  apt-transport-https \
  software-properties-common \
  build-essential \
  openssh-client

# ---------- 2. Git identity (interactive) ----------
log "Configuring git global identity"

EXISTING_NAME="$(git config --global user.name 2>/dev/null || true)"
EXISTING_EMAIL="$(git config --global user.email 2>/dev/null || true)"

KEEP_EXISTING="n"
if [[ -n "$EXISTING_NAME" && -n "$EXISTING_EMAIL" ]]; then
  echo "Git is already configured as: ${EXISTING_NAME} <${EXISTING_EMAIL}>"
  read -rp "Keep this configuration? [Y/n] " REPLY
  REPLY="${REPLY:-Y}"
  [[ "$REPLY" =~ ^[Yy] ]] && KEEP_EXISTING="y"
fi

if [[ "$KEEP_EXISTING" != "y" ]]; then
  echo "Configuring git, e.g.:"
  echo '  git config --global user.name "Your Name"'
  echo '  git config --global user.email "you@example.com"'
  echo

  GIT_NAME=""
  while [[ -z "$GIT_NAME" ]]; do
    read -rp "Your Name: " GIT_NAME
    [[ -z "$GIT_NAME" ]] && warn "Name can't be empty."
  done

  GIT_EMAIL=""
  while [[ -z "$GIT_EMAIL" ]]; do
    read -rp "you@example.com: " GIT_EMAIL
    if [[ -z "$GIT_EMAIL" ]]; then
      warn "Email can't be empty."
    elif [[ ! "$GIT_EMAIL" =~ ^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$ ]]; then
      warn "That doesn't look like a valid email address — try again."
      GIT_EMAIL=""
    fi
  done

  git config --global user.name "$GIT_NAME"
  git config --global user.email "$GIT_EMAIL"
  log "Git configured as: ${GIT_NAME} <${GIT_EMAIL}>"
fi

# ---------- 3. NVM + Node.js + npm ----------
export NVM_DIR="$HOME/.nvm"

if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  log "NVM already installed at ${NVM_DIR} — skipping NVM install"
else
  log "Installing NVM ${NVM_VERSION}"
  curl -o- "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" | bash
fi

# nvm's own scripts reference some variables (e.g. PROVIDED_VERSION) without
# a safe default, so they crash with "unbound variable" under `set -u` when
# only --lts is passed. Temporarily relax nounset just for this block.
set +u
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

shopt -s nullglob
existing_node_versions=("$NVM_DIR"/versions/node/*/)
shopt -u nullglob

if [[ ${#existing_node_versions[@]} -gt 0 ]]; then
  log "A Node.js version is already installed via nvm ($(nvm current 2>/dev/null)) — skipping install"
  nvm use $NODE_LTS 2>/dev/null || nvm use default 2>/dev/null || true
else
  log "Installing latest LTS Node.js (npm comes bundled with it)"
  nvm install $NODE_LTS
  nvm use $NODE_LTS
fi
# Note: `nvm install --lts` already sets the "default" alias to the latest
# LTS automatically; `nvm alias default --lts` is not valid nvm syntax.
set -u

# ---------- 4. Docker Engine + Docker Compose plugin ----------
log "Removing any conflicting old Docker packages"
for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
  sudo apt-get remove -y "$pkg" 2>/dev/null || true
done

log "Adding Docker's official GPG key and apt repository"
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-${VERSION_CODENAME:-noble}}")"

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  ${CODENAME} stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

log "Updating apt with Docker's repository (codename: ${CODENAME})"
if ! sudo apt-get update; then
  warn "Docker has no packages yet for '${CODENAME}' — falling back to 'noble' (24.04 LTS) packages, which are compatible."
  sudo sed -i "s/${CODENAME} stable/noble stable/" /etc/apt/sources.list.d/docker.list
  sudo apt-get update
fi

log "Installing Docker Engine, CLI, containerd and the Compose plugin"
sudo apt-get install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

log "Adding $USER to the docker group (run Docker without sudo)"
sudo groupadd docker 2>/dev/null || true
sudo usermod -aG docker "$USER"

sudo systemctl enable docker.service
sudo systemctl enable containerd.service

# ---------- 5. Visual Studio Code ----------
log "Installing Microsoft's GPG signing key"
sudo apt-get install -y wget gpg
wget -qO- https://packages.microsoft.com/keys/microsoft.asc | \
  sudo gpg --dearmor -o /usr/share/keyrings/microsoft.gpg

log "Adding the VS Code apt repository (deb822 format)"
sudo tee /etc/apt/sources.list.d/vscode.sources > /dev/null <<'EOF'
Types: deb
URIs: https://packages.microsoft.com/repos/code
Suites: stable
Components: main
Architectures: amd64,arm64,armhf
Signed-By: /usr/share/keyrings/microsoft.gpg
EOF

sudo apt-get update
log "Installing Visual Studio Code"
sudo apt-get install -y code

# ---------- 6. Google Chrome ----------
log "Downloading and installing Google Chrome"
TMP_DEB="$(mktemp --suffix=.deb)"
wget -q --show-progress -O "$TMP_DEB" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
sudo apt-get install -y "$TMP_DEB"
rm -f "$TMP_DEB"

# ---------- 7. SSH key (passwordless, ed25519, default ~/.ssh location) ----------
SSH_KEY="$HOME/.ssh/id_ed25519"
if [[ -f "$SSH_KEY" ]]; then
  log "SSH key already exists at ${SSH_KEY} — skipping generation"
else
  log "Generating a passwordless ed25519 SSH key at ${SSH_KEY}"
  mkdir -p "$HOME/.ssh"
  chmod 700 "$HOME/.ssh"
  ssh-keygen -t ed25519 -f "$SSH_KEY" -N "" -C "${USER}@$(hostname)"
  chmod 600 "$SSH_KEY"
  chmod 644 "${SSH_KEY}.pub"
fi

# ---------- 8. summary ----------
log "Installation complete. Versions installed:"
echo "nvm:            $(nvm --version 2>/dev/null || echo 'see new terminal')"
echo "node:           $(node --version 2>/dev/null || echo 'see new terminal')"
echo "npm:            $(npm --version 2>/dev/null || echo 'see new terminal')"
echo "docker:         $(docker --version 2>/dev/null || echo 'see new terminal')"
echo "docker compose: $(docker compose version 2>/dev/null || echo 'see new terminal')"
echo "code:           $(code --version 2>/dev/null | head -1 || echo 'see new terminal')"
echo "google-chrome:  $(google-chrome --version 2>/dev/null || echo 'see new terminal')"
echo "ssh key:        ${SSH_KEY}.pub"
echo "git identity:   $(git config --global user.name 2>/dev/null || echo 'not set') <$(git config --global user.email 2>/dev/null || echo 'not set')>"

warn "IMPORTANT: log out and back in (or reboot) for the docker group membership to take effect."
warn "Also open a NEW terminal (or run 'source ~/.bashrc') so 'nvm', 'node' and 'npm' are on your PATH."
warn "Note: the SSH key has no passphrase, so anyone with access to your account can use it as-is. That's convenient for automation, but if the machine is shared or portable, consider adding a passphrase later with: ssh-keygen -p -f ${SSH_KEY}"
echo
echo "Your public key (copy this to GitHub/GitLab/servers as needed):"
cat "${SSH_KEY}.pub"