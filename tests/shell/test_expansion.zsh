#!/usr/bin/env zsh
# xpnd test suite
# Run: zsh tests/shell/test_expansion.zsh

# set -e  # Disabled: expansion tests return non-zero on no-match, which is expected

# ── Test Framework ───────────────────────────────────────────────────

typeset -g TESTS_RUN=0
typeset -g TESTS_PASSED=0
typeset -g TESTS_FAILED=0

assert_eq() {
  local expected="$1"
  local actual="$2"
  local msg="$3"
  TESTS_RUN=$((TESTS_RUN + 1))

  if [[ "$expected" == "$actual" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo "  PASS: $msg"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo "  FAIL: $msg"
    echo "    expected: '$expected'"
    echo "    actual:   '$actual'"
  fi
}

assert_ne() {
  local unexpected="$1"
  local actual="$2"
  local msg="$3"
  TESTS_RUN=$((TESTS_RUN + 1))

  if [[ "$unexpected" != "$actual" ]]; then
    TESTS_PASSED=$((TESTS_PASSED + 1))
    echo "  PASS: $msg"
  else
    TESTS_FAILED=$((TESTS_FAILED + 1))
    echo "  FAIL: $msg"
    echo "    should not be: '$unexpected'"
    echo "    actual:        '$actual'"
  fi
}

# ── Setup ────────────────────────────────────────────────────────────

# Create temp dir for test config
TEST_DIR=$(mktemp -d)
export XDG_CONFIG_HOME="$TEST_DIR"
export XPND_DIR="$TEST_DIR/xpnd"

# Source the plugin (non-interactive mode - no ZLE)
# We need to test the logic functions directly
typeset -gA XPND_ABBRS

# Source only the non-ZLE parts
# We simulate the plugin by defining functions directly
source_dir="$(cd "$(dirname "$0")/../.." && pwd)"

# Source the plugin but skip ZLE registration (not available in script mode)
# We extract the functions we need
eval "$(sed -n '/^_xpnd_expand/,/^}/p' "$source_dir/xpnd.plugin.zsh")"
eval "$(sed -n '/^_xpnd_save/,/^}/p' "$source_dir/xpnd.plugin.zsh")"
eval "$(sed -n '/^xpnd-add/,/^}/p' "$source_dir/xpnd.plugin.zsh")"
eval "$(sed -n '/^xpnd-rm/,/^}/p' "$source_dir/xpnd.plugin.zsh")"
eval "$(sed -n '/^xpnd-ls/,/^}/p' "$source_dir/xpnd.plugin.zsh")"

# ── Tests: Abbreviation Management ──────────────────────────────────

echo ""
echo "=== Abbreviation Management ==="

# Test: Add abbreviation
XPND_ABBRS=()
xpnd-add gs "git status" > /dev/null
assert_eq "git status" "${XPND_ABBRS[gs]}" "should add abbreviation"

# Test: Add multiple abbreviations
xpnd-add gp "git push" > /dev/null
xpnd-add gco "git checkout" > /dev/null
assert_eq "3" "${#XPND_ABBRS}" "should have 3 abbreviations"

# Test: Update existing abbreviation
xpnd-add gs "git status --short" > /dev/null
assert_eq "git status --short" "${XPND_ABBRS[gs]}" "should update existing abbreviation"

# Test: Remove abbreviation
xpnd-rm gs > /dev/null
assert_eq "" "${XPND_ABBRS[gs]}" "should remove abbreviation"
assert_eq "2" "${#XPND_ABBRS}" "should have 2 abbreviations after removal"

# Test: Remove non-existent abbreviation
local rm_status=0
output=$(xpnd-rm nonexistent 2>&1) || rm_status=$?
assert_eq "1" "$rm_status" "should fail when removing non-existent abbreviation"

# Test: Add with no arguments
local add_status=0
output=$(xpnd-add 2>&1) || add_status=$?
assert_ne "0" "$add_status" "should fail with no arguments"

# Test: List abbreviations
XPND_ABBRS=()
xpnd-add gs "git status" > /dev/null
xpnd-add gp "git push" > /dev/null
output=$(xpnd-ls 2>&1)
[[ "$output" == *"gs"* ]] && [[ "$output" == *"git status"* ]]
assert_eq "0" "$?" "should list abbreviations with keys and values"

# Test: List empty abbreviations
XPND_ABBRS=()
output=$(xpnd-ls 2>&1)
[[ "$output" == *"No abbreviations"* ]]
assert_eq "0" "$?" "should show message when no abbreviations"

# ── Tests: Expansion Logic ──────────────────────────────────────────

echo ""
echo "=== Expansion Logic ==="

# Simulate LBUFFER for expansion tests
# _xpnd_expand reads from LBUFFER and writes to LBUFFER

# Test: Basic expansion at start of line
XPND_ABBRS=()
XPND_ABBRS[gs]="git status"
LBUFFER="gs"
_xpnd_expand
assert_eq "git status" "$LBUFFER" "should expand abbreviation at start of line"

# Test: Expansion after space (mid-line)
XPND_ABBRS[HH]="--help"
LBUFFER="git HH"
_xpnd_expand
assert_eq "git --help" "$LBUFFER" "should expand abbreviation mid-line"

# Test: No expansion for non-matching word
LBUFFER="unknown"
_xpnd_expand
assert_eq "unknown" "$LBUFFER" "should not modify buffer for non-matching word"

# Test: No expansion for partial match
XPND_ABBRS[gs]="git status"
LBUFFER="gsutil"
_xpnd_expand
assert_eq "gsutil" "$LBUFFER" "should not expand partial match (gsutil != gs)"

# Test: Expansion of word that is part of longer command
LBUFFER="echo hello && gs"
_xpnd_expand
assert_eq "echo hello && git status" "$LBUFFER" "should expand last word after &&"

# Test: Empty buffer
LBUFFER=""
_xpnd_expand
assert_eq "" "$LBUFFER" "should handle empty buffer gracefully"

# Test: Buffer with only spaces
LBUFFER="   "
_xpnd_expand
assert_eq "   " "$LBUFFER" "should handle whitespace-only buffer"

# Test: Expansion with special characters in value
XPND_ABBRS[ll]="ls -la --color=auto"
LBUFFER="ll"
_xpnd_expand
assert_eq "ls -la --color=auto" "$LBUFFER" "should handle special chars in expansion value"

# Test: Abbreviation with hyphens
XPND_ABBRS[dc-up]="docker-compose up -d"
LBUFFER="dc-up"
_xpnd_expand
assert_eq "docker-compose up -d" "$LBUFFER" "should handle hyphens in abbreviation key"

# Test: Single character abbreviation
XPND_ABBRS[g]="git"
LBUFFER="g"
_xpnd_expand
assert_eq "git" "$LBUFFER" "should expand single character abbreviation"

# ── Tests: Persistence ──────────────────────────────────────────────

echo ""
echo "=== Persistence ==="

# Test: Save and reload
XPND_ABBRS=()
XPND_ABBRS[gs]="git status"
XPND_ABBRS[gp]="git push"
_xpnd_save

# Clear and reload
XPND_ABBRS=()
source "$XPND_DIR/abbrevs.zsh"
assert_eq "git status" "${XPND_ABBRS[gs]}" "should persist and reload abbreviation"
assert_eq "git push" "${XPND_ABBRS[gp]}" "should persist and reload multiple abbreviations"

# Test: Save with single quotes in value
XPND_ABBRS=()
XPND_ABBRS[sq]="echo 'hello world'"
_xpnd_save
XPND_ABBRS=()
source "$XPND_DIR/abbrevs.zsh"
assert_eq "echo 'hello world'" "${XPND_ABBRS[sq]}" "should handle single quotes in values"

# Test: Save with double quotes in value
XPND_ABBRS=()
XPND_ABBRS[dq]='echo "hello world"'
_xpnd_save
XPND_ABBRS=()
source "$XPND_DIR/abbrevs.zsh"
assert_eq 'echo "hello world"' "${XPND_ABBRS[dq]}" "should handle double quotes in values"

# Test: Save creates directory if missing
rm -rf "$XPND_DIR"
XPND_ABBRS=()
XPND_ABBRS[test]="value"
_xpnd_save
[[ -f "$XPND_DIR/abbrevs.zsh" ]]
assert_eq "0" "$?" "should create config directory if missing"

# Test: Atomic save (temp file + rename)
XPND_ABBRS=()
XPND_ABBRS[test]="value"
_xpnd_save
[[ ! -f "$XPND_DIR/abbrevs.zsh.tmp" ]]
assert_eq "0" "$?" "should not leave temp file after save"

# ── Cleanup ──────────────────────────────────────────────────────────

rm -rf "$TEST_DIR"

# ── Results ──────────────────────────────────────────────────────────

echo ""
echo "================================"
echo "Results: $TESTS_PASSED/$TESTS_RUN passed, $TESTS_FAILED failed"
echo "================================"

if [[ $TESTS_FAILED -gt 0 ]]; then
  exit 1
fi

exit 0
