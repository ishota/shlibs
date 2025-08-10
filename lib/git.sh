# =============================================================================
# git.sh
# -----------------------------------------------------------------------------
# Git-related utility functions for POSIX shell scripts.
# Depends on core.sh for logging and error handling.
# =============================================================================

# Prevent multiple inclusions of this file
[ -n "${LIB_GIT_SH_LOADED-}" ] && return 0
LIB_GIT_SH_LOADED=1

# Load core.sh if not already loaded
if [ -z "${LIB_CORE_SH_LOADED-}" ]; then
  _self_dir=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd -P) || _self_dir=.
  . "${_self_dir}/core.sh"
fi

# Get the current Git branch name
git_current_branch() {
  require git
  git rev-parse --abbrev-ref HEAD
}