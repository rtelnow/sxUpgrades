local _, Sx = ...

Sx.Sources = Sx.Sources or {}

local DEFAULT_LOCALE = "enUS"
local instanceOrder = {}
local bossLookup = {}
local initialized = false

local function isPositiveInteger(value)
    return type(value) == "number"
        and value > 0
        and value == math.floor(value)
end

local function getLocalizedValue(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
    if type(value) ~= "table" then
        return nil
    end

    local localeName = GetLocale and GetLocale() or DEFAULT_LOCALE
    return value[localeName] or value[DEFAULT_LOCALE]
end

local function validateMetadata(metadata)
    return type(metadata) == "table"
        and isPositiveInteger(metadata.version)
        and metadata.license == "GPL-2.0"
        and type(metadata.provenance) == "string"
        and metadata.provenance ~= ""
end

local function validateBoss(boss)
    return type(boss) == "table"
        and type(boss.key) == "string"
        and boss.key ~= ""
        and getLocalizedValue(boss.name) ~= nil
        and isPositiveInteger(boss.order)
end

local function validateInstance(instance)
    if type(instance) ~= "table"
        or getLocalizedValue(instance.name) == nil
        or not isPositiveInteger(instance.order)
        or type(instance.bosses) ~= "table" then
        return nil
    end

    local seenBosses = {}
    for _, boss in ipairs(instance.bosses) do
        if not validateBoss(boss) or seenBosses[boss.key] then
            return nil
        end
        seenBosses[boss.key] = true
    end
    return true
end

function Sx.Sources.Initialize()
    if initialized then
        return true, nil
    end

    local data = Sx.SourceData
    if type(data) ~= "table"
        or not validateMetadata(data.metadata)
        or type(data.instances) ~= "table"
        or type(data.byItem) ~= "table" then
        return nil, "SOURCE_DATA_INVALID"
    end

    local nextInstanceOrder = {}
    local nextBossLookup = {}
    for instanceKey, instance in pairs(data.instances) do
        if type(instanceKey) ~= "string" or instanceKey == "" or not validateInstance(instance) then
            return nil, "SOURCE_DATA_INVALID"
        end

        nextInstanceOrder[#nextInstanceOrder + 1] = {
            key = instanceKey,
            data = instance,
        }
        nextBossLookup[instanceKey] = {}
        for _, boss in ipairs(instance.bosses) do
            nextBossLookup[instanceKey][boss.key] = boss
        end
    end

    table.sort(nextInstanceOrder, function(left, right)
        if left.data.order == right.data.order then
            return left.key < right.key
        end
        return left.data.order < right.data.order
    end)

    instanceOrder = nextInstanceOrder
    bossLookup = nextBossLookup
    initialized = true
    return true, nil
end

function Sx.Sources.GetMetadata()
    return Sx.SourceData and Sx.SourceData.metadata or nil
end

function Sx.Sources.GetLocalizedName(record)
    if type(record) ~= "table" then
        return nil
    end
    return getLocalizedValue(record.name)
end

function Sx.Sources.GetInstances(kind)
    if not initialized then
        return nil
    end

    if kind == nil then
        return instanceOrder
    end

    local matches = {}
    for _, record in ipairs(instanceOrder) do
        if record.data.kind == kind then
            matches[#matches + 1] = record
        end
    end
    return matches
end

function Sx.Sources.GetInstance(instanceKey)
    if not initialized or type(instanceKey) ~= "string" then
        return nil
    end
    return Sx.SourceData.instances[instanceKey]
end

function Sx.Sources.FindInstance(query)
    if not initialized or type(query) ~= "string" or query == "" then
        return nil
    end

    local normalized = string.lower(query)
    for _, record in ipairs(instanceOrder) do
        local localizedName = getLocalizedValue(record.data.name)
        local englishName = type(record.data.name) == "table" and record.data.name.enUS or nil
        if string.lower(record.key) == normalized
            or (localizedName and string.lower(localizedName) == normalized)
            or (englishName and string.lower(englishName) == normalized) then
            return record.key, record.data
        end
    end
    return nil
end

function Sx.Sources.GetBoss(instanceKey, bossKey)
    if not initialized
        or type(instanceKey) ~= "string"
        or type(bossKey) ~= "string"
        or type(bossLookup[instanceKey]) ~= "table" then
        return nil
    end
    return bossLookup[instanceKey][bossKey]
end

function Sx.Sources.GetItemSources(itemID)
    local normalizedItemID = tonumber(itemID)
    if not initialized
        or not isPositiveInteger(normalizedItemID)
        or type(Sx.SourceData.byItem) ~= "table" then
        return nil
    end
    return Sx.SourceData.byItem[normalizedItemID]
end
