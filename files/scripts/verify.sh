#!/usr/bin/env bash
set -oue pipefail

source "/ctx/files/scripts/lib.sh"

log_init

start_phase "Verification"

log "INFO" "Verifying the image contents..."

REQUIRED_PKGS=(
  "fish"
  "kitty"
  "dux-files"
  "yazi"
  "tealdeer"
  "starship"
  "bottom"
  "topgrade"
  "eza"
  "mpv"
  "niri"
  "DankMaterialShell"
  "dux-greeter"
  "greetd"
  "gum"
  "lazygit"
  "udiskie"
)

REQUIRED_CMDS=(
  "fish"
  "kitty"
  "dfiles"
  "yazi"
  "tldr"
  "starship"
  "btm"
  "topgrade"
  "eza"
  "mpv"
  "niri"
  "dms"
  "dms-greeter"
  "lazygit"
  "udiskie"
)

if [[ "${HOST_PROFILE:-}" == "asus" ]]; then
  REQUIRED_PKGS+=("nvidia-container-toolkit")
  REQUIRED_CMDS+=("nvidia-ctk")
fi

MISSING_PKGS=()
for pkg in "${REQUIRED_PKGS[@]}"; do
  rpm -q "$pkg" >/dev/null 2>&1 || MISSING_PKGS+=("$pkg")
done

MISSING_CMDS=()
for cmd in "${REQUIRED_CMDS[@]}"; do
  command -v "$cmd" >/dev/null 2>&1 || MISSING_CMDS+=("$cmd")
done

if ((${#MISSING_PKGS[@]} > 0)); then
  die "Missing required packages: ${MISSING_PKGS[*]}"
fi

if ((${#MISSING_CMDS[@]} > 0)); then
  die "Missing required commands: ${MISSING_CMDS[*]}"
fi

# Fish is the configured login shell; make sure the RPM actually registered it.
if ! grep -qx '/usr/bin/fish' /etc/shells; then
  die "/usr/bin/fish is not listed in /etc/shells"
fi

[[ -f /usr/lib/systemd/user/udiskie.service ]] || die "Expected user unit missing: /usr/lib/systemd/user/udiskie.service"

for conf in \
  /etc/skel/.config/kitty/dank-tabs.conf \
  /etc/skel/.config/kitty/dank-theme.conf; do
  [[ -f "$conf" ]] || die "Expected skel file missing: $conf"
done

log "INFO" "Verification passed"

end_phase
