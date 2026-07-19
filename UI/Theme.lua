local _, Sx = ...

Sx.Theme = {
    colors = {
        background = { 0.075, 0.082, 0.090, 0.98 },
        panel = { 0.135, 0.145, 0.155, 0.98 },
        panelAlt = { 0.110, 0.120, 0.130, 0.98 },
        row = { 0.155, 0.165, 0.175, 0.96 },
        rowHover = { 0.205, 0.190, 0.145, 0.98 },
        rowActive = { 0.205, 0.150, 0.045, 0.98 },
        gold = { 0.90, 0.70, 0.24, 1.00 },
        progressGold = { 0.96, 0.73, 0.12, 1.00 },
        progressTrack = { 0.63, 0.46, 0.12, 1.00 },
        border = { 0.42, 0.33, 0.14, 1.00 },
        borderMuted = { 0.22, 0.20, 0.15, 1.00 },
        text = { 0.91, 0.88, 0.81, 1.00 },
        muted = { 0.52, 0.52, 0.50, 1.00 },
        success = { 0.38, 0.70, 0.18, 1.00 },
        danger = { 0.88, 0.24, 0.24, 1.00 },
        black = { 0.00, 0.00, 0.00, 0.72 },
    },
    spacing = { xs = 4, sm = 8, md = 12, lg = 16 },
    rowHeight = 46,
    bossRowHeight = 34,
}

local Theme = Sx.Theme
local SOLID_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local ROUNDED_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local NORMAL_EDGE_SIZE = 10
local HOVER_EDGE_SIZE = 15

local function setTextureColor(texture, color)
    texture:SetTexture(SOLID_TEXTURE)
    texture:SetVertexColor(color[1], color[2], color[3], color[4] or 1)
end

local function createFallbackBackdrop(frame)
    if frame.sxBackdrop then
        return
    end

    local backdrop = {
        background = frame:CreateTexture(nil, "BACKGROUND"),
        top = frame:CreateTexture(nil, "BORDER"),
        bottom = frame:CreateTexture(nil, "BORDER"),
        left = frame:CreateTexture(nil, "BORDER"),
        right = frame:CreateTexture(nil, "BORDER"),
    }

    backdrop.background:SetPoint("TOPLEFT", 1, -1)
    backdrop.background:SetPoint("BOTTOMRIGHT", -1, 1)
    backdrop.top:SetPoint("TOPLEFT")
    backdrop.top:SetPoint("TOPRIGHT")
    backdrop.top:SetHeight(1)
    backdrop.bottom:SetPoint("BOTTOMLEFT")
    backdrop.bottom:SetPoint("BOTTOMRIGHT")
    backdrop.bottom:SetHeight(1)
    backdrop.left:SetPoint("TOPLEFT")
    backdrop.left:SetPoint("BOTTOMLEFT")
    backdrop.left:SetWidth(1)
    backdrop.right:SetPoint("TOPRIGHT")
    backdrop.right:SetPoint("BOTTOMRIGHT")
    backdrop.right:SetWidth(1)

    frame.sxBackdrop = backdrop
end

local function setFallbackBackdropThickness(frame, thickness)
    local backdrop = frame.sxBackdrop
    if not backdrop then
        return
    end

    backdrop.background:ClearAllPoints()
    backdrop.background:SetPoint("TOPLEFT", thickness, -thickness)
    backdrop.background:SetPoint("BOTTOMRIGHT", -thickness, thickness)
    backdrop.top:SetHeight(thickness)
    backdrop.bottom:SetHeight(thickness)
    backdrop.left:SetWidth(thickness)
    backdrop.right:SetWidth(thickness)
end

local function applyNativeBackdrop(frame, edgeSize)
    frame:SetBackdrop({
        bgFile = SOLID_TEXTURE,
        edgeFile = ROUNDED_BORDER,
        tile = false,
        edgeSize = edgeSize,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
end

function Theme.SetBackdropColors(frame, backgroundColor, borderColor)
    backgroundColor = backgroundColor or Theme.colors.panel
    borderColor = borderColor or Theme.colors.border

    if frame.SetBackdropColor and frame.SetBackdropBorderColor and not frame.sxBackdrop then
        frame:SetBackdropColor(unpack(backgroundColor))
        frame:SetBackdropBorderColor(unpack(borderColor))
        return
    end

    createFallbackBackdrop(frame)
    setTextureColor(frame.sxBackdrop.background, backgroundColor)
    setTextureColor(frame.sxBackdrop.top, borderColor)
    setTextureColor(frame.sxBackdrop.bottom, borderColor)
    setTextureColor(frame.sxBackdrop.left, borderColor)
    setTextureColor(frame.sxBackdrop.right, borderColor)
end

function Theme.ApplyBackdrop(frame, backgroundColor, borderColor)
    if frame.SetBackdrop then
        applyNativeBackdrop(frame, NORMAL_EDGE_SIZE)
    else
        createFallbackBackdrop(frame)
    end

    Theme.SetBackdropColors(frame, backgroundColor, borderColor)
end

function Theme.SetBackdropHovered(frame, hovered)
    if not frame then
        return
    end

    if frame.SetBackdrop and not frame.sxBackdrop then
        applyNativeBackdrop(frame, hovered and HOVER_EDGE_SIZE or NORMAL_EDGE_SIZE)
        return
    end

    createFallbackBackdrop(frame)
    setFallbackBackdropThickness(frame, hovered and 3 or 1)
end

function Theme.CreateSolidTexture(parent, layer, color)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK")
    setTextureColor(texture, color)
    return texture
end
