local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.MainWindow = Sx.UI.MainWindow or {}

local MainWindow = Sx.UI.MainWindow
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local TARGET_WIDTH = 1180
local TARGET_HEIGHT = 660
local MIN_WIDTH = 900
local MIN_HEIGHT = 520
local SCREEN_MARGIN = 80
local COLUMN_GAP = 6

local function normalizeScale(value)
    local scale = tonumber(value) or 1
    if scale < 0.65 or scale > 1.25 then
        return 1
    end

    return scale
end

local function getWindowBounds(scale)
    local parentWidth = UIParent:GetWidth() or TARGET_WIDTH
    local parentHeight = UIParent:GetHeight() or TARGET_HEIGHT
    scale = normalizeScale(scale)

    local maxWidth = math.max(MIN_WIDTH, math.floor((parentWidth - SCREEN_MARGIN) / scale))
    local maxHeight = math.max(MIN_HEIGHT, math.floor((parentHeight - SCREEN_MARGIN) / scale))
    return MIN_WIDTH, MIN_HEIGHT, maxWidth, maxHeight
end

local function getWindowSize(uiState, scale)
    local minWidth, minHeight, maxWidth, maxHeight = getWindowBounds(scale)
    local defaultWidth = math.min(TARGET_WIDTH, maxWidth)
    local defaultHeight = math.min(TARGET_HEIGHT, maxHeight)
    local width = tonumber(uiState and uiState.width) or defaultWidth
    local height = tonumber(uiState and uiState.height) or defaultHeight

    width = math.max(minWidth, math.min(maxWidth, width))
    height = math.max(minHeight, math.min(maxHeight, height))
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

local function refreshProgress(frame, profile)
    local present, total, bankScanned = 0, 0, false
    if Sx.Owned and Sx.Owned.IsReady() then
        present, total, bankScanned = Sx.Owned.GetProgress(profile)
    end

    frame.footerProgress:SetMinMaxValues(0, math.max(1, total))
    if total == 0 then
        frame.footerProgress:SetValue(0)
        frame.footerProgress:SetStatusBarColor(unpack(Theme.colors.progressGold))
        frame.footerSummary:SetText(Sx.GetString("MAIN_PROGRESS_EMPTY"))
        frame.footerSummary:SetTextColor(0, 0, 0, 1)
        return
    end

    if not bankScanned then
        frame.footerProgress:SetValue(0)
        frame.footerProgress:SetStatusBarColor(unpack(Theme.colors.progressGold))
        frame.footerSummary:SetText(Sx.GetString("MAIN_PROGRESS_BANK_UNKNOWN"))
        frame.footerSummary:SetTextColor(0, 0, 0, 1)
        return
    end

    local percent = math.floor((present / total) * 100 + 0.5)
    frame.footerProgress:SetValue(present)
    frame.footerProgress:SetStatusBarColor(unpack(Theme.colors.progressGold))
    frame.footerSummary:SetText(string.format(
        Sx.GetString("MAIN_PROGRESS"),
        present,
        total,
        percent
    ))
    frame.footerSummary:SetTextColor(0, 0, 0, 1)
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

local function saveSize(frame)
    local width = math.floor((frame:GetWidth() or 0) + 0.5)
    local height = math.floor((frame:GetHeight() or 0) + 0.5)
    local saved = Sx.DB.SetWindowSize(width, height)
    if not saved then
        Sx.Print(Sx.GetString("MAIN_SIZE_SAVE_FAILED"))
    end
end

local function applySavedPosition(frame, uiState)
    uiState = uiState or Sx.DB.GetUIState() or {}
    local scale = normalizeScale(uiState.scale)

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


local function applyResizeBounds(frame, scale)
    local minWidth, minHeight, maxWidth, maxHeight = getWindowBounds(scale)

    if frame.SetResizeBounds then
        frame:SetResizeBounds(minWidth, minHeight, maxWidth, maxHeight)
        return
    end

    if frame.SetMinResize then
        frame:SetMinResize(minWidth, minHeight)
    end
    if frame.SetMaxResize then
        frame:SetMaxResize(maxWidth, maxHeight)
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

local function updateColumnLayout(frame, measuredWidth, measuredHeight)
    if not frame.leftColumn or not frame.centerColumn then
        return
    end

    local width = tonumber(measuredWidth) or frame:GetWidth() or TARGET_WIDTH
    local height = tonumber(measuredHeight) or frame:GetHeight() or TARGET_HEIGHT
    local contentWidth = math.max(1, width - 24)
    local columnSpace = math.max(1, contentWidth - COLUMN_GAP * 2)
    local leftWidth = math.floor(columnSpace * 0.22)
    local centerWidth = math.floor(columnSpace * 0.46)

    frame.windowWidth = width
    frame.windowHeight = height
    frame.leftColumn:SetWidth(leftWidth)
    frame.centerColumn:SetWidth(centerWidth)
    if frame.footerSummaryBox and frame.footer then
        frame.footerSummaryBox:ClearAllPoints()
        frame.footerSummaryBox:SetPoint(
            "LEFT",
            frame.footer,
            "LEFT",
            leftWidth + COLUMN_GAP,
            0
        )
        frame.footerSummaryBox:SetWidth(centerWidth)
    end

    if Sx.UI.GearView and Sx.UI.GearView.OnSizeChanged then
        Sx.UI.GearView.OnSizeChanged()
    end
end

local function createResizeGrip(frame)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(24, 24)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    grip:RegisterForDrag("LeftButton")

    grip.marks = {}
    for index = 1, 3 do
        local mark = Theme.CreateSolidTexture(grip, "ARTWORK", Theme.colors.gold)
        mark:SetSize(index * 4, 2)
        mark:SetPoint("BOTTOMRIGHT", -4, 3 + (index - 1) * 5)
        grip.marks[index] = mark
    end

    grip:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton ~= "LeftButton" then
            return
        end

        Sx.UI.Settings.Hide()
        Sx.UI.ListSelector.Hide()
    end)
    grip:SetScript("OnDragStart", function()
        frame:StartSizing("BOTTOMRIGHT")
    end)
    grip:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        updateColumnLayout(frame)
        saveSize(frame)
        savePosition(frame)
    end)

    frame.resizeGrip = grip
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
        Sx.UI.ListSelector.Refresh({}, {})
        frame.footerListCount:SetText(string.format(Sx.GetString("MAIN_LIST_COUNT"), 0))
        refreshProgress(frame, nil)
        Sx.UI.GearView.Refresh(nil)
        Sx.UI.BossView.Refresh(nil)
        Sx.UI.Settings.Refresh()
        return
    end

    local lists = getSortedLists(profile)
    local profileLabel = profile.displayName or Sx.GetString("MAIN_PROFILE_EMPTY")
    frame.profileBox:SetLabel(profileLabel)
    frame.profileBox:SetTooltip(profileLabel)

    Sx.UI.ListSelector.Refresh(profile, lists)
    Sx.UI.GearView.Refresh(profile)
    Sx.UI.BossView.Refresh(profile)
    Sx.UI.Settings.Refresh()
    frame.footerListCount:SetText(string.format(Sx.GetString("MAIN_LIST_COUNT"), #lists))
    refreshProgress(frame, profile)
    frame.footerTooltip:SetText(string.format(
        Sx.GetString("MAIN_TOOLTIP_STATUS"),
        Sx.DB.IsTooltipEnabled()
            and Sx.GetString("MAIN_ENABLED")
            or Sx.GetString("MAIN_DISABLED")
    ))
end

local function createMainWindow()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local uiState = Sx.DB.GetUIState() or {}
    local scale = normalizeScale(uiState.scale)
    local width, height = getWindowSize(uiState, scale)
    local frame = CreateFrame("Frame", "SxUpgradesMainWindow", UIParent, template)
    frame:SetSize(width, height)
    frame.windowWidth = width
    frame.windowHeight = height
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    if frame.SetResizable then
        frame:SetResizable(true)
    end
    applyResizeBounds(frame, scale)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition(self)
    end)
    frame:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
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
    settingsButton:SetAction(function()
        Sx.UI.ListSelector.Hide()
        Sx.UI.Settings.Toggle()
    end)
    frame.settingsButton = settingsButton

    local importButton = Widgets.CreateButton(header, 110, 36, Sx.GetString("MAIN_IMPORT"))
    importButton:SetPoint("RIGHT", settingsButton, "LEFT", -8, 0)
    importButton:SetAction(function()
        Sx.UI.ListSelector.Hide()
        Sx.UI.ImportDialog.Show()
    end)
    frame.importButton = importButton

    local listBar = Widgets.CreatePanel(frame, Theme.colors.panelAlt, Theme.colors.borderMuted)
    listBar:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    listBar:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -6)
    listBar:SetHeight(40)
    frame.listBar = listBar
    Sx.UI.ListSelector.Create(listBar, frame)

    local footer = Widgets.CreatePanel(frame, Theme.colors.panelAlt, Theme.colors.borderMuted)
    footer:SetPoint("BOTTOMLEFT", 12, 12)
    footer:SetPoint("BOTTOMRIGHT", -12, 12)
    footer:SetHeight(38)
    frame.footer = footer

    local footerListCount = footer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footerListCount:SetPoint("LEFT", 12, 0)
    footerListCount:SetTextColor(unpack(Theme.colors.muted))
    frame.footerListCount = footerListCount

    local footerSummaryBox = Widgets.CreatePanel(footer, Theme.colors.progressTrack, Theme.colors.borderMuted)
    footerSummaryBox:SetSize(300, 26)
    footerSummaryBox:SetPoint("CENTER")
    frame.footerSummaryBox = footerSummaryBox

    local footerProgress = CreateFrame("StatusBar", nil, footerSummaryBox)
    footerProgress:SetPoint("TOPLEFT", 1, -1)
    footerProgress:SetPoint("BOTTOMRIGHT", -1, 1)
    footerProgress:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    footerProgress:SetMinMaxValues(0, 1)
    footerProgress:SetValue(0)
    footerProgress:SetStatusBarColor(unpack(Theme.colors.progressGold))
    frame.footerProgress = footerProgress

    local footerSummary = footerProgress:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    footerSummary:SetPoint("CENTER")
    footerSummary:SetTextColor(0, 0, 0, 1)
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
    local columnSpace = contentWidth - COLUMN_GAP * 2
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
    centerColumn:SetPoint("TOPLEFT", leftColumn, "TOPRIGHT", COLUMN_GAP, 0)
    centerColumn:SetPoint("BOTTOMLEFT", leftColumn, "BOTTOMRIGHT", COLUMN_GAP, 0)
    centerColumn:SetWidth(centerWidth)
    frame.centerColumn = centerColumn

    local rightColumn = createColumn(
        body,
        Sx.GetString("MAIN_COLUMN_SOURCES"),
        Sx.GetString("MAIN_EMPTY_SOURCES")
    )
    rightColumn:SetPoint("TOPLEFT", centerColumn, "TOPRIGHT", COLUMN_GAP, 0)
    rightColumn:SetPoint("BOTTOMRIGHT")
    frame.rightColumn = rightColumn

    Sx.UI.GearView.Create(leftColumn, centerColumn)
    Sx.UI.BossView.Create(rightColumn)
    Sx.UI.Settings.Create(frame, settingsButton)
    createResizeGrip(frame)

    frame:SetScript("OnShow", MainWindow.Refresh)
    frame:SetScript("OnSizeChanged", function(self, measuredWidth, measuredHeight)
        updateColumnLayout(self, measuredWidth, measuredHeight)
    end)
    frame:SetScript("OnHide", function()
        Sx.UI.Settings.Hide()
        Sx.UI.ListSelector.Hide()
    end)
    frame:Hide()
    applySavedPosition(frame, uiState)
    updateColumnLayout(frame, width, height)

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
