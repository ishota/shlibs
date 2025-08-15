#!/bin/sh
# =============================================================================
# shlibs init (POSIX compliant)
# - Adds shlibs/bin to PATH for the current session or persistently via shell rc
# - Safe for macOS (Homebrew bash) and generic POSIX /bin/sh
# =============================================================================
set -eu

# Repository / bin path detection (POSIX; no GNU-specific options)
if [ -n "${SHLIBS_REPO-}" ] && [ -d "$SHLIBS_REPO/bin" ]; then
  REPO_DIR=$SHLIBS_REPO
elif [ -d "$PWD/bin" ]; then
  # Sourced from repo root: prefer current directory
  REPO_DIR=$PWD
else
  _self=$0
  # If sourced, $0 may be the shell name (bash/zsh). Try resolving an actual path.
  _resolved=$(command -v -- "$_self" 2>/dev/null || true)
  if [ -n "$_resolved" ] && [ -f "$_resolved" ]; then
    REPO_DIR=$(CDPATH= cd "$(dirname "$_resolved")/.." 2>/dev/null && pwd -P) || REPO_DIR=.
  else
    # Fallback to dirname $0; if that still points to the shell, we’ll just use "."
    REPO_DIR=$(CDPATH= cd "$(dirname "$_self")" 2>/dev/null && pwd -P) || REPO_DIR=.
  fi
fi
BIN_DIR="$REPO_DIR/bin"

START_MARK="# >>> shlibs (init.sh) >>>"
END_MARK="# <<< shlibs (init.sh) <<<"

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

is_sourced() {
  # Returns 0 if the script is being sourced (return is valid); 1 otherwise.
  ( return 0 ) 2>/dev/null
}

detect_profile() {
  # 0) explicit override
  if [ "${SHLIBS_TARGET_SHELL-}" = "bash" ]; then
    if ( command -v shopt >/dev/null 2>&1 && shopt -q login_shell ) 2>/dev/null; then
      printf '%s\n' "$HOME/.bash_profile"; return 0
    fi
    printf '%s\n' "$HOME/.bashrc"; return 0
  elif [ "${SHLIBS_TARGET_SHELL-}" = "zsh" ]; then
    if [ -n "${ZDOTDIR-}" ]; then printf '%s\n' "$ZDOTDIR/.zshrc"; else printf '%s\n' "$HOME/.zshrc"; fi
    return 0
  fi

  # 1) process name (most reliable across mixed environments)
  prof_name=
  comm=$(ps -p $$ -o comm= 2>/dev/null | sed 's@.*/@@')
  case "$comm" in
    bash* )
      if ( command -v shopt >/dev/null 2>&1 && shopt -q login_shell ) 2>/dev/null; then
        prof_name="$HOME/.bash_profile"
      else
        prof_name="$HOME/.bashrc"
      fi ;;
    zsh* )
      if [ -n "${ZDOTDIR-}" ]; then prof_name="$ZDOTDIR/.zshrc"; else prof_name="$HOME/.zshrc"; fi ;;
  esac
  if [ -n "$prof_name" ]; then printf '%s\n' "$prof_name"; return 0; fi

  # 2) fall back to version vars
  if [ -n "${BASH_VERSION-}" ]; then
    if ( command -v shopt >/dev/null 2>&1 && shopt -q login_shell ) 2>/dev/null; then
      printf '%s\n' "$HOME/.bash_profile"
    else
      printf '%s\n' "$HOME/.bashrc"
    fi
  elif [ -n "${ZSH_VERSION-}" ]; then
    if [ -n "${ZDOTDIR-}" ]; then printf '%s\n' "$ZDOTDIR/.zshrc"; else printf '%s\n' "$HOME/.zshrc"; fi
  else
    printf '%s\n' "$HOME/.profile"
  fi
}

path_has_bin() {
  # Return 0 if BIN_DIR is already in PATH, else 1
  oldifs=$IFS; IFS=:
  for p in $PATH; do
    if [ "$p" = "$BIN_DIR" ]; then
      IFS=$oldifs
      return 0
    fi
  done
  IFS=$oldifs
  return 1
}

prepend_to_session() {
  if path_has_bin; then
    printf 'Session : PATH already contains %s\n' "$BIN_DIR" >&2
  else
    PATH=$BIN_DIR:$PATH
    export PATH
    printf 'Session : added to PATH for this session: %s\n' "$BIN_DIR" >&2
  fi
}

strip_from_session() {
  # Rebuild PATH without BIN_DIR (POSIX-safe : splitting by IFS)
  oldifs=$IFS; IFS=:
  newp=
  for p in $PATH; do
    if [ -n "$p" ] && [ "$p" != "$BIN_DIR" ]; then
      if [ -z "${newp-}" ]; then newp=$p; else newp=$newp:$p; fi
    fi
  done
  IFS=$oldifs
  PATH=$newp
  export PATH
  printf 'Session : removed from PATH for this session: %s\n' "$BIN_DIR" >&2
}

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

append_block() {
  file=$1
  # Ensure parent directory and file exist (POSIX; no -- separators)
  dir=$(dirname "$file")
  [ -d "$dir" ] || mkdir -p "$dir"
  [ -f "$file" ] || : > "$file"

  # Remove previous block if present, then append a fresh one
  strip_block "$file"
  {
    printf '\n%s\n' "$START_MARK"
    printf '# Added by shlibs/init.sh on %s\n' "$(date)"
    printf 'export PATH="%s:$PATH"\n' "$BIN_DIR"
    printf '%s\n' "$END_MARK"
  } >> "$file"
}

show_status() {
  printf 'Repo    : %s\n' "$REPO_DIR"
  printf 'Bin     : %s\n' "$BIN_DIR"
  if path_has_bin; then
    printf 'Session : PATH has BIN_DIR (OK)\n'
  else
    printf 'Session : PATH missing BIN_DIR\n'
  fi
  prof=$(detect_profile)
  if [ -f "$prof" ] && grep -F "$START_MARK" "$prof" >/dev/null 2>&1; then
    printf 'Persist : Block present in %s (OK)\n' "$prof"
  else
    printf 'Persist : No block in %s\n' "$prof"
  fi
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
cmd="${1-}"

case "${cmd:-session}" in
  session|--session)
    prepend_to_session
    ;;
  persist|--persist)
    prof=$(detect_profile)
    append_block "$prof"
    printf 'Persist : Appended block to %s\n' "$prof"
    # Refresh current shell if we are sourced and the profile matches the shell
    if is_sourced; then
      if [ -n "${BASH_VERSION-}" ] && printf '%s' "$prof" | grep -F '/.bash' >/dev/null 2>&1; then
        . "$prof" 2>/dev/null || true
      elif [ -n "${ZSH_VERSION-}" ] && printf '%s' "$prof" | grep -F '/.zsh' >/dev/null 2>&1; then
        . "$prof" 2>/dev/null || true
      fi
    fi
    ;;
  remove|--remove)
    strip_from_session || true
    prof=$(detect_profile)
    if [ -f "$prof" ]; then
      strip_block "$prof"
      printf 'Persist : Removed block from %s\n' "$prof"
    else
      printf 'Persist : Profile not found: %s\n' "$prof"
    fi
    ;;
  status|--status)
    show_status
    ;;
  help|-h|--help)
    printf '%s\n' "Usage: . ./init.sh [session|persist|remove|status]"
    printf '%s\n' "  session : Add shlibs/bin to PATH for current shell only"
    printf '%s\n' "  persist : Append PATH block to your shell profile (bash/zsh/profile)"
    printf '%s\n' "  remove  : Remove from current PATH and strip block from profile"
    printf '%s\n' "  status  : Show current status and target profile"
    ;;
  *)
    printf 'Unknown command: %s\n' "$cmd" >&2
    printf 'Try: . ./init.sh --help\n' >&2
    exit 2
    ;;
esac
