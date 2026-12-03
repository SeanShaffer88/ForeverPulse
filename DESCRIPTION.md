# ForeverPulse

Track your solo fights in WoW: Forever.

ForeverPulse records each solo combat session: mana gained, mana spent, five-second-rule time, and every spell you cast with its mana cost. It saves your last 100 sessions, so you can look back and compare fights.

Both windows resize from the bottom-right corner, and a Font slider sets text size from 10 to 18. Sizes and text size are saved. Export any session as plain text, Markdown, or CSV.

Open it with /fp or /foreverpulse. Use /fp clear to wipe saved sessions.

WoW Forever does not let addons read combat-log events, so damage per spell, output-per-mana, and wand uptime are shown as unavailable — never guessed.

For WoW Forever, interface 16001.

## Pending corrections

The Unreleased fixes save the solo prefix when joining a party or raid and restart with a fresh mana baseline after leaving during combat. The tracker gains separate spell paging, and the export body follows the Font slider. Offline semantic mocks do not establish live-client compatibility.
