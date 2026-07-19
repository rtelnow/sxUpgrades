# Changelog

## 0.11.0 — 2026-07-19

- Added a slightly thicker rounded outline while hovering shared buttons,
  selectors, equipment categories, item and enhancement rows, source sections,
  and boss rows.
- Restored each row's original normal, selected, expanded, or completed styling
  when the pointer leaves it.

## 0.10.0 — 2026-07-19

- Added Blizzard's standard empty-slot artwork to equipment categories that
  have no tracked item, while preserving real item icons for populated slots.

## 0.9.0 — 2026-07-19

- Added a required class-specific specialization selector when talent inference
  cannot identify the imported build.
- Blocked preview and commit when an export targets a different character class.
- Added right-click list deletion with explicit confirmation or cancellation.
- Kept deletion atomic by rebuilding the runtime index before replacing the
  saved profile and selecting a deterministic fallback active list.

## 0.8.0 — 2026-07-18

- Added account-wide in-game font-size controls for equipment categories and
  counters, item names, and raid/boss names.
- Kept item metadata two pixels smaller than the configured item-name size.
- Made equipment rows and Loot Sources raid/boss rows respond to font changes.
- Scaled boss skull icons together with the raid/boss font setting.
- Grouped duplicate Loot Sources entries by item while preserving list-color
  markers and counting each unique item once per source.
- Removed item IDs and list names from compact list-membership metadata.
- Changed raid, dungeon, source-category, and boss badges to acquired/total
  progress counters with gray, gold, and green progress states.

## 0.7.0 — 2026-07-18

- Added dedicated TGA graphics for missing, owned/installed, and unknown states.
- Restyled raid, boss, and nested loot rows as rounded auction-style cards.
- Added quality-colored borders to nested loot icons.
- Matched center-column item icon borders to the Loot Sources cards.
- Lightened the base, panel, row, and completed-item backgrounds.
- Enlarged item availability graphics and placed them before item icons.
- Kept the center item header anchored while enhancement rows expand below it.
- Moved 27x27 enhancement-state graphics before their 34x34 icons.
- Increased enhancement names to 16 px and list metadata to 14 px.
- Vertically centered each enhancement text block against its icon.
- Changed slot counters to show owned unique items over tracked unique items.
- Increased item names to 16 px and item metadata to 14 px in both item columns.
- Vertically centered each item text block against its icon in both columns.
- Changed the progress bar to gold with black text across the center column.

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
