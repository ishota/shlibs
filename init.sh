#!/bin/sh
# =============================================================================
# init.sh
# -----------------------------------------------------------------------------
# Add or remove this repository's bin/ directory to/from PATH.
# - Default (session): affect only current shell session (if sourced) or child.
# - persist: write/remove a managed block in your profile and (if sourced) apply now.
# - status : show current and persistent states.
# POSIX sh compatible.
# =============================================================================

set -eu

# Resolve repo and bin path
REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" 2>/dev/null && pwd -P) || REPO_DIR=.
BIN_DIR="$REPO_DIR/bin"

START_MARK="# >>> shlibs (init.sh) >>>"
END_MARK="# <<< shlibs (init.sh) <<<"

# Detect if this script is being sourced (so we can modify current shell env)
is_sourced() {
  # If we're in a subshell, `return` is allowed; use a test in a subshell to avoid set -e side effects
  ( return 0 ) 2>/dev/null
}

# Pick a profile file per shell (fallback to ~/.profile)
detect_profile() {
  shell_name=$(basename "${SHELL:-sh}")
  case "$shell_name" in
    zsh)  printf '%s\n' "${ZDOTDIR:-$HOME}/.zshrc" ;;
    bash) printf '%s\n' "$HOME/.bashrc" ;;
    *)    printf '%s\n' "$HOME/.profile" ;;
  esac
}

# Check PATH contains BIN_DIR (exact path match)
path_contains_bin() {
  case ":$PATH:" in
    *":$BIN_DIR:"*) return 0 ;;
    *)              return 1 ;;
  esac
}

# Prepend BIN_DIR to PATH for the current shell session (idempotent)
export_for_session() {
  if path_contains_bin; then
    printf 'INFO: bin already in PATH for this session: %s\n' "$BIN_DIR" >&2
  else
    export PATH="$BIN_DIR:$PATH"
    printf 'INFO: prepended to PATH for this session: %s\n' "$BIN_DIR" >&2
  fi
}

# Remove BIN_DIR from PATH for the current shell session (all occurrences)
strip_from_session() {
  newp=":$PATH:"
  # Remove middle
  newp=${newp%} ; newp=$(printf '%s' "$newp" | sed "s#:$(printf '%s' "$BIN_DIR" | sed 's/[^^]/[&]/g; s/\^/\\^/g'):#:#g")
  # Remove leading
  case "$newp" in
    ":$BIN_DIR:"*) newp=${newp#":$BIN_DIR:"} ;;
  esac
  # Remove trailing
  case "$newp" in
    *":$BIN_DIR:") newp=${newp%":$BIN_DIR:"} ;;
  esac
  # Trim the sentinel colons
  newp=${newp#:}
  newp=${newp%:}
  export PATH="$newp"
  printf 'INFO: removed from PATH for this session: %s\n' "$BIN_DIR" >&2
}

# Remove our managed block from profile (idempotent)
strip_block() {
  file=$1
  [ -f "$file" ] || return 0
  tmp="${file}.initsh.$$"
  awk -v s="$START_MARK" -v e="$END_MARK" '
    BEGIN { skip=0 }
    $0==s { skip=1; next }
    $0==e { skip=0; next }
    skip==0 { print }
  ' "$file" > "$tmp" && mv "$tmp" "$file"
}

# Append our managed block to profile
append_block() {
  file=$1
  mkdir -p -- "$(dirname -- "$file")"
  [ -f "$file" ] || : > "$file"
  strip_block "$file"
  {
    printf '\n%s\n' "$START_MARK"
    printf '# Added by shlibs/init.sh on %s\n' "$(date)"
    printf 'export PATH="%s:$PATH"\n' "$BIN_DIR"
    printf '%s\n' "$END_MARK"
  } >> "$file"
}

show_status() {
  prof=$(detect_profile)
  printf 'Repo dir : %s\n' "$REPO_DIR"
  printf 'Bin dir  : %s\n' "$BIN_DIR"
  printf 'Profile  : %s\n' "$prof"
  if path_contains_bin; then
    printf 'Session  : PATH includes bin (OK)\n'
  else
    printf 'Session  : PATH does NOT include bin\n'
  fi
  if [ -f "$prof" ] && grep -qF "$START_MARK" "$prof"; then
    printf 'Persist  : Block present in profile (OK)\n'
  else
    printf 'Persist  : No block in profile\n'
  fi
}

apply_now_note() {
  if is_sourced; then
    printf 'NOTE: Changes applied to this shell.\n'
  else
    printf 'NOTE: To apply in the current shell, run as: . ./init.sh <command>\n'
  fi
}

CMD=${1:-session}

case "$CMD" in
  persist|--persist)
    [ -d "$BIN_DIR" ] || { printf 'ERROR: bin/ not found at %s\n' "$BIN_DIR" >&2; exit 1; }
    prof=$(detect_profile)
    append_block "$prof"
    printf 'DONE: Wrote PATH block to %s\n' "$prof"
    if is_sourced; then
      # Apply immediately to current shell
      export_for_session
      # Re-source profile to respect user’s other settings/order
      # (if the user profile adds PATH in other ways, this keeps coherence)
      # shellcheck disable=SC1090
      . "$prof" 2>/dev/null || true
    fi
    apply_now_note
    ;;

  remove|--remove)
    prof=$(detect_profile)
    strip_block "$prof"
    printf 'DONE: Removed PATH block from %s (if it existed)\n' "$prof"
    if is_sourced; then
      # Remove from the current shell PATH too
      if path_contains_bin; then strip_from_session; fi
      # Re-source profile in case it reconstructs PATH
      # shellcheck disable=SC1090
      . "$prof" 2>/dev/null || true
    fi
    apply_now_note
    ;;

  session|"" )
    [ -d "$BIN_DIR" ] || { printf 'ERROR: bin/ not found at %s\n' "$BIN_DIR" >&2; exit 1; }
    if is_sourced; then
      export_for_session
      printf 'DONE: PATH updated for this shell session.\n'
    else
      export_for_session
      printf 'NOTE: This change only affects the child shell running this script.\n'
      printf '      To affect your current shell, run: . ./init.sh\n'
    fi
    ;;

  status|--status)
    show_status
    ;;

  help|-h|--help)
    cat <<EOF
Usage: ./init.sh [command]

Commands:
  (none) | session     Prepend bin/ to PATH for this shell session
  persist | --persist  Persistently add bin/ to PATH in your profile (and apply now if sourced)
  remove  | --remove   Remove the persistent PATH block (and remove from current PATH if sourced)
  status  | --status   Show current and persistent PATH status
  help    | --help     Show this help

Tips:
- Run with "dot" to apply to the *current* shell immediately:
    . ./init.sh persist
    . ./init.sh remove
    . ./init.sh session
EOF
    ;;

  *)
    printf 'ERROR: unknown command: %s\n' "$CMD" >&2
    printf 'Try: ./init.sh --help\n' >&2
    exit 2
    ;;
esac