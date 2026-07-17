local _, Sx = ...

Sx.Index = Sx.Index or {}

local function getSortedListIds(lists)
    local listIds = {}

    for listId, list in pairs(lists) do
        if type(listId) == "string" and type(list) == "table" then
            listIds[#listIds + 1] = listId
        end
    end

    table.sort(listIds)
    return listIds
end

local function addMembership(nextIndex, profile, list, entry)
    if type(entry) ~= "table"
        or type(entry.itemID) ~= "number"
        or entry.itemID <= 0
        or entry.itemID ~= math.floor(entry.itemID) then
        return
    end

    local memberships = nextIndex.itemToMemberships[entry.itemID]
    if not memberships then
        memberships = {}
        nextIndex.itemToMemberships[entry.itemID] = memberships
    end

    -- Every entry remains distinct; equal item IDs can represent two slots.
    memberships[#memberships + 1] = {
        profileId = profile.id,
        listId = list.id,
        listName = list.name,
        listColor = Sx.DB.Copy(list.color),
        entryId = entry.entryId,
        itemID = entry.itemID,
        slot = entry.slot,
        enchant = Sx.DB.Copy(entry.enchant),
        gems = Sx.DB.Copy(entry.gems or {}),
    }
end

function Sx.Index.Rebuild(profile)
    if profile == nil then
        local errorCode
        profile, errorCode = Sx.Profiles.GetActive()
        if not profile then
            return nil, errorCode
        end
    end

    if type(profile) ~= "table" or type(profile.lists) ~= "table" then
        return nil, "INVALID_PROFILE"
    end

    local nextIndex = {
        profileId = profile.id,
        itemToMemberships = {},
    }

    local listIds = getSortedListIds(profile.lists)
    for _, listId in ipairs(listIds) do
        local list = profile.lists[listId]
        if list.enabled ~= false and type(list.entries) == "table" then
            for _, entry in ipairs(list.entries) do
                addMembership(nextIndex, profile, list, entry)
            end
        end
    end

    -- Runtime data is swapped only after the complete replacement is built.
    Sx.RuntimeIndex = nextIndex
    return nextIndex, nil
end

function Sx.Index.GetMemberships(itemID)
    local normalizedItemID = tonumber(itemID)
    if not normalizedItemID
        or normalizedItemID <= 0
        or normalizedItemID ~= math.floor(normalizedItemID) then
        return nil
    end

    local runtimeIndex = Sx.RuntimeIndex
    if type(runtimeIndex) ~= "table"
        or type(runtimeIndex.itemToMemberships) ~= "table" then
        return nil
    end

    return runtimeIndex.itemToMemberships[normalizedItemID]
end
