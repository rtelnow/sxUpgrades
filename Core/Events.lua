local addonName, Sx = ...

local eventFrame = CreateFrame("Frame")
local pendingItemLinks = {}
local reportedOwnedErrors = {}

local function reportOwnedError(errorCode)
    errorCode = errorCode or "OWNED_SCAN_FAILED"
    if reportedOwnedErrors[errorCode] then
        return
    end

    reportedOwnedErrors[errorCode] = true
    Sx.Print(string.format(
        Sx.GetString("OWNED_STATE_UNAVAILABLE"),
        Sx.GetString(errorCode)
    ))
end

local function callOwned(methodName)
    local method = Sx.Owned and Sx.Owned[methodName]
    if type(method) ~= "function" or not Sx.Owned.IsReady() then
        return
    end

    local callOk, success, errorCode = pcall(method)
    if not callOk or not success then
        reportOwnedError(callOk and errorCode or "OWNED_SCAN_FAILED")
    end
end

local function printItemLink(itemLink)
    Sx.Print(string.format(Sx.GetString("ITEM_LINK_MESSAGE"), itemLink))
end

local function showVersion()
    local message = string.format(Sx.GetString("VERSION_MESSAGE"), Sx.version)
    Sx.Print(message)
end

local function showStartupError(errorCode)
    local reason = Sx.GetString(errorCode or "DB_NOT_READY")
    Sx.Print(string.format(Sx.GetString("STARTUP_ERROR"), reason))
end

local function showStatus()
    if Sx.startupError then
        showStartupError(Sx.startupError)
        return
    end

    local profile, errorCode = Sx.Profiles.GetActive()
    if not profile then
        showStartupError(errorCode)
        return
    end

    local listCount = Sx.Profiles.GetListCount(profile)
    local message = string.format(
        Sx.GetString("STATUS_MESSAGE"),
        profile.displayName,
        Sx.DB.GetSchemaVersion(),
        listCount
    )
    Sx.Print(message)
end

local function showIndex(argument)
    if Sx.startupError or not Sx.isReady then
        showStartupError(Sx.startupError or "INDEX_NOT_READY")
        return
    end

    local itemID = tonumber(argument)
    if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) then
        Sx.Print(Sx.GetString("INDEX_USAGE"))
        return
    end

    local memberships = Sx.Index.GetMemberships(itemID)
    local count = memberships and #memberships or 0
    Sx.Print(string.format(Sx.GetString("INDEX_RESULT"), itemID, count))

    if not memberships then
        return
    end

    for _, membership in ipairs(memberships) do
        Sx.Print(string.format(
            Sx.GetString("INDEX_MEMBERSHIP"),
            membership.listId or "?",
            membership.listName or "?",
            membership.entryId or "?"
        ))
    end
end

local function showItemSource(argument)
    if Sx.startupError or not Sx.isReady then
        showStartupError(Sx.startupError or "SOURCE_DATA_INVALID")
        return
    end

    local itemID = tonumber(argument)
    if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) then
        Sx.Print(Sx.GetString("SOURCE_USAGE"))
        return
    end

    local sources = Sx.Sources.GetItemSources(itemID)
    local count = sources and #sources or 0
    Sx.Print(string.format(Sx.GetString("SOURCE_ITEM_HEADER"), itemID, count))
    if count == 0 then
        Sx.Print(string.format(Sx.GetString("SOURCE_ITEM_OTHER"), Sx.GetString("SOURCE_UNKNOWN")))
        return
    end

    for _, source in ipairs(sources) do
        if source.type == "BOSS" then
            local instance = Sx.Sources.GetInstance(source.instance)
            local boss = Sx.Sources.GetBoss(source.instance, source.boss)
            local instanceName = Sx.Sources.GetLocalizedName(instance) or source.instance
            local bossName = Sx.Sources.GetLocalizedName(boss) or source.boss
            Sx.Print(string.format(Sx.GetString("SOURCE_ITEM_BOSS"), instanceName, bossName))
        else
            local label = source.profession or source.name or source.type or Sx.GetString("SOURCE_UNKNOWN")
            local instance = source.instance and Sx.Sources.GetInstance(source.instance) or nil
            local instanceName = Sx.Sources.GetLocalizedName(instance)
            if instanceName then
                label = instanceName .. " — " .. label
            end
            Sx.Print(string.format(Sx.GetString("SOURCE_ITEM_OTHER"), label))
        end
    end
end

local function showInstanceSources(argument)
    if Sx.startupError or not Sx.isReady then
        showStartupError(Sx.startupError or "SOURCE_DATA_INVALID")
        return
    end

    if type(argument) ~= "string" or argument == "" then
        Sx.Print(Sx.GetString("SOURCES_USAGE"))
        return
    end

    local instanceKey, instance = Sx.Sources.FindInstance(argument)
    if not instance then
        Sx.Print(string.format(Sx.GetString("SOURCE_INSTANCE_NOT_FOUND"), argument))
        return
    end

    local totalNeeded = 0
    for _, boss in ipairs(instance.bosses) do
        local need = Sx.Index.GetBossNeed(instanceKey, boss.key)
        totalNeeded = totalNeeded + (need and need.count or 0)
    end

    local instanceName = Sx.Sources.GetLocalizedName(instance) or instanceKey
    Sx.Print(string.format(
        Sx.GetString("SOURCE_INSTANCE_HEADER"),
        instanceName,
        #instance.bosses,
        totalNeeded
    ))

    for _, boss in ipairs(instance.bosses) do
        local need = Sx.Index.GetBossNeed(instanceKey, boss.key)
        local count = need and need.count or 0
        local bossName = Sx.Sources.GetLocalizedName(boss) or boss.key
        local messageKey = count > 0 and "SOURCE_BOSS_NEEDED" or "SOURCE_BOSS_EMPTY"
        Sx.Print(string.format(Sx.GetString(messageKey), count, bossName))
    end
end

local function setListState(argument)
    if Sx.startupError or not Sx.isReady then
        showStartupError(Sx.startupError or "INDEX_NOT_READY")
        return
    end

    local listId, state = argument:match("^(%S+)%s+(%S+)$")
    if not listId or (state ~= "on" and state ~= "off") then
        Sx.Print(Sx.GetString("LIST_STATE_USAGE"))
        return
    end

    local enabled = state == "on"
    local list, errorCode = Sx.Profiles.SetListEnabled(listId, enabled)
    if not list then
        Sx.Print(string.format(Sx.GetString("LIST_STATE_ERROR"), Sx.GetString(errorCode)))
        return
    end

    local stateText = enabled and Sx.GetString("LIST_ENABLED") or Sx.GetString("LIST_DISABLED")
    Sx.Print(string.format(Sx.GetString("LIST_STATE_CHANGED"), list.id, list.name, stateText))

    if Sx.UI.MainWindow then
        Sx.UI.MainWindow.Refresh()
    end
end

local function setTooltipState(argument)
    if Sx.startupError or not Sx.isReady then
        showStartupError(Sx.startupError or "TOOLTIP_HOOK_FAILED")
        return
    end

    if argument ~= "on" and argument ~= "off" then
        Sx.Print(Sx.GetString("TOOLTIP_STATE_USAGE"))
        return
    end

    local enabled = argument == "on"
    local changed, errorCode = Sx.DB.SetTooltipEnabled(enabled)
    if not changed then
        Sx.Print(string.format(Sx.GetString("TOOLTIP_STATE_ERROR"), Sx.GetString(errorCode)))
        return
    end

    local stateText = enabled and Sx.GetString("TOOLTIP_ENABLED") or Sx.GetString("TOOLTIP_DISABLED")
    Sx.Print(string.format(Sx.GetString("TOOLTIP_STATE_CHANGED"), stateText))

    if Sx.UI.MainWindow then
        Sx.UI.MainWindow.Refresh()
    end
end

local function showItemLink(argument)
    if Sx.startupError or not Sx.isReady then
        showStartupError(Sx.startupError or "TOOLTIP_HOOK_FAILED")
        return
    end

    local itemID = Sx.Game.GetItemID(argument)
    if not itemID then
        Sx.Print(Sx.GetString("ITEM_LINK_USAGE"))
        return
    end

    local itemLink = Sx.Game.GetItemLink(itemID)
    if itemLink then
        printItemLink(itemLink)
        return
    end

    pendingItemLinks[itemID] = true
    Sx.Game.RequestItemData(itemID)

    -- Some clients fill the cache synchronously even though the first lookup
    -- returned nil. Recheck before waiting for GET_ITEM_INFO_RECEIVED.
    itemLink = Sx.Game.GetItemLink(itemID)
    if pendingItemLinks[itemID] and itemLink then
        pendingItemLinks[itemID] = nil
        printItemLink(itemLink)
        return
    end

    Sx.Print(string.format(Sx.GetString("ITEM_LINK_LOADING"), itemID))
end

local function showOwnedState(argument)
    if not Sx.Owned or not Sx.Owned.IsReady() then
        Sx.Print(Sx.GetString("OWNED_STATE_NOT_READY"))
        return
    end

    local itemID = Sx.Game.GetItemID(argument)
    if not itemID then
        Sx.Print(Sx.GetString("OWNED_USAGE"))
        return
    end

    local status = Sx.Owned.GetStatus(itemID)
    local messageKey = status == "PRESENT" and "OWNED_RESULT_PRESENT"
        or status == "BANK_UNKNOWN" and "OWNED_RESULT_BANK_UNKNOWN"
        or "OWNED_RESULT_MISSING"
    Sx.Print(string.format(Sx.GetString(messageKey), itemID))
end

function Sx.Events.GET_ITEM_INFO_RECEIVED(itemID, success)
    itemID = Sx.Game.GetItemID(itemID)
    if not itemID then
        return
    end

    if pendingItemLinks[itemID] then
        pendingItemLinks[itemID] = nil
        local itemLink = success ~= false and Sx.Game.GetItemLink(itemID)
        if itemLink then
            printItemLink(itemLink)
        else
            Sx.Print(Sx.GetString("ITEM_LINK_UNAVAILABLE"))
        end
    end

    if Sx.UI.GearView then
        Sx.UI.GearView.OnItemDataReceived(itemID, success)
    end
    if Sx.UI.BossView then
        Sx.UI.BossView.OnItemDataReceived(itemID, success)
    end
end

function Sx.Events.ADDON_LOADED(loadedAddonName)
    if loadedAddonName ~= addonName then
        return
    end

    local initialized, errorCode = Sx.DB.Initialize()
    if not initialized then
        Sx.startupError = errorCode
        return
    end

    Sx.isLoaded = true
end

function Sx.Events.PLAYER_LOGIN()
    if not Sx.isLoaded or Sx.startupError then
        return
    end

    local sourcesReady, errorCode = Sx.Sources.Initialize()
    if not sourcesReady then
        Sx.startupError = errorCode
        return
    end

    local profile
    profile, errorCode = Sx.Profiles.EnsureCurrent()
    if not profile then
        Sx.startupError = errorCode
        return
    end

    local ownedCallOk, ownedReady, ownedError = pcall(Sx.Owned.Initialize)
    if not ownedCallOk or not ownedReady then
        reportOwnedError(ownedCallOk and ownedError or "OWNED_SCAN_FAILED")
    end

    local tooltipReady
    tooltipReady, errorCode = Sx.Tooltip.Initialize()
    if not tooltipReady then
        Sx.startupError = errorCode
        return
    end

    local mainWindowReady
    mainWindowReady, errorCode = Sx.UI.MainWindow.Initialize()
    if not mainWindowReady then
        Sx.startupError = errorCode
        return
    end

    local minimapCallOk, minimapReady, minimapError = pcall(Sx.UI.MinimapButton.Initialize)
    if not minimapCallOk or not minimapReady then
        local reason = minimapCallOk and Sx.GetString(minimapError or "MINIMAP_BUTTON_FAILED")
            or Sx.GetString("MINIMAP_BUTTON_FAILED")
        Sx.Print(string.format(Sx.GetString("MINIMAP_BUTTON_UNAVAILABLE"), reason))
    end

    Sx.isReady = true
end

function Sx.Events.PLAYER_EQUIPMENT_CHANGED()
    callOwned("RefreshCarried")

    local mainWindow = Sx.UI
        and Sx.UI.MainWindow
        and Sx.UI.MainWindow.frame
    if mainWindow and mainWindow:IsShown() then
        Sx.UI.MainWindow.Refresh()
    end
end

function Sx.Events.BAG_UPDATE_DELAYED()
    callOwned("RefreshContainers")
end

function Sx.Events.BANKFRAME_OPENED()
    callOwned("OpenBank")
end

function Sx.Events.BANKFRAME_CLOSED()
    callOwned("CloseBank")
end

function Sx.Events.PLAYERBANKSLOTS_CHANGED()
    if Sx.Owned and Sx.Owned.IsBankOpen() then
        callOwned("RefreshContainers")
    end
end

function Sx.Events.PLAYERBANKBAGSLOTS_CHANGED()
    if Sx.Owned and Sx.Owned.IsBankOpen() then
        callOwned("RefreshContainers")
    end
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local handler = Sx.Events[event]
    if handler then
        handler(...)
    end
end)

eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("BAG_UPDATE_DELAYED")
eventFrame:RegisterEvent("BANKFRAME_OPENED")
eventFrame:RegisterEvent("BANKFRAME_CLOSED")
eventFrame:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
eventFrame:RegisterEvent("PLAYERBANKBAGSLOTS_CHANGED")

-- WoW requires these global slash-command registration keys.
SLASH_SXUPGRADES1 = "/sx"
SlashCmdList.SXUPGRADES = function(message)
    local input = message or ""
    input = input:match("^%s*(.-)%s*$")

    local command, argument = input:match("^(%S+)%s*(.-)$")
    command = command and string.lower(command) or ""
    argument = argument and string.lower(argument) or ""

    if command == "" then
        if Sx.startupError or not Sx.isReady then
            showStartupError(Sx.startupError or "MAIN_WINDOW_FAILED")
            return
        end

        local shown, errorCode = Sx.UI.MainWindow.Toggle()
        if not shown then
            showStartupError(errorCode or "MAIN_WINDOW_FAILED")
        end
        return
    end

    if command == "version" then
        showVersion()
        return
    end

    if command == "status" then
        showStatus()
        return
    end

    if command == "import" then
        Sx.UI.ImportDialog.Show()
        return
    end

    if command == "index" then
        showIndex(argument)
        return
    end

    if command == "source" then
        showItemSource(argument)
        return
    end

    if command == "sources" then
        showInstanceSources(argument)
        return
    end

    if command == "list" then
        setListState(argument)
        return
    end

    if command == "tooltip" then
        setTooltipState(argument)
        return
    end

    if command == "link" then
        showItemLink(argument)
        return
    end

    if command == "owned" then
        showOwnedState(argument)
        return
    end

    Sx.Print(Sx.GetString("HELP_MESSAGE"))
end
