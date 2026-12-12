#!/usr/bin/env bash
curl_fetch() { curl -fsS -X GET --retry 5 "${1}"; }

curl_get() {
    if [[ ! $# -eq 2 ]]; then
        err "Specify local file path and URL"
        return 1
    fi
    curl -fLsS --retry 5 "${2}" -o "${1}"
}

unarchive() {
    local archive="${1}" dest="${2}"
    if [[ ! $# -eq 2 ]]; then
        err "Specify paths to archive and destination"
        return 1
    fi

    [[ ! -d "$dest" ]] && mkdir -p "$dest"

    case "$archive" in
        *.zip)
            log_debug "Extracting ZIP archive in: ${dest}"
            unzip "$archive" -d "$dest"
            ;;
        *.7z)
            log_debug "Extracting 7-ZIP archive in: ${dest}"
            7z x -o"$dest" "$archive"
            ;;
        *.tar.* | *.tar | *.tbz | *.tbz2 | *.tgz | *.tlz | *.txz | *.tzst)
            log_debug "Extracting TAR archive in: ${dest}"
            tar -xf "$archive" -C "$dest"
            ;;
        *.rar)
            log_debug "Extracting RAR archive in: ${dest}"
            cd "$dest" || return 1
            unrar x "$archive"
            cd - || return 1
            ;;
        *)
            err "Unknown archive file: ${archive}" && return 1
            ;;
    esac
}
