#!/bin/bash
# One-step setup, run from inside the cloned folder. You name two things:
# your second brain (this folder) and your focus timer (the app).
# Safe to re-run: never overwrites your vault or interrupts a running lap.
#
# Non-interactive: SECOND_BRAIN_NAME="Atlas" TIMER_NAME="Tick" ./setup.sh
set -euo pipefail

main() {
  local ROOT APPS STATE BRAIN TIMER BUILT
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  APPS="${MAHDI_APPS_DIR:-$HOME/Applications}"
  STATE="$HOME/Library/Application Support/SecondBrainPomodoro/session.json"

  if [ "$(uname)" != "Darwin" ]; then echo "The timer needs a Mac (macOS 14 or later)."; return 1; fi
  if ! command -v swift >/dev/null 2>&1; then
    echo "Swift is missing. Run: xcode-select --install   then run this script again."; return 1
  fi

  clean() { printf '%s' "$1" | tr -d '/:\\"' | sed 's/^[ .]*//; s/[ .]*$//'; }
  ask() {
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
    echo "Give your second brain a name of your own (this folder will be renamed to it)." >&2
    BRAIN="$(ask "Second brain name:")"
  fi
  if [ -z "$TIMER" ]; then
    echo "Now name your focus timer (it becomes <name>.app)." >&2
    TIMER="$(ask "Timer name:")"
  fi

  mkdir -p "$ROOT/trash"
  if [ -e "$ROOT/vault" ]; then
    echo "Vault already exists at $ROOT/vault; leaving it alone."
  else
    cp -R "$ROOT/vault-template" "$ROOT/vault"
    echo "Created your vault at $ROOT/vault"
  fi
  cat > "$ROOT/CLAUDE.local.md" <<MSG
# Names

This folder is my second brain, called "$BRAIN". My focus timer is called "$TIMER" and lives at ~/Applications/$TIMER.app.
MSG

  if [ -z "${SKIP_BUILD:-}" ]; then MAHDI_NAME="$TIMER" "$ROOT/timer/build.sh"; fi
  BUILT="$ROOT/dist/$TIMER.app"
  [ -d "$BUILT" ] || { echo "Missing $BUILT; build first."; return 1; }

  if [ -f "$STATE" ] && ! grep -q '"phase" *: *"ready"' "$STATE"; then
    echo "A lap is running. Finish it, then run this script again to install."; return 1
  fi
  mkdir -p "$APPS"
  [ -n "${NO_QUIT:-}" ] || osascript -e "tell application \"$TIMER\" to quit" >/dev/null 2>&1 || true
  if [ -d "$APPS/$TIMER.app" ]; then rm -rf "$APPS/$TIMER-previous.app"; mv "$APPS/$TIMER.app" "$APPS/$TIMER-previous.app"; fi
  cp -R "$BUILT" "$APPS/"
  echo "Installed $APPS/$TIMER.app"
  [ -n "${NO_OPEN:-}" ] || open "$APPS/$TIMER.app"

  local FINAL="$ROOT" PARENT; PARENT="$(dirname "$ROOT")"
  if [ -z "${NO_RENAME:-}" ] && [ "$(basename "$ROOT")" != "$BRAIN" ] && [ ! -e "$PARENT/$BRAIN" ]; then
    mv "$ROOT" "$PARENT/$BRAIN"; FINAL="$PARENT/$BRAIN"
    echo "Renamed this folder to $FINAL"
  fi
  cat <<MSG

Next:
1. Open Obsidian > "Open folder as vault" > $FINAL/vault
2. In $TIMER, click the play button and choose that same vault folder.
3. Open $FINAL in Claude Code; it reads CLAUDE.md and knows the rules.
MSG
}
main "$@"
exit
