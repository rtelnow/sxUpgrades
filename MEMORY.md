# System Memory & Context

## Active Phase & Goal

**Current phase:** D2.1 — Main Window (not started; plan awaiting approval)  
**Current goal:** Build the movable, position-persistent three-column window shell from the approved visual reference.

**State:** D1.6 passed its complete real-client gate with the owner's phase-2 paladin export. The real list imported, survived `/reload`, and indexed correctly. Items 30125 and 29066 showed correct named links, list membership, compatible socket placement, compact gem effects, item- and spell-based enchant effects, and no duplicate lines or visible Lua error. D2.1 has not started.

### Next Steps

1. Propose the focused D2.1 main-window shell plan and wait for owner approval.
2. Re-open the approved visual reference and relevant UI architecture notes.
3. Implement only the movable/persistent three-column shell and its phase gate.
4. Do not begin D2.2 gear/import content until D2.1 passes in the real client.

## Architectural Decisions

- 2026-07-17 — Build a standalone modular WoW addon using Lua 5.1-compatible syntax and native WoW Frame APIs.
- 2026-07-17 — Target TBC Classic Anniversary 2.5.6 with `## Interface: 20506` for MVP.
- 2026-07-17 — Use manual official Sixty Upgrades JSON copy/paste; no HTTP, hidden GraphQL, server, or companion app.
- 2026-07-17 — Vendor `rxi/json.lua` under MIT for JSON decoding and isolate the external schema in `Import/Sixty.lua`.
- 2026-07-17 — Store profiles/lists in local SavedVariables and apply imports with copy-then-swap semantics.
- 2026-07-17 — Build in-memory `itemID → memberships` and boss-needs indexes; tooltip rendering never scans all lists.
- 2026-07-17 — Use a versioned, normalized, locally bundled TBC source pack with provenance and compatible licensing.
- 2026-07-17 — Use pure Lua dynamic Frames for the main window; no AceGUI and no XML solely for structure in MVP.
- 2026-07-17 — Treat imported gems/enchants as recommendations in 0.1; exact installed-state validation is deferred.
- 2026-07-17 — Codex is the active coding assistant. `AGENTS.md` is its primary persistent instruction file; no unrelated Claude/Cursor/Gemini configuration was generated.
- 2026-07-17 — Never automate input or control the World of Warcraft client. The owner considers this an EULA violation. All real-client interaction must be performed manually by the owner; Codex may only edit/install addon files and inspect user-provided evidence.
- 2026-07-17 — Whenever the owner must open or copy a local file for a test, provide a direct clickable link to that exact file in the same instruction. Never refer to a fixture only by a descriptive name.
- 2026-07-17 — After installing every build that needs owner verification, show a native Windows notification titled `Sx Upgrades` with the text `Готово для теста`, then provide test steps and clickable file links in chat. This does not authorize any automated interaction with WoW.
- 2026-07-17 — After the owner provides the final D1.5 tooltip screenshot, perform one approved tooltip-layout refinement: place gem recommendations adjacent to the item's socket lines and the enchant recommendation immediately after the item's special-effect/stat block. Do not implement this before the screenshot; preserve compatibility with other tooltip addons.

## Known Issues & Quirks

- A bundled Git executable was found, but this workspace is not currently a valid Git worktree (`fatal: not a git repository`). The canonical repository is `https://github.com/rtelnow/sxUpgrades`, but no push/commit has been performed here.
- No Lua syntax checker or test runner has been confirmed in the environment. Do not report syntax/test success until a tool is detected or a harness is added.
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
- The exact distribution/license treatment of the generated AtlasLoot-derived source pack must be audited before public release.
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
- [ ] D2.1 — Main Window.
- [ ] D2.2 — Gear + Import UI.
- [ ] D2.3 — Sources.
- [ ] D2.4 — Boss UI.
- [ ] D2.5 — Visual pass.
- [ ] D2.6 — Release candidate.

## Last Handoff

D1.6 is complete and accepted in the real client with a real Sixty Upgrades export. The complete Day 1 path (import, persistence, index, named chat link, tooltip, gems, item-based enchants, and `spellId` enchants) passed. D2.1 is next but has not started; propose its main-window shell plan and wait for approval.
