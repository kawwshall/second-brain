# Second brain

One folder that holds everything: a short-list Obsidian vault, a small Mac focus timer that writes into it, and a `CLAUDE.md` so Claude Code works by the same rules in every new chat. You name both the folder and the timer.

This repository shares only the reusable setup. It holds no one's personal vault, daily logs, client work or session data.

## Set up (Mac, macOS 14 or later)

Needs the Swift 6 toolchain (Xcode 16 or later, or Command Line Tools; if missing, run `xcode-select --install` first). No accounts, API keys or packages.

```sh
git clone https://github.com/kawwshall/second-brain.git
cd second-brain
./setup.sh
```

Setup asks for two names of your own. The first renames this folder; the second becomes your timer app in `~/Applications`. It then copies the starter vault to `vault/` (git ignores it, so updates never touch your notes), writes `CLAUDE.local.md` with your names, and builds and installs the timer. Re-running is safe: it never overwrites your vault or interrupts a running lap. For no questions, run `SECOND_BRAIN_NAME="…" TIMER_NAME="…" ./setup.sh`.

Then open the `vault/` folder in Obsidian ("Open folder as vault"), click the timer's play button and choose the same folder, and open the whole folder in Claude Code.

## What's in the folder

| Path | What it is |
| --- | --- |
| `vault/` | Your notes. Created by setup, private, never committed |
| `vault-template/` | The clean starter vault setup copies from |
| `timer/` | Source of the focus timer, its icon, tests and `build.sh` |
| `CLAUDE.md` | Rules Claude Code reads at the start of every chat |
| `setup.sh` | One-step setup |

## How the vault works

Short lists and plain daily logs. Clubs have a time horizon: red must finish within the period, blue is next, white if possible, gold extra. Daily notes live in `vault/datodine/` and use personal dates like `26·308` (year plus day of year); the starter vault already configures Obsidian for this. Today's red is due today; a year's red goes in the year note, not copied into every day. Start from `Home.md`. The rules in full are in `vault-template/AGENTS.md`.

## How Claude works here

Claude Code sees only the folder you open it in. Each new chat starts blank, reads `CLAUDE.md` (and `CLAUDE.local.md`), and so knows the conventions and where things are. It remembers nothing between chats except what is written in files, so keep decisions in your notes.

## The timer

A small floating 25-minute lap timer that writes timestamped notes into today's daily page. Closing a lap early earns a shorter break (one minute per five focused, 1 to 5). Details, limits and the code layout are in [timer/README.md](timer/README.md).

## Update and develop

```sh
git pull
./setup.sh
swift run --package-path timer MahdiChecks
```

Quit-safe: setup refuses to install while a lap is running. See [CONTRIBUTING.md](CONTRIBUTING.md). Code, starter text and icon assets are under the [MIT license](LICENSE). The icon was AI-generated for this project.
