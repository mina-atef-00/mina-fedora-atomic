#!/usr/bin/env bash
set -oue pipefail

source "/ctx/files/scripts/lib.sh"

log_init

start_phase "CLI & GUI Apps"

section "STAGE 5: CLI Tools + GUI Utilities"

# Enable COPR repositories needed for this layer
log "INFO" "Enabling COPR repositories..."
COPRS=(
  "lihaohong/yazi"
  "lilay/tealdeer"
  "lilay/topgrade"
)

for repo in "${COPRS[@]}"; do
  copr_enable "$repo"
done

PKGS=(
  # CLI Tools
  "eza"
  "bat"
  "ripgrep"
  "fd-find"
  "zoxide"
  "inxi"
  "bottom"
  "tealdeer"
  "du-dust"
  "fastfetch"
  "starship"
  "fish"
  "topgrade"
  "yazi"
  "chezmoi"
  "lazygit"
  "udiskie"
  "evtest"
  "wev"
  "age"
  "wlr-randr"
  "wtype"
  "ShellCheck"
  "xset"
  "podman-compose"
  "yt-dlp"

  # GUI Utilities
  "kitty"
  "dux-files"
  "qalculate-gtk"
  "sox"
  "v4l-utils"
  "qalculate"
  "swappy"
  "gnome-disk-utility"
  "baobab"
  "seahorse"
  "loupe"
  "mpv"
  "@virtualization"
)

# `procs` is not packaged for Fedora 45 and has no F45 COPR, so it is not in
# the list above.

dnf_install "${PKGS[@]}"

# starship and bottom have current Fedora 45 builds in Terra; the atim COPRs
# only serve stale fc44 packages.
log "INFO" "Installing starship and bottom from Terra..."
dnf5 install -y --nogpgcheck \
  --repofrompath "terra,https://repos.fyralabs.com/terra$(rpm -E %fedora)" \
  terra-release terra-gpg-keys
dnf5 install -y --repo=terra --setopt=install_weak_deps=False starship bottom
dnf5 remove -y terra-release terra-gpg-keys

# Set default shell to Fish
if [ -f /etc/default/useradd ]; then
  sed -i 's|SHELL=/bin/bash|SHELL=/usr/bin/fish|' /etc/default/useradd
fi

log "INFO" "CLI Tools & GUI Utilities: Complete"

end_phase
