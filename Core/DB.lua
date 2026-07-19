local _, Sx = ...

local SCHEMA_VERSION = 1
local FONT_SIZE_MIN = 10
local FONT_SIZE_MAX = 24
local FONT_SIZE_DEFAULTS = {
    slotLabels = 14,
    slotCounts = 14,
    itemNames = 16,
    sourceNames = 14,
}

local ACCOUNT_DEFAULTS = {
    schemaVersion = SCHEMA_VERSION,
    addonVersion = "0.3.0",
    settings = {
        tooltipEnabled = true,
        showEnhancementRecommendations = true,
        fontSizes = FONT_SIZE_DEFAULTS,
    },
    sourceData = {
        game = "TBC",
        version = 0,
        provenance = "",
    },
    profiles = {},
}

local CHARACTER_DEFAULTS = {
    owned = {
        bankScanned = false,
        bankScannedAt = 0,
        bankItems = {},
    },
    ui = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        scale = 1.0,
        minimapAngle = 225,
        selectedInstance = "KARAZHAN",
    },
}

Sx.DB = Sx.DB or {}

local function copyValue(value, seen)
    if type(value) ~= "table" then
        return value
    end

    seen = seen or {}
    if seen[value] then
        return seen[value]
    end

    local copy = {}
    seen[value] = copy

    for key, child in pairs(value) do
        copy[copyValue(key, seen)] = copyValue(child, seen)
    end

    return copy
end

local function hasEntries(value)
    return next(value) ~= nil
end

local function applyMissingDefaults(target, defaults)
    for key, defaultValue in pairs(defaults) do
        local currentValue = target[key]

        if currentValue == nil then
            target[key] = copyValue(defaultValue)
        elseif type(defaultValue) == "table" then
            applyMissingDefaults(currentValue, defaultValue)
        end
    end
end

local function validateOptionalType(container, key, expectedType)
    local value = container[key]
    if value ~= nil and type(value) ~= expectedType then
        return nil, "INVALID_DB_FIELD"
    end

    return true, nil
end

local function validateAccountDB(database)
    if type(database) ~= "table" then
        return nil, "INVALID_ACCOUNT_DB"
    end

    if database.schemaVersion == nil then
        if hasEntries(database) then
            return nil, "UNSUPPORTED_DB_SCHEMA"
        end
    elseif database.schemaVersion ~= SCHEMA_VERSION then
        return nil, "UNSUPPORTED_DB_SCHEMA"
    end

    local valid, errorCode = validateOptionalType(database, "addonVersion", "string")
    if not valid then
        return nil, errorCode
    end

    valid, errorCode = validateOptionalType(database, "settings", "table")
    if not valid then
        return nil, errorCode
    end

    valid, errorCode = validateOptionalType(database, "sourceData", "table")
    if not valid then
        return nil, errorCode
    end

    valid, errorCode = validateOptionalType(database, "profiles", "table")
    if not valid then
        return nil, errorCode
    end

    if database.settings then
        valid, errorCode = validateOptionalType(database.settings, "tooltipEnabled", "boolean")
        if not valid then
            return nil, errorCode
        end

        valid, errorCode = validateOptionalType(database.settings, "showEnhancementRecommendations", "boolean")
        if not valid then
            return nil, errorCode
        end

        valid, errorCode = validateOptionalType(database.settings, "fontSizes", "table")
        if not valid then
            return nil, errorCode
        end

        if database.settings.fontSizes then
            for key in pairs(FONT_SIZE_DEFAULTS) do
                local value = database.settings.fontSizes[key]
                if value ~= nil
                    and (type(value) ~= "number"
                        or value ~= math.floor(value)
                        or value < FONT_SIZE_MIN
                        or value > FONT_SIZE_MAX) then
                    return nil, "INVALID_DB_FIELD"
                end
            end
        end
    end

    if database.sourceData then
        valid, errorCode = validateOptionalType(database.sourceData, "game", "string")
        if not valid then
            return nil, errorCode
        end

        valid, errorCode = validateOptionalType(database.sourceData, "version", "number")
        if not valid then
            return nil, errorCode
        end

        valid, errorCode = validateOptionalType(database.sourceData, "provenance", "string")
        if not valid then
            return nil, errorCode
        end
    end

    return true, nil
end

local function validateCharacterDB(database)
    if type(database) ~= "table" then
        return nil, "INVALID_CHARACTER_DB"
    end

    local valid, errorCode = validateOptionalType(database, "activeProfileId", "string")
    if not valid then
        return nil, errorCode
    end

    valid, errorCode = validateOptionalType(database, "ui", "table")
    if not valid then
        return nil, errorCode
    end

    if database.ui then
        for _, key in ipairs({ "point", "relativePoint", "selectedInstance" }) do
            valid, errorCode = validateOptionalType(database.ui, key, "string")
            if not valid then
                return nil, errorCode
            end
        end

        for _, key in ipairs({ "x", "y", "scale", "width", "height", "minimapAngle" }) do
            valid, errorCode = validateOptionalType(database.ui, key, "number")
            if not valid then
                return nil, errorCode
            end
        end
    end

    valid, errorCode = validateOptionalType(database, "owned", "table")
    if not valid then
        return nil, errorCode
    end

    if database.owned then
        valid, errorCode = validateOptionalType(database.owned, "bankScanned", "boolean")
        if not valid then
            return nil, errorCode
        end

        valid, errorCode = validateOptionalType(database.owned, "bankScannedAt", "number")
        if not valid then
            return nil, errorCode
        end

        valid, errorCode = validateOptionalType(database.owned, "bankItems", "table")
        if not valid then
            return nil, errorCode
        end

        if database.owned.bankItems then
            for itemID, present in pairs(database.owned.bankItems) do
                if type(itemID) ~= "number"
                    or itemID <= 0
                    or itemID ~= math.floor(itemID)
                    or present ~= true then
                    return nil, "INVALID_DB_FIELD"
                end
            end
        end
    end

    return true, nil
end

local function prepareDatabase(existing, defaults, validator)
    if existing == nil then
        return copyValue(defaults), nil
    end

    local valid, errorCode = validator(existing)
    if not valid then
        return nil, errorCode
    end

    local prepared = copyValue(existing)
    applyMissingDefaults(prepared, defaults)
    return prepared, nil
end

function Sx.DB.Initialize()
    local nextAccount, errorCode = prepareDatabase(SxUpgradesDB, ACCOUNT_DEFAULTS, validateAccountDB)
    if not nextAccount then
        return nil, errorCode
    end

    local nextCharacter
    nextCharacter, errorCode = prepareDatabase(SxUpgradesCharDB, CHARACTER_DEFAULTS, validateCharacterDB)
    if not nextCharacter then
        return nil, errorCode
    end

    nextAccount.addonVersion = Sx.version

    -- Commit only after both copies validate, so invalid saved data is not erased.
    SxUpgradesDB = nextAccount
    SxUpgradesCharDB = nextCharacter

    Sx.DB.account = nextAccount
    Sx.DB.character = nextCharacter
    Sx.DB.isReady = true

    return true, nil
end

function Sx.DB.IsReady()
    return Sx.DB.isReady == true
end

function Sx.DB.GetAccount()
    return Sx.DB.account
end

function Sx.DB.GetCharacter()
    return Sx.DB.character
end

function Sx.DB.GetSchemaVersion()
    return SCHEMA_VERSION
end

function Sx.DB.Copy(value)
    return copyValue(value)
end

function Sx.DB.IsTooltipEnabled()
    local account = Sx.DB.GetAccount()
    return account
        and account.settings
        and account.settings.tooltipEnabled ~= false
end

function Sx.DB.SetTooltipEnabled(enabled)
    if enabled ~= true and enabled ~= false then
        return nil, "INVALID_TOOLTIP_STATE"
    end

    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local nextAccount = copyValue(Sx.DB.GetAccount())
    nextAccount.settings.tooltipEnabled = enabled

    SxUpgradesDB = nextAccount
    Sx.DB.account = nextAccount

    return true, nil
end

function Sx.DB.GetFontSize(key)
    local defaultValue = FONT_SIZE_DEFAULTS[key]
    if not defaultValue then
        return nil
    end

    local account = Sx.DB.GetAccount()
    local fontSizes = account and account.settings and account.settings.fontSizes
    local value = fontSizes and fontSizes[key]
    if type(value) ~= "number" then
        return defaultValue
    end

    return math.max(FONT_SIZE_MIN, math.min(FONT_SIZE_MAX, math.floor(value)))
end

function Sx.DB.SetFontSize(key, value)
    if not FONT_SIZE_DEFAULTS[key]
        or type(value) ~= "number"
        or value ~= math.floor(value)
        or value < FONT_SIZE_MIN
        or value > FONT_SIZE_MAX then
        return nil, "INVALID_DB_FIELD"
    end

    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local nextAccount = copyValue(Sx.DB.GetAccount())
    nextAccount.settings.fontSizes = nextAccount.settings.fontSizes or copyValue(FONT_SIZE_DEFAULTS)
    nextAccount.settings.fontSizes[key] = value

    SxUpgradesDB = nextAccount
    Sx.DB.account = nextAccount
    return true, nil
end

function Sx.DB.GetFontSizeBounds()
    return FONT_SIZE_MIN, FONT_SIZE_MAX
end

function Sx.DB.GetUIState()
    local character = Sx.DB.GetCharacter()
    return character and character.ui or nil
end

function Sx.DB.SetWindowPosition(point, relativePoint, x, y)
    if type(point) ~= "string"
        or type(relativePoint) ~= "string"
        or type(x) ~= "number"
        or type(y) ~= "number" then
        return nil, "INVALID_DB_FIELD"
    end

    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local nextCharacter = copyValue(Sx.DB.GetCharacter())
    nextCharacter.ui.point = point
    nextCharacter.ui.relativePoint = relativePoint
    nextCharacter.ui.x = x
    nextCharacter.ui.y = y

    SxUpgradesCharDB = nextCharacter
    Sx.DB.character = nextCharacter

    return true, nil
end

function Sx.DB.SetWindowSize(width, height)
    if type(width) ~= "number"
        or type(height) ~= "number"
        or width <= 0
        or height <= 0 then
        return nil, "INVALID_DB_FIELD"
    end

    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local nextCharacter = copyValue(Sx.DB.GetCharacter())
    nextCharacter.ui.width = width
    nextCharacter.ui.height = height

    SxUpgradesCharDB = nextCharacter
    Sx.DB.character = nextCharacter

    return true, nil
end

function Sx.DB.SetMinimapAngle(angle)
    if type(angle) ~= "number"
        or angle ~= angle
        or angle == math.huge
        or angle == -math.huge then
        return nil, "INVALID_DB_FIELD"
    end

    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local nextCharacter = copyValue(Sx.DB.GetCharacter())
    nextCharacter.ui.minimapAngle = angle % 360

    SxUpgradesCharDB = nextCharacter
    Sx.DB.character = nextCharacter

    return true, nil
end

function Sx.DB.GetBankSnapshot()
    local character = Sx.DB.GetCharacter()
    local owned = character and character.owned
    if not owned then
        return {}, false, 0
    end

    return owned.bankItems or {}, owned.bankScanned == true, tonumber(owned.bankScannedAt) or 0
end

function Sx.DB.SetBankSnapshot(itemSet, scannedAt)
    if type(itemSet) ~= "table" or type(scannedAt) ~= "number" then
        return nil, "INVALID_DB_FIELD"
    end

    local normalizedItems = {}
    for itemID, present in pairs(itemSet) do
        if type(itemID) ~= "number"
            or itemID <= 0
            or itemID ~= math.floor(itemID)
            or present ~= true then
            return nil, "INVALID_DB_FIELD"
        end
        normalizedItems[itemID] = true
    end

    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local nextCharacter = copyValue(Sx.DB.GetCharacter())
    nextCharacter.owned = nextCharacter.owned or {}
    nextCharacter.owned.bankScanned = true
    nextCharacter.owned.bankScannedAt = scannedAt
    nextCharacter.owned.bankItems = normalizedItems

    SxUpgradesCharDB = nextCharacter
    Sx.DB.character = nextCharacter

    return true, nil
end
