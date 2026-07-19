local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.ListSelector = Sx.UI.ListSelector or {}

local ListSelector = Sx.UI.ListSelector
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local ROW_HEIGHT = 28
local MAX_PANEL_HEIGHT = 360
local PANEL_HEADER_HEIGHT = 38
local UNKNOWN = "UNKNOWN"
local DELETE_DIALOG_KEY = "SX_UPGRADES_DELETE_LIST"

local CLASS_ORDER = {
    "DRUID",
    "HUNTER",
    "MAGE",
    "PALADIN",
    "PRIEST",
    "ROGUE",
    "SHAMAN",
    "WARLOCK",
    "WARRIOR",
    UNKNOWN,
}

local CLASS_LABEL_KEYS = {
    DRUID = "CLASS_DRUID",
    HUNTER = "CLASS_HUNTER",
    MAGE = "CLASS_MAGE",
    PALADIN = "CLASS_PALADIN",
    PRIEST = "CLASS_PRIEST",
    ROGUE = "CLASS_ROGUE",
    SHAMAN = "CLASS_SHAMAN",
    WARLOCK = "CLASS_WARLOCK",
    WARRIOR = "CLASS_WARRIOR",
    UNKNOWN = "LIST_SELECTOR_UNKNOWN_CLASS",
}

local CLASS_SPECIALIZATIONS = {
    DRUID = { "BALANCE", "FERAL_COMBAT", "RESTORATION" },
    HUNTER = { "BEAST_MASTERY", "MARKSMANSHIP", "SURVIVAL" },
    MAGE = { "ARCANE", "FIRE", "FROST" },
    PALADIN = { "HOLY", "PROTECTION", "RETRIBUTION" },
    PRIEST = { "DISCIPLINE", "HOLY", "SHADOW" },
    ROGUE = { "ASSASSINATION", "COMBAT", "SUBTLETY" },
    SHAMAN = { "ELEMENTAL", "ENHANCEMENT", "RESTORATION" },
    WARLOCK = { "AFFLICTION", "DEMONOLOGY", "DESTRUCTION" },
    WARRIOR = { "ARMS", "FURY", "PROTECTION" },
}

local SPECIALIZATION_LABEL_KEYS = {
    AFFLICTION = "SPEC_AFFLICTION",
    ARCANE = "SPEC_ARCANE",
    ARMS = "SPEC_ARMS",
    ASSASSINATION = "SPEC_ASSASSINATION",
    BALANCE = "SPEC_BALANCE",
    BEAST_MASTERY = "SPEC_BEAST_MASTERY",
    COMBAT = "SPEC_COMBAT",
    DEMONOLOGY = "SPEC_DEMONOLOGY",
    DESTRUCTION = "SPEC_DESTRUCTION",
    DISCIPLINE = "SPEC_DISCIPLINE",
    ELEMENTAL = "SPEC_ELEMENTAL",
    ENHANCEMENT = "SPEC_ENHANCEMENT",
    FERAL_COMBAT = "SPEC_FERAL_COMBAT",
    FIRE = "SPEC_FIRE",
    FROST = "SPEC_FROST",
    FURY = "SPEC_FURY",
    HOLY = "SPEC_HOLY",
    MARKSMANSHIP = "SPEC_MARKSMANSHIP",
    PROTECTION = "SPEC_PROTECTION",
    RESTORATION = "SPEC_RESTORATION",
    RETRIBUTION = "SPEC_RETRIBUTION",
    SHADOW = "SPEC_SHADOW",
    SUBTLETY = "SPEC_SUBTLETY",
    SURVIVAL = "SPEC_SURVIVAL",
    UNKNOWN = "LIST_SELECTOR_UNKNOWN_SPECIALIZATION",
}

local function isKnownClass(classKey)
    return type(CLASS_SPECIALIZATIONS[classKey]) == "table"
end

local function isKnownSpecialization(classKey, specialization)
    local orderedSpecs = CLASS_SPECIALIZATIONS[classKey]
    if type(orderedSpecs) ~= "table" then
        return false
    end

    for _, specKey in ipairs(orderedSpecs) do
        if specKey == specialization then
            return true
        end
    end

    return false
end

local function getClassLabel(classKey)
    return Sx.GetString(CLASS_LABEL_KEYS[classKey] or "LIST_SELECTOR_UNKNOWN_CLASS")
end

local function getSpecializationLabel(specKey)
    return Sx.GetString(
        SPECIALIZATION_LABEL_KEYS[specKey] or "LIST_SELECTOR_UNKNOWN_SPECIALIZATION"
    )
end

local function getEnabledCount(lists)
    local enabledCount = 0
    for _, list in ipairs(lists) do
        if list.enabled ~= false then
            enabledCount = enabledCount + 1
        end
    end
    return enabledCount
end

local function getListIds(lists)
    local listIds = {}
    for _, list in ipairs(lists) do
        listIds[#listIds + 1] = list.id
    end
    return listIds
end

local function sortLists(lists)
    table.sort(lists, function(left, right)
        local leftName = string.lower(left.name or left.id or "")
        local rightName = string.lower(right.name or right.id or "")
        if leftName == rightName then
            return (left.id or "") < (right.id or "")
        end
        return leftName < rightName
    end)
end

local function buildGroups(lists)
    local groups = {}

    for _, list in ipairs(lists) do
        local classKey = type(list.targetClass) == "string"
            and string.upper(list.targetClass)
            or UNKNOWN
        if not isKnownClass(classKey) then
            classKey = UNKNOWN
        end

        local specKey = type(list.specialization) == "string"
            and string.upper(list.specialization)
            or UNKNOWN
        if classKey == UNKNOWN or not isKnownSpecialization(classKey, specKey) then
            specKey = UNKNOWN
        end

        groups[classKey] = groups[classKey] or {}
        groups[classKey][specKey] = groups[classKey][specKey] or {}
        groups[classKey][specKey][#groups[classKey][specKey] + 1] = list
    end

    return groups
end

local function appendGroupRows(rows, classKey, specGroups)
    local classLists = {}
    local orderedSpecs = CLASS_SPECIALIZATIONS[classKey] or {}
    local specOrder = {}

    for _, specKey in ipairs(orderedSpecs) do
        specOrder[#specOrder + 1] = specKey
    end
    specOrder[#specOrder + 1] = UNKNOWN

    for _, specKey in ipairs(specOrder) do
        local specLists = specGroups[specKey]
        if type(specLists) == "table" and #specLists > 0 then
            sortLists(specLists)
            for _, list in ipairs(specLists) do
                classLists[#classLists + 1] = list
            end
        end
    end

    if #classLists == 0 then
        return
    end

    rows[#rows + 1] = {
        kind = "class",
        label = getClassLabel(classKey),
        lists = classLists,
    }

    for _, specKey in ipairs(specOrder) do
        local specLists = specGroups[specKey]
        if type(specLists) == "table" and #specLists > 0 then
            rows[#rows + 1] = {
                kind = "specialization",
                label = getSpecializationLabel(specKey),
                lists = specLists,
            }

            for _, list in ipairs(specLists) do
                rows[#rows + 1] = {
                    kind = "list",
                    label = list.name or list.id or "?",
                    list = list,
                    lists = { list },
                }
            end
        end
    end
end

local function buildRows(lists)
    local groups = buildGroups(lists)
    local rows = {}

    for _, classKey in ipairs(CLASS_ORDER) do
        local specGroups = groups[classKey]
        if type(specGroups) == "table" then
            appendGroupRows(rows, classKey, specGroups)
        end
    end

    return rows
end

local function showStateError(errorCode)
    Sx.Print(string.format(
        Sx.GetString("LIST_STATE_ERROR"),
        Sx.GetString(errorCode or "INVALID_LIST_STATE")
    ))
end

local function setRowsEnabled(lists, enabled)
    local changed, errorCode = Sx.Profiles.SetListsEnabled(getListIds(lists), enabled)
    if not changed then
        showStateError(errorCode)
        return
    end

    Sx.UI.MainWindow.Refresh()
end

local function deleteList(listId)
    local deleted, errorCode = Sx.Profiles.DeleteList(listId)
    if not deleted then
        Sx.Print(string.format(
            Sx.GetString("LIST_DELETE_ERROR"),
            Sx.GetString(errorCode or "LIST_NOT_FOUND")
        ))
        return
    end

    Sx.Print(string.format(
        Sx.GetString("LIST_DELETE_SUCCESS"),
        deleted.name or deleted.id or "?"
    ))
    Sx.UI.MainWindow.Refresh()
end

local function ensureDeleteDialog()
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then
        return false
    end
    if StaticPopupDialogs[DELETE_DIALOG_KEY] then
        return true
    end

    StaticPopupDialogs[DELETE_DIALOG_KEY] = {
        text = Sx.GetString("LIST_DELETE_CONFIRM"),
        button1 = Sx.GetString("LIST_DELETE_ACCEPT"),
        button2 = Sx.GetString("LIST_DELETE_CANCEL"),
        OnAccept = function(dialog, data)
            deleteList(data or dialog.data)
        end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        exclusive = true,
        preferredIndex = 3,
    }
    return true
end

local function showDeleteDialog(list)
    if type(list) ~= "table" or type(list.id) ~= "string" then
        return
    end
    if not ensureDeleteDialog() then
        Sx.Print(string.format(
            Sx.GetString("LIST_DELETE_ERROR"),
            Sx.GetString("MAIN_WINDOW_FAILED")
        ))
        return
    end

    ListSelector.Hide()
    StaticPopup_Show(
        DELETE_DIALOG_KEY,
        list.name or list.id,
        nil,
        list.id
    )
end

local function createRow(selector, index)
    local button = Widgets.CreateButton(selector.content, 100, ROW_HEIGHT - 2, "")
    button.poolIndex = index
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 12, 0)
    button.label:SetPoint("RIGHT", -58, 0)
    button.label:SetJustifyH("LEFT")

    local marker = Theme.CreateSolidTexture(button, "ARTWORK", Theme.colors.muted)
    marker:SetSize(10, 10)
    marker:SetPoint("LEFT", 10, 0)
    marker:Hide()
    button.marker = marker

    local state = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    state:SetJustifyH("LEFT")
    button.state = state

    local check = button:CreateTexture(nil, "OVERLAY")
    check:SetSize(18, 18)
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetVertexColor(unpack(Theme.colors.success))
    check:Hide()
    button.check = check
    button.sxKeepListSelectorOpen = true

    button:SetAction(function(self)
        local row = self.rowData
        if not row then
            return
        end

        if row.kind == "list" then
            local changed, errorCode = Sx.Profiles.SetListEnabled(
                row.list.id,
                row.list.enabled == false
            )
            if not changed then
                showStateError(errorCode)
                return
            end
            Sx.UI.MainWindow.Refresh()
            return
        end

        local enabledCount = getEnabledCount(row.lists)
        setRowsEnabled(row.lists, enabledCount < #row.lists)
    end)

    button:HookScript("OnMouseDown", function(self, mouseButton)
        local row = self.rowData
        if mouseButton == "RightButton" and row and row.kind == "list" then
            showDeleteDialog(row.list)
        end
    end)

    selector.rows[index] = button
    return button
end

local function refreshRow(selector, button, row, index)
    local indent = row.kind == "class" and 12 or (row.kind == "specialization" and 30 or 54)
    local enabledCount = getEnabledCount(row.lists)
    local contentWidth = math.max(120, selector.content:GetWidth() or 120)
    local trailingWidth = row.kind == "list" and 28 or 60
    local maxLabelWidth = math.max(40, contentWidth - indent - trailingWidth)

    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", selector.content, "TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
    button:SetPoint("TOPRIGHT", selector.content, "TOPRIGHT", 0, -(index - 1) * ROW_HEIGHT)
    button:SetHeight(ROW_HEIGHT - 2)
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", indent, 0)
    button.label:SetWidth(maxLabelWidth)
    button:SetLabel(row.label)
    button:SetTooltip(row.label)
    button:SetEnabledState(true)
    button.rowData = row

    local labelWidth = button.label.GetStringWidth and button.label:GetStringWidth() or 0
    labelWidth = math.min(maxLabelWidth, math.max(0, labelWidth))
    button.state:ClearAllPoints()
    button.check:ClearAllPoints()

    if row.kind == "list" then
        local enabled = row.list.enabled ~= false
        local color = type(row.list.color) == "table" and row.list.color or Theme.colors.muted
        button.marker:ClearAllPoints()
        button.marker:SetPoint("LEFT", indent - 18, 0)
        button.marker:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1, 1)
        button.marker:Show()
        button.state:SetText("")
        button.check:SetPoint("LEFT", button.label, "LEFT", labelWidth + 6, 0)
        if enabled then
            button.check:Show()
        else
            button.check:Hide()
        end
        button:SetAlpha(enabled and 1 or 0.55)

        local borderColor = row.list.id == selector.activeListId
            and Theme.colors.gold
            or Theme.colors.borderMuted
        button:SetColors(Theme.colors.row, borderColor)
    else
        button.marker:Hide()
        button.check:Hide()
        button.state:SetPoint("LEFT", button.label, "LEFT", labelWidth + 8, 0)
        button.state:SetWidth(52)
        button.state:SetText(string.format("%d/%d", enabledCount, #row.lists))
        button.state:SetTextColor(unpack(
            enabledCount == #row.lists and Theme.colors.success or Theme.colors.muted
        ))
        button:SetAlpha(1)
        button:SetColors(Theme.colors.panelAlt, Theme.colors.borderMuted)
    end

    button:Show()
end

local function clampScroll(selector)
    local scrollRange = math.max(0, selector.content:GetHeight() - selector.scrollFrame:GetHeight())
    local current = selector.scrollFrame:GetVerticalScroll() or 0
    selector.scrollFrame:SetVerticalScroll(math.max(0, math.min(scrollRange, current)))
end

function ListSelector.Refresh(profile, lists)
    local selector = ListSelector.selector
    if not selector then
        return
    end

    lists = type(lists) == "table" and lists or {}
    local selectedCount = getEnabledCount(lists)
    selector.button:SetLabel(string.format(
        Sx.GetString("LIST_SELECTOR_SUMMARY"),
        selectedCount,
        #lists
    ))
    selector.button:SetTooltip(Sx.GetString("LIST_SELECTOR_HELP"))
    selector.button:SetEnabledState(#lists > 0)
    selector.activeListId = type(profile) == "table" and profile.activeListId or nil

    local rows = buildRows(lists)
    for _, button in ipairs(selector.rows) do
        button:Hide()
    end

    for index, row in ipairs(rows) do
        local button = selector.rows[index] or createRow(selector, index)
        refreshRow(selector, button, row, index)
    end

    local contentHeight = math.max(1, #rows * ROW_HEIGHT)
    local panelHeight = math.min(MAX_PANEL_HEIGHT, PANEL_HEADER_HEIGHT + contentHeight + 8)
    selector.panel:SetHeight(math.max(84, panelHeight))
    selector.content:SetHeight(contentHeight)
    clampScroll(selector)

    if #lists == 0 then
        selector.panel:Hide()
    end
end

function ListSelector.Hide()
    if ListSelector.selector then
        ListSelector.selector.panel:Hide()
        ListSelector.selector.button.arrow:SetText("v")
    end
end

function ListSelector.Toggle()
    local selector = ListSelector.selector
    if not selector or not selector.button.sxEnabled then
        return
    end

    if selector.panel:IsShown() then
        ListSelector.Hide()
        return
    end

    if Sx.UI.Settings then
        Sx.UI.Settings.Hide()
    end
    selector.panel:Show()
    selector.button.arrow:SetText("^")
end

function ListSelector.Create(parent, mainFrame)
    if ListSelector.selector then
        return ListSelector.selector
    end

    local selector = {
        parent = parent,
        mainFrame = mainFrame,
        rows = {},
    }

    local button = Widgets.CreateButton(parent, 100, 30, "")
    button:SetPoint("LEFT", 8, 0)
    button:SetPoint("RIGHT", -8, 0)
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 14, 0)
    button.label:SetPoint("RIGHT", -34, 0)
    button.label:SetJustifyH("LEFT")
    button:SetAction(ListSelector.Toggle)
    button.sxKeepListSelectorOpen = true
    selector.button = button

    local arrow = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow:SetPoint("RIGHT", -12, 0)
    arrow:SetText("v")
    arrow:SetTextColor(unpack(Theme.colors.gold))
    button.arrow = arrow

    local panel = Widgets.CreatePanel(mainFrame, Theme.colors.background, Theme.colors.border)
    panel:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, -4)
    panel:SetPoint("TOPRIGHT", parent, "BOTTOMRIGHT", 0, -4)
    panel:SetFrameLevel(parent:GetFrameLevel() + 20)
    panel:EnableMouse(true)
    panel:Hide()
    selector.panel = panel

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText(Sx.GetString("LIST_SELECTOR_TITLE"))
    title:SetTextColor(unpack(Theme.colors.gold))
    panel.title = title

    local scrollFrame = CreateFrame("ScrollFrame", nil, panel)
    scrollFrame:SetPoint("TOPLEFT", 8, -PANEL_HEADER_HEIGHT)
    scrollFrame:SetPoint("BOTTOMRIGHT", -8, 8)
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        local scrollRange = math.max(0, selector.content:GetHeight() - self:GetHeight())
        local nextValue = (self:GetVerticalScroll() or 0) - delta * ROW_HEIGHT * 2
        self:SetVerticalScroll(math.max(0, math.min(scrollRange, nextValue)))
    end)
    selector.scrollFrame = scrollFrame

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(math.max(1, (mainFrame.windowWidth or 900) - 56))
    content:SetHeight(1)
    scrollFrame:SetScrollChild(content)
    selector.content = content

    ListSelector.selector = selector
    return selector
end
