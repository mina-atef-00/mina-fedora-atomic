#!/usr/bin/env bash
# shellcheck disable=SC2034
#
# state.sh - Build state shared across Containerfile stages.
#
# The image build is split into one RUN per stage, so anything that must survive
# between stages (build start time, phase counter, COPR manifest) is persisted
# under /var/lib/build-state. final.sh removes that directory before the image
# is finalized.

declare -g GUM_LOG_LEVEL=""
declare -g GUM_LOG_FORMAT=""
declare -g GUM_NO_EMOJI="${GUM_NO_EMOJI:-}"
declare -g _GUM_AVAILABLE=""
declare -g _PHASE_COUNT=0
declare -g _PHASE_TOTAL=""
declare -g _BUILD_STATE_DIR="${_BUILD_STATE_DIR:-/var/lib/build-state}"
declare -g _PHASE_COUNT_FILE="${_BUILD_STATE_DIR}/phase-count"
declare -g _BUILD_START_FILE="${_BUILD_STATE_DIR}/build-start"
declare -g _COPR_LIST_FILE="${_BUILD_STATE_DIR}/copr-list.txt"
declare -g _PHASE_START_TIME=""
declare -g _BUILD_START_TIME=""
declare -g _CURRENT_PHASE="${_CURRENT_PHASE:-unknown}"
declare -g _CURRENT_STEP="${_CURRENT_STEP:-unknown}"
declare -g _ERROR_START_TIME=""
declare -A _WARNING_COUNTS=()
declare -g _COMPLETE_COUNT=0
declare -g _VERBOSE_MODE=""
declare -g _CURRENT_PHASE_NAME=""

ensure_state_dir() {
    mkdir -p "$_BUILD_STATE_DIR"
}

state_init_build_start() {
    ensure_state_dir
    if [[ ! -s "$_BUILD_START_FILE" ]]; then
        date +%s >"$_BUILD_START_FILE"
    fi
}

state_build_start() {
    if [[ -s "$_BUILD_START_FILE" ]]; then
        cat "$_BUILD_START_FILE"
    else
        date +%s
    fi
}

state_read_phase_count() {
    local value=""
    if [[ -s "$_PHASE_COUNT_FILE" ]]; then
        value="$(cat "$_PHASE_COUNT_FILE" 2>/dev/null || true)"
    fi
    if [[ "$value" =~ ^[0-9]+$ ]]; then
        echo "$value"
    else
        echo "0"
    fi
}

state_write_phase_count() {
    ensure_state_dir
    echo "$1" >"$_PHASE_COUNT_FILE"
}

copr_record() {
    local repo="$1"
    ensure_state_dir
    if ! grep -qxF "$repo" "$_COPR_LIST_FILE" 2>/dev/null; then
        printf '%s\n' "$repo" >>"$_COPR_LIST_FILE"
    fi
}
