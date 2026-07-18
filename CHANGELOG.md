# Changelog

## 0.3.0 — 2026-07-18

- Added automatic binary item-availability detection across equipped items,
  carried bags, and the current character's personal bank.
- Added a persisted personal-bank snapshot that refreshes when the bank opens.
- Added truthful owned, missing, and bank-not-yet-scanned markers in Gear and
  Loot Sources.
- Added `/sx owned <itemID>` for availability diagnostics.

## 0.2.0 — 2026-07-18

- Added a native minimap button using the standalone Sx Upgrades icon.
- Added left-click main-window toggle and drag positioning around the minimap.
- Added per-character minimap-button position persistence without changing the
  SavedVariables schema.
- Added localized minimap-button instructions and non-blocking initialization.

## 0.1.0 — 2026-07-18

- Added official Sixty Upgrades JSON copy/paste import with preview and atomic
  new/replace commits.
- Added local character profiles, multiple colored lists, persistence, and
  immediate list toggles.
- Added standard item-tooltip list, gem, and enchant recommendations.
- Added a modern three-column window with adaptive slot navigation and
  expandable enhancement cards.
- Added the versioned AtlasLootClassic-derived TBC source pack and raid/boss
  accordion with item tooltips and Shift-click.
- Added truthful crafted, quest, vendor, reputation, PvP, other, and unknown
  source sections.
- Added the compact tooltip-marking settings panel.
