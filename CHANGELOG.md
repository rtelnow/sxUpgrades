# Changelog

## 0.6.0 — 2026-07-18

- Changed raid and boss badges to count only outstanding target memberships.
- Kept completed bosses expandable with a muted zero-count state.
- Kept acquired item rows visible while dimming them around the green check.
- Kept pre-bank-scan items outstanding instead of hiding uncertain targets.

## 0.5.0 — 2026-07-18

- Added exact gem and enchant validation for concrete equipped item links.
- Added installed, missing, and unknown state markers beside recommendations.
- Added duplicate-gem occurrence checks and equipment-change refreshes.
- Kept bag and bank copies unknown to avoid judging the wrong item instance.

## 0.4.0 — 2026-07-18

- Added a footer progress bar for the combined set of enabled gear lists.
- Counted duplicate target item IDs once and excluded gems and enchants.
- Used the existing equipment, bag, and cached personal-bank availability state.
- Withheld the percentage until the personal bank has been scanned.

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
