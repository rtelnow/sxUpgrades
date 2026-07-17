local _, Sx = ...

local ADAPTER_VERSION = 1
local MAX_STORED_WARNINGS = 50

Sx.Import = Sx.Import or {}
Sx.Import.Sixty = Sx.Import.Sixty or {}

local Sixty = Sx.Import.Sixty
local Validate = Sx.Import.Validate

local function addWarning(preview, code, index)
    preview.warningCount = preview.warningCount + 1

    if #preview.warnings < MAX_STORED_WARNINGS then
        preview.warnings[#preview.warnings + 1] = {
            code = code,
            index = index,
        }
    end
end

local function normalizeEnchant(value, preview, itemIndex)
    if value == nil then
        return nil
    end

    if type(value) ~= "table" then
        addWarning(preview, "INVALID_ENCHANT", itemIndex)
        return nil
    end

    local enchantID = Validate.NormalizeOptionalInteger(value.id)
    local itemID = Validate.NormalizeOptionalInteger(value.itemId or value.itemID)
    local spellID = Validate.NormalizeOptionalInteger(value.spellId or value.spellID)
    local importedName = Validate.NormalizeName(value.name)

    if not enchantID and not itemID and not spellID and not importedName then
        addWarning(preview, "INVALID_ENCHANT", itemIndex)
        return nil
    end

    preview.enchantCount = preview.enchantCount + 1

    return {
        enchantID = enchantID,
        itemID = itemID,
        spellID = spellID,
        importedName = importedName,
    }
end

local function normalizeGems(value, preview, itemIndex)
    if value == nil then
        return {}
    end

    local gems, errorCode = Validate.GetArrayValues(value)
    if not gems then
        addWarning(preview, errorCode or "INVALID_GEMS", itemIndex)
        return {}
    end

    local limits = Validate.GetLimits()
    local normalized = {}

    for gemIndex, gem in ipairs(gems) do
        if gemIndex > limits.maxGems then
            addWarning(preview, "TOO_MANY_GEMS", itemIndex)
        elseif type(gem) ~= "table" then
            addWarning(preview, "INVALID_GEM", itemIndex)
        else
            local itemID = Validate.NormalizePositiveInteger(gem.id or gem.itemId or gem.itemID)
            if not itemID then
                addWarning(preview, "INVALID_GEM", itemIndex)
            else
                normalized[#normalized + 1] = {
                    itemID = itemID,
                    importedName = Validate.NormalizeName(gem.name),
                }
                preview.gemCount = preview.gemCount + 1
            end
        end
    end

    return normalized
end

local function normalizeCharacter(value)
    if type(value) ~= "table" then
        return nil
    end

    local gameClass = Validate.NormalizeName(value.gameClass)
    if gameClass then
        gameClass = string.upper(gameClass)
    end

    return {
        name = Validate.NormalizeName(value.name),
        level = Validate.NormalizeOptionalInteger(value.level),
        gameClass = gameClass,
        race = Validate.NormalizeName(value.race),
        faction = Validate.NormalizeName(value.faction),
    }
end

local function normalizeItem(value, itemIndex, slotCounts, preview)
    if type(value) ~= "table" then
        addWarning(preview, "INVALID_ITEM", itemIndex)
        return nil
    end

    local itemID = Validate.NormalizePositiveInteger(value.id or value.itemId or value.itemID)
    if not itemID then
        addWarning(preview, "INVALID_ITEM_ID", itemIndex)
        return nil
    end

    local slot = Validate.NormalizeSlot(value.slot)
    if not slot then
        addWarning(preview, "UNKNOWN_SLOT", itemIndex)
        return nil
    end

    slotCounts[slot] = (slotCounts[slot] or 0) + 1

    return {
        entryId = slot .. ":" .. slotCounts[slot],
        itemID = itemID,
        slot = slot,
        order = itemIndex,
        enchant = normalizeEnchant(value.enchant, preview, itemIndex),
        gems = normalizeGems(value.gems, preview, itemIndex),
    }
end

function Sixty.Decode(text)
    local cleaned, errorCode = Validate.CheckText(text)
    if not cleaned then
        return nil, errorCode
    end

    if not Sx.JSON or type(Sx.JSON.decode) ~= "function" then
        return nil, "JSON_DECODER_UNAVAILABLE"
    end

    local decoded
    local ok, decodeError = pcall(function()
        decoded = Sx.JSON.decode(cleaned)
    end)

    if not ok or type(decoded) ~= "table" then
        return nil, "INVALID_JSON", decodeError
    end

    return decoded, nil
end

function Sixty.Normalize(document, profile)
    if type(document) ~= "table" or type(document.items) ~= "table" then
        return nil, "UNSUPPORTED_SCHEMA"
    end

    local items, errorCode = Validate.GetArrayValues(document.items)
    if not items then
        return nil, errorCode
    end

    local wishlistCount = 0
    if document.wishlist ~= nil then
        local wishlist
        wishlist, errorCode = Validate.GetArrayValues(document.wishlist)
        if not wishlist then
            return nil, errorCode
        end
        wishlistCount = #wishlist
    end

    local limits = Validate.GetLimits()
    if #items + wishlistCount > limits.maxEntries then
        return nil, "IMPORT_TOO_MANY_ENTRIES"
    end

    local preview = {
        itemCount = 0,
        gemCount = 0,
        enchantCount = 0,
        warningCount = 0,
        ignoredWishlistCount = wishlistCount,
        warnings = {},
    }

    local character = normalizeCharacter(document.character)
    if character and character.gameClass and profile and profile.class then
        if character.gameClass ~= string.upper(profile.class) then
            addWarning(preview, "PROFILE_MISMATCH")
        end
    end

    local entries = {}
    local slotCounts = {}

    for itemIndex, item in ipairs(items) do
        local entry = normalizeItem(item, itemIndex, slotCounts, preview)
        if entry then
            entries[#entries + 1] = entry
        end
    end

    if #entries == 0 then
        return nil, "NO_VALID_ITEMS"
    end

    preview.itemCount = #entries

    return {
        adapterVersion = ADAPTER_VERSION,
        provider = "sixtyupgrades",
        name = Validate.NormalizeName(document.name, "Imported Set"),
        phase = Validate.NormalizeOptionalInteger(document.phase),
        character = character,
        entries = entries,
        preview = preview,
    }, nil
end

function Sixty.Prepare(text, profile)
    local document, errorCode, detail = Sixty.Decode(text)
    if not document then
        return nil, errorCode, detail
    end

    return Sixty.Normalize(document, profile)
end
