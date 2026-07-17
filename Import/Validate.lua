local _, Sx = ...

local MAX_IMPORT_LENGTH = 250000
local MAX_JSON_DEPTH = 64
local MAX_ENTRIES = 500
local MAX_GEMS = 4
local MAX_NAME_LENGTH = 200

local SLOT_ALIASES = {
    HEAD = "HEAD",
    NECK = "NECK",
    SHOULDER = "SHOULDER",
    SHOULDERS = "SHOULDER",
    BACK = "BACK",
    CLOAK = "BACK",
    CHEST = "CHEST",
    WRIST = "WRIST",
    WRISTS = "WRIST",
    HAND = "HANDS",
    HANDS = "HANDS",
    GLOVES = "HANDS",
    WAIST = "WAIST",
    BELT = "WAIST",
    LEG = "LEGS",
    LEGS = "LEGS",
    FEET = "FEET",
    BOOTS = "FEET",
    FINGER = "FINGER",
    FINGER1 = "FINGER",
    FINGER2 = "FINGER",
    RING = "FINGER",
    RING1 = "FINGER",
    RING2 = "FINGER",
    TRINKET = "TRINKET",
    TRINKET1 = "TRINKET",
    TRINKET2 = "TRINKET",
    MAINHAND = "MAIN_HAND",
    MAINHANDWEAPON = "MAIN_HAND",
    TWOHAND = "MAIN_HAND",
    TWOHANDWEAPON = "MAIN_HAND",
    OFFHAND = "OFF_HAND",
    OFFHANDWEAPON = "OFF_HAND",
    SHIELD = "OFF_HAND",
    HELDINOFFHAND = "OFF_HAND",
    RANGED = "RANGED",
    RANGEDRIGHT = "RANGED",
    RELIC = "RANGED",
}

Sx.Import = Sx.Import or {}
Sx.Import.Validate = Sx.Import.Validate or {}

local Validate = Sx.Import.Validate

local function trim(value)
    return value:match("^%s*(.-)%s*$")
end

local function truncateUtf8(value, maxCharacters)
    local byteIndex = 1
    local characterCount = 0
    local lastCompleteByte = 0
    local byteLength = #value

    while byteIndex <= byteLength and characterCount < maxCharacters do
        local firstByte = string.byte(value, byteIndex)
        local characterLength = 1

        if firstByte >= 240 then
            characterLength = 4
        elseif firstByte >= 224 then
            characterLength = 3
        elseif firstByte >= 192 then
            characterLength = 2
        end

        if byteIndex + characterLength - 1 > byteLength then
            break
        end

        lastCompleteByte = byteIndex + characterLength - 1
        byteIndex = lastCompleteByte + 1
        characterCount = characterCount + 1
    end

    if byteIndex > byteLength then
        return value
    end

    return string.sub(value, 1, lastCompleteByte)
end

local function validateJsonDepth(text)
    local depth = 0
    local inString = false
    local escaped = false

    for index = 1, #text do
        local character = string.sub(text, index, index)

        if inString then
            if escaped then
                escaped = false
            elseif character == "\\" then
                escaped = true
            elseif character == '"' then
                inString = false
            end
        elseif character == '"' then
            inString = true
        elseif character == "{" or character == "[" then
            depth = depth + 1
            if depth > MAX_JSON_DEPTH then
                return nil, "IMPORT_TOO_DEEP"
            end
        elseif character == "}" or character == "]" then
            depth = depth - 1
            if depth < 0 then
                return nil, "INVALID_JSON"
            end
        end
    end

    if inString or depth ~= 0 then
        return nil, "INVALID_JSON"
    end

    return true, nil
end

function Validate.CheckText(text)
    if type(text) ~= "string" then
        return nil, "IMPORT_EMPTY"
    end

    local cleaned = trim(text)
    if cleaned == "" then
        return nil, "IMPORT_EMPTY"
    end

    if #cleaned > MAX_IMPORT_LENGTH then
        return nil, "IMPORT_TOO_LARGE"
    end

    local valid, errorCode = validateJsonDepth(cleaned)
    if not valid then
        return nil, errorCode
    end

    return cleaned, nil
end

function Validate.GetArrayValues(value)
    if type(value) ~= "table" then
        return nil, "UNSUPPORTED_SCHEMA"
    end

    local keys = {}
    for key in pairs(value) do
        if type(key) ~= "number" or key < 1 or key ~= math.floor(key) then
            return nil, "UNSUPPORTED_SCHEMA"
        end

        keys[#keys + 1] = key
    end

    table.sort(keys)

    local result = {}
    for index, key in ipairs(keys) do
        if key ~= index then
            return nil, "UNSUPPORTED_SCHEMA"
        end

        result[index] = value[key]
    end

    return result, nil
end

function Validate.NormalizePositiveInteger(value)
    local number = tonumber(value)
    if not number or number <= 0 or number ~= math.floor(number) then
        return nil
    end

    return number
end

function Validate.NormalizeOptionalInteger(value)
    if value == nil then
        return nil
    end

    return Validate.NormalizePositiveInteger(value)
end

function Validate.NormalizeName(value, fallback)
    if type(value) ~= "string" then
        return fallback
    end

    local normalized = trim(value)
    if normalized == "" then
        return fallback
    end

    return truncateUtf8(normalized, MAX_NAME_LENGTH)
end

function Validate.NormalizeSlot(value)
    if type(value) ~= "string" then
        return nil
    end

    local key = string.upper(value)
    key = string.gsub(key, "[^A-Z0-9]", "")
    return SLOT_ALIASES[key]
end

function Validate.GetLimits()
    return {
        maxImportLength = MAX_IMPORT_LENGTH,
        maxJsonDepth = MAX_JSON_DEPTH,
        maxEntries = MAX_ENTRIES,
        maxGems = MAX_GEMS,
        maxNameLength = MAX_NAME_LENGTH,
    }
end
