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

local function getSourceSignature(source)
    return table.concat({
        source.type or "UNKNOWN",
        source.instance or "",
        source.boss or "",
        source.name or "",
        source.profession or "",
        tostring(source.recipeID or ""),
    }, "\031")
end

local function addOtherNeed(nextIndex, source, membership)
    local sourceType = type(source.type) == "string" and source.type or "UNKNOWN"
    local typeNeeds = nextIndex.otherNeeds[sourceType]
    if not typeNeeds then
        typeNeeds = {}
        nextIndex.otherNeeds[sourceType] = typeNeeds
    end

    local signature = getSourceSignature(source)
    local need = typeNeeds[signature]
    if not need then
        need = {
            source = Sx.DB.Copy(source),
            count = 0,
            memberships = {},
        }
        typeNeeds[signature] = need
    end

    need.count = need.count + 1
    need.memberships[#need.memberships + 1] = membership
end

local function addBossNeed(nextIndex, source, membership)
    if type(source.instance) ~= "string"
        or type(source.boss) ~= "string"
        or not Sx.Sources
        or not Sx.Sources.GetBoss(source.instance, source.boss) then
        addOtherNeed(nextIndex, { type = "UNKNOWN" }, membership)
        return
    end

    local instanceNeeds = nextIndex.bossNeeds[source.instance]
    if not instanceNeeds then
        instanceNeeds = {}
        nextIndex.bossNeeds[source.instance] = instanceNeeds
    end

    local need = instanceNeeds[source.boss]
    if not need then
        need = {
            count = 0,
            memberships = {},
        }
        instanceNeeds[source.boss] = need
    end

    need.count = need.count + 1
    need.memberships[#need.memberships + 1] = membership
end

local function addSourceNeeds(nextIndex, membership)
    local sources = Sx.Sources
        and Sx.Sources.GetItemSources
        and Sx.Sources.GetItemSources(membership.itemID)
    if type(sources) ~= "table" or #sources == 0 then
        addOtherNeed(nextIndex, { type = "UNKNOWN" }, membership)
        return
    end

    local seenSources = {}
    local addedSource = false
    for _, source in ipairs(sources) do
        if type(source) == "table" then
            local signature = getSourceSignature(source)
            if not seenSources[signature] then
                seenSources[signature] = true
                addedSource = true
                if source.type == "BOSS" then
                    addBossNeed(nextIndex, source, membership)
                else
                    addOtherNeed(nextIndex, source, membership)
                end
            end
        end
    end

    if not addedSource then
        addOtherNeed(nextIndex, { type = "UNKNOWN" }, membership)
    end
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
    local membership = {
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
    memberships[#memberships + 1] = membership
    addSourceNeeds(nextIndex, membership)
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
        bossNeeds = {},
        otherNeeds = {},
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

function Sx.Index.GetBossNeed(instanceKey, bossKey)
    local runtimeIndex = Sx.RuntimeIndex
    if type(runtimeIndex) ~= "table"
        or type(runtimeIndex.bossNeeds) ~= "table"
        or type(runtimeIndex.bossNeeds[instanceKey]) ~= "table" then
        return nil
    end
    return runtimeIndex.bossNeeds[instanceKey][bossKey]
end

function Sx.Index.GetBossNeeds()
    local runtimeIndex = Sx.RuntimeIndex
    if type(runtimeIndex) ~= "table" or type(runtimeIndex.bossNeeds) ~= "table" then
        return nil
    end
    return runtimeIndex.bossNeeds
end

function Sx.Index.GetOtherNeeds()
    local runtimeIndex = Sx.RuntimeIndex
    if type(runtimeIndex) ~= "table" or type(runtimeIndex.otherNeeds) ~= "table" then
        return nil
    end
    return runtimeIndex.otherNeeds
end
