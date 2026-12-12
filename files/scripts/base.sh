#!/usr/bin/env bash
set -oue pipefail

source "/ctx/files/scripts/lib.sh"

log_init

echo ""
echo "=========================================="
echo " MINA FEDORA ATOMIC BUILD"
echo " Profile: ${HOST_PROFILE:-default}"
echo " Image: ${IMAGE_NAME:-mina-fedora-atomic}"
echo "=========================================="
echo ""

install_gum() {
    echo ">>> Installing gum for enhanced logging..."
    if dnf5 install -y gum; then
        echo ">>> Gum installed successfully!"
        return 0
    else
        echo ">>> Gum installation failed, using fallback mode"
        export GUM_NO_EMOJI=1
        return 1
    fi
}

if command -v gum &>/dev/null; then
    echo ">>> Gum already installed"
else
    install_gum || true
fi

gum_status="NOT AVAILABLE"
command -v gum &>/dev/null && gum_status="AVAILABLE"
echo ""
echo ">>> Gum availability: $gum_status"
echo ""

print_header \
  "${IMAGE_NAME:-mina-fedora-atomic}" \
  "${HOST_PROFILE:-default}" \
  "${BASE_IMAGE:-ghcr.io/ublue-os/base-main:45}"

start_phase "Base Setup"

log "INFO" "Base Setup..."

# Pre-cleanup
log "INFO" "Performing pre-build cleanup..."
dnf5 clean all
rm -rf /usr/share/backgrounds/fedora-workstation
rm -rf /usr/share/backgrounds/f*

# Environment preparation
log "INFO" "Preparing OS environment..."
mkdir -vp /var/roothome
chmod 700 /var/roothome
mkdir -vp /var/lib/alternatives
mkdir -vp /etc/environment.d

log "INFO" "Base Setup: Complete"

end_phase
