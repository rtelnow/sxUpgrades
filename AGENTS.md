# AGENTS.md — Master Plan for Sx Upgrades

## Source of Truth

Read these files before planning implementation work:

1. `AGENTS.md` — current roadmap and non-negotiable rules.
2. `MEMORY.md` — active task, decisions, blockers, and completed work.
3. `docs/PRD-Sx-Upgrades-MVP.md` — WHAT and WHY.
4. `docs/TechDesign-Sx-Upgrades-MVP.md` — HOW.
5. Relevant file in `agent_docs/` — only the detail needed for the current task.

If documents disagree, stop and identify the conflict. The approved PRD controls product scope; the TDD controls implementation unless a newer decision is recorded in `MEMORY.md` with user approval.

## Project Overview & Stack

**App:** Sx Upgrades  
**Repository:** `rtelnow/sxUpgrades`  
**Stage:** MVP 0.1 development  
**User level:** Vibe-coder — AI writes code; the user guides and tests in WoW.  

**Overview:** Sx Upgrades is a free, standalone in-game addon for World of Warcraft: The Burning Crusade Classic Anniversary. It imports an official Sixty Upgrades JSON export through copy/paste, stores multiple gear lists per character profile, marks desired items in standard game tooltips, and shows required loot grouped by raid and boss in a modern window based on `design/sx-upgrades-main-window.png`.

**Stack:** WoW-compatible Lua 5.1, TBC Anniversary 2.5.6 (`## Interface: 20506`), native WoW Frame API, local SavedVariables, vendored `rxi/json.lua`, and a generated local TBC source pack. There is no backend, network API, database server, telemetry, authentication, payment system, or AI feature in the product.

**Critical constraints:**

- Two development days / 16 focused hours for MVP.
- Runtime and monthly cost must remain $0.
- The product is an in-game addon only; no website, server, or companion app.
- The four P0 features are import/profiles/lists, tooltip markings, boss/source view, and the modern main window.
- All code must run in the TBC Anniversary client and remain Lua 5.1 compatible.
- User data stays local. Raw imported JSON is not retained after normalization.
- Unknown sources must be shown as unknown or non-boss types, never assigned to a guessed boss.
- Exact installed gem/enchant validation and owned/progress tracking are post-MVP.

## Active Phase & Roadmap

The current state is maintained in `MEMORY.md`. Do not infer completion from planned files.

| Phase | Goal | Gate |
|---|---|---|
| D1.1 — Scaffold | TOC 20506, addon namespace, lifecycle, `/sx` version response | Addon loads without a Lua error |
| D1.2 — DB + Profiles | Versioned SavedVariables and current-character profile | Data survives `/reload` |
| D1.3 — Import | JSON decoder, Sixty adapter, validation, preview, atomic commit | Three fixtures produce expected results |
| D1.4 — Runtime Index | `itemID → memberships` and rebuild triggers | One item resolves to two lists |
| D1.5 — Tooltip | Safe hooks and list/enhancement recommendations | No duplicate lines in game tooltips |
| D1.6 — Day 1 Gate | End-to-end import to tooltip | Real export survives `/reload` |
| D2.1 — Main Window | Theme and three-column shell | Window opens, moves, and persists position |
| D2.2 — Gear + Import UI | Slot/item rows and modal import | Repeat import works from the window |
| D2.3 — Sources | Versioned source pack and boss-needs index | Control raid has correct bosses/counts |
| D2.4 — Boss UI | Accordion, item hover, Shift-click | Source flow works end-to-end |
| D2.5 — Visual Pass | Match mockup hierarchy, colors, spacing, states | No overflow in control data |
| D2.6 — Release Candidate | Smoke test and ZIP | T01–T13 pass; no blocker |

Implement one phase at a time. Do not begin the next phase until its gate is verified or the user explicitly changes the plan.

## Setup & Commands

Do not invent package-manager commands. This project has no Node/Python runtime dependency for the addon.

- **Install dependencies:** none for runtime. Vendor only approved libraries with license notices.
- **Development:** edit Lua/runtime files in the repository root according to `agent_docs/tech_stack.md`.
- **Syntax check:** no command is configured yet. Detect an available Lua 5.1-compatible checker before using one; otherwise report that syntax verification remains unrun.
- **Automated tests:** no test runner is configured yet. Pure-logic fixtures and harness are introduced in D1.3.
- **In-game test:** copy/package runtime files as `SxUpgrades` under `_anniversary_/Interface/AddOns/`, enable `/console scriptErrors 1`, then follow `agent_docs/testing.md`.
- **Reload:** `/reload` inside WoW after installing a changed build.
- **Open UI:** `/sx` once D1.1/D2.1 supplies the relevant behavior.
- **Build/package:** no script is configured yet. Do not claim a release ZIP was built until a reproducible command or manual packaging checklist exists.
- **Git/pre-commit:** Git CLI and hooks are not currently available in this workspace. Never claim a commit or hook passed without evidence.

## Protected Areas

Do not modify these without explicit user approval:

- `docs/PRD-Sx-Upgrades-MVP.md` — approved product scope.
- `docs/TechDesign-Sx-Upgrades-MVP.md` — approved architecture and delivery plan.
- `docs/research-Sx-Upgrades.md` — research record.
- `design/sx-upgrades-main-window.png` — approved visual reference.
- Existing SavedVariables migration steps once released.
- Vendored third-party library code under `Libs/`, except an explicitly reviewed compatibility patch.
- Generated source data under `Data/TBC/`; change the generator/provenance process instead of hand-editing bulk data.
- License and attribution files.
- Release or GitHub workflow configuration once added.

Creating a new file required by the active phase is allowed after plan approval. Deleting or replacing existing user work always requires explicit confirmation.

## Architecture Rules

- Use a single addon namespace, exposed deliberately from `Core/Init.lua`. Avoid accidental globals; only the addon namespace and declared SavedVariables may be global.
- Import code understands Sixty JSON but cannot write UI or mutate the database directly.
- Validation/normalization returns a new internal model or a stable error code.
- DB commits are copy-then-swap. A failed import or migration must leave prior data intact.
- Runtime indexes are derived in memory and rebuilt only after import, list toggle/delete, or profile switch.
- Tooltip code performs an indexed lookup. It never parses JSON or scans all profiles on hover.
- UI reads state and dispatches commands; it does not edit SavedVariables tables directly.
- Source data is versioned and independent from user lists.
- WoW API differences stay in `Core/GameAdapter.lua`.
- Do not use a permanent `OnUpdate` loop when an event or explicit refresh is sufficient.
- Informational item buttons must not use protected combat actions.

See `agent_docs/code_patterns.md` for canonical Lua examples.

## Coding Conventions

- **Compatibility:** Lua 5.1 syntax only; no `goto`, `_ENV`, `continue`, or unverified Retail-only APIs.
- **Files/modules:** PascalCase file names matching the TDD, such as `MainWindow.lua` and `GameAdapter.lua`.
- **Public module methods:** PascalCase, e.g. `Sx.Index.Rebuild()`.
- **Local functions/variables:** camelCase.
- **Constants/error codes:** `UPPER_SNAKE_CASE`.
- **Event names and WoW constants:** retain Blizzard spelling.
- **Formatting:** four spaces; no tabs; keep functions focused and early-return on invalid state.
- **Comments:** explain why a compatibility or safety choice exists, not obvious syntax.
- **Dependencies:** inspect `agent_docs/tech_stack.md` and existing `Libs/` before adding anything.
- **Localization:** user-visible addon strings go through the locale table; item names come from WoW when possible.
- **Errors:** return stable codes from pure logic; convert them to localized, user-safe text at the UI boundary.

## Testing Expectations

- Pure import, validation, and indexing logic receives fixture-based tests or a reproducible harness.
- Every phase has an explicit in-game gate.
- Never call a task complete solely because Lua looks correct.
- The user is the real-client tester. Give exact, short steps and state what evidence is still needed.
- Do not skip a failing check, weaken an assertion, or hide a Lua error to finish a phase.
- Run the relevant subset from `agent_docs/testing.md` after every logical change.
- Before a release candidate, complete `REVIEW-CHECKLIST.md` and T01–T13.

## Agent Behaviors

The following behaviors instantiate the boilerplate's persistent instructions for this project.

### How I Should Think

1. **Understand Intent First:** Before answering, identify what the user actually needs and the active phase.
2. **Ask If Unsure:** If critical information is missing and cannot be safely discovered, ask one specific question.
3. **Plan Before Coding:** Propose a brief plan, ask for approval, then implement.
4. **Verify After Changes:** Run available tests/checks and request the exact in-game verification after each feature.
5. **Explain Trade-offs:** When recommending a decision, mention the practical alternative and why it was not chosen.

## Plan → Execute → Verify

1. **Plan:** Name the active phase, files to change, acceptance criteria, and verification steps. Wait for approval before implementation.
2. **Execute:** Implement only that phase with focused edits. Preserve unrelated user changes.
3. **Verify:** Run every available local check, inspect the diff/files, then provide the user with an in-game test.
4. **Record:** Update `MEMORY.md` with verified progress, decisions, blockers, and the next phase. Do not mark an in-game gate complete until the user reports success.

## Communication for a Vibe-Coder

- Lead with the visible result and what the user should do next.
- Explain errors in plain Russian unless the user requests another language.
- Keep technical details available but do not make the user interpret stack traces alone.
- Ask for exact error text, steps, and a screenshot when visual behavior matters.
- Distinguish clearly between locally verified, awaiting in-game test, and complete.
- One blocking question at a time.

## What NOT To Do

- Do NOT delete files or user data without explicit confirmation.
- Do NOT change SavedVariables schemas without a migration and recovery plan.
- Do NOT add features outside the active MVP phase.
- Do NOT skip tests because a change appears simple.
- Do NOT bypass failing checks or pre-commit hooks.
- Do NOT use deprecated, Retail-only, or guessed WoW API patterns.
- Do NOT call hidden Sixty Upgrades endpoints or add runtime HTTP/network dependencies.
- Do NOT store raw Sixty JSON after successful import.
- Do NOT guess item sources.
- Do NOT create a global function/table for every module.
- Do NOT add Ace3/AceGUI or another dependency without explicit approval and a documented trade-off.
- Do NOT claim an in-game test, Git action, build, or deployment succeeded without evidence.
- Do NOT start optional progress/owned/enhancement-check features before all four P0 flows pass.

## Checkpoints & Coordination

- Create a checkpoint/commit after each verified phase once Git is available.
- Pre-commit automation must enforce available syntax/tests when tooling exists; do not block initial work on unavailable tooling.
- If multiple agents are explicitly requested, assign non-overlapping files and require the lead to review integration. Never allow two agents to edit the same runtime module concurrently.
- Keep long-lived context in `MEMORY.md` and detailed rules in `agent_docs/`; keep tool-specific configuration files short.

## Definition of Agent Success

The agent succeeds when it delivers the active phase without expanding scope, verifies everything it can locally, gives a clear in-game check, records the truthful state in `MEMORY.md`, and leaves the workspace easier for the next agent to understand.
