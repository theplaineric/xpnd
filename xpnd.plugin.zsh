#!/usr/bin/env zsh
# xpnd - Minimal text expansion for zsh
# Works in any terminal: iTerm, Ghostty, Kitty, Terminal.app
# Zero dependencies. Zero permissions. Just zsh.
#
# Installation: Add to ~/.zshrc:
#   source /path/to/xpnd.plugin.zsh
#
# Usage:
#   xpnd-add gs "git status"    # Add abbreviation
#   xpnd-rm gs                  # Remove abbreviation
#   xpnd-ls                     # List all abbreviations
#
# Type abbreviation + Space to expand. Ctrl+Space for literal space.

# ── Abbreviation Storage ──────────────────────────────────────────────

typeset -gA XPND_ABBRS

# Config directory
XPND_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/xpnd"

# Load saved abbreviations if they exist
[[ -f "$XPND_DIR/abbrevs.zsh" ]] && source "$XPND_DIR/abbrevs.zsh"

# ── Core Expansion Logic ─────────────────────────────────────────────

_xpnd_expand() {
  emulate -L zsh
  setopt localoptions noglob

  # Extract the word immediately before the cursor
  local word=${LBUFFER##* }

  # Empty word means cursor is after a space - nothing to expand
  [[ -z "$word" ]] && return 1

  # Also handle the case where the word IS the entire buffer (no spaces)
  if [[ "$LBUFFER" == "$word" ]]; then
    word="$LBUFFER"
  fi

  # Fast path: O(1) hash lookup, skip if no match
  if [[ -n "${XPND_ABBRS[$word]+x}" ]]; then
    LBUFFER="${LBUFFER%$word}${XPND_ABBRS[$word]}"
    return 0
  fi

  return 1
}

# ── ZLE Widgets ──────────────────────────────────────────────────────

# Space key: expand abbreviation, then insert space
_xpnd_space() {
  _xpnd_expand
  zle self-insert
}

# Enter key: expand abbreviation, then execute
_xpnd_enter() {
  _xpnd_expand
  zle accept-line
}

# Ctrl+Space: insert literal space without expansion
_xpnd_literal_space() {
  LBUFFER+=" "
}

# Register widgets
zle -N _xpnd_space
zle -N _xpnd_enter
zle -N _xpnd_literal_space

# Bind keys
bindkey ' ' _xpnd_space
bindkey '^M' _xpnd_enter
bindkey '^ ' _xpnd_literal_space

# ── Persistence ──────────────────────────────────────────────────────

_xpnd_save() {
  mkdir -p "$XPND_DIR"
  # Write abbreviations as a sourceable zsh file
  local tmpfile="$XPND_DIR/abbrevs.zsh.tmp"
  {
    echo '# xpnd abbreviations - auto-generated, do not edit manually'
    echo '# Modify using xpnd-add and xpnd-rm'
    echo 'typeset -gA XPND_ABBRS'
    echo 'XPND_ABBRS=('
    for key in ${(ko)XPND_ABBRS}; do
      # Use ${(qq)} for proper zsh quoting (handles all special chars)
      echo "  ${(qq)key} ${(qq)XPND_ABBRS[$key]}"
    done
    echo ')'
  } > "$tmpfile"
  # Atomic rename
  mv "$tmpfile" "$XPND_DIR/abbrevs.zsh"
}

# ── Management Commands ──────────────────────────────────────────────

xpnd-add() {
  if [[ $# -lt 2 ]]; then
    echo "Usage: xpnd-add <abbreviation> <expansion>"
    echo "Example: xpnd-add gs \"git status\""
    return 1
  fi

  local key="$1"
  shift
  local value="$*"

  # Check if already exists
  if [[ -n "${XPND_ABBRS[$key]+x}" ]]; then
    echo "Updated: $key -> $value (was: ${XPND_ABBRS[$key]})"
  else
    echo "Added: $key -> $value"
  fi

  XPND_ABBRS[$key]="$value"
  _xpnd_save
}

xpnd-rm() {
  if [[ $# -lt 1 ]]; then
    echo "Usage: xpnd-rm <abbreviation>"
    return 1
  fi

  if [[ -z "${XPND_ABBRS[$1]+x}" ]]; then
    echo "Not found: $1"
    return 1
  fi

  echo "Removed: $1 -> ${XPND_ABBRS[$1]}"
  unset "XPND_ABBRS[$1]"
  _xpnd_save
}

xpnd-ls() {
  if [[ ${#XPND_ABBRS} -eq 0 ]]; then
    echo "No abbreviations defined."
    echo "Add one: xpnd-add gs \"git status\""
    return 0
  fi

  # Find the longest key for alignment
  local max_len=0
  for key in ${(ko)XPND_ABBRS}; do
    (( ${#key} > max_len )) && max_len=${#key}
  done

  echo "Abbreviations (${#XPND_ABBRS}):"
  echo ""
  for key in ${(ko)XPND_ABBRS}; do
    printf "  %-${max_len}s  ->  %s\n" "$key" "${XPND_ABBRS[$key]}"
  done
  echo ""
  echo "Type abbreviation + Space to expand. Ctrl+Space for literal space."
}
