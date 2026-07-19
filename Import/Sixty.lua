local _, Sx = ...

local ADAPTER_VERSION = 2
local MAX_STORED_WARNINGS = 50
local MIN_SPECIALIZATION_MARGIN = 2

local CLASS_SPECIALIZATIONS = {
    DRUID = { "BALANCE", "FERAL_COMBAT", "RESTORATION" },
    HUNTER = { "BEAST_MASTERY", "MARKSMANSHIP", "SURVIVAL" },
    MAGE = { "ARCANE", "FIRE", "FROST" },
    PALADIN = { "HOLY", "PROTECTION", "RETRIBUTION" },
    PRIEST = { "DISCIPLINE", "HOLY", "SHADOW" },
    ROGUE = { "ASSASSINATION", "COMBAT", "SUBTLETY" },
    SHAMAN = { "ELEMENTAL", "ENHANCEMENT", "RESTORATION" },
    WARLOCK = { "AFFLICTION", "DEMONOLOGY", "DESTRUCTION" },
    WARRIOR = { "ARMS", "FURY", "PROTECTION" },
}

Sx.Import = Sx.Import or {}
Sx.Import.Sixty = Sx.Import.Sixty or {}

local Sixty = Sx.Import.Sixty
local Validate = Sx.Import.Validate

function Sixty.GetSpecializations(gameClass)
    local classKey = type(gameClass) == "string" and string.upper(gameClass) or nil
    local available = classKey and CLASS_SPECIALIZATIONS[classKey] or nil
    local result = {}

    for index, specialization in ipairs(available or {}) do
        result[index] = specialization
    end

    return result
end

function Sixty.IsSpecializationAvailable(gameClass, specialization)
    local specKey = type(specialization) == "string" and string.upper(specialization) or nil
    for _, available in ipairs(Sixty.GetSpecializations(gameClass)) do
        if available == specKey then
            return true
        end
    end

    return false
end

function Sixty.WithSpecialization(normalized, specialization)
    local gameClass = type(normalized) == "table"
        and type(normalized.character) == "table"
        and normalized.character.gameClass
        or nil
    if not Sixty.IsSpecializationAvailable(gameClass, specialization) then
        return nil, "INVALID_SPECIALIZATION"
    end

    local replacement = Sx.DB.Copy(normalized)
    replacement.specialization = string.upper(specialization)
    return replacement, nil
end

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

local function getTalentRankTotal(value)
    local talents = Validate.GetArrayValues(value)
    if not talents or #talents == 0 then
        return nil
    end

    local total = 0
    for _, talent in ipairs(talents) do
        if type(talent) ~= "table" then
            return nil
        end

        local rank = Validate.NormalizePositiveInteger(talent.rank)
        if not rank or rank > 5 then
            return nil
        end
        total = total + rank
    end

    return total > 0 and total or nil
end

local function getTalentCode(document, gameClass)
    if type(document.links) ~= "table" or type(gameClass) ~= "string" then
        return nil
    end

    local talentURL = Validate.NormalizeName(document.links.talents)
    if not talentURL then
        return nil
    end

    local classSlug, code = talentURL:match("/talents/([^/]+)/([^/?#]+)")
    if not classSlug or not code or string.upper(classSlug) ~= gameClass then
        return nil
    end

    return code
end

local function estimateTalentTreePoints(code, totalRanks)
    local knownPoints = { 0, 0, 0 }
    local fullRankTalents = { 0, 0, 0 }
    local activeTree
    local lastWasSingleRank = false

    for index = 1, string.len(code) do
        local character = string.sub(code, index, index)
        local number = tonumber(character)

        if number and ((number >= 0 and number <= 2) or (number >= 6 and number <= 8)) then
            activeTree = number <= 2 and (number + 1) or (number - 5)
            lastWasSingleRank = false
        elseif number and number >= 3 and number <= 5 then
            if not activeTree or not lastWasSingleRank then
                return nil
            end
            knownPoints[activeTree] = knownPoints[activeTree] + number - 1
            lastWasSingleRank = false
        elseif character:match("^[A-Za-z]$") then
            if not activeTree then
                return nil
            end

            if character == string.upper(character) then
                fullRankTalents[activeTree] = fullRankTalents[activeTree] + 1
                lastWasSingleRank = false
            else
                knownPoints[activeTree] = knownPoints[activeTree] + 1
                lastWasSingleRank = true
            end
        else
            return nil
        end
    end

    local knownTotal = knownPoints[1] + knownPoints[2] + knownPoints[3]
    local fullRankTotal = fullRankTalents[1] + fullRankTalents[2] + fullRankTalents[3]
    local remainingRanks = totalRanks - knownTotal
    if remainingRanks < fullRankTotal or remainingRanks > fullRankTotal * 5 then
        return nil
    end

    local scores = { knownPoints[1], knownPoints[2], knownPoints[3] }
    if fullRankTotal > 0 then
        -- The compact link omits exact max ranks for uppercase talent tokens.
        -- Preserve the exported point total and leave close hybrid builds unknown.
        for treeIndex = 1, 3 do
            scores[treeIndex] = scores[treeIndex]
                + remainingRanks * fullRankTalents[treeIndex] / fullRankTotal
        end
    elseif remainingRanks ~= 0 then
        return nil
    end

    return scores
end

function Sixty.InferSpecialization(document, gameClass)
    local specializations = Sixty.GetSpecializations(gameClass)
    if type(document) ~= "table" or #specializations == 0 then
        return nil
    end

    local totalRanks = getTalentRankTotal(document.talents)
    local talentCode = getTalentCode(document, gameClass)
    if not totalRanks or not talentCode then
        return nil
    end

    local scores = estimateTalentTreePoints(talentCode, totalRanks)
    if not scores then
        return nil
    end

    local bestIndex = 1
    local secondScore = -1
    for treeIndex = 2, 3 do
        if scores[treeIndex] > scores[bestIndex] then
            secondScore = scores[bestIndex]
            bestIndex = treeIndex
        else
            secondScore = math.max(secondScore, scores[treeIndex])
        end
    end

    if scores[bestIndex] <= 0 or scores[bestIndex] - secondScore < MIN_SPECIALIZATION_MARGIN then
        return nil
    end

    return specializations[bestIndex]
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
    local specialization
    if character and character.gameClass and profile and profile.class then
        if character.gameClass ~= string.upper(profile.class) then
            return nil, "IMPORT_CLASS_MISMATCH"
        end
    end
    if character and character.gameClass then
        specialization = Sixty.InferSpecialization(document, character.gameClass)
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
        specialization = specialization,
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
