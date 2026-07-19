# Testing Strategy

## Principle

Sx Upgrades runs inside WoW, so source inspection alone is not proof. Use two layers:

1. fixture/harness checks for pure import, validation and index logic;
2. manual verification in the real TBC Anniversary 2.5.6 client for WoW API, SavedVariables, tooltip and UI behavior.

The human owner performs real-client gates. The AI must provide exact steps and must not mark them passed before the user confirms the result.

## Frameworks

- **Unit tests:** No framework configured yet. Add a minimal Lua 5.1-compatible harness in D1.3 if a compatible interpreter is detected; otherwise keep pure fixtures and run them through an in-addon debug harness.
- **Integration tests:** Real-client scenarios for import → DB → index → tooltip/UI.
- **E2E:** Manual top user journey in WoW.
- **Visual tests:** Screenshot comparison with `design/sx-upgrades-main-window.png`.
- **Lua errors:** `/console scriptErrors 1`; BugGrabber/BugSack optional and not a dependency.
- **Coverage:** No numeric code-coverage requirement for MVP. Every P0 acceptance criterion and pure critical branch must have a fixture or manual scenario.
- **Pre-commit hooks:** Not configured because Git CLI/tooling is unavailable. Once available, add only commands that actually exist and update this file.

Never use generic commands such as `npm test`, `npm run lint`, or `tsc` for this Lua addon.

## Rules & Requirements

- Every P0 acceptance criterion needs a fixture, phase gate or explicit real-client scenario.
- Run the relevant checks after each feature and fix failures before continuing.
- Never skip, weaken or replace a failing assertion to make a phase pass.
- Never report an unavailable test tool as a successful test run.
- Real-client gates require user confirmation.
- Before a release candidate, complete `REVIEW-CHECKLIST.md` using Lua/WoW equivalents where generic web checks are not applicable.
- Record verified state, failures and new architectural decisions in `MEMORY.md`.

## Execution

No automated command exists yet. When D1.3 adds a Lua-compatible harness, record the exact all-tests and single-fixture commands here. Until then:

1. inspect changed files and validate all available local checks;
2. install the runtime folder in the TBC Anniversary client;
3. run the phase gate below;
4. capture the full Lua error and reproduction if it fails;
5. update `MEMORY.md` only with truthful verified state.

## Fixture Set

Create these only when D1.3 begins:

```text
Tests/fixtures/sixty-minimal.json
Tests/fixtures/sixty-full.json
Tests/fixtures/sixty-invalid.json
```

Required fixture cases:

- valid minimal `items` array;
- full export with phase, gems, enchant and optional wishlist;
- missing talents/buffs;
- no gems/enchant;
- empty items;
- damaged JSON;
- numeric item ID represented as string;
- unknown slot;
- oversized input boundary;
- repeat import as replacement;
- repeat import as new list;
- different class/version warning;
- duplicate itemID in two ring/trinket entries;
- one item in multiple lists.

Use anonymized real exports when possible. Do not commit personal names or public set identifiers unnecessarily.

## Pure Logic Checks

### Import and validation

- Decoder failures become `INVALID_JSON`.
- Empty text becomes `IMPORT_EMPTY`.
- Over-limit text becomes `IMPORT_TOO_LARGE`.
- Missing/invalid `items` becomes `UNSUPPORTED_SCHEMA` or `NO_VALID_ITEMS` as specified.
- IDs are positive integers.
- Slots use internal constants.
- Names are bounded.
- Gems are bounded to four per entry.
- Unknown fields do not break import.
- Warnings count skipped entries.
- Raw JSON is not present in committed data.

### DB and profiles

- First load creates a GUID-keyed profile.
- Lists in different profiles do not mix.
- Replace/new behavior keeps unrelated lists.
- Failed commit leaves the old list unchanged.
- Schema version is present.
- Future migration failure retains prior data.

### Runtime indexes

- One itemID maps to every enabled membership.
- Disabled lists are excluded.
- Duplicate slot entries remain distinct runtime memberships but are grouped by
  itemID inside each concrete Loot Sources section.
- Deleting/replacing/toggling rebuilds index once.
- Boss and source counts use unique item IDs within that concrete source.
- Multiple sources are preserved.
- Unknown and typed non-boss sources are not assigned to a boss.

## Mandatory Real-Client Scenarios

| ID | Scenario | Steps | Expected result |
|---|---|---|---|
| T01 | Clean install | Install runtime folder, enable Lua errors, enter world | Addon loads with no critical Lua error |
| T02 | Open UI | Run `/sx` | Current phase behavior opens or reports version as specified; D2.1 opens window |
| T03 | Full import | Open Import, paste full valid JSON, confirm | Preview counts are correct and list saves |
| T04 | Invalid import | Paste damaged JSON after a working list exists | Clear error; prior list remains unchanged |
| T05 | Multiple memberships | Import/enable two lists containing one control item; hover it | Both list names appear exactly once |
| T06 | Toggle list | Disable one of the lists | It disappears from tooltip and boss counts after refresh |
| T07 | Chat link | Click/hover an item link in chat | ItemRefTooltip contains the correct Sx block |
| T08 | Persistence | Move window/change setting, run `/reload`, reopen | Profile, lists, position and setting survive |
| T09 | Uncached item | Display an item not in cache | Safe loading state, then refreshed item data |
| T10 | Control raid | Select a raid with mixed needed/not-needed bosses | All bosses visible; needed yellow/gold; zero gray; counts correct |
| T11 | Boss item interaction | Hover and Shift-click a boss item | Standard item tooltip; chat link behavior works |
| T12 | Unknown/non-boss source | Import a crafted/PvP/unknown item | It is not assigned to a random boss |
| T13 | Enhancement recommendation | Import entry with gems/enchant; hover generic item | Recommendation shown; no false “missing” assertion |
| T14 | Smoke session | Play normally for 30 minutes with common tooltip interactions | No blocker, duplicate Sx lines or noticeable hover delay |
| T15 | Unknown specialization | Preview a same-class export without recognizable talents | Class-specific selector appears; save stays disabled until one specialization is selected |
| T16 | Class mismatch | Preview an export for another class | Localized error appears; no preview can be committed and existing lists remain unchanged |
| T17 | Delete list | Right-click a list name, cancel once, then confirm | Cancel preserves it; confirm removes it, refreshes all views, and survives `/reload` |
| T18 | Empty equipment icons | Open the main window with at least one empty tracked category | Every empty category uses the matching Blizzard character-slot icon; populated categories still use item icons |
| T19 | Hover outlines | Move the pointer across header buttons, equipment categories, center items/enhancements, source sections, bosses, and right-column items | Each hovered row gains a slightly thicker outline and restores its exact prior state on leave |

## Phase Gates

### D1.1 — Scaffold

- TOC has Interface 20506 and only existing runtime files.
- Addon loads in TBC Anniversary.
- `/sx` produces the specified minimal response.
- No Lua error on login or `/reload`.

### D1.2 — DB + Profiles

- Current GUID profile is created.
- Schema version is recorded.
- Data survives `/reload` and a normal logout/login.
- No existing SavedVariables are erased on invalid state.

### D1.3 — Import

- Minimal/full/invalid fixtures have expected outcomes.
- Preview counts entries/gems/enchants.
- Replace/new flow behaves correctly.
- Failed import does not modify DB.

### D1.4 — Runtime Index

- One itemID resolves to two active lists.
- Disabled list and different profile are excluded.
- Duplicate ring/trinket entries remain separate.

### D1.5 — Tooltip

- T05 and T07 pass.
- Repeated hover creates no duplicate lines.
- Toggle prevents all Sx lines.
- Generic link shows recommendation, not installed-state claim.

### D1.6 — Day 1 Gate

- Real export completes import → `/reload` → tooltip.
- No blocking Lua error remains.

### D2.1–D2.2 — Main/Gear/Import UI

- `/sx` opens/closes the frame; Esc closes it.
- Frame moves and persists position.
- Profile/list/slot/item data is visible.
- Repeat import works from the modal.
- Long text does not leave its row.

### D2.3–D2.4 — Sources/Boss UI

- T10–T12 pass.
- Boss counts update with list toggle.
- Hover/Shift-click uses standard game behavior.

### D2.5 — Visual Gate

- Capture screenshot at normal UI scale.
- Compare three-column proportions, header/footer, hierarchy, colors and active/disabled states to the approved mockup.
- Check empty, typical and overflow datasets.
- Function/readability fixes precede decorative tweaks.

### D2.6 — Release Candidate

- T01–T13 all confirmed.
- T14 smoke test complete or explicitly awaiting user evidence.
- Runtime ZIP contains one `SxUpgrades` folder and no internal agent/docs/test artifacts.
- Version metadata matches.
- Licenses/provenance present.

## Compatibility Checks

When available, test with AtlasLoot and Pawn enabled together. Sx must add tooltip content through hooks without replacing or deleting other addons' lines.

Test at least:

- bag/equipment/loot or merchant GameTooltip;
- ItemRefTooltip from chat;
- shopping comparison tooltips if present in target client;
- `/reload`;
- clean SavedVariables and existing SavedVariables;
- ruRU and enUS strings that affect layout.

## Visual Verification Loop

1. **Generate:** implement one UI phase.
2. **Render:** user opens the window in WoW and captures a screenshot.
3. **Inspect:** compare layout, overflow, contrast and states with the reference.
4. **Refine:** make focused corrections.
5. **Re-render:** repeat until the phase criteria pass.

Do not use browser/mobile checks for this project; the relevant viewport is the WoW UI at actual UI scale.

## Failure Report Template

```text
Build/commit:
WoW client version:
Locale and UI scale:
Exact steps:
Expected result:
Actual result:
Full Lua error/stack trace:
Still happens after /reload: yes/no
Screenshot if visual:
```

Every fix must preserve this reproduction as either a fixture or a documented manual step.

## Before Declaring a Phase Complete

- [ ] All available local checks were run and their result is reported.
- [ ] No check was skipped or weakened to pass.
- [ ] No unrelated user file was changed.
- [ ] Relevant phase gate passed in the real client or is clearly marked “awaiting user test.”
- [ ] Acceptance criteria from `agent_docs/product_requirements.md` remain satisfied.
- [ ] `MEMORY.md` records verified state and next step.
- [ ] New architectural choices are documented.

If a tool is unavailable, state that plainly. Unavailable verification is not a pass.
