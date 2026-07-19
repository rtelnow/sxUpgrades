# Code Patterns

## Purpose

These are the canonical implementation patterns for Sx Upgrades. Prefer them over new abstractions. The project is a native WoW addon, so generic web patterns such as controllers, REST services, React state, SQL, or async HTTP do not apply.

## Architecture Pattern

**Primary pattern:** modular layered addon with pure domain boundaries.

```text
WoW events / UI actions
        ↓ commands
Core DB + Profiles ──→ Runtime Index
        ↑                    ↓
Import adapter         Tooltip / Main UI
        ↑                    ↑
Sixty JSON            GameAdapter + Data pack
```

Rules:

- Domain/import/index logic is independent from Frame rendering.
- UI never directly mutates SavedVariables.
- Import never knows about Frames or tooltip hooks.
- Source data never knows about user profiles.
- GameAdapter is the only location for compatibility fallbacks.
- Reuse current modules before creating another abstraction.

## Data Fetching

There is no web/network fetching in the addon. Runtime data access uses only:

- WoW item/cache APIs behind `Core/GameAdapter.lua`;
- direct reads from the local versioned TBC source pack;
- direct reads from normalized SavedVariables through DB/Profile methods.

Never add HTTP, hidden Sixty endpoints, sockets or an external service. Keep WoW API calls out of render loops when a cached view model or event-driven refresh is sufficient.

## State Management

- **Persisted state:** `SxUpgradesDB` and `SxUpgradesCharDB`, owned by Core/DB and Profiles.
- **Derived state:** `Sx.RuntimeIndex`, rebuilt explicitly after relevant commands.
- **UI state:** selected rows/panels and reusable frame pools; persist only the settings named in the TDD.
- **Import form state:** transient raw text, preview and warnings inside ImportDialog; discard raw text after commit/close.
- **Rule:** Do not introduce a state library. Native Lua tables, commands and explicit refresh events are sufficient.

## Namespace Pattern

Create one intentional namespace in D1.1. Subsequent files obtain it without creating extra globals.

```lua
-- Core/Init.lua
local addonName, Sx = ...

Sx.name = addonName
Sx.version = "0.1.0"
Sx.Core = Sx.Core or {}
Sx.UI = Sx.UI or {}

-- Keep the namespace supplied by WoW's addon loader; avoid SxFeature globals.
```

Every runtime Lua file begins with:

```lua
local addonName, Sx = ...
```

Do not rely on file-local variables from another file. Share only through an explicit namespace module.

## Event Registration Pattern

Keep event wiring thin. Hand work to module functions.

```lua
local addonName, Sx = ...

local events = CreateFrame("Frame")

events:SetScript("OnEvent", function(_, event, ...)
    local handler = Sx.Events[event]
    if handler then
        handler(...)
    end
end)

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
```

Event handlers should validate that the event belongs to Sx Upgrades where required and should remain short.

## Command Boundary

User actions call commands that own state changes:

```lua
function Sx.Commands.SetListEnabled(profileId, listId, enabled)
    local list, errorCode = Sx.DB.GetList(profileId, listId)
    if not list then
        return nil, errorCode
    end

    list.enabled = enabled == true
    Sx.Index.Rebuild(profileId)
    Sx.Events.Publish("LISTS_CHANGED", profileId)
    return true, nil
end
```

The UI receives view models and invokes commands. It does not do `SxUpgradesDB.profiles[...] = ...` itself.

## Validation

Validate once at the import boundary, then operate on normalized internal values.

```lua
local MAX_IMPORT_LENGTH = 250000
local MAX_ENTRIES = 500

function Sx.Import.ValidateRoot(document)
    if type(document) ~= "table" or type(document.items) ~= "table" then
        return nil, "UNSUPPORTED_SCHEMA"
    end

    if #document.items > MAX_ENTRIES then
        return nil, "TOO_MANY_ITEMS"
    end

    return true, nil
end
```

Rules:

- Convert IDs with `tonumber`, require positive integers, then store numbers.
- Use a slot mapping table; do not trust external slot strings as internal keys.
- Clamp names to 200 characters.
- Store at most four gems per entry.
- Ignore unknown external fields.
- Record skipped entries and warnings in preview.
- Raw decoder exceptions are converted to `INVALID_JSON`.

## Normalizer Pattern

The Sixty adapter returns a new table and has no side effects:

```lua
function Sx.Import.NormalizeSixty(document)
    local normalized = {
        adapterVersion = 1,
        name = Sx.Import.NormalizeName(document.name),
        phase = tonumber(document.phase),
        entries = {},
        warnings = {},
    }

    for index, item in ipairs(document.items) do
        local entry, warning = Sx.Import.NormalizeItem(item, index)
        if entry then
            normalized.entries[#normalized.entries + 1] = entry
        elseif warning then
            normalized.warnings[#normalized.warnings + 1] = warning
        end
    end

    if #normalized.entries == 0 then
        return nil, "NO_VALID_ITEMS"
    end

    return normalized, nil
end
```

`wishlist` is not included in progress or the base set unless a future explicit option enables it.

## Atomic DB Commit

Never mutate the live list while parsing.

```lua
function Sx.DB.ReplaceList(profileId, listId, normalized)
    local profile = Sx.DB.GetProfile(profileId)
    if not profile then
        return nil, "PROFILE_NOT_FOUND"
    end

    local replacement = Sx.DB.BuildList(normalized, listId)
    if not replacement then
        return nil, "COMMIT_FAILED"
    end

    -- One final assignment makes a failed build leave the prior list untouched.
    profile.lists[listId] = replacement
    Sx.Index.Rebuild(profileId)
    return replacement, nil
end
```

For migrations, copy the affected structure, run one version step, validate, then swap. Never clear the whole database when a migration fails.

## Runtime Index Pattern

Build indexes after state changes, never during tooltip rendering.

```lua
function Sx.Index.Rebuild(profileId)
    local nextIndex = {
        itemToMemberships = {},
        bossNeeds = {},
        unknownSources = {},
    }

    for listId, list in Sx.DB.IterEnabledLists(profileId) do
        for _, entry in ipairs(list.entries) do
            local memberships = nextIndex.itemToMemberships[entry.itemID]
            if not memberships then
                memberships = {}
                nextIndex.itemToMemberships[entry.itemID] = memberships
            end

            memberships[#memberships + 1] = {
                listId = listId,
                entryId = entry.entryId,
                itemID = entry.itemID,
            }
        end
    end

    Sx.RuntimeIndex = nextIndex
    Sx.Index.BuildBossNeeds(profileId, nextIndex)
end
```

Two entries with the same `itemID` remain distinct runtime memberships so tooltip
and list consumers retain complete context. Loot Sources is the exception at the
view-model boundary: group memberships by `itemID` inside each concrete source,
count the item once, and preserve every selected list as a color marker.

## Tooltip Pattern

Tooltip hooks are additive and idempotent:

```lua
local function onTooltipSetItem(tooltip)
    if tooltip.IsForbidden and tooltip:IsForbidden() then
        return
    end

    local _, itemLink = Sx.Game.GetTooltipItem(tooltip)
    if not itemLink or tooltip.__sxRenderedLink == itemLink then
        return
    end

    local itemID = Sx.Game.GetItemID(itemLink)
    local memberships = itemID and Sx.Index.GetMemberships(itemID)
    if not memberships or #memberships == 0 then
        return
    end

    tooltip.__sxRenderedLink = itemLink
    Sx.Tooltip.RenderMemberships(tooltip, memberships)
    tooltip:Show()
end
```

On clear, reset `tooltip.__sxRenderedLink`. Never replace Blizzard tooltip methods. Add no line when the module is disabled or there is no match.

For a generic vendor/boss link, enhancements are phrased as recommendations. Only a future concrete owned-item link may be judged as missing an enchant or gem.

## Source Data Pattern

Generated data is declarative:

```lua
Sx.Data.TBC = {
    metadata = {
        version = 20260717,
        provenance = "AtlasLoot TBC Anniversary",
        license = "GPL-2.0",
    },
    instances = {},
    byItem = {},
}
```

Rules:

- Stable ASCII keys, localized display names.
- Preserve explicit boss order.
- A source is typed: `BOSS`, `CRAFT`, `QUEST`, `REPUTATION`, `PVP`, `VENDOR`, or `UNKNOWN`.
- Multiple sources are arrays.
- Unknown never falls back to an arbitrary boss.
- Bulk generated data is not manually patched; fix the source/generator and regenerate.

## GameAdapter Pattern

Feature detection belongs in a wrapper:

```lua
function Sx.Game.GetItemInfo(itemID)
    if C_Item and C_Item.GetItemInfo then
        return C_Item.GetItemInfo(itemID)
    end

    return GetItemInfo(itemID)
end
```

The exact availability of each branch must be tested in TBC 2.5.6. Do not scatter `if C_Item then` checks across UI files.

## UI State Pattern

Render from a view model derived from DB + RuntimeIndex:

```lua
local viewModel = Sx.ViewModels.BuildMainWindow(selectedProfileId)
mainWindow:Render(viewModel)
```

Rendering rules:

- Create long-lived Frames once.
- Reuse row pools and hide unused rows.
- No permanent `OnUpdate` for simple state.
- Refresh only after explicit domain events or item-cache events.
- Clamp the main window to screen.
- Use ellipsis/width limits and show full text in tooltip.
- Use standard item tooltips instead of reproducing item stats.

## Item Cache Pattern

If item info is unavailable:

1. Render a safe loading row.
2. Request item data through GameAdapter if supported.
3. Register the itemID as pending.
4. On the verified load-result event, refresh only visible rows that depend on it.

Do not block import because an item is not cached.

## Error Handling

- Expected input/state failures: `return nil, "STABLE_ERROR_CODE"`.
- UI boundary: translate code and show one concise message.
- Unexpected errors: keep the full Lua stack trace available to the tester.
- Never use an empty `pcall` handler to hide a bug.
- Never claim success when a verification tool was unavailable.

## Testing Pattern

- Pure functions: fixture-driven tests/harness.
- SavedVariables: copy-before-commit and `/reload` tests.
- Tooltip: real-client tests across GameTooltip and ItemRefTooltip.
- UI: empty, normal, overflowing and asynchronous item states.
- Boss data: control raid, zero-count boss, multiple source and unknown source.
- Regression: every reported bug gains a fixture or exact manual step.

Run the relevant checks after each feature and fix failures before continuing.

## File and Naming Conventions

- Files/modules: PascalCase, matching the TDD layout.
- Public module methods: PascalCase.
- Local functions/variables: camelCase.
- Constants and error codes: `UPPER_SNAKE_CASE`.
- Stable data keys: uppercase ASCII, such as `KARAZHAN`.
- User-visible strings: locale keys; item names come from WoW when available.
- One intentional addon namespace plus the two declared SavedVariables; no scattered globals.

## Change Discipline

- One active phase at a time.
- Focused edits over rewrites.
- No new dependency without approval and a documented comparison.
- No schema change without migration/recovery.
- No UI polish before the phase's functional gate.
- Update `MEMORY.md` after verified progress or a new architectural decision.
