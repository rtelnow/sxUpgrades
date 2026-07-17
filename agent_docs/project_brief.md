# Project Brief (Persistent)

## Product

- **Name:** Sx Upgrades.
- **Repository:** `https://github.com/rtelnow/sxUpgrades`.
- **Product vision:** Move a player's exact Sixty Upgrades gear plan into WoW so desired loot and its sources are visible without opening a browser.
- **Tagline:** Перенеси план экипировки из Sixty Upgrades в игру и сразу увидь, какой лут тебе нужен.
- **Target audience:** Players of WoW TBC Classic Anniversary who plan gear in Sixty Upgrades and use loot/BiS addons but want their own lists available in game.
- **Primary tester:** The product owner; AI writes code and the owner verifies real-client behavior.
- **MVP target:** A free, installable 0.1 build after two development days / 16 focused hours.

## Problem

Sixty Upgrades is useful for planning, but its plan stays in a browser. Existing in-game addons can show loot or generic BiS sets but do not import the user's official Sixty Upgrades export. Players must alt-tab or manually recreate lists, especially when maintaining Main BiS, offspec and PvP/phase variants.

Sx Upgrades closes the gap with a local `Export → Copy → Paste` flow and fast in-game lookups.

## MVP Promise

After importing a valid official Sixty Upgrades JSON export, the player can:

1. keep multiple independently enabled lists in character profiles;
2. hover an item and see every active list it belongs to;
3. see imported gem/enchant recommendations without a false installed-state claim;
4. open a modern three-column window and find required items by raid and boss.

## Key Principles

1. End-to-end correctness and recoverable data.
2. All four P0 flows at sufficient quality.
3. A recognizable, usable implementation of the approved mockup.
4. Clear testing after every phase.
5. Decorative polish and P1 only after P0 passes.

Functionality and visual quality have equal product importance. Under the timebox, simplify decorative detail before simplifying core behavior.

## Design Direction

**Vibe:** modern, clean, compact, game-native and practical.

The approved reference is `design/sx-upgrades-main-window.png`:

- top controls for profile, phase, import and settings;
- colored list toggles;
- left slot navigation;
- central desired-item rows with memberships and expandable improvements;
- right raid/boss accordion with gray/yellow states and item counts;
- bottom import/status area and tooltip toggle.

Gold/yellow means relevant/active, gray means no current need, and WoW quality colors remain authoritative for item names. Meaning must also be communicated by icons/text/counts, not color alone.

## Non-Negotiable Constraints

- Target only TBC Anniversary 2.5.6 / Interface 20506 for MVP.
- In-game addon only; no website, server, external database or companion app.
- Runtime/monthly cost: $0.
- No product AI features.
- No runtime HTTP or hidden Sixty Upgrades endpoint.
- User data remains in SavedVariables.
- Raw JSON is discarded after normalization.
- No guessed item sources.
- No exact missing gem/enchant claim for a generic item link.
- Public release requires license/attribution review.

## Conventions

- One deliberate addon namespace.
- Lua 5.1-compatible syntax.
- PascalCase module files and public module methods; camelCase locals; uppercase constants/error codes.
- Import, DB, Index, Data, Tooltip, UI and GameAdapter remain separate.
- UI dispatches commands and renders view models; it does not edit DB tables.
- DB writes use copy-then-swap.
- Runtime index is rebuilt on state change, not searched exhaustively on hover.
- Events/explicit refresh replace permanent `OnUpdate` loops.
- All uncertain WoW API differences go through GameAdapter and a real-client test.

## Quality Gates

- Each phase has a gate in `AGENTS.md` and `agent_docs/testing.md`.
- Pure import/index logic uses fixtures or a reproducible harness.
- Real-client behavior is never marked complete without user confirmation.
- A failed test is fixed before the next phase.
- New bugs receive a regression fixture or exact manual reproduction step.
- `MEMORY.md` is updated after a verified phase, new blocker or approved architecture change.
- The release candidate must pass T01–T13 plus a 30-minute smoke session.

## Key Commands

No package-manager, test, lint or build command is currently configured. This is intentional and must not be replaced by invented npm commands.

- In WoW: `/console scriptErrors 1`.
- Reload: `/reload`.
- Open Sx Upgrades: `/sx` once implemented.
- Local checks: detect available Lua tooling first, then record exact commands in `agent_docs/tech_stack.md` and `MEMORY.md`.

## Source Documents

- Product scope: `docs/PRD-Sx-Upgrades-MVP.md`.
- Technical design: `docs/TechDesign-Sx-Upgrades-MVP.md`.
- Research and external evidence: `docs/research-Sx-Upgrades.md`.
- Visual reference: `design/sx-upgrades-main-window.png`.
- Current build state: `MEMORY.md`.

## Update Cadence

Update this brief only when a persistent project rule, product priority, target platform or quality gate changes with user approval. Keep task-level progress in `MEMORY.md`; do not turn this file into a changelog.
