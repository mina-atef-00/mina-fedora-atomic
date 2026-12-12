# Multi-Stage Container Architecture for Mina's Fedora Atomic
# Stages organized by change frequency for optimal caching

# ============================================================================
# Global build arguments (single source of truth for the Fedora version)
# ============================================================================
ARG FEDORA_VERSION=45
ARG BASE_IMAGE=ghcr.io/ublue-os/base-main:${FEDORA_VERSION}
ARG AKMODS_IMAGE=ghcr.io/ublue-os/akmods:main-${FEDORA_VERSION}
ARG AKMODS_NVIDIA_IMAGE=ghcr.io/ublue-os/akmods-nvidia-open:main-${FEDORA_VERSION}

# ============================================================================
# STAGE 0: BUILD CONTEXT
# ============================================================================
FROM scratch AS ctx
COPY files /files

# ============================================================================
# STAGE 1: BASE SETUP
# Base OS + cleanup + environment prep
# ============================================================================
FROM ${BASE_IMAGE} AS base

FROM base AS setup
ARG HOST_PROFILE
ARG IMAGE_NAME
ARG BASE_IMAGE
ENV HOST_PROFILE="${HOST_PROFILE}" \
    IMAGE_NAME="${IMAGE_NAME}" \
    BASE_IMAGE="${BASE_IMAGE}"
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/base.sh /ctx/files/scripts/base.sh
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/base.sh

# ============================================================================
# STAGE 2: KERNEL MODULES (Akmods)
# Common + NVIDIA (conditional on profile)
# NOTE: These tags must match the kernel version in base-main:45
# Check https://github.com/ublue-os/akmods/pkgs/container/akmods for available tags
# ============================================================================
FROM ${AKMODS_IMAGE} AS akmods-common
FROM ${AKMODS_NVIDIA_IMAGE} AS akmods-nvidia

FROM setup AS akmods
COPY --from=akmods-common /rpms /tmp/akmods-common
COPY --from=akmods-nvidia /rpms /tmp/akmods-nvidia
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/akmods.sh /ctx/files/scripts/akmods.sh
ARG HOST_PROFILE
ENV HOST_PROFILE="${HOST_PROFILE}"
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    /ctx/files/scripts/akmods.sh

# ============================================================================
# STAGE 3: CORE DESKTOP + FILESYSTEMS + NETWORKING
# Includes RPM Fusion and the Dux COPR
# ============================================================================
FROM akmods AS core
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/core.sh /ctx/files/scripts/core.sh
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/core.sh

# ============================================================================
# STAGE 4: MULTIMEDIA + CODECS + EDITORS + GIT
# Uses RPM Fusion already enabled in the akmods stage
# ============================================================================
FROM core AS media
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/media.sh /ctx/files/scripts/media.sh
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/media.sh

# ============================================================================
# STAGE 5: CLI TOOLS + GUI UTILITIES
# Enables remaining COPRs and Terra, stores the COPR list for cleanup
# ============================================================================
FROM media AS apps
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/apps.sh /ctx/files/scripts/apps.sh
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/apps.sh

# ============================================================================
# STAGE 6: HARDWARE PROFILE
# Profile-specific packages, configurations, systemd services
# ============================================================================
FROM apps AS profile
COPY --from=ctx /files /ctx/files
ARG HOST_PROFILE
ARG IMAGE_NAME
ENV HOST_PROFILE="${HOST_PROFILE}" \
    IMAGE_NAME="${IMAGE_NAME}"
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/profile.sh

# ============================================================================
# STAGE 7: THEMING
# Fonts, themes, visual customization
# ============================================================================
FROM profile AS theme
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/theme.sh /ctx/files/scripts/theme.sh
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/theme.sh

# ============================================================================
# STAGE 8: VERIFICATION
# Fail the build if any required package, command or unit is missing
# ============================================================================
FROM theme AS verify
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/verify.sh /ctx/files/scripts/verify.sh
ARG HOST_PROFILE
ENV HOST_PROFILE="${HOST_PROFILE}"
RUN --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/verify.sh

# ============================================================================
# STAGE 9: FINALIZATION
# Cleanup, validation, and final setup
# ============================================================================
FROM verify AS final
COPY --from=ctx /files/scripts/lib.sh /ctx/files/scripts/lib.sh
COPY --from=ctx /files/scripts/lib /ctx/files/scripts/lib
COPY --from=ctx /files/scripts/final.sh /ctx/files/scripts/final.sh
ARG HOST_PROFILE
ARG IMAGE_NAME
ENV HOST_PROFILE="${HOST_PROFILE}" \
    IMAGE_NAME="${IMAGE_NAME}"
RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    /ctx/files/scripts/final.sh

# Final validation
RUN bootc container lint
