# Sx Upgrades

Sx Upgrades is a free in-game gear-planning addon for World of Warcraft: The
Burning Crusade Classic Anniversary. Version 0.6.0 targets client 2.5.6 with
`## Interface: 20506`.

## Features

- Import an official Sixty Upgrades JSON export through copy and paste.
- Keep separate local profiles and multiple colored gear lists.
- Mark desired items, gems, and enchants in standard game tooltips.
- Browse desired gear by slot and expand imported enhancement recommendations.
- Group required drops by raid, boss, and truthful non-boss source type.
- Hover item rows for standard tooltips and Shift-click links into chat.
- Open or close the main window from a draggable, per-character minimap button.
- Detect desired items in equipment, carried bags, and the cached personal bank.
- Track combined BiS progress across enabled lists without double-counting items.
- Validate recommended gems and enchants against the concrete equipped item.
- Update raid and boss counters from the character's remaining target items.

## Installation

1. Close World of Warcraft or return to the character screen.
2. Extract the `SxUpgrades` folder into:
   `_anniversary_/Interface/AddOns/`
3. Enable **Sx Upgrades** in the AddOns list.
4. Enter the world and run `/sx`.

## Import

1. Export the build as JSON from Sixty Upgrades.
2. Open `/sx` and choose **Import**.
3. Paste the JSON, preview it, then import it as a new list or replace the
   active list.

Imported data is stored only in local WoW SavedVariables. The addon has no
network access, backend, telemetry, account system, or paid feature. Raw JSON
is discarded after normalization.

## Settings and commands

The **Settings** button toggles Sx markings in item tooltips. Useful commands:

- `/sx` — open or close the main window.
- `/sx import` — open the import dialog.
- `/sx status` — show profile and list status.
- `/sx owned <itemID>` — diagnose an item's availability on the character.
- `/sx tooltip on|off` — enable or disable tooltip markings.

## MVP limitations

- TBC Anniversary is the only supported game version in 0.6.0.
- Gems and enchants are checked only against a matching equipped item; generic,
  bag, and bank links remain recommendations without a false missing claim.
- Personal-bank availability refreshes when the bank is opened; mail, auction,
  and guild-bank contents are not included.
- Unknown sources are shown as unknown instead of being assigned to a guessed
  boss.

Sx Upgrades is an independent compatibility project and is not affiliated with
or endorsed by Sixty Upgrades, Blizzard Entertainment, or AtlasLootClassic.

## License and third-party notices

Sx Upgrades is distributed under GPL-2.0-only. See `LICENSE`, `LICENSES.md`, and
`Data/TBC/COPYING-AtlasLoot-GPL-2.0.txt`. The bundled `rxi/json.lua` retains its
MIT notice. The generated TBC source pack retains AtlasLootClassic provenance
and GPL-2.0-only notices in `Data/TBC/README.md`.
