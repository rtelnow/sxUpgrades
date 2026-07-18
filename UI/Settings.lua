local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.Settings = Sx.UI.Settings or {}

local Settings = Sx.UI.Settings
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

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
end

function Settings.Create(parent, anchor)
    if Settings.view then
        return true, nil
    end
    if not parent or not anchor then
        return nil, "MAIN_WINDOW_FAILED"
    end

    local panel = CreateFrame("Frame", nil, parent, getBackdropTemplate())
    panel:SetSize(330, 126)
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
    settingRow:SetPoint("BOTTOMRIGHT", -10, 10)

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
    }
    Settings.view = view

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
