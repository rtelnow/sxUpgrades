# Tech Stack & Tools

This file is the implementation-level stack reference for Sx Upgrades. Do not substitute web or Retail technologies because examples from generic AI templates mention them.

## Runtime Stack

| Area | Exact choice | Version/status | Why |
|---|---|---|---|
| Product runtime | World of Warcraft addon | TBC Classic Anniversary 2.5.6 | The only supported MVP platform |
| TOC interface | `## Interface: 20506` | Required | Matches the target client from research/TDD |
| Language | WoW-compatible Lua | Lua 5.1-compatible syntax | WoW embeds Lua; no external runtime is available in game |
| UI | Native WoW Frame API | Target-client API | Exact control of the supplied three-column mockup |
| Persistence | `SavedVariables` + `SavedVariablesPerCharacter` | Schema v1 for MVP | Local profiles/lists with no server |
| JSON | `rxi/json.lua` | `0.1.2` at `dbf4b2dd2eb7c23be2773c89eb059dadd6436f94` | Small pure-Lua decoder, Lua 5.1 compatible, MIT; vendored with only addon-namespace integration |
| Loot sources | Generated normalized Lua data | Version field `YYYYMMDD` | Fast local item-to-boss lookups with provenance |
| Localization | Lua locale tables | `enUS`, `ruRU` | User-facing addon text; item names come from WoW cache |
| Package | Addon folder/ZIP | MVP `0.1.0` | Manual WoW installation |

## What Is Deliberately Absent

- **Frontend framework:** none; the WoW Frame API is the UI layer.
- **Backend:** none.
- **Network API:** none.
- **Database/ORM:** none; local Lua SavedVariables only.
- **Authentication/payments/email/analytics:** none.
- **Product AI:** none.
- **Ace3/AceGUI:** not approved for MVP.
- **XML layout:** not needed for initial dynamic UI.
- **Node/npm, Python, Docker, browser build, hosting:** not runtime requirements.

## Repository Layout

The repository root is the addon project root:

```text
sxUpgrades/
├─ SxUpgrades.toc
├─ LICENSE
├─ LICENSES.md
├─ README.md
├─ CHANGELOG.md
├─ AGENTS.md
├─ MEMORY.md
├─ REVIEW-CHECKLIST.md
├─ docs/
├─ design/
├─ agent_docs/
├─ Libs/
│  └─ json.lua
├─ Core/
│  ├─ Init.lua
│  ├─ Events.lua
│  ├─ DB.lua
│  ├─ Profiles.lua
│  ├─ Index.lua
│  └─ GameAdapter.lua
├─ Import/
│  ├─ Sixty.lua
│  └─ Validate.lua
├─ Data/TBC/
│  ├─ Instances.lua
│  ├─ Sources.lua
│  └─ Metadata.lua
├─ Tooltip/
│  └─ Hook.lua
├─ UI/
│  ├─ Theme.lua
│  ├─ Widgets.lua
│  ├─ MainWindow.lua
│  ├─ ImportDialog.lua
│  └─ Settings.lua
├─ Locale/
│  ├─ enUS.lua
│  └─ ruRU.lua
├─ Tests/
│  ├─ fixtures/
│  └─ manual-checklist.md
└─ tools/
   └─ README-source-generation.md
```

Only create directories needed by the active phase. Do not scaffold every empty runtime file in D1.1.

## TOC Contract

The intended runtime load order is:

```toc
## Interface: 20506
## Title: Sx Upgrades
## Notes: Import Sixty Upgrades gear plans and show them in item tooltips
## Version: 0.1.0
## Author: Roman
## SavedVariables: SxUpgradesDB
## SavedVariablesPerCharacter: SxUpgradesCharDB

Libs\json.lua
Locale\enUS.lua
Locale\ruRU.lua
Core\Init.lua
Core\GameAdapter.lua
Core\DB.lua
Core\Profiles.lua
Data\TBC\Instances.lua
Data\TBC\Sources.lua
Core\Index.lua
Import\Validate.lua
Import\Sixty.lua
Tooltip\Hook.lua
UI\Theme.lua
UI\Widgets.lua
UI\ImportDialog.lua
UI\Settings.lua
UI\MainWindow.lua
Core\Events.lua
```

During early phases, list only files that actually exist. WoW treats a missing TOC file entry as a load problem; do not pre-list future modules.

## Setup and Verification Commands

There is no package install command.

### Local workspace

```text
Setup:       none
Development: edit Lua files directly
Test runner: not configured yet
Linter:      not configured yet
Build:       not configured yet
Git hooks:   not configured; Git CLI is unavailable in the current environment
```

Before using `lua`, `luac`, `stylua`, or any test framework, detect that it exists and record the chosen command here and in `MEMORY.md`. Do not silently require a tool the user does not have.

### Real-client test

1. Package or copy only runtime files into a folder named `SxUpgrades`.
2. Place it under the user's WoW `_anniversary_/Interface/AddOns/` directory.
3. Enable Lua errors with `/console scriptErrors 1`.
4. Reload with `/reload`.
5. Run the phase-specific steps from `agent_docs/testing.md`.

The exact local WoW installation path has not been provided; do not guess it or overwrite an existing addon folder.

## Approved WoW APIs and Patterns

Use wrappers in `Core/GameAdapter.lua` for these categories:

- Character identity: GUID, name, realm, class, faction.
- Item data: names, links, icons, quality and async loading.
- Tooltip item extraction.
- Modified item click handling.
- Bag/equipment links only when post-MVP enhancement checking is implemented.

Approved lifecycle/events for the design:

- `ADDON_LOADED`
- `PLAYER_LOGIN`
- `ITEM_DATA_LOAD_RESULT`, after availability is confirmed in the target client
- `GameTooltip:HookScript("OnTooltipSetItem", handler)` and corresponding clear handling
- `SlashCmdList` for `/sx`

Feature-detect namespaced APIs such as `C_Item` and use verified Classic fallbacks. Do not assume a current Retail documentation example exists in 2.5.6.

## State and Storage

### Persisted

- `SxUpgradesDB`: schema version, addon version, settings, source metadata, profiles, lists and normalized entries.
- `SxUpgradesCharDB`: selected profile and UI position/scale/selection for the current character.

### Runtime only

- `itemToMemberships`
- `bossNeeds`
- cached UI rows and pending item-data refreshes
- transient import preview
- transient raw import text

Never persist the raw Sixty JSON or derived runtime indexes.

## Error Handling Pattern

Pure modules return a value or a stable error code. UI modules translate the code through Locale and show a safe message.

```lua
local Import = Sx.Import

function Import.Decode(text)
    if type(text) ~= "string" or text:match("^%s*$") then
        return nil, "IMPORT_EMPTY"
    end

    if #text > 250000 then
        return nil, "IMPORT_TOO_LARGE"
    end

    local ok, decoded = pcall(Sx.JSON.decode, text)
    if not ok or type(decoded) ~= "table" then
        return nil, "INVALID_JSON"
    end

    return decoded, nil
end

-- The dialog owns presentation. It does not expose decoder details to the user.
local document, errorCode = Import.Decode(editBox:GetText())
if not document then
    Sx.UI.ShowError(Sx.L[errorCode] or Sx.L.UNKNOWN_ERROR)
    return
end
```

Do not use `error()` for expected user input failures. Unexpected WoW API errors may be caught at a narrow boundary, but they must not be silently swallowed.

## Styling & Component Examples

Create small factories in `UI/Widgets.lua` and reuse frames rather than rebuilding them every refresh.

```lua
function Sx.UI.CreateListToggle(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetHeight(32)

    button.background = button:CreateTexture(nil, "BACKGROUND")
    button.background:SetAllPoints()
    button.background:SetColorTexture(unpack(Sx.Theme.colors.row))

    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    button.label:SetPoint("LEFT", 28, 0)
    button.label:SetPoint("RIGHT", -8, 0)
    button.label:SetJustifyH("LEFT")

    -- Update() owns display state; SavedVariables are changed by a command elsewhere.
    function button:Update(viewModel)
        self.label:SetText(viewModel.name)
        self:SetAlpha(viewModel.enabled and 1 or 0.55)
    end

    return button
end
```

This factory is illustrative. Confirm exact APIs like `SetColorTexture` in the target client through `GameAdapter` or a real-client spike when uncertain.

## Naming Conventions

- Files and module names: `PascalCase`.
- Public module methods: `PascalCase`.
- Local functions and variables: `camelCase`.
- Constants and error codes: `UPPER_SNAKE_CASE`.
- Internal slot keys: stable uppercase names such as `HEAD`, `FINGER`, `TRINKET`.
- Data keys: stable ASCII keys such as `KARAZHAN` and `MALCHEZAAR`.
- Locale keys: error/action names such as `IMPORT_EMPTY`, `ACTION_IMPORT`.
- One addon namespace: `Sx` or `SxUpgrades`, chosen once in D1.1 and kept consistent.

## Dependency Governance

- Check existing `Libs/` and this file before adding a library.
- Prefer native Lua/WoW APIs.
- Vendored code must have an exact source URL, revision, license and notice in `LICENSES.md`.
- Do not edit vendored code except for a documented compatibility/safety patch.
- A normalized AtlasLoot-derived source pack needs provenance and a public-release license review.

## Packaging

The release ZIP must contain one top-level `SxUpgrades/` folder. Exclude `.git`, `docs/`, `design/`, `agent_docs/`, internal fixtures and source-generation tools unless the release process explicitly includes developer artifacts. Runtime `README.md`, `LICENSE`, `LICENSES.md`, and `CHANGELOG.md` remain included.
