#!/usr/bin/env bash
#
# lib.sh - Entrypoint for the build helper library.
#
# The implementation is split under lib/ so that packaging, state and logging
# concerns stay separate. Every script sources this file:
#
#   source "/ctx/files/scripts/lib.sh"
#
# Environment Variables:
#   GUM_LOG_LEVEL  - Log verbosity: debug, info (default), warn, error
#   GUM_LOG_FORMAT - Output format: text (default), json
#   GUM_NO_EMOJI   - Set to disable emojis (useful for non-Unicode CI environments)

set -euo pipefail

_LIB_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=lib/state.sh
source "${_LIB_DIR}/lib/state.sh"
# shellcheck source=lib/log.sh
source "${_LIB_DIR}/lib/log.sh"
# shellcheck source=lib/dnf.sh
source "${_LIB_DIR}/lib/dnf.sh"
# shellcheck source=lib/util.sh
source "${_LIB_DIR}/lib/util.sh"
