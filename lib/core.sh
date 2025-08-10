# =============================================================================
# core.sh
# -----------------------------------------------------------------------------
# Core library for POSIX shell scripts.
# Provides strict mode, logging, error handling, dependency checking,
# and dynamic loading of other library modules.
# =============================================================================

# Prevent multiple inclusions of this file
[ -n "${LIB_CORE_SH_LOADED-}" ] && return 0
LIB_CORE_SH_LOADED=1

# Enable strict mode for safer scripting
set -eu  # Exit on error (-e) and treat unset variables as an error (-u)

# Enable pipefail if supported (POSIX compliant)
( set -o pipefail ) 2>/dev/null && set -o pipefail || true

# ---------------------------
# Logging functions
# ---------------------------
_log() { 
  lvl=$1  # First argument is the log level
  shift   # Remove log level from arguments list
  printf '[%s] %s\n' "$lvl" "$*" >&2   # Print message to stderr
}

info()  { _log INFO "$@"; }
warn()  { _log WARN "$@"; }
error() { _log ERROR "$@"; }

# Exit with an error message
die()   {
  error "$@"
  exit 1
}

# ---------------------------
# Dependency check
# ---------------------------
require() {
  command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

# ---------------------------
# Library loader
# ---------------------------
# Load one or more library modules by name (without .sh extension)
lib_use() {
  for m in "$@"; do
    . "${LIB_DIR}/${m}.sh"
  done
}

# ---------------------------
# Error trap
# ---------------------------
on_err() {
  error "failed (status=$?)"
}
trap 'on_err' ERR 2>/dev/null || true  # Some sh implementations may not support ERR