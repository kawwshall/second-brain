# {{BRAIN}}

This folder is my second brain and nothing else. Other projects live elsewhere; here they only get short project notes.

## What lives where
- `vault/` — the Obsidian vault (the only one Obsidian opens for this). Its own rules are in `vault/AGENTS.md`: follow them.
- `trash/` — things removed from the vault, kept so they can be restored. Never empty it without asking.

## Vault conventions
- Personal dates are `YY·DDD` (e.g. `26·339`); daily notes are `vault/datodine/YY·DDD.md`.
- Clubs: red = must finish within the period, blue = next, white = if possible, gold = extra. Today's clubs live in the daily note; this year's in `vault/notosur/This year.md`.
- One summary per day, under "what got done / where to start next". No extra summary sections or generated pages.
- Short lists in my own words. Mark things submitted / prepared / tried / planned / waiting / unverified exactly as the notes support.
- Each project gets one note in `vault/Projects/` saying what it is, where its folder lives, and what's next. Code and big files stay outside the vault.

## {{TIMER}} (the focus timer)
- Installed at `~/Applications/{{TIMER}}.app`; it writes laps and timestamped notes into `vault/datodine/` and keeps `vault/last touched.md` current.
- Install only when no lap is running: check `phase` in `~/Library/Application Support/SecondBrainPomodoro/session.json` is `ready`, quit {{TIMER}}, keep the old app as `{{TIMER}}-previous.app`, copy the new one in, relaunch.

## Privacy
- Never open anything that looks like credentials, `.env` files or ID documents.
- Daily logs contain personal lines. Never quote or summarize private ones.
- Ask before deleting anything; prefer moving to `trash/`.

## Style
Keep replies short: a few plain sentences, lead with the result.
