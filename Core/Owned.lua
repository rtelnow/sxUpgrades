local _, Sx = ...

Sx.Owned = Sx.Owned or {}

local Owned = Sx.Owned
local carriedItems = {}
local bankItems = {}
local availableItems = {}
local bankScanned = false
local bankOpen = false

local function setsEqual(left, right)
    for itemID in pairs(left) do
        if not right[itemID] then
            return false
        end
    end
    for itemID in pairs(right) do
        if not left[itemID] then
            return false
        end
    end
    return true
end

local function rebuildAvailableItems()
    local nextItems = {}
    for itemID in pairs(carriedItems) do
        nextItems[itemID] = true
    end
    for itemID in pairs(bankItems) do
        nextItems[itemID] = true
    end

    local changed = not setsEqual(availableItems, nextItems)
    availableItems = nextItems
    return changed
end

local function refreshVisibleWindow()
    local mainWindow = Sx.UI
        and Sx.UI.MainWindow
        and Sx.UI.MainWindow.frame
    if mainWindow and mainWindow:IsShown() then
        Sx.UI.MainWindow.Refresh()
    end
end

local function refresh(includeBank, forceBankSnapshot)
    local nextCarried, errorCode = Sx.Game.GetCarriedItemSet()
    if not nextCarried then
        return nil, errorCode
    end

    local changed = not setsEqual(carriedItems, nextCarried)
    carriedItems = nextCarried

    if includeBank then
        local nextBank
        nextBank, errorCode = Sx.Game.GetBankItemSet()
        if not nextBank then
            return nil, errorCode
        end

        local bankChanged = not setsEqual(bankItems, nextBank)
        if bankChanged or forceBankSnapshot or not bankScanned then
            local saved
            saved, errorCode = Sx.DB.SetBankSnapshot(nextBank, Sx.Game.GetTimestamp())
            if not saved then
                return nil, errorCode
            end
        end

        bankItems = nextBank
        bankScanned = true
        changed = changed or bankChanged or forceBankSnapshot
    end

    changed = rebuildAvailableItems() or changed
    if changed then
        refreshVisibleWindow()
    end

    return true, nil
end

function Owned.Initialize()
    if Owned.isReady then
        return true, nil
    end

    local savedBankItems, savedBankScanned = Sx.DB.GetBankSnapshot()
    bankItems = Sx.DB.Copy(savedBankItems or {})
    bankScanned = savedBankScanned == true

    local ready, errorCode = refresh(false, false)
    if not ready then
        return nil, errorCode
    end

    Owned.isReady = true
    return true, nil
end

function Owned.IsReady()
    return Owned.isReady == true
end

function Owned.IsOwned(itemID)
    itemID = Sx.Game.GetItemID(itemID)
    return itemID and availableItems[itemID] == true or false
end

function Owned.IsBankScanned()
    return bankScanned == true
end

function Owned.IsBankOpen()
    return bankOpen == true
end

function Owned.GetStatus(itemID)
    if Owned.IsOwned(itemID) then
        return "PRESENT"
    end
    if not Owned.IsBankScanned() then
        return "BANK_UNKNOWN"
    end
    return "MISSING"
end

function Owned.GetProgress(profile)
    local targetItems = {}
    local total = 0
    local present = 0

    if type(profile) == "table" and type(profile.lists) == "table" then
        for _, list in pairs(profile.lists) do
            if type(list) == "table"
                and list.enabled ~= false
                and type(list.entries) == "table" then
                for _, entry in ipairs(list.entries) do
                    local itemID = type(entry) == "table"
                        and Sx.Game.GetItemID(entry.itemID)
                    if itemID and not targetItems[itemID] then
                        targetItems[itemID] = true
                        total = total + 1
                    end
                end
            end
        end
    end

    for itemID in pairs(targetItems) do
        if Owned.IsOwned(itemID) then
            present = present + 1
        end
    end

    return present, total, Owned.IsBankScanned()
end

function Owned.RefreshCarried()
    if not Owned.IsReady() then
        return nil, "OWNED_STATE_NOT_READY"
    end
    return refresh(false, false)
end

function Owned.RefreshContainers()
    if not Owned.IsReady() then
        return nil, "OWNED_STATE_NOT_READY"
    end
    return refresh(bankOpen, false)
end

function Owned.OpenBank()
    if not Owned.IsReady() then
        return nil, "OWNED_STATE_NOT_READY"
    end

    bankOpen = true
    return refresh(true, true)
end

function Owned.CloseBank()
    bankOpen = false
    return true, nil
end
