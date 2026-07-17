local _, Sx = ...

Sx.Tooltip = Sx.Tooltip or {}

local DEFAULT_COLOR = { 0.90, 0.75, 0.30 }

local function resolveRecommendationName(itemID, importedName, fallbackID)
    if itemID then
        local gameName = Sx.Game.GetItemName(itemID)
        if gameName then
            return gameName
        end
    end

    if type(importedName) == "string" and importedName ~= "" then
        return importedName
    end

    return string.format(Sx.GetString("TOOLTIP_RECOMMENDATION_ID"), fallbackID or itemID or 0)
end

local EFFECT_REPLACEMENTS = {
    { "spell damage and healing", "SP" },
    { "damage and healing done by magical spells and effects", "SP" },
    { "spell critical strike rating", "Spell Crit" },
    { "spell critical rating", "Spell Crit" },
    { "critical strike rating", "Crit" },
    { "spell hit rating", "Spell Hit" },
    { "hit rating", "Hit" },
    { "spell haste rating", "Spell Haste" },
    { "haste rating", "Haste" },
    { "ranged attack power", "RAP" },
    { "attack power", "AP" },
    { "spell penetration", "Spell Pen" },
    { "block rating", "Block" },
    { "defense rating", "DEF" },
    { "dodge rating", "Dodge" },
    { "parry rating", "Parry" },
    { "resilience rating", "Resil" },
    { "all resistances", "All Res" },
    { "all stats", "Stats" },
    { "armor", "Armor" },
    { "strength", "STR" },
    { "agility", "AGI" },
    { "stamina", "STA" },
    { "intellect", "INT" },
    { "spirit", "SPI" },
    { "spell damage", "SP" },
    { "healing", "Heal" },
    { "health", "HP" },
    { "mana", "Mana" },
    { "stun resist", "Stun Resist" },
}

local enhancementSummaryCache = {}

local function trimText(text)
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    return text
end

local function addBenefitSign(part)
    if string.find(part, "^%d") then
        return "+" .. part
    end

    if string.find(part, "^%l") then
        return string.upper(string.sub(part, 1, 1)) .. string.sub(part, 2)
    end

    return part
end

local function abbreviateEnhancementEffect(text)
    if type(text) ~= "string" or text == "" then
        return nil
    end

    local summary = string.lower(text)
    summary = string.gsub(summary, "%.%s+.*$", "")
    summary = string.gsub(summary, "^use:%s*", "")
    summary = string.gsub(summary, "^equip:%s*", "")
    summary = string.gsub(summary, "^permanently%s+", "")
    summary = string.gsub(summary, "^enchant.-%s+to%s+", "")
    summary = string.gsub(summary, "^adds?%s+", "")
    summary = string.gsub(summary, "up to%s+", "")
    summary = string.gsub(summary, "%s+to an? .-$", "")
    summary = string.gsub(summary, "^increases?%s+its%s+(.+)%s+by%s+(%d+%%?)%.?$", "%2 %1")
    summary = string.gsub(summary, "^increases?%s+(.+)%s+by%s+(%d+%%?)%.?$", "%2 %1")
    summary = string.gsub(summary, "^grants?%s+", "")
    summary = string.gsub(
        summary,
        "reduces? the duration of stun effects? by (%d+)%%",
        "-%1%% Stun Duration"
    )
    summary = string.gsub(summary, "reduces? stun duration by (%d+)%%", "-%1%% Stun Duration")
    summary = string.gsub(summary, "(%d+)%% reduced stun duration", "-%1%% Stun Duration")
    summary = string.gsub(summary, "(%d+)%% increased critical damage", "+%1%% Crit Dmg")
    summary = string.gsub(summary, "increases? critical damage by (%d+)%%", "+%1%% Crit Dmg")
    summary = string.gsub(summary, "(%+?%d+)%s+mana%s+per%s+5%s+sec%.?", "%1 MP5")
    summary = string.gsub(summary, "(%+?%d+)%s+mana%s+every%s+5%s+sec%.?", "%1 MP5")

    for _, replacement in ipairs(EFFECT_REPLACEMENTS) do
        summary = string.gsub(summary, replacement[1], replacement[2])
    end

    summary = string.gsub(summary, "%s+and%s+", ", ")
    summary = string.gsub(summary, "%s*&%s*", ", ")
    summary = string.gsub(summary, "minor run speed increase", "Minor Run Speed")
    summary = string.gsub(summary, "%.$", "")
    summary = string.gsub(summary, "%s+", " ")

    local parts = {}
    for part in string.gmatch(summary, "[^,]+") do
        part = trimText(part)
        if part ~= "" then
            parts[#parts + 1] = addBenefitSign(part)
        end
    end

    if #parts == 0 then
        return nil
    end

    return table.concat(parts, ", ")
end

local function getEnhancementSummary(itemID, spellID)
    itemID = Sx.Game.GetItemID(itemID)
    spellID = Sx.Game.GetItemID(spellID)
    if not itemID and not spellID then
        return nil
    end

    local cacheKey = itemID and ("item:" .. itemID) or ("spell:" .. spellID)
    if enhancementSummaryCache[cacheKey] then
        return enhancementSummaryCache[cacheKey]
    end

    local effectText = Sx.Game.GetEnhancementEffectText(itemID, spellID)
    local summary = abbreviateEnhancementEffect(effectText)
    if summary then
        enhancementSummaryCache[cacheKey] = summary
    end

    return summary
end

local function shortenEnchantName(name)
    if type(name) ~= "string" then
        return name
    end

    return string.gsub(name, "^Enchant%s+.-%s+%-%s+", "Enchant - ", 1)
end

local function resolveRecommendationLabel(itemID, spellID, importedName, fallbackID, isEnchant)
    local name = resolveRecommendationName(itemID, importedName, fallbackID)
    if isEnchant then
        name = shortenEnchantName(name)
    end

    local summary = getEnhancementSummary(itemID, spellID)
    if summary then
        return string.format(Sx.GetString("TOOLTIP_ENHANCEMENT_WITH_EFFECT"), name, summary)
    end

    return name
end

local function buildRecommendationParts(membership, placement)
    local parts = {}
    local enchant = membership.enchant
    placement = placement or {}

    if type(enchant) == "table" and not placement.enchant then
        local enchantName = resolveRecommendationLabel(
            enchant.itemID,
            enchant.spellID,
            enchant.importedName,
            enchant.enchantID,
            true
        )
        parts[#parts + 1] = enchantName
    end

    local gemNames = {}
    if type(membership.gems) == "table" then
        for _, gem in ipairs(membership.gems) do
            if type(gem) == "table"
                and not (placement.gems and placement.gems[gem]) then
                gemNames[#gemNames + 1] = resolveRecommendationLabel(
                    gem.itemID,
                    nil,
                    gem.importedName,
                    gem.itemID
                )
            end
        end
    end

    for _, gemName in ipairs(gemNames) do
        parts[#parts + 1] = gemName
    end

    return parts
end

local function getTooltipTextLines(tooltip)
    if type(tooltip.GetName) ~= "function" or type(tooltip.NumLines) ~= "function" then
        return {}
    end

    local nameOk, tooltipName = pcall(tooltip.GetName, tooltip)
    local countOk, lineCount = pcall(tooltip.NumLines, tooltip)
    if not nameOk
        or type(tooltipName) ~= "string"
        or tooltipName == ""
        or not countOk
        or type(lineCount) ~= "number" then
        return {}
    end

    local lines = {}
    for lineIndex = 1, lineCount do
        local line = _G[tooltipName .. "TextLeft" .. lineIndex]
        if line and type(line.GetText) == "function" and type(line.SetText) == "function" then
            lines[#lines + 1] = line
        end
    end

    return lines
end

local function getSocketDefinitions()
    local globalDefinitions = {
        { socketType = "META", globalName = "EMPTY_SOCKET_META" },
        { socketType = "RED", globalName = "EMPTY_SOCKET_RED" },
        { socketType = "YELLOW", globalName = "EMPTY_SOCKET_YELLOW" },
        { socketType = "BLUE", globalName = "EMPTY_SOCKET_BLUE" },
        { socketType = "PRISMATIC", globalName = "EMPTY_SOCKET_PRISMATIC" },
        { socketType = "NO_COLOR", globalName = "EMPTY_SOCKET_NO_COLOR" },
    }
    local definitions = {}

    for _, definition in ipairs(globalDefinitions) do
        local label = _G[definition.globalName]
        if type(label) == "string" and label ~= "" then
            definitions[#definitions + 1] = {
                socketType = definition.socketType,
                label = label,
            }
        end
    end

    return definitions
end

local function getSocketType(text, socketDefinitions)
    if type(text) ~= "string" then
        return nil
    end

    for _, definition in ipairs(socketDefinitions) do
        if string.find(text, definition.label, 1, true) then
            return definition.socketType
        end
    end

    return nil
end

local function isSpecialPropertyLine(line, text)
    if type(text) ~= "string" then
        return false
    end

    local triggerNames = {
        "ITEM_SPELL_TRIGGER_ONEQUIP",
        "ITEM_SPELL_TRIGGER_ONUSE",
        "ITEM_SPELL_TRIGGER_ONPROC",
        "ITEM_SPELL_TRIGGER_CHANCEONHIT",
    }

    for _, globalName in ipairs(triggerNames) do
        local trigger = _G[globalName]
        if type(trigger) == "string" and trigger ~= "" and string.find(text, trigger, 1, true) then
            return true
        end
    end

    if type(line.GetTextColor) == "function" then
        local ok, red, green, blue = pcall(line.GetTextColor, line)
        if ok
            and type(red) == "number"
            and type(green) == "number"
            and type(blue) == "number"
            and green >= 0.65
            and green > red * 1.5
            and green > blue * 1.2 then
            return true
        end
    end

    return false
end

local function appendInlineTexts(line, texts)
    if not line or #texts == 0 then
        return false
    end

    local textOk, existingText = pcall(line.GetText, line)
    if not textOk or type(existingText) ~= "string" or existingText == "" then
        return false
    end

    local nextText = existingText .. "\n" .. table.concat(texts, "\n")
    return pcall(line.SetText, line, nextText)
end

local function buildInlineText(localizationKey, listName, recommendationName)
    return "|cffd1d1d1" .. string.format(
        Sx.GetString(localizationKey),
        listName,
        recommendationName
    ) .. "|r"
end

local function getPlacement(placements, membership)
    local placement = placements[membership]
    if not placement then
        placement = {
            enchant = false,
            gems = {},
        }
        placements[membership] = placement
    end

    return placement
end


local function containsSocketType(socketTypes, expectedType)
    if type(socketTypes) ~= "table" then
        return false
    end

    for _, socketType in ipairs(socketTypes) do
        if socketType == expectedType then
            return true
        end
    end

    return false
end

local function canUseSocket(socketType, gemSocketTypes)
    if type(gemSocketTypes) ~= "table" or #gemSocketTypes == 0 then
        return nil
    end

    if socketType == "PRISMATIC" or socketType == "NO_COLOR" then
        return not containsSocketType(gemSocketTypes, "META")
    end

    return containsSocketType(gemSocketTypes, socketType)
end

local function findSocketLine(socketLines, usedSocketLines, gemSocketTypes)
    if type(gemSocketTypes) == "table" and #gemSocketTypes > 0 then
        for socketIndex, socketLine in ipairs(socketLines) do
            if not usedSocketLines[socketIndex]
                and canUseSocket(socketLine.socketType, gemSocketTypes) then
                return socketIndex
            end
        end

        return nil
    end

    -- If an older client cannot expose the gem subclass, retain a predictable
    -- sequential fallback instead of dropping the recommendation entirely.
    for socketIndex = 1, #socketLines do
        if not usedSocketLines[socketIndex] then
            return socketIndex
        end
    end

    return nil
end

local function getSortedGemRecommendations(membership)
    local recommendations = {}

    if type(membership.gems) ~= "table" then
        return recommendations
    end

    for gemIndex, gem in ipairs(membership.gems) do
        if type(gem) == "table" then
            recommendations[#recommendations + 1] = {
                gem = gem,
                gemIndex = gemIndex,
                socketTypes = Sx.Game.GetGemSocketTypes(gem.itemID),
            }
        end
    end

    table.sort(recommendations, function(left, right)
        local leftCount = type(left.socketTypes) == "table" and #left.socketTypes or 99
        local rightCount = type(right.socketTypes) == "table" and #right.socketTypes or 99
        if leftCount == rightCount then
            return left.gemIndex < right.gemIndex
        end
        return leftCount < rightCount
    end)

    return recommendations
end

local function placeEnhancementRecommendations(tooltip, memberships)
    local lines = getTooltipTextLines(tooltip)
    local socketDefinitions = getSocketDefinitions()
    local socketLines = {}
    local lastSpecialLine

    for _, line in ipairs(lines) do
        local ok, text = pcall(line.GetText, line)
        local socketType = ok and getSocketType(text, socketDefinitions)
        if socketType then
            socketLines[#socketLines + 1] = {
                line = line,
                socketType = socketType,
            }
        end
        if ok and isSpecialPropertyLine(line, text) then
            lastSpecialLine = line
        end
    end

    local placements = {}
    local socketAdditions = {}
    local enchantTexts = {}
    local enchantMemberships = {}

    for _, membership in ipairs(memberships) do
        local usedSocketLines = {}
        local recommendations = getSortedGemRecommendations(membership)
        for _, recommendation in ipairs(recommendations) do
            local socketIndex = findSocketLine(
                socketLines,
                usedSocketLines,
                recommendation.socketTypes
            )
            if socketIndex then
                local addition = {
                    membership = membership,
                    gem = recommendation.gem,
                    text = buildInlineText(
                        "TOOLTIP_INLINE_GEM",
                        membership.listName or membership.listId or "?",
                        resolveRecommendationLabel(
                            recommendation.gem.itemID,
                            nil,
                            recommendation.gem.importedName,
                            recommendation.gem.itemID
                        )
                    ),
                }

                if not socketAdditions[socketIndex] then
                    socketAdditions[socketIndex] = {}
                end
                socketAdditions[socketIndex][#socketAdditions[socketIndex] + 1] = addition
                usedSocketLines[socketIndex] = true
            end
        end

        local enchant = membership.enchant
        if type(enchant) == "table" and lastSpecialLine then
            local enchantName = resolveRecommendationLabel(
                enchant.itemID,
                enchant.spellID,
                enchant.importedName,
                enchant.enchantID,
                true
            )
            enchantTexts[#enchantTexts + 1] = buildInlineText(
                "TOOLTIP_INLINE_ENCHANT",
                membership.listName or membership.listId or "?",
                enchantName
            )
            enchantMemberships[#enchantMemberships + 1] = membership
        end
    end

    for socketIndex, additions in pairs(socketAdditions) do
        local texts = {}
        for _, addition in ipairs(additions) do
            texts[#texts + 1] = addition.text
        end

        if appendInlineTexts(socketLines[socketIndex].line, texts) then
            for _, addition in ipairs(additions) do
                getPlacement(placements, addition.membership).gems[addition.gem] = true
            end
        end
    end

    if lastSpecialLine and appendInlineTexts(lastSpecialLine, enchantTexts) then
        for _, membership in ipairs(enchantMemberships) do
            getPlacement(placements, membership).enchant = true
        end
    end

    return placements
end

local function getListColor(membership)
    local color = membership.listColor
    if type(color) ~= "table" then
        return unpack(DEFAULT_COLOR)
    end

    local red = tonumber(color[1]) or DEFAULT_COLOR[1]
    local green = tonumber(color[2]) or DEFAULT_COLOR[2]
    local blue = tonumber(color[3]) or DEFAULT_COLOR[3]
    return red, green, blue
end

function Sx.Tooltip.RenderMemberships(tooltip, memberships, placements)
    if not tooltip or type(tooltip.AddLine) ~= "function" then
        return
    end

    tooltip:AddLine(Sx.GetString("TOOLTIP_HEADER"), 1.00, 0.76, 0.28)

    for _, membership in ipairs(memberships) do
        local red, green, blue = getListColor(membership)
        tooltip:AddLine(
            string.format(Sx.GetString("TOOLTIP_LIST_LINE"), membership.listName or membership.listId or "?"),
            red,
            green,
            blue,
            true
        )

        local parts = buildRecommendationParts(membership, placements and placements[membership])
        for _, part in ipairs(parts) do
            tooltip:AddLine(
                string.format(
                    Sx.GetString("TOOLTIP_INLINE_GEM"),
                    membership.listName or membership.listId or "?",
                    part
                ),
                0.82,
                0.82,
                0.82,
                true
            )
        end
    end
end

local function isForbidden(tooltip)
    if type(tooltip.IsForbidden) ~= "function" then
        return false
    end

    local ok, forbidden = pcall(tooltip.IsForbidden, tooltip)
    if not ok then
        return true
    end

    return forbidden and true or false
end

local function onTooltipSetItem(tooltip)
    if not Sx.DB.IsTooltipEnabled() or isForbidden(tooltip) then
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
    local placements = placeEnhancementRecommendations(tooltip, memberships)
    Sx.Tooltip.RenderMemberships(tooltip, memberships, placements)

    if type(tooltip.Show) == "function" then
        tooltip:Show()
    end
end

local function onTooltipCleared(tooltip)
    tooltip.__sxRenderedLink = nil
end

local function supportsScript(tooltip, scriptName)
    if type(tooltip.HasScript) ~= "function" then
        return true
    end

    local ok, supported = pcall(tooltip.HasScript, tooltip, scriptName)
    return ok and supported ~= nil and supported ~= false
end

local function hookTooltip(tooltip)
    if not tooltip
        or type(tooltip.HookScript) ~= "function"
        or not supportsScript(tooltip, "OnTooltipSetItem")
        or not supportsScript(tooltip, "OnTooltipCleared") then
        return false
    end

    local clearHooked = pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", onTooltipCleared)
    if not clearHooked then
        return false
    end

    local itemHooked = pcall(tooltip.HookScript, tooltip, "OnTooltipSetItem", onTooltipSetItem)
    return itemHooked == true
end

function Sx.Tooltip.Initialize()
    if Sx.Tooltip.isInitialized then
        return true, nil
    end

    local tooltips = {}
    local candidates = {
        GameTooltip,
        ItemRefTooltip,
        ShoppingTooltip1,
        ShoppingTooltip2,
        ItemRefShoppingTooltip1,
        ItemRefShoppingTooltip2,
    }

    for index = 1, 6 do
        local tooltip = candidates[index]
        if tooltip then
            tooltips[#tooltips + 1] = tooltip
        end
    end

    local hookedCount = 0
    for _, tooltip in ipairs(tooltips) do
        if hookTooltip(tooltip) then
            hookedCount = hookedCount + 1
        end
    end

    if hookedCount == 0 then
        return nil, "TOOLTIP_HOOK_FAILED"
    end

    Sx.Tooltip.isInitialized = true
    Sx.Tooltip.hookedCount = hookedCount
    return true, nil
end
