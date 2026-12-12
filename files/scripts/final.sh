#!/usr/bin/env bash
set -oue pipefail

source "/ctx/files/scripts/lib.sh"

log_init

start_phase "Finalization"

log "INFO" "Finalization..."

# Remove unwanted packages
REMOVE_PKGS=(
  "firefox"
  "firefox-langpacks"
  "toolbox"
  "console-login-helper-messages"
  "gnome-tour"
  "gnome-software"
  "swaylock"
  "waybar"
  "fuzzel"
  "alacritty"
  "nodejs"
  "nodejs-docs"
  "nodejs-full-i18n"
  "rpmfusion-free-release"
  "rpmfusion-nonfree-release"
)

log "INFO" "Removing unwanted packages..."
PACKAGES_BEFORE=$(rpm -qa | wc -l)
dnf5 remove -y "${REMOVE_PKGS[@]}" 2>/dev/null || true
PACKAGES_AFTER=$(rpm -qa | wc -l)
PACKAGES_REMOVED=$((PACKAGES_BEFORE - PACKAGES_AFTER))
if [[ $PACKAGES_REMOVED -lt 0 ]]; then
    PACKAGES_REMOVED=0
fi

# Disable build-time repositories to keep the runtime clean.
log "INFO" "Disabling build-time repositories..."
copr_disable_all
rm -f /etc/yum.repos.d/nvidia-container-toolkit.repo
dnf5 remove -y terra-release terra-gpg-keys 2>/dev/null || true

ENABLED_COPRS="$(grep -l '^enabled=1' /etc/yum.repos.d/_copr:*.repo 2>/dev/null || true)"
if [[ -n "$ENABLED_COPRS" ]]; then
  die "COPR repositories are still enabled in the final image: ${ENABLED_COPRS}"
fi
if [[ -e /usr/share/dnf5/repos.d/terra.repo ]]; then
  die "Terra repository was not removed from the final image"
fi

# Setup Flathub
log "INFO" "Adding Flathub repository..."
curl --retry 3 -Lo /etc/flatpak/remotes.d/flathub.flatpakrepo https://dl.flathub.org/repo/flathub.flatpakrepo

# Package manager cleanup
log "INFO" "Cleaning DNF artifacts..."
dnf5 clean all
rm -rf /var/lib/dnf
rm -rf /var/cache/dnf
rm -rf /var/cache/libdnf5

# UI debloat - Remove clutter from Application Menu
log "INFO" "Removing clutter from Application Menu..."
REMOVE_DESKTOP_FILES=(
  "byobu"
  "nvim"
  "btop"
  "echomixer"
  "envy24control"
  "hdajackretask"
  "hdspmixer"
  "hdspconf"
  "htop"
  "hwmixvolume"
  "nvtop"
  "cmake-gui"
  "fish"
)

for file in "${REMOVE_DESKTOP_FILES[@]}"; do
  rm -vf "/usr/share/applications/${file}.desktop" 2>/dev/null || true
done

# Filesystem minimization
log "INFO" "Removing unused system files..."
rm -rf /usr/share/doc

# Remove Skel fluff
rm -rvf /etc/skel/.mozilla 2>/dev/null || true
rm -rvf /etc/skel/.config/user-tmpfiles.d 2>/dev/null || true

# Boot cleanup
log "INFO" "Sanitizing /boot..."
# shellcheck disable=SC2114,SC2115
rm -rf /boot/*
mkdir -p /boot

# Var cleanup
log "INFO" "Sanitizing /var..."
rm -rf /var/lib/alternatives
rm -rf /var/lib/freeipmi
rm -rf /var/lib/greetd
rm -rf /var/lib/AccountsService
rm -rf /var/lib/iscsi
rm -rf /var/lib/papirus-folders

# General cleanup
rm -rf /var/log/*
mkdir -p /var/log/journal

# Tmp cleanup
log "INFO" "Cleaning temporary directories..."
rm -rf /var/tmp/*
chmod 1777 /var/tmp
rm -rf /tmp/*

# Remove the build context copied into the profile stage
rm -rf /ctx

# Fix systemd service permissions BEFORE dracut to avoid warnings
log "INFO" "Fixing systemd service permissions..."
find /usr/lib/systemd/system -type f -name "*.service" -exec chmod 644 {} + 2>/dev/null || true

# Rebuild the initramfs in the ostree/bootc location. dracut's default output
# is /boot, which bootc ignores and container lint flags as non-empty.
KERNEL_VERSION="$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel | sort -V | tail -1)"
if command -v dracut &>/dev/null; then
  log "INFO" "Rebuilding initramfs for ${KERNEL_VERSION}..."
  mkdir -p "/usr/lib/modules/${KERNEL_VERSION}"
  dracut --force --no-hostonly --kver "${KERNEL_VERSION}" \
    "/usr/lib/modules/${KERNEL_VERSION}/initramfs.img" || die "Initramfs generation failed - build aborted"
fi
if [[ -n "$(ls -A /boot 2>/dev/null)" ]]; then
  die "/boot is not empty after initramfs generation"
fi

log "INFO" "Finalization: Complete"
log "INFO" "Build finished successfully for image: ${IMAGE_NAME}"
log "INFO" "Profile: ${HOST_PROFILE}"

end_phase

# Metrics are collected after end_phase (which writes the phase counter) and
# before removing build state.
DURATION="$(get_build_duration)"
IMAGE_SIZE="$(du -sh /usr 2>/dev/null | cut -f1 || echo unknown)"
PACKAGES_TOTAL="$(rpm -qa | wc -l)"
DATE_STR="$(date +%Y%m%d)"

# Runtime-only directories are recreated at boot; empty them so container lint
# does not complain about stale build state.
find /run -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true
rm -rf /var/lib/build-state

# Note: image size is a proxy (du -sh /usr); the final container size is not
# available inside the build. Stages counts the image build stages.
print_footer \
    "success" \
    "${DURATION}" \
    "${IMAGE_SIZE}" \
    "9" \
    "${PACKAGES_TOTAL}" \
    "${PACKAGES_REMOVED}" \
    "latest" \
    "latest.${DATE_STR}" \
    "${DATE_STR}"
