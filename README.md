# xpnd

Minimal text expansion for zsh. Works in any terminal.

## Install

Add to `~/.zshrc`:

```zsh
source /path/to/xpnd.plugin.zsh
```

## Usage

```zsh
xpnd-add gs "git status"       # Add abbreviation
xpnd-add gp "git push"         # Add another
xpnd-rm gs                     # Remove abbreviation
xpnd-ls                        # List all abbreviations
```

Type an abbreviation and press **Space** or **Enter** to expand it.

Press **Ctrl+Space** for a literal space (no expansion).

## How It Works

xpnd uses zsh's ZLE (Zsh Line Editor) to intercept keystrokes. When you press Space or Enter, it checks if the word before the cursor matches an abbreviation and replaces it inline.

- O(1) hash lookup per keystroke
- Zero dependencies, zero permissions
- Abbreviations persist in `~/.config/xpnd/abbrevs.zsh`
- Works with iTerm, Ghostty, Kitty, Terminal.app, or any terminal

## Tests

```zsh
zsh tests/shell/test_expansion.zsh
```
