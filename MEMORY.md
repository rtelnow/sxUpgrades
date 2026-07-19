# System Memory & Context

## Active Phase & Goal

**Current phase:** P1.10 — Unified Hover Border (accepted)
**Current goal:** Select and plan the next post-MVP refinement.

**State:** D2.6/MVP 0.1.0 through P1.10/0.11.0 are accepted. T18 and T19 passed in the real client: empty equipment categories use Blizzard slot artwork; hoverable buttons and rows gain a stronger outline; and an expanded center-column item persistently keeps the emphasized hover background and thick gold outline. Archive and installed-file hash checks pass. No SavedVariables schema changed. A standalone Lua 5.1 checker remains unavailable.

### Next Steps

1. Choose the next post-MVP refinement and propose its focused implementation plan.
2. Do not push or publish without an explicit owner request.

## Architectural Decisions

- 2026-07-18 — The owner removed manual acquired-item marking from the product roadmap. Any future owned/progress state must come from verified game data rather than a user-maintained flag.
- 2026-07-18 — Automatic owned-state is binary per itemID: present or absent across equipped slots, carried bags, and the current character's bank/bank bags; copy counts are intentionally out of scope. Bank data is refreshed and persisted when the bank is opened because the WoW API cannot inspect closed-bank contents remotely; the UI must not imply an unscanned bank is current.
- 2026-07-17 — Build a standalone modular WoW addon using Lua 5.1-compatible syntax and native WoW Frame APIs.
- 2026-07-17 — Target TBC Classic Anniversary 2.5.6 with `## Interface: 20506` for MVP.
- 2026-07-17 — Use manual official Sixty Upgrades JSON copy/paste; no HTTP, hidden GraphQL, server, or companion app.
- 2026-07-17 — Vendor `rxi/json.lua` under MIT for JSON decoding and isolate the external schema in `Import/Sixty.lua`.
- 2026-07-17 — Store profiles/lists in local SavedVariables and apply imports with copy-then-swap semantics.
- 2026-07-17 — Build in-memory `itemID → memberships` and boss-needs indexes; tooltip rendering never scans all lists.
- 2026-07-17 — Use a versioned, normalized, locally bundled TBC source pack with provenance and compatible licensing.
- 2026-07-18 — Keep the source pack AtlasLoot-only. The owner cancelled Questie/QuestieDB integration after its separate GPLv3 repository was found; unresolved items remain under `Source not found` rather than being guessed.
- 2026-07-17 — Use pure Lua dynamic Frames for the main window; no AceGUI and no XML solely for structure in MVP.
- 2026-07-17 — Treat imported gems/enchants as recommendations in 0.1; exact installed-state validation is deferred.
- 2026-07-17 — Codex is the active coding assistant. `AGENTS.md` is its primary persistent instruction file; no unrelated Claude/Cursor/Gemini configuration was generated.
- 2026-07-17 — Never automate input or control the World of Warcraft client. The owner considers this an EULA violation. All real-client interaction must be performed manually by the owner; Codex may only edit/install addon files and inspect user-provided evidence.
- 2026-07-17 — Whenever the owner must open or copy a local file for a test, provide a direct clickable link to that exact file in the same instruction. Never refer to a fixture only by a descriptive name.
- 2026-07-17 — After installing every build that needs owner verification, show a native Windows notification titled `Sx Upgrades` with the text `Готово для теста`, then provide test steps and clickable file links in chat. This does not authorize any automated interaction with WoW.
- 2026-07-17 — After the owner provides the final D1.5 tooltip screenshot, perform one approved tooltip-layout refinement: place gem recommendations adjacent to the item's socket lines and the enchant recommendation immediately after the item's special-effect/stat block. Do not implement this before the screenshot; preserve compatibility with other tooltip addons.
- 2026-07-18 — P1.1 uses a standalone native minimap button with the approved `Media/MinimapIcon.tga`; no Ace3 or LibDBIcon dependency. Left-click toggles MainWindow, dragging attaches a temporary OnUpdate only for the drag duration, and the normalized angle is stored per character without a schema bump. The feature still requires its real-client gate.
- 2026-07-18 — The owner explicitly approved GPL-2.0-only for the complete Sx Upgrades distribution so the AtlasLootClassic-derived source pack remains license-compatible. The release includes the top-level notice, full GPL v2 text, MIT notice for `rxi/json.lua`, and source-pack provenance.
- 2026-07-18 — Release packages are produced by `tools/package_release.ps1` from the TOC manifest plus explicit notice files. ZIP entries use portable forward-slash paths under one `SxUpgrades` root and exclude development-only artifacts.
- 2026-07-18 — The owner superseded the old phase-control UI requirement: phase metadata remains normalized and stored, but is no longer displayed in the main-window header. The remaining requested refinements must be implemented and tested one at a time.
- 2026-07-18 — Imported-list specialization is derived from the talent tree with the greatest allocated-point total. Names and stat-weight profile labels are not authoritative specialization signals; missing talent data produces an explicit Unknown specialization.
- 2026-07-18 — Sixty's compact talent link omits the numeric rank of maxed talents. The adapter combines link tree placement with the exact total from exported talent ranks, treats a close result as Unknown, and stores only class/spec metadata rather than raw talent data.
- 2026-07-18 — The owner reconfirmed that enhancement status circles must represent actual gems/enchants on the equipped item, then chose to keep that validation deferred. The current visual pass does not claim installed state.
- 2026-07-18 — P1.4 exact enhancement state is evaluated only from a concrete equipped item link. The same item in bags or the bank still counts as available, but its enhancements remain unknown; an equipped copy may be reported missing only when the imported recommendation has a comparable `enchantID` or gem itemID.
- 2026-07-18 — P1.5 Loot Sources counts each existing source membership as outstanding until its itemID is known to be available. A single owned itemID therefore completes all selected-list memberships for that item; completed memberships remain visible, and an unscanned bank never causes an item to be hidden as completed.
- 2026-07-18 — P1.6 uses the modern Retail Auction House as its visual language while preserving the existing three-column product structure. Missing known states use a red hollow circle, owned/installed states use a green circle with a check, and truly unknown states retain the yellow question mark. Loot Sources uses rounded raid/boss/item cards, and the progress bar is gold with black text across the center-column width.
- 2026-07-19 — P1.7 exposes three account-wide font controls from 10 through 24 px: equipment categories and counters share one control, item names use one control, and raid/boss names share one control. The older stored `slotCounts` value remains tolerated but is no longer exposed or rendered, avoiding a destructive SavedVariables migration.
- 2026-07-19 — Loot Sources groups memberships by itemID only within each concrete boss/non-boss source. One visible row and one badge count represent the item, while color markers preserve every selected-list membership. The runtime index remains membership-complete for tooltips and other consumers.
- 2026-07-19 — Loot Sources raid/dungeon, non-boss category, and boss badges show acquired unique items over total unique items. Counter text is gray at zero progress, gold when partial, and green when complete; its size follows the shared raid/boss font control.
- 2026-07-19 — A known imported class that differs from the current profile class is a stable import error at both Preview and Commit boundaries. Missing class metadata remains backward-compatible and cannot offer class-specific specialization choices.
- 2026-07-19 — When a known same-class export has no inferred specialization, Import requires an explicit choice from that class's three TBC talent specializations before New or Replace can commit.
- 2026-07-19 — List deletion is available only from a right-click confirmation dialog. Cancel is non-mutating; confirmation deletes on a copied profile, rebuilds the runtime index, then swaps the profile and selects the first remaining list ID if the active list was removed.

## Known Issues & Quirks

- Four progress-bar texture concepts are available under `design/progress-bars/`; no variant has been selected, converted to a runtime TGA, or integrated. The current `WHITE8X8` fill and P1.9 runtime behavior remain unchanged.
- The local PC workspace is the source of truth. The bundled Git executable is available through the Codex workspace runtime. D1.6 is checkpointed as `34c3637`, D2.1 as `f65f5d3`, and the old unrelated GitHub template history was connected through the content-preserving merge `fb36180`. The project tree remained identical, no force-push was used, and `main` was published to `origin/main` after the owner explicitly requested it.
- No Lua syntax checker or test runner has been confirmed in the environment. Do not report syntax/test success until a tool is detected or a harness is added.
- The refined 0.8.0 archive was built as `dist/SxUpgrades-0.8.0.zip` with SHA-256 `237DB181D218E99A6C91CA54ACB176593DF27A1EEA5F30E4D0DA11D63E620E53`; the updated BossView was hash-verified after installation into the Anniversary client. The real-client gate is still pending.
- The owner verified the acquired/total Loot Sources counters in the real client on 2026-07-19; raid/dungeon and boss badges work as intended.
- The 0.9.0 archive was built as `dist/SxUpgrades-0.9.0.zip` with SHA-256 `417B06DDA0542669E7C3118BAE29CDAC294BC9B987E987C2844548DA3289D4AA`. Its 38-entry manifest passed, and the version plus all changed runtime files were hash-verified after installation into the Anniversary client. The owner explicitly requested a Windows notification followed by PC shutdown after this preparation.
- The 0.10.0 archive was built as `dist/SxUpgrades-0.10.0.zip` with SHA-256 `CF99256C3545834FD04AF68C65C581BC8295B4A8B0B5A10BB536273D563B8ACF`. Its 38-entry manifest and installed-file hashes passed; T18 remains pending.
- The refined 0.11.0 archive uses a stronger 15-unit native hover edge (3 px in the fallback renderer), keeps that emphasized outline on expanded center items, and has SHA-256 `660CE89B79332963D03E89CD78F2B1A3A54910C2C2BE76E371B216023BC22A23`. Its 38-entry manifest and installed-file hashes passed; T19 remains pending.
- D1.3 fixture parsing is verified in the real client through the Enter fallback: minimal `1/0/0/0`, full `2/2/1/0` plus one ignored wishlist entry, and invalid JSON rejection all matched expectations. Enter could add trailing whitespace after preview and trigger OnTextChanged, which immediately disabled Import as New again. The installed build compares trimmed source text before invalidating preview and still uses direct button `OnMouseDown`. Automated client control is prohibited; continue with owner-performed tests only.
- D1.3 Minimal Test committed successfully as a new list in the real client. Chat reported `Imported list: Minimal Test`, and `/sx status` reported DB schema 1 and `Lists: 1`.
- D1.3 Full Test committed successfully as a second list. Chat reported the expected full counts and `Imported list: Full Test`; `/sx status` reported `Lists: 2`.
- D1.3 invalid JSON rejection passed in the real client; Import as New remained unavailable and both existing lists were preserved.
- D1.3 Replace Active passed in the real client; chat reported `Replaced active list: Minimal Test` and the list count remained 2.
- D1.3 persistence passed: after `/reload`, `/sx status` still reported `Lists: 2`.
- The bundled D1.3 fixtures are synthetic. At least one real, preferably anonymized, Sixty Upgrades export is still needed before the D1.6 end-to-end gate.
- The first D1.5 `/sx link 29076` test exposed a plain-numeric-string parsing gap in `GameAdapter.GetItemID`; it has been fixed and installed.
- The real D1.6 `/sx link 30125` check exposed a second uncached-link defect: the fallback printed `[item:30125]` before the client knew the item name. The command must wait for `GET_ITEM_INFO_RECEIVED` and then print the real quality-colored named link; it must never fabricate an `[item:<id>]` label.
- The follow-up D1.6 screenshot confirmed the uncached link fix (`[Justicar Chestguard]`) and `spellId` effect extraction (`+15 Resil`). For display only, shorten imported crafted-enchant names from `Enchant <slot> - <effect>` to `Enchant - <effect>` because the item slot is already visible in the base tooltip; named glyphs, inscriptions, and spellthreads remain unchanged.
- D1.5 ItemRefTooltip rendering passed for item 29076: both active lists appeared once, and the imported enchant/gems were phrased as recommendations using resolved in-game names.
- D1.5 disabled-list tooltip refresh passed: after `/sx list list-1 off`, the same item tooltip showed only Full Test and its recommendations.
- D1.5 module disable passed: after `/sx tooltip off`, the item tooltip contained no Sx Upgrades header or lines.
- D1.5 base normal-hover/idempotency gate passed: with the module and both lists enabled, normal GameTooltip showed Minimal Test and Full Test once across repeated hovers.
- The approved D1.5 inline-layout refinement uses game gem subclass data to pair recommendations with compatible socket colors. Meta and multicolor gems are matched by compatibility rather than raw export order; older clients retain the lower-block fallback when placement data is unavailable.
- The owner requested minimal inline enhancement labels: each placed gem/enchant line contains only the item-list name and the resolved recommendation name (`List: Item`), without an Sx prefix or recommendation-type wording.
- Inline gem/enchant labels must append a concise English effect summary in parentheses, derived from the item's own game tooltip when available (for example `+6 SP, +6 STA` or `-10% Stun Duration`).
- The first real export revealed that Sixty Upgrades represents many crafted enchants with `spellId` instead of `itemId`. Preserve this optional field and scan the spell tooltip so those enchant effects can also receive compact summaries.
- D1.5 final inline-layout/effect-summary gate passed in the real client; the owner accepted the result.
- The generated AtlasLoot-derived source pack includes pinned provenance, hashes, a GPL-2.0-only notice, and the full upstream GPL v2 text. The owner approved the matching top-level GPL-2.0-only license on 2026-07-18.
- Public release should not imply official Sixty Upgrades partnership; request permission for compatibility wording before publishing.
- The two-day estimate is high risk. P1 features and decorative polish must not displace the four P0 flows.

## Completed Phases

- [x] Part 1 research saved as `docs/research-Sx-Upgrades.md`.
- [x] Part 2 PRD saved as `docs/PRD-Sx-Upgrades-MVP.md`.
- [x] Part 3 TDD saved as `docs/TechDesign-Sx-Upgrades-MVP.md`.
- [x] Part 4 progressive-disclosure workspace configuration created.
- [x] D1.1 — Scaffold. Real-client gate passed.
- [x] D1.2 — DB + Profiles. Real-client status and persistence gate passed.
- [x] D1.3 — Import. Real-client gate passed.
- [x] D1.4 — Runtime Index. Real-client gate passed.
- [x] D1.5 — Tooltip. Real-client gate passed.
- [x] D1.6 — Day 1 gate. Real-export end-to-end gate passed.
- [x] D2.1 — Main Window. Real-client gate passed.
- [x] D2.2 — Gear + Import UI. Real-client gate passed.
- [x] D2.3 — Sources. Real-client source resolution and full Karazhan boss/count gate passed.
- [x] D2.4 — Boss UI. Real-client accordion, counts, item hover/Shift-click, list refresh, non-boss sections, and responsive width gate passed.
- [x] D2.5 — Visual pass. Real-client hierarchy, overflow, long-text, count-badge, and adaptive left-panel gate passed.
- [x] D2.6 — Release candidate. T01–T14 and archive audit passed.

## Last Handoff

MVP 0.1.0 is complete and accepted in the real client. T01–T14 passed, the AtlasLoot-only ZIP is audited with SHA-256 `15F288195B5B8C4B387587F2E6DB2953D28565162360AD8780132129256B9ED8`, and the installed runtime matches it. Local generator, manifest, Lua compatibility, locale parity, provenance, archive content, and installed-file hash checks passed; a Lua interpreter remains unavailable. The verified local release checkpoint exists; await an explicit push/publish or P1 direction.
