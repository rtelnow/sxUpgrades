local _, Sx = ...

Sx.Game = Sx.Game or {}

local GEM_SOCKET_TYPES_BY_SUBCLASS = {
    [0] = { "RED" },
    [1] = { "BLUE" },
    [2] = { "YELLOW" },
    [3] = { "RED", "BLUE" },
    [4] = { "YELLOW", "BLUE" },
    [5] = { "RED", "YELLOW" },
    [6] = { "META" },
    [8] = { "RED", "YELLOW", "BLUE" },
}

local GEM_SOCKET_TYPES_BY_NAME = {
    META = { "META" },
    RED = { "RED" },
    BLUE = { "BLUE" },
    YELLOW = { "YELLOW" },
    PURPLE = { "RED", "BLUE" },
    GREEN = { "YELLOW", "BLUE" },
    ORANGE = { "RED", "YELLOW" },
    PRISMATIC = { "RED", "YELLOW", "BLUE" },
}

local enhancementEffectCache = {}
local enhancementScanner

local EQUIPPED_SLOT_TOKENS = {
    HEAD = { "HeadSlot" },
    NECK = { "NeckSlot" },
    SHOULDER = { "ShoulderSlot" },
    BACK = { "BackSlot" },
    CHEST = { "ChestSlot" },
    WRIST = { "WristSlot" },
    HANDS = { "HandsSlot" },
    WAIST = { "WaistSlot" },
    LEGS = { "LegsSlot" },
    FEET = { "FeetSlot" },
    FINGER = { "Finger0Slot", "Finger1Slot" },
    TRINKET = { "Trinket0Slot", "Trinket1Slot" },
    MAIN_HAND = { "MainHandSlot" },
    OFF_HAND = { "SecondaryHandSlot" },
    RANGED = { "RangedSlot" },
}

local EQUIPPED_SLOT_FALLBACKS = {
    HEAD = { 1 },
    NECK = { 2 },
    SHOULDER = { 3 },
    BACK = { 15 },
    CHEST = { 5 },
    WRIST = { 9 },
    HANDS = { 10 },
    WAIST = { 6 },
    LEGS = { 7 },
    FEET = { 8 },
    FINGER = { 11, 12 },
    TRINKET = { 13, 14 },
    MAIN_HAND = { 16 },
    OFF_HAND = { 17 },
    RANGED = { 18 },
}

local function getEquippedSlotIndices(slotKey)
    local indices = {}
    local tokens = EQUIPPED_SLOT_TOKENS[slotKey]

    if type(_G.GetInventorySlotInfo) == "function" and type(tokens) == "table" then
        for _, token in ipairs(tokens) do
            local ok, slotIndex = pcall(_G.GetInventorySlotInfo, token)
            slotIndex = ok and tonumber(slotIndex) or nil
            if slotIndex and slotIndex > 0 then
                indices[#indices + 1] = slotIndex
            end
        end
    end

    if #indices == 0 then
        local fallbacks = EQUIPPED_SLOT_FALLBACKS[slotKey]
        for _, slotIndex in ipairs(fallbacks or {}) do
            indices[#indices + 1] = slotIndex
        end
    end

    return indices
end

function Sx.Game.GetEmptyInventorySlotTexture(slotKey)
    local tokens = EQUIPPED_SLOT_TOKENS[slotKey]
    if type(tokens) ~= "table" or type(_G.GetInventorySlotInfo) ~= "function" then
        return nil
    end

    for _, token in ipairs(tokens) do
        local ok, _, texture = pcall(_G.GetInventorySlotInfo, token)
        if ok and ((type(texture) == "string" and texture ~= "") or type(texture) == "number") then
            return texture
        end
    end

    return nil
end

local function getContainerNumSlots(containerID)
    if _G.C_Container and type(_G.C_Container.GetContainerNumSlots) == "function" then
        local ok, slotCount = pcall(_G.C_Container.GetContainerNumSlots, containerID)
        if ok and type(slotCount) == "number" then
            return slotCount
        end
    end

    if type(_G.GetContainerNumSlots) == "function" then
        local ok, slotCount = pcall(_G.GetContainerNumSlots, containerID)
        if ok and type(slotCount) == "number" then
            return slotCount
        end
    end

    return nil
end

local function getContainerItemID(containerID, slotIndex)
    if _G.C_Container and type(_G.C_Container.GetContainerItemID) == "function" then
        local ok, itemID = pcall(_G.C_Container.GetContainerItemID, containerID, slotIndex)
        if ok then
            return itemID
        end
    end

    if type(_G.GetContainerItemID) == "function" then
        local ok, itemID = pcall(_G.GetContainerItemID, containerID, slotIndex)
        if ok then
            return itemID
        end
    end

    if _G.C_Container and type(_G.C_Container.GetContainerItemInfo) == "function" then
        local ok, info = pcall(_G.C_Container.GetContainerItemInfo, containerID, slotIndex)
        if ok and type(info) == "table" then
            return info.itemID or tonumber(string.match(info.hyperlink or "", "item:(%d+)"))
        end
    end

    if type(_G.GetContainerItemLink) == "function" then
        local ok, itemLink = pcall(_G.GetContainerItemLink, containerID, slotIndex)
        if ok and type(itemLink) == "string" then
            return tonumber(string.match(itemLink, "item:(%d+)"))
        end
    end

    return nil
end

local function addContainerItems(itemSet, containerID)
    local slotCount = getContainerNumSlots(containerID)
    if type(slotCount) ~= "number" then
        return nil
    end

    for slotIndex = 1, slotCount do
        local itemID = tonumber(getContainerItemID(containerID, slotIndex))
        if itemID and itemID > 0 and itemID == math.floor(itemID) then
            itemSet[itemID] = true
        end
    end

    return true
end

local EFFECT_LINE_KEYWORDS = {
    "agility",
    "armor",
    "attack power",
    "block",
    "critical",
    "damage",
    "defense",
    "dodge",
    "haste",
    "healing",
    "health",
    "hit rating",
    "intellect",
    "mana",
    "parry",
    "resilience",
    "resist",
    "spell",
    "spirit",
    "stamina",
    "strength",
    "stun",
}

local IGNORED_EFFECT_LINE_PREFIXES = {
    "binds ",
    "classes:",
    "item level ",
    "matches a ",
    "only fits ",
    "requires ",
    "sell price",
    "unique",
}

local function copyArray(values)
    local result = {}

    for index, value in ipairs(values) do
        result[index] = value
    end

    return result
end

local function stripTooltipFormatting(text)
    if type(text) ~= "string" then
        return nil
    end

    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.gsub(text, "|T.-|t", "")
    text = string.gsub(text, "\n", " ")
    text = string.gsub(text, "%s+", " ")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")

    if text == "" then
        return nil
    end

    return text
end

local function getEnhancementScanner()
    if enhancementScanner then
        return enhancementScanner
    end

    local existingScanner = _G.SxUpgradesEffectScanner
    if existingScanner then
        enhancementScanner = existingScanner
        return enhancementScanner
    end

    if not CreateFrame or not UIParent then
        return nil
    end

    local ok, scanner = pcall(
        CreateFrame,
        "GameTooltip",
        "SxUpgradesEffectScanner",
        UIParent,
        "GameTooltipTemplate"
    )
    if not ok or not scanner then
        return nil
    end

    scanner:SetOwner(UIParent, "ANCHOR_NONE")
    enhancementScanner = scanner
    return enhancementScanner
end

local function getEffectLineScore(text)
    local lowerText = string.lower(text)

    for _, prefix in ipairs(IGNORED_EFFECT_LINE_PREFIXES) do
        if string.find(lowerText, prefix, 1, true) == 1 then
            return nil
        end
    end

    local score = 0
    if string.find(lowerText, "use:", 1, true) == 1
        or string.find(lowerText, "equip:", 1, true) == 1 then
        score = score + 100
    end
    if string.find(text, "+", 1, true) then
        score = score + 40
    end
    if string.find(text, "%%") then
        score = score + 20
    end

    for _, keyword in ipairs(EFFECT_LINE_KEYWORDS) do
        if string.find(lowerText, keyword, 1, true) then
            score = score + 10
        end
    end

    if score < 10 then
        return nil
    end

    return score
end

local function getRealmName()
    if not GetRealmName then
        return nil
    end

    local realmName = GetRealmName()
    if type(realmName) ~= "string" or realmName == "" then
        return nil
    end

    return realmName
end

function Sx.Game.GetCharacterKey()
    if not UnitGUID then
        return nil, "CHARACTER_GUID_UNAVAILABLE"
    end

    local guid = UnitGUID("player")
    if type(guid) ~= "string" or guid == "" then
        return nil, "CHARACTER_GUID_UNAVAILABLE"
    end

    return guid, nil
end

function Sx.Game.GetCharacterSnapshot()
    local guid, errorCode = Sx.Game.GetCharacterKey()
    if not guid then
        return nil, errorCode
    end

    local characterName
    local realmName

    if UnitFullName then
        characterName, realmName = UnitFullName("player")
    end

    if (type(characterName) ~= "string" or characterName == "") and UnitName then
        characterName = UnitName("player")
    end

    if type(realmName) ~= "string" or realmName == "" then
        realmName = getRealmName()
    end

    if type(characterName) ~= "string" or characterName == "" then
        return nil, "CHARACTER_NAME_UNAVAILABLE"
    end

    local classTag
    if UnitClass then
        classTag = select(2, UnitClass("player"))
    end

    local faction
    if UnitFactionGroup then
        faction = UnitFactionGroup("player")
    end

    local displayName = characterName
    if realmName then
        displayName = characterName .. "-" .. realmName
    end

    return {
        id = guid,
        displayName = displayName,
        class = classTag,
        faction = faction,
        game = "TBC",
    }, nil
end

function Sx.Game.GetTimestamp()
    if GetServerTime then
        return GetServerTime()
    end

    if time then
        return time()
    end

    return 0
end

function Sx.Game.GetCursorPositionForFrame(frame)
    if type(_G.GetCursorPosition) ~= "function" then
        return nil, nil
    end

    local ok, cursorX, cursorY = pcall(_G.GetCursorPosition)
    if not ok or type(cursorX) ~= "number" or type(cursorY) ~= "number" then
        return nil, nil
    end

    local scale = 1
    if frame and type(frame.GetEffectiveScale) == "function" then
        local scaleOk, effectiveScale = pcall(frame.GetEffectiveScale, frame)
        if scaleOk and type(effectiveScale) == "number" and effectiveScale > 0 then
            scale = effectiveScale
        end
    end

    return cursorX / scale, cursorY / scale
end

function Sx.Game.GetCarriedItemSet()
    local itemSet = {}
    local inventoryAvailable = type(_G.GetInventoryItemID) == "function"
        or type(_G.GetInventoryItemLink) == "function"
    local containersAvailable = getContainerNumSlots(0) ~= nil

    if not inventoryAvailable and not containersAvailable then
        return nil, "OWNED_SCAN_FAILED"
    end

    if inventoryAvailable then
        local firstSlot = tonumber(_G.INVSLOT_FIRST_EQUIPPED) or 1
        local lastSlot = tonumber(_G.INVSLOT_LAST_EQUIPPED) or 19
        for slotIndex = firstSlot, lastSlot do
            local ok, itemID
            if type(_G.GetInventoryItemID) == "function" then
                ok, itemID = pcall(_G.GetInventoryItemID, "player", slotIndex)
            else
                local itemLink
                ok, itemLink = pcall(_G.GetInventoryItemLink, "player", slotIndex)
                itemID = ok and type(itemLink) == "string"
                    and tonumber(string.match(itemLink, "item:(%d+)"))
                    or nil
            end
            itemID = ok and tonumber(itemID) or nil
            if itemID and itemID > 0 and itemID == math.floor(itemID) then
                itemSet[itemID] = true
            end
        end
    end

    if containersAvailable then
        local bagSlotCount = tonumber(_G.NUM_BAG_SLOTS) or 4
        for containerID = 0, bagSlotCount do
            addContainerItems(itemSet, containerID)
        end
    end

    return itemSet, nil
end

function Sx.Game.GetEquippedItemLink(slotKey, itemID)
    if type(slotKey) ~= "string" or type(_G.GetInventoryItemLink) ~= "function" then
        return nil
    end

    local expectedItemID = Sx.Game.GetItemID(itemID)
    for _, slotIndex in ipairs(getEquippedSlotIndices(slotKey)) do
        local ok, itemLink = pcall(_G.GetInventoryItemLink, "player", slotIndex)
        if ok and type(itemLink) == "string" then
            local equippedItemID = Sx.Game.GetItemID(itemLink)
            if not expectedItemID or equippedItemID == expectedItemID then
                return itemLink, slotIndex
            end
        end
    end

    return nil
end

function Sx.Game.ParseItemEnhancements(itemLink)
    if type(itemLink) ~= "string" then
        return nil
    end

    local payload = string.match(itemLink, "item:([^|]+)")
    if not payload then
        return nil
    end

    local fields = {}
    for field in string.gmatch(payload .. ":", "([^:]*):") do
        fields[#fields + 1] = field
        if #fields >= 6 then
            break
        end
    end

    local itemID = tonumber(fields[1])
    if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) then
        return nil
    end

    local enchantID = tonumber(fields[2])
    if not enchantID or enchantID <= 0 or enchantID ~= math.floor(enchantID) then
        enchantID = nil
    end

    local gemIDs = {}
    local gemCounts = {}
    for fieldIndex = 3, 6 do
        local gemID = tonumber(fields[fieldIndex])
        if gemID and gemID > 0 and gemID == math.floor(gemID) then
            gemIDs[#gemIDs + 1] = gemID
            gemCounts[gemID] = (gemCounts[gemID] or 0) + 1
        end
    end

    return {
        itemID = itemID,
        enchantID = enchantID,
        gemIDs = gemIDs,
        gemCounts = gemCounts,
    }
end

function Sx.Game.GetBankItemSet()
    local itemSet = {}
    local bankContainer = tonumber(_G.BANK_CONTAINER) or -1
    if not addContainerItems(itemSet, bankContainer) then
        return nil, "BANK_SCAN_UNAVAILABLE"
    end

    local bagSlotCount = tonumber(_G.NUM_BAG_SLOTS) or 4
    local bankBagCount = tonumber(_G.NUM_BANKBAGSLOTS) or 7
    for containerID = bagSlotCount + 1, bagSlotCount + bankBagCount do
        addContainerItems(itemSet, containerID)
    end

    return itemSet, nil
end

function Sx.Game.GetTooltipItem(tooltip)
    if not tooltip or type(tooltip.GetItem) ~= "function" then
        return nil, nil
    end

    local ok, itemName, itemLink = pcall(tooltip.GetItem, tooltip)
    if not ok then
        return nil, nil
    end

    return itemName, itemLink
end

function Sx.Game.GetItemID(value)
    if type(value) == "number" then
        if value > 0 and value == math.floor(value) then
            return value
        end
        return nil
    end

    if type(value) ~= "string" then
        return nil
    end

    local itemID = tonumber(value)
    if not itemID then
        itemID = tonumber(string.match(value, "item:(%d+)"))
    end

    if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) then
        return nil
    end

    return itemID
end

function Sx.Game.GetItemName(itemID)
    if not GetItemInfo then
        return nil
    end

    local itemName = GetItemInfo(itemID)
    if type(itemName) ~= "string" or itemName == "" then
        return nil
    end

    return itemName
end

function Sx.Game.GetItemDisplayInfo(itemID)
    itemID = Sx.Game.GetItemID(itemID)
    if not itemID or not GetItemInfo then
        return nil
    end

    local itemName, itemLink, quality, itemLevel, _, _, _, _, _, icon = GetItemInfo(itemID)
    if type(itemName) ~= "string" or itemName == "" then
        return nil
    end

    return {
        itemID = itemID,
        name = itemName,
        link = itemLink,
        quality = tonumber(quality),
        itemLevel = tonumber(itemLevel),
        icon = icon,
    }
end

function Sx.Game.GetItemQualityColor(quality)
    quality = tonumber(quality)

    if quality and type(_G.GetItemQualityColor) == "function" then
        local ok, red, green, blue = pcall(_G.GetItemQualityColor, quality)
        if ok and type(red) == "number" and type(green) == "number" and type(blue) == "number" then
            return red, green, blue
        end
    end

    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if type(color) == "table" then
        return color.r or 1, color.g or 1, color.b or 1
    end

    return 0.91, 0.88, 0.81
end

function Sx.Game.GetSpellDisplayInfo(spellID)
    spellID = Sx.Game.GetItemID(spellID)
    if not spellID or type(_G.GetSpellInfo) ~= "function" then
        return nil
    end

    local name, _, icon = _G.GetSpellInfo(spellID)
    if type(name) ~= "string" or name == "" then
        return nil
    end

    return {
        spellID = spellID,
        name = name,
        icon = icon,
    }
end

function Sx.Game.ShowItemTooltip(owner, itemID, anchor)
    itemID = Sx.Game.GetItemID(itemID)
    if not owner or not itemID or not GameTooltip then
        return nil
    end

    local itemLink = Sx.Game.GetItemLink(itemID) or ("item:" .. itemID)
    if type(GameTooltip.SetOwner) ~= "function" or type(GameTooltip.SetHyperlink) ~= "function" then
        return nil
    end

    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    local shown = pcall(GameTooltip.SetHyperlink, GameTooltip, itemLink)
    if not shown then
        return nil
    end

    GameTooltip:Show()
    return true
end

function Sx.Game.HideItemTooltip(owner)
    if not GameTooltip or type(GameTooltip.Hide) ~= "function" then
        return
    end

    if type(GameTooltip.GetOwner) == "function" then
        local ok, tooltipOwner = pcall(GameTooltip.GetOwner, GameTooltip)
        if ok and tooltipOwner ~= owner then
            return
        end
    end

    GameTooltip:Hide()
end

function Sx.Game.ShowEnhancementTooltip(owner, itemID, spellID)
    itemID = Sx.Game.GetItemID(itemID)
    if itemID then
        return Sx.Game.ShowItemTooltip(owner, itemID)
    end

    spellID = Sx.Game.GetItemID(spellID)
    if not owner or not spellID or not GameTooltip then
        return nil
    end

    if type(GameTooltip.SetOwner) ~= "function" then
        return nil
    end

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shown
    if type(GameTooltip.SetSpellByID) == "function" then
        shown = pcall(GameTooltip.SetSpellByID, GameTooltip, spellID)
    elseif type(GameTooltip.SetHyperlink) == "function" then
        shown = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. spellID)
    end

    if not shown then
        return nil
    end

    GameTooltip:Show()
    return true
end

function Sx.Game.GetGemSocketTypes(itemID)
    itemID = Sx.Game.GetItemID(itemID)
    if not itemID or not GetItemInfo then
        return nil
    end

    local _, _, _, _, _, _, itemSubType, _, _, _, _, _, subclassID = GetItemInfo(itemID)
    local socketTypes = GEM_SOCKET_TYPES_BY_SUBCLASS[subclassID]
    if socketTypes then
        return copyArray(socketTypes)
    end

    -- The numeric subclass is authoritative. The English-name fallback keeps
    -- older clients useful if they expose only the legacy GetItemInfo fields.
    if type(itemSubType) == "string" then
        local normalizedSubType = string.upper(itemSubType)
        for subtypeName, fallbackTypes in pairs(GEM_SOCKET_TYPES_BY_NAME) do
            if string.find(normalizedSubType, subtypeName, 1, true) then
                return copyArray(fallbackTypes)
            end
        end
    end

    return nil
end

function Sx.Game.GetEnhancementEffectText(itemID, spellID)
    itemID = Sx.Game.GetItemID(itemID)
    spellID = Sx.Game.GetItemID(spellID)
    if not itemID and not spellID then
        return nil
    end

    local cacheKey = itemID and ("item:" .. itemID) or ("spell:" .. spellID)
    if enhancementEffectCache[cacheKey] then
        return enhancementEffectCache[cacheKey]
    end

    local scanner = getEnhancementScanner()
    if not scanner
        or type(scanner.SetHyperlink) ~= "function"
        or type(scanner.NumLines) ~= "function" then
        return nil
    end

    if type(scanner.Hide) == "function" then
        scanner:Hide()
    end
    if type(scanner.ClearLines) == "function" then
        scanner:ClearLines()
    end
    if type(scanner.SetOwner) == "function" then
        scanner:SetOwner(UIParent, "ANCHOR_NONE")
    end

    local setOk
    if itemID then
        local itemLink = Sx.Game.GetItemLink(itemID) or ("item:" .. itemID)
        setOk = pcall(scanner.SetHyperlink, scanner, itemLink)
    elseif type(scanner.SetSpellByID) == "function" then
        setOk = pcall(scanner.SetSpellByID, scanner, spellID)
    else
        setOk = pcall(scanner.SetHyperlink, scanner, "spell:" .. spellID)
    end
    if not setOk then
        return nil
    end

    local countOk, lineCount = pcall(scanner.NumLines, scanner)
    if not countOk or type(lineCount) ~= "number" then
        return nil
    end

    local bestText
    local bestScore = 0
    for lineIndex = 2, lineCount do
        local line = _G["SxUpgradesEffectScannerTextLeft" .. lineIndex]
        if line and type(line.GetText) == "function" then
            local textOk, text = pcall(line.GetText, line)
            text = textOk and stripTooltipFormatting(text)
            if text then
                local score = getEffectLineScore(text)
                if score and score > bestScore then
                    bestText = text
                    bestScore = score
                end
            end
        end
    end

    if type(scanner.Hide) == "function" then
        scanner:Hide()
    end

    if bestText then
        enhancementEffectCache[cacheKey] = bestText
    end

    return bestText
end

function Sx.Game.GetItemLink(itemID)
    itemID = Sx.Game.GetItemID(itemID)
    if not itemID then
        return nil
    end

    if GetItemInfo then
        local _, itemLink = GetItemInfo(itemID)
        if type(itemLink) == "string" and itemLink ~= "" then
            return itemLink
        end
    end

    return nil
end

function Sx.Game.HandleModifiedItemClick(itemLink)
    if type(itemLink) ~= "string"
        or itemLink == ""
        or type(_G.HandleModifiedItemClick) ~= "function" then
        return nil
    end

    local ok, handled = pcall(_G.HandleModifiedItemClick, itemLink)
    if not ok then
        return nil
    end
    return handled
end

function Sx.Game.RequestItemData(itemID)
    itemID = Sx.Game.GetItemID(itemID)
    if not itemID then
        return nil
    end

    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    elseif GetItemInfo then
        GetItemInfo(itemID)
    end

    return true
end
