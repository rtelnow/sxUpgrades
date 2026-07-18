local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.MinimapButton = Sx.UI.MinimapButton or {}

local MinimapButton = Sx.UI.MinimapButton

local DEFAULT_ANGLE = 225
local BUTTON_SIZE = 32
local RADIUS_OFFSET = 8
local ICON_TEXTURE = "Interface\\AddOns\\SxUpgrades\\Media\\MinimapIcon"
local BORDER_TEXTURE = "Interface\\Minimap\\MiniMap-TrackingBorder"
local HIGHLIGHT_TEXTURE = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"

local function atan2(y, x)
    if type(math.atan2) == "function" then
        return math.atan2(y, x)
    end

    if x > 0 then
        return math.atan(y / x)
    end
    if x < 0 and y >= 0 then
        return math.atan(y / x) + math.pi
    end
    if x < 0 and y < 0 then
        return math.atan(y / x) - math.pi
    end
    if y > 0 then
        return math.pi / 2
    end
    if y < 0 then
        return -math.pi / 2
    end

    return 0
end

local function normalizeAngle(angle)
    angle = tonumber(angle) or DEFAULT_ANGLE
    if angle ~= angle or angle == math.huge or angle == -math.huge then
        return DEFAULT_ANGLE
    end

    return angle % 360
end

local function getButtonRadius()
    local width = tonumber(Minimap:GetWidth()) or 140
    local height = tonumber(Minimap:GetHeight()) or 140
    return math.min(width, height) / 2 + RADIUS_OFFSET
end

local function setButtonPosition(button, angle)
    angle = normalizeAngle(angle)
    local radians = math.rad(angle)
    local radius = getButtonRadius()

    button.angle = angle
    button:ClearAllPoints()
    button:SetPoint(
        "CENTER",
        Minimap,
        "CENTER",
        math.cos(radians) * radius,
        math.sin(radians) * radius
    )
end

local function updateDragPosition(button)
    local cursorX, cursorY = Sx.Game.GetCursorPositionForFrame(Minimap)
    local centerX, centerY = Minimap:GetCenter()
    if not cursorX or not cursorY or not centerX or not centerY then
        return
    end

    local radians = atan2(cursorY - centerY, cursorX - centerX)
    setButtonPosition(button, math.deg(radians))
end

local function showTooltip(button)
    if not GameTooltip then
        return
    end

    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:AddLine(Sx.GetString("MAIN_TITLE"), 1, 0.82, 0)
    GameTooltip:AddLine(Sx.GetString("MINIMAP_TOOLTIP_CLICK"), 1, 1, 1)
    GameTooltip:AddLine(Sx.GetString("MINIMAP_TOOLTIP_DRAG"), 0.72, 0.72, 0.72)
    GameTooltip:Show()
end

local function hideTooltip(button)
    if not GameTooltip then
        return
    end

    if type(GameTooltip.GetOwner) == "function" and GameTooltip:GetOwner() ~= button then
        return
    end

    GameTooltip:Hide()
end

local function createButton()
    if not Minimap or type(Minimap.GetCenter) ~= "function" then
        return nil
    end

    local button = CreateFrame("Button", nil, Minimap)
    button:SetSize(BUTTON_SIZE, BUTTON_SIZE)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")

    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(ICON_TEXTURE)
    icon:SetPoint("TOPLEFT", 7, -7)
    icon:SetPoint("BOTTOMRIGHT", -7, 7)
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture(BORDER_TEXTURE)
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", 0, 0)
    button.border = border

    button:SetHighlightTexture(HIGHLIGHT_TEXTURE)

    button:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton == "LeftButton" then
            -- If the client did not emit OnClick after the previous drag,
            -- do not let that stale suppression consume the next real click.
            self.suppressClick = nil
        end
    end)
    button:SetScript("OnClick", function(self, mouseButton)
        if mouseButton ~= "LeftButton" then
            return
        end
        if self.suppressClick then
            self.suppressClick = nil
            return
        end

        Sx.UI.MainWindow.Toggle()
    end)
    button:SetScript("OnDragStart", function(self)
        self.isDragging = true
        self:SetScript("OnUpdate", updateDragPosition)
        hideTooltip(self)
    end)
    button:SetScript("OnDragStop", function(self)
        self.isDragging = nil
        self.suppressClick = true
        self:SetScript("OnUpdate", nil)
        updateDragPosition(self)

        local saved = Sx.DB.SetMinimapAngle(self.angle or DEFAULT_ANGLE)
        if not saved then
            Sx.Print(Sx.GetString("MINIMAP_POSITION_SAVE_FAILED"))
        end
    end)
    button:SetScript("OnEnter", function(self)
        if not self.isDragging then
            showTooltip(self)
        end
    end)
    button:SetScript("OnLeave", hideTooltip)
    button:SetScript("OnHide", function(self)
        self.isDragging = nil
        self:SetScript("OnUpdate", nil)
        hideTooltip(self)
    end)

    local uiState = Sx.DB.GetUIState() or {}
    setButtonPosition(button, uiState.minimapAngle)
    return button
end

function MinimapButton.Initialize()
    if MinimapButton.frame then
        return true, nil
    end

    MinimapButton.frame = createButton()
    if not MinimapButton.frame then
        return nil, "MINIMAP_BUTTON_FAILED"
    end

    return true, nil
end
