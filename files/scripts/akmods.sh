#!/usr/bin/env bash
set -oue pipefail

source "/ctx/files/scripts/lib.sh"

log_init

start_phase "Kernel Modules"

log "INFO" "Kernel Modules (Akmods)..."

# Kernel version of the target image, not of the build host (containers share
# the host kernel, so `uname -r` reports the CI runner kernel and is wrong).
KERNEL_VERSION="$(rpm -q --qf '%{VERSION}-%{RELEASE}.%{ARCH}\n' kernel | sort -V | tail -1)"
log "INFO" "Target kernel version: ${KERNEL_VERSION}"

# Enable RPM Fusion (required for akmods and multimedia packages on all hosts)
log "INFO" "Enabling RPM Fusion repositories..."
dnf5 install -y "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm" --quiet
dnf5 install -y "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm" --quiet

# Debug info
log "INFO" "Checking /tmp/akmods-nvidia contents..."
ls -la /tmp/akmods-nvidia/ 2>/dev/null || log "WARN" "akmods-nvidia directory not found"

# Install common akmods (v4l2loopback, ublue-os-addons)
if [ -d "/tmp/akmods-common" ]; then
  log "INFO" "Installing common akmods..."

  if [ -d "/tmp/akmods-common/ublue-os" ]; then
    dnf5 install -y --quiet /tmp/akmods-common/ublue-os/ublue-os-akmods*.rpm
  fi

  if [ -d "/tmp/akmods-common/kmods" ]; then
    # Install the userspace package first (required dependency). It is not
    # fatal on its own: the kernel module below is what actually matters.
    dnf5 install -y --quiet v4l2loopback || log "WARN" "v4l2loopback userspace package was not installed"
    dnf5 install -y --quiet /tmp/akmods-common/kmods/kmod-v4l2loopback*.rpm
  fi
else
  log "WARN" "Common akmods directory not found at /tmp/akmods-common"
fi

# Install NVIDIA kernel modules and userspace drivers for ASUS profile
if [[ "$HOST_PROFILE" == "asus" ]]; then
  log "INFO" "Installing NVIDIA drivers..."

  if [ -d "/tmp/akmods-nvidia" ]; then
    log "INFO" "Installing NVIDIA kernel modules..."

    if [ -d "/tmp/akmods-nvidia/ublue-os" ]; then
      log "INFO" "Installing ublue-os-nvidia-addons..."
      ls -la /tmp/akmods-nvidia/ublue-os/
      dnf5 install -y --quiet /tmp/akmods-nvidia/ublue-os/ublue-os-nvidia*.rpm
    fi

    if [ -d "/tmp/akmods-nvidia/kmods" ]; then
      log "INFO" "Installing kmod-nvidia packages..."
      ls -la /tmp/akmods-nvidia/kmods/
      dnf5 install -y --quiet /tmp/akmods-nvidia/kmods/kmod-nvidia*.rpm
    fi

    # Verify NVIDIA modules are installed for the target kernel
    NVIDIA_MODULE_DIR="/usr/lib/modules/${KERNEL_VERSION}/extra/nvidia"

    if [ -d "$NVIDIA_MODULE_DIR" ]; then
      log "INFO" "Checking NVIDIA kernel modules in ${NVIDIA_MODULE_DIR}..."
      ls -la "${NVIDIA_MODULE_DIR}/"

      REQUIRED_MODULES="nvidia nvidia-drm nvidia-modeset nvidia-peermem nvidia-uvm"
      MISSING_MODULES=""

      for mod in $REQUIRED_MODULES; do
        if [ ! -f "${NVIDIA_MODULE_DIR}/${mod}.ko.xz" ]; then
          MISSING_MODULES="${MISSING_MODULES} ${mod}"
        fi
      done

      if [ -z "$MISSING_MODULES" ]; then
        log "INFO" "All NVIDIA kernel modules verified for kernel ${KERNEL_VERSION}"
      else
        log "WARN" "Missing NVIDIA kernel modules:${MISSING_MODULES}"
        log "WARN" "NVIDIA support may not work on first boot - modules will be built by akmods-dkms on boot"
      fi
    else
      log "WARN" "NVIDIA kernel module directory not found at ${NVIDIA_MODULE_DIR}"
      log "WARN" "Checking all module directories..."
      find /usr/lib/modules -name "nvidia*.ko*" 2>/dev/null || log "WARN" "No nvidia modules found anywhere"
      log "WARN" "NVIDIA support may not work on first boot - modules will be built by akmods-dkms on boot"
    fi
  else
    log "WARN" "NVIDIA akmods directory not found at /tmp/akmods-nvidia"
  fi

  # Install NVIDIA userspace drivers
  dnf_install \
    nvidia-driver \
    nvidia-driver-cuda \
    nvidia-driver-libs \
    nvidia-modprobe \
    nvidia-persistenced \
    nvidia-settings \
    libnvidia-fbc \
    libva-nvidia-driver

  # NVIDIA Container Toolkit: provides nvidia-ctk, which generates the CDI
  # spec used by nvctk-cdi.service so containers can access the GPU.
  log "INFO" "Installing NVIDIA Container Toolkit..."
  curl -fsSL --retry 3 https://nvidia.github.io/libnvidia-container/gpgkey -o /tmp/nvidia-container-toolkit.gpgkey
  rpm --import /tmp/nvidia-container-toolkit.gpgkey
  rm -f /tmp/nvidia-container-toolkit.gpgkey
  cat >/etc/yum.repos.d/nvidia-container-toolkit.repo <<'EOF'
[nvidia-container-toolkit]
name=nvidia-container-toolkit
baseurl=https://nvidia.github.io/libnvidia-container/stable/rpm/$basearch
repo_gpgcheck=1
gpgcheck=0
enabled=1
gpgkey=https://nvidia.github.io/libnvidia-container/gpgkey
EOF
  dnf_install nvidia-container-toolkit
else
  log "INFO" "Profile is not 'asus', skipping NVIDIA drivers"
fi

# The akmods RPMs are only needed during the build.
rm -rf /tmp/akmods-common /tmp/akmods-nvidia

log "INFO" "Kernel Modules: Complete"

end_phase
