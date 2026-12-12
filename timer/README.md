# Mahdi

A 240 × 70 point floating Pomodoro companion for macOS. Drag it wherever it is comfortable. It stays above ordinary windows and has a menu-bar timer too.

## Use

- Click the play button, connect your vault, and write an optional starting note. **Start lap** begins 25 minutes of focus.
- The note button opens a small editor. Notes autosave after an 800 ms typing pause. Continue editing the current entry, or choose **New note** for another one.
- At expiry, or when you choose **Finish…**, write an optional closing note. **Save & take break** starts a break of one minute per five minutes focused (at least 1, at most 5), so a full lap earns 5 minutes and a lap closed at 7 earns 2.
- When the break ends, the next lap waits for you to start it.

Daily entries contain only a local timestamp and the text you enter:

```text
12:00 starting lecture 1
12:14 check the worked example again
12:25 finished the example; start exercises next
```

No generated lap labels, task names, or comment markers are added. Multiline editor text becomes one log line. Blank notes add no entry. Existing clubs, tasks, and summaries stay in place. New pages follow the starter daily layout.

## Vault and local state

Choose a folder through the app; there is no machine-specific path in the source. Daily notes currently use the fixed folder `datodine` and `YY·DDD.md` names. Switch vaults when the timer is ready, after completing the lap and break.

| Location | Contents |
| --- | --- |
| `<vault>/datodine/YY·DDD.md` | Your plain Markdown daily log |
| `<vault>/.laps-index.json` | Entry IDs and the last saved line, used to update a note without duplicates |
| `~/Library/Application Support/SecondBrainPomodoro/config.json` | Your selected vault path |
| `~/Library/Application Support/SecondBrainPomodoro/session.json` | Timer deadline and note drafts |

The internal Application Support directory and bundle ID retain their original names so early Mahdi installations keep their sessions. Do not commit the index, config, or session files; they contain personal text or local paths. The app makes no network requests.

## Current limits

The timer uses wall-clock time. Sleep counts as elapsed time; expiry is detected when the Mac wakes. Sound requires the app to be running. Sessions and drafts survive relaunch. The floating position resets to the bottom right on launch.

Use one running copy of Mahdi per vault. Edits to the same log line in Obsidian cause the next app save to append a fresh line, preserving the external edit. Simultaneous writes from multiple devices/apps are not transactionally coordinated. A corrupt index produces a save error rather than silently replacing tracking data. Keep your normal vault backups.

This version has fixed 25/5 durations, no pause control, and no automatic next lap. It is a small working foundation for future updates.

## Build and check

From the repository root:

```sh
swift run --package-path timer MahdiChecks
./timer/build.sh
```

The build script uses `swift`, `codesign`, and the included `.icns` asset. To package directly into a chosen directory, set `MAHDI_INSTALL_DIR`; quit an existing installed app before replacing it.

## Unlogged nudge

When Mahdi is ready (no lap running) and you are actively using the Mac, the widget's label changes from "ready" to, for example, "42m unlogged" once 30 minutes pass since your last logged line that day. Nothing pops up and there is no sound. Start a lap with a starting note, or open the note editor, to log what you are doing. It stays quiet before your first line of the day.

## Last touched

Mahdi keeps one page, `last touched.md`, at the vault root. It reads the `redclub` list in your year note (any `.md` in `notosur/` with a `redclub` heading) and, for each item that contains a `[[link]]`, shows the last daily note that links it and how many days ago. Items without a link say so; add a link to track them. The page refreshes when the app opens, when you connect a vault, after each daily report, and from the menu bar's **Update last touched**. Mahdi only writes this page; it never edits your year note or Home. The starter Home embeds it with `![[last touched]]`.

## Daily focus report

The automatic nightly report is **off by default**, so a day has one summary that you or another tool writes under `what got done / where to start next`. Turn it on with `defaults write local.kaushal.secondbrainlaps mahdiNightlyReport -bool true`. The menu bar's **Write today’s focus report** command always works. Lap timing is recorded either way.

At 11:59 p.m. local time, Mahdi writes short report bullets directly under the day's wrap-up. It refreshes the report after midnight to include the last minute. If the Mac is asleep or the app is closed, missed reports are written when Mahdi runs again. The menu bar's **Write today’s focus report** command previews the day so far in the same section.

Keep writing your usual notes. On macOS 26 or later with Apple Intelligence enabled, Mahdi uses Apple's on-device model to group timestamped notes by project and summarize concrete progress and next steps. Mahdi adds the measured timer total separately, excluding recorded breaks. Reports are generated locally.

If the model is unavailable or cannot process the log, Mahdi writes a basic report using explicit start, switch, and completion phrases. Basic estimates are marked with `~`. The menu bar shows which report was saved, and Mahdi Settings shows whether the model is available.

New timing data lives in the vault's private `.mahdi-timing.json`. Older notes can contribute estimates. Older laps have no recorded timing. Automatic reports begin with the day this version first runs for the connected vault.

## How it works inside

The ecosystem has two independent pieces: a copyable Obsidian starter vault and a native Mac tool. The vault is useful without the tool. Mahdi can connect to any vault that uses the documented daily layout.

Mahdi uses SwiftUI for the compact widget and note popover, AppKit for its floating panel and vault picker, and Foundation for local files. There are no remote services or third-party runtime packages.

`Sources/Mahdi/MahdiApp.swift` holds the timer state, draft persistence, folder selection, and UI. `Sources/MahdiCore/DailyLog.swift` owns personal-date filenames, daily templates, insertion before the wrap-up section, and entry updates. The MahdiChecks executable runs core tests against temporary vaults only, with no XCTest dependency.

A lap moves through `ready → focus → closing → break → ready`. The deadline is an absolute date so a delayed timer tick does not stretch the countdown. Closing and starting the next lap require user action. Notes are saved after a short debounce and on app termination; drafts are also persisted separately.

Daily files contain no app metadata. The hidden index maps day/entry ID to its last plain line. If that exact line is still present, autosave replaces it. If someone changed it elsewhere, the app preserves that text and appends the new version. Files are written atomically, but the Markdown file and index are separate writes, not a multi-file transaction.

`timer/build.sh` creates an app bundle, installs its icon, and applies a local ad-hoc signature. The current bundle ID is retained for compatibility with the earliest local version. CI runs core tests and the same app packaging script on macOS.

Breaks scale with focus: one minute per five minutes focused, at least 1 and at most 5, so a lap closed at 7 minutes earns 2.

## Next improvements

Not promises:

- Remember the widget's screen position.
- Let people choose focus/break durations and their daily-note folder.
- Improve recovery and conflict handling for concurrent Obsidian edits.
- Add timer-transition and restored-session tests.
- Produce signed, notarized Mac releases when distribution is ready.
