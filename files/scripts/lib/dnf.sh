#!/usr/bin/env bash
#
# dnf.sh - Package and repository helpers.
#
# All installs fail loudly: a missing package or a broken repository must abort
# the build instead of producing an image with a half-empty package set.

filter_dnf_output() {
    local line
    local complete_shown=0
    _COMPLETE_COUNT=0

    while IFS= read -r line; do
        if [[ "$line" =~ ^\[ ]]; then
            continue
        fi
        if [[ "$line" == *"Copying blob"* ]]; then
            continue
        fi
        if [[ "$line" == *"Writing manifest"* ]]; then
            continue
        fi
        if [[ "$line" =~ ^[0-9]+%\ \| ]]; then
            continue
        fi
        if [[ "$line" == *"KiB/s"* ]]; then
            continue
        fi
        if [[ "$line" == *"Complete!"* ]]; then
            ((_COMPLETE_COUNT++)) || true
            if [[ $complete_shown -eq 0 ]]; then
                echo "$line"
                complete_shown=1
            fi
            continue
        fi
        echo "$line"
    done

    if [[ $_COMPLETE_COUNT -gt 1 ]]; then
        log_item "✅" "$((_COMPLETE_COUNT - 1)) additional completions suppressed" 1
    fi
}

dnf_install() {
    local output
    if ! output=$(dnf5 install -y "$@" --quiet 2>&1); then
        printf '%s\n' "$output" | filter_dnf_output
        log_error "dnf5 install failed for: $*"
        return 1
    fi
    printf '%s\n' "$output" | filter_dnf_output
}

dnf_remove() {
    local output
    if ! output=$(dnf5 remove -y "$@" --quiet 2>&1); then
        printf '%s\n' "$output" | filter_dnf_output
        log_warn "dnf5 remove failed for: $*"
        return 1
    fi
    printf '%s\n' "$output" | filter_dnf_output
}

copr_enable() {
    local repo="$1"
    local output
    if ! output=$(dnf5 -y copr enable "$repo" 2>&1); then
        printf '%s\n' "$output"
        log_error "Failed to enable COPR repository: $repo"
        return 1
    fi
    printf '%s\n' "$output" | grep -v "Please note\|quality may vary\|Fedora Project\|Bugzilla\|documentation.html\|owner of this repository\|Be aware that\|content. Please review\|These repositories are being" || true
    copr_record "$repo"
}

copr_disable_all() {
    [[ -s "$_COPR_LIST_FILE" ]] || return 0

    local repo
    while IFS= read -r repo; do
        [[ -n "$repo" ]] || continue
        if ! dnf5 -y copr disable "$repo" >/dev/null 2>&1; then
            log_warn "Could not disable COPR repository: $repo"
        fi
    done <"$_COPR_LIST_FILE"
}
