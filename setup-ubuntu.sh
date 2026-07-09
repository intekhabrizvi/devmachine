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
  apt-transport-https \
  software-properties-common \
  build-essential

# ---------- 2. NVM + Node.js + npm ----------
log "Installing NVM ${NVM_VERSION}"
curl -o- "https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh" | bash

# Make nvm available in this script's current shell
export NVM_DIR="$HOME/.nvm"
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"

log "Installing latest LTS Node.js (npm comes bundled with it)"
nvm install $NODE_LTS
nvm use $NODE_LTS
nvm alias default $NODE_LTS

# ---------- 3. Docker Engine + Docker Compose plugin ----------
log "Removing any conflicting old Docker packages"
for pkg in docker.io docker-doc docker-compose docker-compose-v2 podman-docker containerd runc; do
  sudo apt-get remove -y "$pkg" 2>/dev/null || true
done

log "Adding Docker's official GPG key and apt repository"
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")"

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

# ---------- 4. Visual Studio Code ----------
log "Adding Microsoft's GPG key and VS Code apt repository"
sudo install -m 0755 -d /etc/apt/keyrings
wget -qO- https://packages.microsoft.com/keys/microsoft.asc | \
  gpg --dearmor | sudo tee /etc/apt/keyrings/packages.microsoft.gpg > /dev/null
sudo chmod a+r /etc/apt/keyrings/packages.microsoft.gpg

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/packages.microsoft.gpg] https://packages.microsoft.com/repos/code stable main" | \
  sudo tee /etc/apt/sources.list.d/vscode.list > /dev/null

sudo apt-get update
log "Installing Visual Studio Code"
sudo apt-get install -y code

# ---------- 5. Google Chrome ----------
log "Downloading and installing Google Chrome"
TMP_DEB="$(mktemp --suffix=.deb)"
wget -q --show-progress -O "$TMP_DEB" https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
sudo apt-get install -y "$TMP_DEB"
rm -f "$TMP_DEB"

# ---------- 6. summary ----------
log "Installation complete. Versions installed:"
echo "nvm:            $(nvm --version 2>/dev/null || echo 'see new terminal')"
echo "node:           $(node --version 2>/dev/null || echo 'see new terminal')"
echo "npm:            $(npm --version 2>/dev/null || echo 'see new terminal')"
echo "docker:         $(docker --version 2>/dev/null || echo 'see new terminal')"
echo "docker compose: $(docker compose version 2>/dev/null || echo 'see new terminal')"
echo "code:           $(code --version 2>/dev/null | head -1 || echo 'see new terminal')"
echo "google-chrome:  $(google-chrome --version 2>/dev/null || echo 'see new terminal')"

warn "IMPORTANT: log out and back in (or reboot) for the docker group membership to take effect."
warn "Also open a NEW terminal (or run 'source ~/.bashrc') so 'nvm', 'node' and 'npm' are on your PATH."
