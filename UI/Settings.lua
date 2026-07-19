local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.Settings = Sx.UI.Settings or {}

local Settings = Sx.UI.Settings
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local FONT_SETTINGS = {
    { key = "slotLabels", localeKey = "SETTINGS_FONT_SLOT_LABELS" },
    { key = "itemNames", localeKey = "SETTINGS_FONT_ITEM_NAMES" },
    { key = "sourceNames", localeKey = "SETTINGS_FONT_SOURCE_NAMES" },
}

local function getBackdropTemplate()
    return BackdropTemplateMixin and "BackdropTemplate" or nil
end

local function refreshView(view)
    if not view then
        return
    end

    local enabled = Sx.DB.IsTooltipEnabled()
    view.state:SetText(enabled and Sx.GetString("MAIN_ENABLED") or Sx.GetString("MAIN_DISABLED"))
    view.state:SetTextColor(unpack(enabled and Theme.colors.success or Theme.colors.muted))
    view.toggle:SetLabel(enabled and Sx.GetString("SETTINGS_DISABLE") or Sx.GetString("SETTINGS_ENABLE"))
    view.toggle:SetColors(
        enabled and Theme.colors.rowHover or Theme.colors.row,
        enabled and Theme.colors.gold or Theme.colors.borderMuted
    )

    local minimum, maximum = Sx.DB.GetFontSizeBounds()
    for _, definition in ipairs(FONT_SETTINGS) do
        local row = view.fontRows and view.fontRows[definition.key]
        if row then
            local value = Sx.DB.GetFontSize(definition.key)
            row.value:SetText(string.format("%d px", value))
            row.minus:SetEnabledState(value > minimum)
            row.plus:SetEnabledState(value < maximum)
        end
    end
end

local function changeFontSize(view, key, delta)
    local minimum, maximum = Sx.DB.GetFontSizeBounds()
    local current = Sx.DB.GetFontSize(key)
    local nextValue = math.max(minimum, math.min(maximum, current + delta))
    if nextValue == current then
        return
    end

    local changed, errorCode = Sx.DB.SetFontSize(key, nextValue)
    if not changed then
        Sx.Print(Sx.GetString(errorCode or "INVALID_DB_FIELD"))
        return
    end

    refreshView(view)
    if Sx.UI.MainWindow then
        Sx.UI.MainWindow.Refresh()
    end
end

local function createFontRow(parent, view, definition, index)
    local row = Widgets.CreatePanel(parent, Theme.colors.panelAlt, Theme.colors.borderMuted)
    row:SetPoint("TOPLEFT", 10, -(151 + (index - 1) * 44))
    row:SetPoint("TOPRIGHT", -10, -(151 + (index - 1) * 44))
    row:SetHeight(38)

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", 10, 0)
    label:SetPoint("RIGHT", -126, 0)
    label:SetJustifyH("LEFT")
    label:SetText(Sx.GetString(definition.localeKey))
    label:SetTextColor(unpack(Theme.colors.text))

    local plus = Widgets.CreateButton(row, 28, 26, "+")
    plus:SetPoint("RIGHT", -8, 0)

    local value = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    value:SetPoint("RIGHT", plus, "LEFT", -4, 0)
    value:SetWidth(52)
    value:SetJustifyH("CENTER")
    value:SetTextColor(unpack(Theme.colors.gold))

    local minus = Widgets.CreateButton(row, 28, 26, "-")
    minus:SetPoint("RIGHT", value, "LEFT", -4, 0)

    minus:SetAction(function()
        changeFontSize(view, definition.key, -1)
    end)
    plus:SetAction(function()
        changeFontSize(view, definition.key, 1)
    end)

    view.fontRows[definition.key] = {
        row = row,
        value = value,
        minus = minus,
        plus = plus,
    }
end

function Settings.Create(parent, anchor)
    if Settings.view then
        return true, nil
    end
    if not parent or not anchor then
        return nil, "MAIN_WINDOW_FAILED"
    end

    local panel = CreateFrame("Frame", nil, parent, getBackdropTemplate())
    panel:SetSize(420, 296)
    panel:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -8)
    panel:SetFrameLevel(parent:GetFrameLevel() + 30)
    panel:EnableMouse(true)
    Theme.ApplyBackdrop(panel, Theme.colors.background, Theme.colors.gold)

    local shadow = Theme.CreateSolidTexture(panel, "BACKGROUND", Theme.colors.black)
    shadow:SetPoint("TOPLEFT", -6, 6)
    shadow:SetPoint("BOTTOMRIGHT", 6, -6)

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText(Sx.GetString("SETTINGS_TITLE"))
    title:SetTextColor(unpack(Theme.colors.gold))

    local close = Widgets.CreateButton(panel, 24, 24, "X")
    close:SetPoint("TOPRIGHT", -8, -8)
    close:SetAction(function()
        panel:Hide()
    end)

    local rule = Theme.CreateSolidTexture(panel, "ARTWORK", Theme.colors.border)
    rule:SetPoint("TOPLEFT", 10, -39)
    rule:SetPoint("TOPRIGHT", -10, -39)
    rule:SetHeight(1)

    local settingRow = Widgets.CreatePanel(panel, Theme.colors.panelAlt, Theme.colors.borderMuted)
    settingRow:SetPoint("TOPLEFT", 10, -48)
    settingRow:SetPoint("TOPRIGHT", -10, -48)
    settingRow:SetHeight(68)

    local label = settingRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 10, -9)
    label:SetText(Sx.GetString("SETTINGS_TOOLTIP_LABEL"))
    label:SetTextColor(unpack(Theme.colors.text))

    local state = settingRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    state:SetPoint("LEFT", label, "RIGHT", 8, 0)

    local help = settingRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -7)
    help:SetPoint("RIGHT", -102, 0)
    help:SetJustifyH("LEFT")
    help:SetText(Sx.GetString("SETTINGS_TOOLTIP_HELP"))
    help:SetTextColor(unpack(Theme.colors.muted))
    if help.SetWordWrap then
        help:SetWordWrap(true)
    end

    local toggle = Widgets.CreateButton(settingRow, 82, 30, "")
    toggle:SetPoint("RIGHT", -10, 0)

    local view = {
        panel = panel,
        state = state,
        toggle = toggle,
        fontRows = {},
    }
    Settings.view = view

    local fontTitle = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fontTitle:SetPoint("TOPLEFT", 12, -126)
    fontTitle:SetText(Sx.GetString("SETTINGS_FONT_TITLE"))
    fontTitle:SetTextColor(unpack(Theme.colors.gold))

    local fontRange = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fontRange:SetPoint("TOPRIGHT", -12, -128)
    fontRange:SetText(Sx.GetString("SETTINGS_FONT_RANGE"))
    fontRange:SetTextColor(unpack(Theme.colors.muted))

    for index, definition in ipairs(FONT_SETTINGS) do
        createFontRow(panel, view, definition, index)
    end

    toggle:SetAction(function()
        local changed, errorCode = Sx.DB.SetTooltipEnabled(not Sx.DB.IsTooltipEnabled())
        if not changed then
            Sx.Print(string.format(
                Sx.GetString("TOOLTIP_STATE_ERROR"),
                Sx.GetString(errorCode or "INVALID_TOOLTIP_STATE")
            ))
            return
        end

        refreshView(view)
        if Sx.UI.MainWindow then
            Sx.UI.MainWindow.Refresh()
        end
    end)

    refreshView(view)
    panel:Hide()
    return true, nil
end

function Settings.Refresh()
    refreshView(Settings.view)
end

function Settings.Toggle()
    local view = Settings.view
    if not view then
        return
    end

    if view.panel:IsShown() then
        view.panel:Hide()
    else
        refreshView(view)
        view.panel:Show()
    end
end

function Settings.Hide()
    if Settings.view then
        Settings.view.panel:Hide()
    end
end
