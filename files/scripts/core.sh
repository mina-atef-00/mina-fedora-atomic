#!/usr/bin/env bash
set -oue pipefail

source "/ctx/files/scripts/lib.sh"

log_init

start_phase "Core Desktop"

section "STAGE 3: Core Desktop + Filesystems + Networking"

# Note: RPM Fusion already enabled in the akmods stage for NVIDIA support

# Enable COPR repositories needed for this layer
log "INFO" "Enabling COPR repositories..."
copr_enable duxlabs/dux-repo

PKGS=(
  # Core Desktop
  "niri"
  "libdwarf"
  "DankMaterialShell"
  "greetd"
  "dux-greeter"
  "qt5ct"
  "qt6ct"
  "power-profiles-daemon"
  "cava"
  "adw-gtk3-theme"
  "papirus-icon-theme"
  "breeze-cursor-theme"
  "xwayland-satellite"
  "xdg-desktop-portal-gnome"
  "xdg-terminal-exec"
  "xdg-user-dirs"

  # Filesystems/Backends
  "gnome-keyring"
  "gnome-keyring-pam"
  "gvfs"
  "gvfs-fuse"
  "fuse-libs"
  "fuse3-libs"
  "gvfs-gphoto2"
  "gvfs-goa"
  "gvfs-mtp"
  "gvfs-smb"
  "seatd"
  "cabextract"
  "fontconfig"
  "xorg-x11-font-utils"
  "greetd-selinux"
  "p7zip"
  "p7zip-plugins"
  "unrar"
  "android-tools"

  # Networking
  "vpnc"
  "openssh-askpass"
  "openconnect"
  "bluez-tools"
  "firewall-config"
)

dnf_install "${PKGS[@]}"

log "INFO" "Core Desktop: Complete"

end_phase
