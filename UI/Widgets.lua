local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.Widgets = Sx.UI.Widgets or {}

local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local function getBackdropTemplate()
    return BackdropTemplateMixin and "BackdropTemplate" or nil
end

function Widgets.ShowTextTooltip(owner, text, anchor)
    if not owner or type(text) ~= "string" or text == "" or not GameTooltip then
        return
    end

    GameTooltip:SetOwner(owner, anchor or "ANCHOR_TOP")
    GameTooltip:ClearLines()
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
end

function Widgets.HideTextTooltip()
    if GameTooltip then
        GameTooltip:Hide()
    end
end

function Widgets.CreatePanel(parent, backgroundColor, borderColor)
    local panel = CreateFrame("Frame", nil, parent, getBackdropTemplate())
    Theme.ApplyBackdrop(panel, backgroundColor, borderColor)
    return panel
end

function Widgets.CreateSectionTitle(parent, text)
    local title = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetText(text or "")
    title:SetTextColor(unpack(Theme.colors.gold))
    title:SetJustifyH("CENTER")
    if title.SetWordWrap then
        title:SetWordWrap(false)
    end
    return title
end

local function setButtonVisual(button, hovered)
    local backgroundColor = hovered
        and (button.sxHoverBackground or Theme.colors.rowHover)
        or (button.sxNormalBackground or Theme.colors.row)
    local borderColor = hovered
        and (button.sxHoverBorder or Theme.colors.gold)
        or (button.sxNormalBorder or Theme.colors.borderMuted)
    Theme.SetBackdropColors(button, backgroundColor, borderColor)
end

function Widgets.CreateButton(parent, width, height, text)
    local button = CreateFrame("Button", nil, parent, getBackdropTemplate())
    button:SetSize(width, height)
    button.sxEnabled = true
    button.sxNormalBackground = Theme.colors.row
    button.sxNormalBorder = Theme.colors.borderMuted
    button.sxHoverBackground = Theme.colors.rowHover
    button.sxHoverBorder = Theme.colors.gold
    Theme.ApplyBackdrop(button, Theme.colors.row, Theme.colors.borderMuted)

    local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", 12, 0)
    label:SetPoint("RIGHT", -12, 0)
    label:SetJustifyH("CENTER")
    if label.SetWordWrap then
        label:SetWordWrap(false)
    end
    if label.SetMaxLines then
        label:SetMaxLines(1)
    end
    label:SetText(text or "")
    label:SetTextColor(unpack(Theme.colors.text))
    button.label = label

    function button:SetLabel(value)
        self.label:SetText(value or "")
    end

    function button:SetAction(action)
        self.sxAction = action
    end

    function button:SetEnabledState(enabled)
        self.sxEnabled = enabled ~= false
        self:SetAlpha(self.sxEnabled and 1 or 0.48)
    end

    function button:SetTooltip(value)
        self.sxTooltip = value
    end

    function button:SetColors(normalBackground, normalBorder, hoverBackground, hoverBorder)
        self.sxNormalBackground = normalBackground or Theme.colors.row
        self.sxNormalBorder = normalBorder or Theme.colors.borderMuted
        self.sxHoverBackground = hoverBackground or Theme.colors.rowHover
        self.sxHoverBorder = hoverBorder or Theme.colors.gold
        setButtonVisual(self, false)
    end

    button:SetScript("OnEnter", function(self)
        if self.sxEnabled then
            setButtonVisual(self, true)
        end

        Widgets.ShowTextTooltip(self, self.sxTooltip, "ANCHOR_TOP")
    end)
    button:SetScript("OnLeave", function(self)
        setButtonVisual(self, false)
        Widgets.HideTextTooltip()
    end)
    button:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton == "LeftButton"
            and not self.sxKeepListSelectorOpen
            and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
        if mouseButton == "LeftButton" and self.sxEnabled and self.sxAction then
            self.sxAction(self)
        end
    end)

    return button
end

function Widgets.CreateLabelBox(parent, width, labelText)
    local box = Widgets.CreatePanel(parent, Theme.colors.row, Theme.colors.borderMuted)
    box:SetWidth(width)
    box:EnableMouse(true)

    local label = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", 12, 0)
    label:SetPoint("RIGHT", -24, 0)
    label:SetJustifyH("LEFT")
    if label.SetWordWrap then
        label:SetWordWrap(false)
    end
    if label.SetMaxLines then
        label:SetMaxLines(1)
    end
    label:SetText(labelText or "")
    label:SetTextColor(unpack(Theme.colors.text))
    box.label = label

    local arrow = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText("v")
    arrow:SetTextColor(unpack(Theme.colors.muted))
    box.arrow = arrow

    function box:SetLabel(value)
        self.label:SetText(value or "")
    end

    function box:SetTooltip(value)
        self.sxTooltip = value
    end

    box:SetScript("OnEnter", function(self)
        Widgets.ShowTextTooltip(self, self.sxTooltip, "ANCHOR_TOP")
    end)
    box:SetScript("OnLeave", function()
        Widgets.HideTextTooltip()
    end)
    box:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
    end)

    return box
end

function Widgets.CreateOwnedStatus(parent)
    local status = CreateFrame("Frame", nil, parent)
    status:SetSize(20, 20)
    status:EnableMouse(true)

    local ring = status:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ring:SetPoint("CENTER", 0, 0)
    ring:SetText("○")
    status.ring = ring

    local check = status:CreateTexture(nil, "OVERLAY")
    check:SetSize(18, 18)
    check:SetPoint("CENTER", 0, 0)
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetVertexColor(unpack(Theme.colors.success))
    check:Hide()
    status.check = check

    status:SetScript("OnEnter", function(self)
        Widgets.ShowTextTooltip(self, self.sxTooltip, "ANCHOR_TOP")
    end)
    status:SetScript("OnLeave", Widgets.HideTextTooltip)
    status:SetScript("OnHide", Widgets.HideTextTooltip)

    return status
end

function Widgets.RefreshOwnedStatus(status, itemID)
    local ownedReady = Sx.Owned and Sx.Owned.IsReady()
    local owned = ownedReady and Sx.Owned.IsOwned(itemID)
    local bankScanned = ownedReady and Sx.Owned.IsBankScanned()

    status.check:Hide()
    if owned then
        status.ring:SetText("○")
        status.ring:SetTextColor(unpack(Theme.colors.success))
        status.check:Show()
        status.sxTooltip = Sx.GetString("OWNED_STATUS_PRESENT")
    elseif not bankScanned then
        status.ring:SetText("?")
        status.ring:SetTextColor(unpack(Theme.colors.gold))
        status.sxTooltip = Sx.GetString("OWNED_STATUS_BANK_UNKNOWN")
    else
        status.ring:SetText("○")
        status.ring:SetTextColor(unpack(Theme.colors.muted))
        status.sxTooltip = Sx.GetString("OWNED_STATUS_MISSING")
    end
end

function Widgets.RefreshEnhancementStatus(status, state)
    status.check:Hide()
    if state == "INSTALLED" then
        status.ring:SetText("○")
        status.ring:SetTextColor(unpack(Theme.colors.success))
        status.check:Show()
        status.sxTooltip = Sx.GetString("ENHANCEMENT_STATUS_INSTALLED")
    elseif state == "MISSING" then
        status.ring:SetText("○")
        status.ring:SetTextColor(unpack(Theme.colors.muted))
        status.sxTooltip = Sx.GetString("ENHANCEMENT_STATUS_MISSING")
    else
        status.ring:SetText("?")
        status.ring:SetTextColor(unpack(Theme.colors.gold))
        status.sxTooltip = Sx.GetString("ENHANCEMENT_STATUS_UNKNOWN")
    end
end
