# ForeverPulse — Features

## Session tracking

- Records solo combat only. Joining a party or raid saves the solo portion immediately. Leaving a group while still in combat starts a fresh solo session.
- Saves up to 100 sessions. The oldest session is dropped when the limit is reached.
- Each session stores the target, zone, start time, and length of the fight.
- The last session opens on its own when combat ends.

## Mana tracking

- Mana gained and mana spent for the whole session.
- Five-second-rule time: how long you stayed in the five-second window after spending mana.
- Mana changes not linked to a spell cost are counted in the session total, not dropped.

## Spell tracking

- Every spell cast in the session, with a cast count. Separate spell paging reaches the complete list.
- The base mana cost and the actual mana spent for each spell, using the game's spell-cost API when available.

## Windows

- Tracker window and export window, both resizable from the bottom-right corner.
- Font slider sets text size from 10 to 18, in whole numbers.
- Window sizes, window position, and text size are saved between game sessions.
- Long export text scrolls instead of being cut off.

## Export

- Export any session as plain text, Markdown, or CSV.
- Copy the export text straight from the export window.

## Commands

- `/fp` or `/foreverpulse` — open or hide the tracker.
- `/fp clear` — delete the saved and current sessions, after a confirmation.

## Known limits

- WoW Forever blocks addons from reading combat-log events.
- Per-spell damage, output-per-mana, and wand uptime are shown as unavailable. The addon does not guess these numbers.

## Beta status

Version 1.1.1-beta.1 targets WoW Forever Interface 16001. Offline regression and grammar checks passed; live-client behavior, native resizing, taint and performance remain unverified.
