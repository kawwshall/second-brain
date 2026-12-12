# My second brain

This folder is my second brain and nothing else. Other projects live elsewhere; here they only get short project notes. `CLAUDE.local.md` (made by `setup.sh`) holds the names I chose for this folder and my focus timer.

## What lives where
- `vault/` — my Obsidian vault (the only one Obsidian opens for this). Its own rules are in `vault/AGENTS.md`: follow them. It is private and never committed.
- `vault-template/` — the clean starter that `setup.sh` copies into `vault/` once. Never put personal notes in it.
- `timer/` — source of the focus timer app (Swift). Change it here, then run `swift run --package-path timer MahdiChecks` and `timer/build.sh`. Tests use temporary vaults only.
- `trash/` — things removed from the vault, kept so they can be restored. Never empty it without asking.

## Vault conventions
- Personal dates are `YY·DDD` (e.g. `26·339`); daily notes are `vault/datodine/YY·DDD.md`.
- Clubs: red = must finish within the period, blue = next, white = if possible, gold = extra. Today's clubs live in the daily note; this year's in `vault/notosur/This year.md`. Daily and yearly lists stay separate.
- One summary per day, under "what got done / where to start next". No extra summary sections or generated pages.
- Short lists in my own words. Mark things submitted / prepared / tried / planned / waiting / unverified exactly as the notes support.
- Each project gets one note in `vault/Projects/` saying what it is, where its folder lives, and what's next. Code and big files stay outside the vault.

## The focus timer
- It runs 25-minute laps and writes timestamped notes into `vault/datodine/`. A break is one minute per five minutes focused (1 to 5), so a lap closed early earns a shorter break. It keeps `vault/last touched.md` current.
- Install only when no lap is running: check `phase` in `~/Library/Application Support/SecondBrainPomodoro/session.json` is `ready`, quit the app, keep the old copy as `<name>-previous.app`, copy the new one into `~/Applications`, relaunch. `setup.sh` does all of this.

## Privacy
- Never open anything that looks like credentials, `.env` files or ID documents.
- Daily logs contain personal lines. Never quote or summarize private ones.
- Ask before deleting anything; prefer moving to `trash/`.

## Style
Keep replies short: a few plain sentences, lead with the result.
