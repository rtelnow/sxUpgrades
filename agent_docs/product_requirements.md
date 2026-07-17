# Product Requirements

This is the implementation-facing extraction of the approved PRD. The complete source remains `docs/PRD-Sx-Upgrades-MVP.md`.

## Product and Goal

**Product:** Sx Upgrades — a free in-game addon for World of Warcraft: The Burning Crusade Classic Anniversary 2.5.6.

**One-line value:** Перенеси план экипировки из Sixty Upgrades в игру и сразу увидь, какой лут тебе нужен.

**MVP goal:** In two development days, deliver one complete working flow:

1. export a build from Sixty Upgrades;
2. paste the export into the addon;
3. see desired-item information in game tooltips;
4. open Sx Upgrades and find desired items by raid and boss.

The product owner is the only required MVP tester. Public release is not part of the two-day deadline.

## Target User and Primary Story

**Target user:** A TBC Anniversary player who plans gear with Sixty Upgrades, runs dungeons/raids, understands basic WoW mechanics, and does not need to know addon development.

**Primary story:**

> Роман готовится к рейду и хранит Main BiS и альтернативный список в Sixty Upgrades. После установки Sx Upgrades он один раз вставляет официальный JSON-экспорт. Во время рейда Роман наводит курсор на предмет и сразу видит, в какие его списки тот входит. Перед следующим рейдом он открывает окно аддона и видит, с каких боссов ещё нужны предметы.

**Aha moment:** The player sees “Нужен: Main BiS, Phase 2” on a dropped item and makes a decision without opening a browser.

## P0 — Must Have

### 1. Import, Profiles and Multiple Lists

**What:** Manual import of the official Sixty Upgrades JSON export through a paste field. Data is stored locally in a character profile. One profile supports multiple independently enabled lists.

**User story:**

> Как игрок, я хочу импортировать несколько планов экипировки, чтобы сравнивать один предмет со всеми актуальными списками.

**Acceptance criteria:**

- [ ] `/sx` opens the addon and Import opens a paste field.
- [ ] A valid export imports in at most three actions: open, paste, confirm.
- [ ] Preview shows the list name and recognized item, gem and enchant counts.
- [ ] Invalid/unsupported JSON shows a clear error and does not corrupt saved data.
- [ ] The user can create at least two lists, enable/disable each and switch profile.
- [ ] Re-import offers replace existing or save as new.
- [ ] Desired gems and enchants are stored with the entry for display and future checking.

### 2. Game Tooltip Markings

**What:** Standard item tooltips receive a compact Sx Upgrades block containing all active lists with the itemID and imported desired gems/enchant.

**User story:**

> Как игрок, я хочу видеть нужность предмета прямо при наведении, чтобы не сверяться с браузером во время игры.

**Acceptance criteria:**

- [ ] One item correctly lists every active list containing it.
- [ ] A disabled list disappears from the tooltip immediately after state refresh.
- [ ] Desired gems/enchants are shown by name without claiming they are absent from a generic item link.
- [ ] Reopening a tooltip does not duplicate Sx lines.
- [ ] The tooltip module can be disabled completely.
- [ ] Hovering ordinary items creates no noticeable delay or Lua error.

### 3. Raids, Bosses and Required Loot

**What:** A dedicated area groups active-list entries by raid and boss using a local TBC index.

**User story:**

> Как рейдер, я хочу видеть всех боссов выбранного рейда и число нужных вещей у каждого, чтобы планировать приоритетные походы.

**Acceptance criteria:**

- [ ] Every boss in the selected raid's local index is visible.
- [ ] Bosses with zero needed items are gray; bosses with needed loot are yellow/gold.
- [ ] The count beside a boss matches requirements from active lists.
- [ ] Needed items appear after/under the boss and open a standard game tooltip on hover.
- [ ] Disabling a list recalculates colors, counts and items.
- [ ] Unknown, crafted, reputation and PvP sources are not assigned to a random boss and use a separate section.

### 4. Modern Main Window Based on the Mockup

**What:** One in-game window combines profile selection, lists, gear and sources. Its structure follows `design/sx-upgrades-main-window.png`.

**User story:**

> Как игрок, я хочу управлять билдами и источниками в одном понятном окне, чтобы аддон ощущался современным и не перегружал игру.

**Acceptance criteria:**

- [ ] The window opens/closes through `/sx` and its close button.
- [ ] Current profile, list toggles, items and source panel are visible.
- [ ] Long names do not escape controls and are available in full via tooltip.
- [ ] Item buttons support standard hover and Shift-click chat links.
- [ ] Size/position and selected profile survive `/reload`.
- [ ] In two days, preserve structure, density and hierarchy before pixel-perfect decoration.

## P1 — Nice to Have Only If Time Remains

- **Progress:** `получено / всего` for the target set.
- **Manual ownership:** Mark an item as acquired manually.
- **Minimap button:** Open the main window from the minimap.
- **Onboarding polish:** Improved empty states and a short first-run instruction.

P1 must not start until all four P0 flows pass their gates.

## Not in the Two-Day MVP

| Feature | When to reconsider |
|---|---|
| Exact automatic validation of installed gems/enchants | Version 1.1 after testing owned item links in the real client |
| Full BiS progress based on equipment and upgrades | Version 1.1–1.2 |
| Classic Era, SoD, WotLK and Cataclysm support | After TBC adapter/data-pack stabilization |
| Automatic import from a Sixty URL | Not without an official API and an external app/server, which is outside this product |
| Inter-player/cloud profile sync | Only after proven demand and a security design |
| Complete source localization | After functional MVP testing |
| CurseForge/public publication | After testing and license/permission review |

## Success Metrics

No server analytics are required. The owner measures success using the manual checklist.

| Metric | Target at end of day 2 | Measurement |
|---|---:|---|
| Complete user flow | One successful import → tooltip → boss pass | Real TBC Anniversary client |
| Import compatibility | Three real exports without editing JSON | Builds with varied lists/slots |
| Membership accuracy | 100% of control items show expected active lists | Compare to Sixty exports |
| Critical errors | Zero blocking Lua errors | Clean install, `/reload`, repeat import and 30 minutes of ordinary play |

## UI/UX Requirements

**Design words:** modern, clean, compact, game-native, practical.

**Visual principles:**

1. Needed actions/items are obvious at first glance.
2. Gold/yellow indicates relevant/active; gray indicates no current need.
3. Retain WoW character without the visual overload of older loot browsers.
4. Use standard game item tooltips and links instead of copying stats.
5. Meaning is not communicated by color alone.

**Required areas:**

- profile selector;
- active phase/list context;
- import and settings actions;
- colored list toggles;
- slot navigation;
- desired-item list;
- imported gem/enchant recommendations;
- raid/boss source accordion;
- item hover and Shift-click;
- import/status footer and tooltip toggle.

Progress bar is P1 and must not show fake progress without reliable owned-state.

## Constraints

- Development: two days / 16 focused hours.
- Budget: $0 development/runtime requirement; $0 monthly operating cost.
- Team: AI-assisted implementation, one human product owner/tester.
- Platform: in-game TBC Anniversary addon only.
- Runtime: Lua 5.1-compatible; Interface 20506.
- Data: local SavedVariables only; no raw export retention.
- Network: none.
- Source data: local, versioned, licensed/provenanced TBC index.
- Scope: four P0 features before visual extras or P1.

## Definition of Done

- [ ] All four P0 features work without placeholders.
- [ ] Clean install loads without critical Lua errors.
- [ ] Three real exports import without editing JSON.
- [ ] Two active lists appear correctly on one control item.
- [ ] Disabling a list updates tooltip and boss counts.
- [ ] Every boss in the control raid is visible; needed bosses/counts are correct.
- [ ] Hovering an item in the window opens the standard game tooltip.
- [ ] Profile and UI state survive `/reload`.
- [ ] Invalid import does not damage existing data.
- [ ] Desired gems/enchants import and display without false installed-state claims.
- [ ] A 30-minute manual session finds no blocking error.
- [ ] Code/source data include clear license/provenance information.

## Simplification Order

If time is insufficient, simplify in this order:

1. animations, resizing and secondary hover effects;
2. custom dropdown styling;
3. Settings beyond tooltip toggle;
4. progress/owned-state;
5. exact enhancement checking;
6. detailed non-boss categories, while keeping a truthful “Other/Unknown” state.

Do not silently remove import, multiple lists, tooltip, three-column window or the basic boss/source panel.
