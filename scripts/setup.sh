#!/bin/bash
# One-step setup: your second-brain folder (vault + CLAUDE.md) and the focus timer app.
# You choose both names. Safe to re-run: never overwrites an existing vault,
# CLAUDE.md, or running lap.
#
# Non-interactive: SECOND_BRAIN_NAME="Atlas" TIMER_NAME="Tick" ./scripts/setup.sh
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APPS="${MAHDI_APPS_DIR:-$HOME/Applications}"
STATE="$HOME/Library/Application Support/SecondBrainPomodoro/session.json"

if [ "$(uname)" != "Darwin" ]; then echo "The timer needs a Mac (macOS 14 or later)."; exit 1; fi
if ! command -v swift >/dev/null 2>&1; then
  echo "Swift is missing. Run: xcode-select --install   then run this script again."; exit 1
fi

clean() { printf '%s' "$1" | tr -d '/:\\"' | sed 's/^[ .]*//; s/[ .]*$//'; }
ask() { # ask "<prompt>" -> prints a non-empty cleaned name
  local reply=""
  while [ -z "$reply" ]; do
    printf '%s ' "$1" >&2
    IFS= read -r reply || { echo "No name given." >&2; exit 1; }
    reply="$(clean "$reply")"
  done
  printf '%s' "$reply"
}
BRAIN="$(clean "${SECOND_BRAIN_NAME:-}")"
TIMER="$(clean "${TIMER_NAME:-}")"
if [ -z "$BRAIN" ]; then
  echo "Give your second brain a name of your own (it becomes the folder ~/<name>)." >&2
  BRAIN="$(ask "Second brain name:")"
fi
if [ -z "$TIMER" ]; then
  echo "Now name your focus timer (it becomes <name>.app)." >&2
  TIMER="$(ask "Timer name:")"
fi
HOME_DIR="${SECOND_BRAIN_DIR:-$HOME/$BRAIN}"

mkdir -p "$HOME_DIR/trash"
if [ -e "$HOME_DIR/vault" ]; then
  echo "Vault already exists at $HOME_DIR/vault; leaving it alone."
else
  cp -R "$ROOT/vault-template" "$HOME_DIR/vault"
  echo "Created your vault at $HOME_DIR/vault"
fi
if [ -e "$HOME_DIR/CLAUDE.md" ]; then
  echo "CLAUDE.md already exists; leaving it alone."
else
  sed -e "s|{{BRAIN}}|$BRAIN|g" -e "s|{{TIMER}}|$TIMER|g" "$ROOT/workspace-template/CLAUDE.md" > "$HOME_DIR/CLAUDE.md"
fi

if [ -z "${SKIP_BUILD:-}" ]; then MAHDI_NAME="$TIMER" "$ROOT/scripts/build-mahdi.sh"; fi
BUILT="$ROOT/dist/$TIMER.app"
[ -d "$BUILT" ] || { echo "Missing $BUILT; build first."; exit 1; }

if [ -f "$STATE" ] && ! grep -q '"phase" *: *"ready"' "$STATE"; then
  echo "A lap is running. Finish it, then run this script again to install."; exit 1
fi
mkdir -p "$APPS"
[ -n "${NO_QUIT:-}" ] || osascript -e "tell application \"$TIMER\" to quit" >/dev/null 2>&1 || true
if [ -d "$APPS/$TIMER.app" ]; then rm -rf "$APPS/$TIMER-previous.app"; mv "$APPS/$TIMER.app" "$APPS/$TIMER-previous.app"; fi
cp -R "$BUILT" "$APPS/"
echo "Installed $APPS/$TIMER.app"
[ -n "${NO_OPEN:-}" ] || open "$APPS/$TIMER.app"
cat <<MSG

Next:
1. Open Obsidian > "Open folder as vault" > $HOME_DIR/vault
2. In $TIMER, click the play button and choose that same vault folder.
3. Open $HOME_DIR in Claude Code to work with the vault; it will read CLAUDE.md.
MSG
