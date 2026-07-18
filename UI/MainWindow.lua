local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.MainWindow = Sx.UI.MainWindow or {}

local MainWindow = Sx.UI.MainWindow
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local TARGET_WIDTH = 1180
local TARGET_HEIGHT = 660
local SCREEN_MARGIN = 80

local function getWindowSize()
    local parentWidth = UIParent:GetWidth() or TARGET_WIDTH
    local parentHeight = UIParent:GetHeight() or TARGET_HEIGHT
    local width = math.min(TARGET_WIDTH, math.max(900, parentWidth - SCREEN_MARGIN))
    local height = math.min(TARGET_HEIGHT, math.max(520, parentHeight - SCREEN_MARGIN))
    return math.floor(width), math.floor(height)
end

local function getSortedLists(profile)
    local lists = {}

    if type(profile) ~= "table" or type(profile.lists) ~= "table" then
        return lists
    end

    for listId, list in pairs(profile.lists) do
        if type(listId) == "string" and type(list) == "table" then
            lists[#lists + 1] = list
        end
    end

    table.sort(lists, function(left, right)
        return (left.id or "") < (right.id or "")
    end)
    return lists
end

local function getActiveList(profile)
    if type(profile) ~= "table"
        or type(profile.lists) ~= "table"
        or type(profile.activeListId) ~= "string" then
        return nil
    end

    return profile.lists[profile.activeListId]
end

local function getEntryCount(list)
    if type(list) ~= "table" or type(list.entries) ~= "table" then
        return 0
    end

    return #list.entries
end

local function savePosition(frame)
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    if not point then
        return
    end

    local saved = Sx.DB.SetWindowPosition(point, relativePoint or point, x or 0, y or 0)
    if not saved then
        Sx.Print(Sx.GetString("MAIN_POSITION_SAVE_FAILED"))
    end
end

local function applySavedPosition(frame)
    local uiState = Sx.DB.GetUIState() or {}
    local scale = tonumber(uiState.scale) or 1
    if scale < 0.65 or scale > 1.25 then
        scale = 1
    end

    frame:SetScale(scale)
    frame:ClearAllPoints()
    local positioned = pcall(
        frame.SetPoint,
        frame,
        uiState.point or "CENTER",
        UIParent,
        uiState.relativePoint or "CENTER",
        tonumber(uiState.x) or 0,
        tonumber(uiState.y) or 0
    )
    if not positioned then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
end

local function createColumn(parent, titleText, emptyText, options)
    local column = Widgets.CreatePanel(parent, Theme.colors.panelAlt, Theme.colors.borderMuted)
    local hideHeader = type(options) == "table" and options.hideHeader == true

    local header = Widgets.CreateSectionTitle(column, titleText)
    header:SetPoint("TOPLEFT", 10, -12)
    header:SetPoint("TOPRIGHT", -10, -12)
    if hideHeader then
        header:Hide()
    end
    column.header = header

    local rule = Theme.CreateSolidTexture(column, "ARTWORK", Theme.colors.border)
    rule:SetPoint("TOPLEFT", 8, -38)
    rule:SetPoint("TOPRIGHT", -8, -38)
    rule:SetHeight(1)
    if hideHeader then
        rule:Hide()
    end
    column.rule = rule
    column.contentTopInset = hideHeader and 8 or 44

    local empty = column:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    empty:SetPoint("LEFT", 12, 6)
    empty:SetPoint("RIGHT", -12, 6)
    empty:SetJustifyH("CENTER")
    if empty.SetWordWrap then
        empty:SetWordWrap(true)
    end
    empty:SetText(emptyText)
    empty:SetTextColor(unpack(Theme.colors.muted))
    column.empty = empty

    return column
end

local function createListButton(frame, index)
    local button = Widgets.CreateButton(frame.listBar, 180, 30, "")
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 30, 0)
    button.label:SetPoint("RIGHT", -10, 0)
    button.label:SetJustifyH("LEFT")

    local marker = Theme.CreateSolidTexture(button, "ARTWORK", Theme.colors.muted)
    marker:SetSize(12, 12)
    marker:SetPoint("LEFT", 10, 0)
    button.marker = marker
    button.poolIndex = index

    button:SetAction(function(self)
        local changed, errorCode = Sx.Profiles.SetListEnabled(
            self.listId,
            not self.listEnabled
        )
        if not changed then
            Sx.Print(string.format(
                Sx.GetString("LIST_STATE_ERROR"),
                Sx.GetString(errorCode or "INVALID_LIST_STATE")
            ))
            return
        end

        MainWindow.Refresh()
    end)

    frame.listButtons[index] = button
    return button
end

local function refreshListButtons(frame, profile, lists)
    for _, button in ipairs(frame.listButtons) do
        button:Hide()
    end

    if #lists == 0 then
        frame.emptyLists:Show()
        return
    end

    frame.emptyLists:Hide()
    local availableWidth = frame.windowWidth - 40
    local spacing = 8
    local buttonWidth = math.floor((availableWidth - spacing * (#lists - 1)) / #lists)
    buttonWidth = math.max(70, math.min(260, buttonWidth))
    local previous

    for index, list in ipairs(lists) do
        local button = frame.listButtons[index] or createListButton(frame, index)
        local enabled = list.enabled ~= false
        local color = type(list.color) == "table" and list.color or Theme.colors.muted

        button:ClearAllPoints()
        if previous then
            button:SetPoint("LEFT", previous, "RIGHT", spacing, 0)
        else
            button:SetPoint("LEFT", frame.listBar, "LEFT", 8, 0)
        end
        button:SetWidth(buttonWidth)
        button:SetLabel(list.name or list.id or "?")
        button:SetTooltip(list.name or list.id or "?")
        button:SetEnabledState(true)
        button:SetAlpha(enabled and 1 or 0.45)
        button.listId = list.id
        button.listEnabled = enabled
        button.marker:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1, 1)

        local borderColor = list.id == profile.activeListId
            and Theme.colors.gold
            or Theme.colors.borderMuted
        button:SetColors(Theme.colors.row, borderColor)
        button:Show()
        previous = button
    end
end

function MainWindow.Refresh()
    local frame = MainWindow.frame
    if not frame then
        return
    end

    local profile = Sx.Profiles.GetActive()
    if not profile then
        frame.profileBox:SetLabel(Sx.GetString("MAIN_PROFILE_EMPTY"))
        frame.profileBox:SetTooltip(Sx.GetString("MAIN_PROFILE_EMPTY"))
        frame.phaseBox:SetLabel(Sx.GetString("MAIN_PHASE_NONE"))
        frame.phaseBox:SetTooltip(Sx.GetString("MAIN_PHASE_NONE"))
        refreshListButtons(frame, {}, {})
        frame.footerListCount:SetText(string.format(Sx.GetString("MAIN_LIST_COUNT"), 0))
        frame.footerSummary:SetText(string.format(Sx.GetString("MAIN_SUMMARY"), 0))
        Sx.UI.GearView.Refresh(nil)
        Sx.UI.BossView.Refresh(nil)
        return
    end

    local lists = getSortedLists(profile)
    local activeList = getActiveList(profile)
    local profileLabel = profile.displayName or Sx.GetString("MAIN_PROFILE_EMPTY")
    frame.profileBox:SetLabel(profileLabel)
    frame.profileBox:SetTooltip(profileLabel)

    if activeList and activeList.phase then
        local phaseLabel = string.format(Sx.GetString("MAIN_PHASE_FORMAT"), activeList.phase)
        frame.phaseBox:SetLabel(phaseLabel)
        frame.phaseBox:SetTooltip(phaseLabel)
    else
        frame.phaseBox:SetLabel(Sx.GetString("MAIN_PHASE_NONE"))
        frame.phaseBox:SetTooltip(Sx.GetString("MAIN_PHASE_NONE"))
    end

    refreshListButtons(frame, profile, lists)
    Sx.UI.GearView.Refresh(profile)
    Sx.UI.BossView.Refresh(profile)
    frame.footerListCount:SetText(string.format(Sx.GetString("MAIN_LIST_COUNT"), #lists))
    frame.footerSummary:SetText(string.format(
        Sx.GetString("MAIN_SUMMARY"),
        activeList and getEntryCount(activeList) or 0
    ))
    frame.footerTooltip:SetText(string.format(
        Sx.GetString("MAIN_TOOLTIP_STATUS"),
        Sx.DB.IsTooltipEnabled()
            and Sx.GetString("MAIN_ENABLED")
            or Sx.GetString("MAIN_DISABLED")
    ))
end

local function createMainWindow()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local width, height = getWindowSize()
    local frame = CreateFrame("Frame", "SxUpgradesMainWindow", UIParent, template)
    frame:SetSize(width, height)
    frame.windowWidth = width
    frame.windowHeight = height
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition(self)
    end)

    local shadow = Theme.CreateSolidTexture(frame, "BACKGROUND", Theme.colors.black)
    shadow:SetPoint("TOPLEFT", -8, 8)
    shadow:SetPoint("BOTTOMRIGHT", 8, -8)
    frame.shadow = shadow
    Theme.ApplyBackdrop(frame, Theme.colors.background, Theme.colors.border)

    local innerBorder = Widgets.CreatePanel(frame, Theme.colors.background, Theme.colors.borderMuted)
    innerBorder:SetPoint("TOPLEFT", 7, -7)
    innerBorder:SetPoint("BOTTOMRIGHT", -7, 7)
    frame.innerBorder = innerBorder

    local header = Widgets.CreatePanel(frame, Theme.colors.panelAlt, Theme.colors.borderMuted)
    header:SetPoint("TOPLEFT", 12, -12)
    header:SetPoint("TOPRIGHT", -12, -12)
    header:SetHeight(54)
    frame.header = header

    local profileBox = Widgets.CreateLabelBox(header, 230, "")
    profileBox:SetPoint("TOPLEFT", 8, -8)
    profileBox:SetHeight(38)
    frame.profileBox = profileBox

    local phaseBox = Widgets.CreateLabelBox(header, 126, "")
    phaseBox:SetPoint("LEFT", profileBox, "RIGHT", 8, 0)
    phaseBox:SetHeight(38)
    frame.phaseBox = phaseBox

    local titleFont = _G.GameFontNormalHuge and "GameFontNormalHuge" or "GameFontNormalLarge"
    local title = header:CreateFontString(nil, "OVERLAY", titleFont)
    title:SetPoint("CENTER", header, "CENTER", 0, 0)
    title:SetText(Sx.GetString("MAIN_TITLE"))
    title:SetTextColor(unpack(Theme.colors.gold))
    frame.title = title

    local closeButton = Widgets.CreateButton(header, 36, 36, "X")
    closeButton:SetPoint("TOPRIGHT", -8, -9)
    closeButton.label:SetTextColor(1, 0.82, 0.20)
    closeButton:SetColors({ 0.28, 0.03, 0.02, 1 }, Theme.colors.gold)
    closeButton:SetAction(function()
        frame:Hide()
    end)
    frame.closeButton = closeButton

    local settingsButton = Widgets.CreateButton(header, 116, 36, Sx.GetString("MAIN_SETTINGS"))
    settingsButton:SetPoint("RIGHT", closeButton, "LEFT", -8, 0)
    settingsButton:SetEnabledState(false)
    frame.settingsButton = settingsButton

    local importButton = Widgets.CreateButton(header, 110, 36, Sx.GetString("MAIN_IMPORT"))
    importButton:SetPoint("RIGHT", settingsButton, "LEFT", -8, 0)
    importButton:SetAction(function()
        Sx.UI.ImportDialog.Show()
    end)
    frame.importButton = importButton

    local listBar = Widgets.CreatePanel(frame, Theme.colors.panelAlt, Theme.colors.borderMuted)
    listBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    listBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -6)
    listBar:SetHeight(40)
    frame.listBar = listBar
    frame.listButtons = {}

    local emptyLists = listBar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyLists:SetPoint("LEFT", 12, 0)
    emptyLists:SetText(Sx.GetString("MAIN_LISTS_EMPTY"))
    emptyLists:SetTextColor(unpack(Theme.colors.muted))
    frame.emptyLists = emptyLists

    local footer = Widgets.CreatePanel(frame, Theme.colors.panelAlt, Theme.colors.borderMuted)
    footer:SetPoint("BOTTOMLEFT", 12, 12)
    footer:SetPoint("BOTTOMRIGHT", -12, 12)
    footer:SetHeight(38)
    frame.footer = footer

    local footerListCount = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerListCount:SetPoint("LEFT", 12, 0)
    footerListCount:SetTextColor(unpack(Theme.colors.muted))
    frame.footerListCount = footerListCount

    local footerSummaryBox = Widgets.CreatePanel(footer, Theme.colors.row, Theme.colors.borderMuted)
    footerSummaryBox:SetSize(300, 26)
    footerSummaryBox:SetPoint("CENTER")
    frame.footerSummaryBox = footerSummaryBox

    local footerSummary = footerSummaryBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    footerSummary:SetPoint("CENTER")
    footerSummary:SetTextColor(unpack(Theme.colors.gold))
    frame.footerSummary = footerSummary

    local footerTooltip = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerTooltip:SetPoint("RIGHT", -12, 0)
    footerTooltip:SetTextColor(unpack(Theme.colors.text))
    frame.footerTooltip = footerTooltip

    local body = CreateFrame("Frame", nil, frame)
    body:SetPoint("TOPLEFT", listBar, "BOTTOMLEFT", 0, -6)
    body:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 6)
    frame.body = body

    local contentWidth = width - 24
    local gap = 6
    local columnSpace = contentWidth - gap * 2
    local leftWidth = math.floor(columnSpace * 0.22)
    local centerWidth = math.floor(columnSpace * 0.46)

    local leftColumn = createColumn(
        body,
        Sx.GetString("MAIN_COLUMN_SLOTS"),
        Sx.GetString("MAIN_EMPTY_SLOTS"),
        { hideHeader = true }
    )
    leftColumn:SetPoint("TOPLEFT")
    leftColumn:SetPoint("BOTTOMLEFT")
    leftColumn:SetWidth(leftWidth)
    frame.leftColumn = leftColumn

    local centerColumn = createColumn(
        body,
        Sx.GetString("MAIN_COLUMN_ITEMS"),
        Sx.GetString("MAIN_EMPTY_ITEMS")
    )
    centerColumn:SetPoint("TOPLEFT", leftColumn, "TOPRIGHT", gap, 0)
    centerColumn:SetPoint("BOTTOMLEFT", leftColumn, "BOTTOMRIGHT", gap, 0)
    centerColumn:SetWidth(centerWidth)
    frame.centerColumn = centerColumn

    local rightColumn = createColumn(
        body,
        Sx.GetString("MAIN_COLUMN_SOURCES"),
        Sx.GetString("MAIN_EMPTY_SOURCES")
    )
    rightColumn:SetPoint("TOPLEFT", centerColumn, "TOPRIGHT", gap, 0)
    rightColumn:SetPoint("BOTTOMRIGHT")
    frame.rightColumn = rightColumn

    Sx.UI.GearView.Create(leftColumn, centerColumn)
    Sx.UI.BossView.Create(rightColumn)

    frame:SetScript("OnShow", MainWindow.Refresh)
    frame:Hide()
    applySavedPosition(frame)

    table.insert(UISpecialFrames, frame:GetName())
    return frame
end

function MainWindow.Initialize()
    if MainWindow.frame then
        return true, nil
    end

    MainWindow.frame = createMainWindow()
    if not MainWindow.frame then
        return nil, "MAIN_WINDOW_FAILED"
    end

    return true, nil
end

function MainWindow.Show()
    if not MainWindow.frame then
        local ready, errorCode = MainWindow.Initialize()
        if not ready then
            return nil, errorCode
        end
    end

    MainWindow.Refresh()
    MainWindow.frame:Show()
    return true, nil
end

function MainWindow.Toggle()
    if MainWindow.frame and MainWindow.frame:IsShown() then
        MainWindow.frame:Hide()
        return true, nil
    end

    return MainWindow.Show()
end
