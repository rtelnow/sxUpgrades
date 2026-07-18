local _, Sx = ...

Sx.Enhancements = Sx.Enhancements or {}

local Enhancements = Sx.Enhancements

Enhancements.INSTALLED = "INSTALLED"
Enhancements.MISSING = "MISSING"
Enhancements.UNKNOWN = "UNKNOWN"

function Enhancements.GetEquippedState(slotKey, itemID)
    local itemLink = Sx.Game.GetEquippedItemLink(slotKey, itemID)
    if not itemLink then
        return nil
    end

    local state = Sx.Game.ParseItemEnhancements(itemLink)
    if not state or state.itemID ~= Sx.Game.GetItemID(itemID) then
        return nil
    end

    return state
end

function Enhancements.GetRecommendationStatus(equippedState, detail)
    if type(equippedState) ~= "table" or type(detail) ~= "table" then
        return Enhancements.UNKNOWN
    end

    if detail.kind == "GEM" then
        local gemID = Sx.Game.GetItemID(detail.itemID)
        if not gemID then
            return Enhancements.UNKNOWN
        end

        local requiredCount = tonumber(detail.occurrenceIndex) or 1
        local installedCount = type(equippedState.gemCounts) == "table"
            and tonumber(equippedState.gemCounts[gemID])
            or 0
        return installedCount >= requiredCount
            and Enhancements.INSTALLED
            or Enhancements.MISSING
    end

    if detail.kind == "ENCHANT" then
        local enchantID = tonumber(detail.enchantID)
        if not enchantID or enchantID <= 0 then
            return Enhancements.UNKNOWN
        end

        return equippedState.enchantID == enchantID
            and Enhancements.INSTALLED
            or Enhancements.MISSING
    end

    return Enhancements.UNKNOWN
end
