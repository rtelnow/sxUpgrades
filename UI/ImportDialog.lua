local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.ImportDialog = Sx.UI.ImportDialog or {}

local ImportDialog = Sx.UI.ImportDialog

local function trimText(value)
    return (value or ""):match("^%s*(.-)%s*$")
end

local function setButtonEnabled(button, enabled)
    button.sxEnabled = enabled

    if enabled then
        button:Enable()
        button:SetAlpha(1)
    else
        button:Disable()
        button:SetAlpha(0.45)
    end
end

local function setStatus(frame, message, isError)
    frame.status:SetText(message or "")

    if isError then
        frame.status:SetTextColor(1.0, 0.30, 0.25)
    else
        frame.status:SetTextColor(0.90, 0.75, 0.30)
    end
end

local function resetPreview(frame, clearText)
    frame.preview = nil
    frame.previewText = nil
    setButtonEnabled(frame.importNewButton, false)
    setButtonEnabled(frame.replaceButton, false)

    if clearText then
        frame.suppressTextChanged = true
        frame.editBox:SetText("")
        frame.suppressTextChanged = false
    end
end

local function showError(frame, errorCode)
    local reason = Sx.GetString(errorCode or "COMMIT_FAILED")
    local message = string.format(Sx.GetString("IMPORT_ERROR"), reason)
    setStatus(frame, message, true)
    Sx.Print(message)
end

local function runSafely(frame, action)
    local ok, detail = pcall(action, frame)
    if ok then
        return
    end

    resetPreview(frame, false)
    setStatus(frame, Sx.GetString("IMPORT_RUNTIME_ERROR"), true)
    Sx.Print(string.format(Sx.GetString("IMPORT_RUNTIME_DETAIL"), tostring(detail)))
end

local function previewImport(frame)
    local profile, errorCode = Sx.Profiles.GetActive()
    if not profile then
        showError(frame, errorCode)
        return
    end

    local normalized
    normalized, errorCode = Sx.Import.Sixty.Prepare(frame.editBox:GetText(), profile)
    if not normalized then
        resetPreview(frame, false)
        showError(frame, errorCode)
        return
    end

    frame.preview = normalized
    frame.previewText = trimText(frame.editBox:GetText())
    setButtonEnabled(frame.importNewButton, true)

    local activeList = Sx.Profiles.GetActiveList(profile)
    setButtonEnabled(frame.replaceButton, activeList ~= nil)

    local preview = normalized.preview
    local message = string.format(
        Sx.GetString("IMPORT_PREVIEW_MESSAGE"),
        normalized.name,
        preview.itemCount,
        preview.gemCount,
        preview.enchantCount,
        preview.warningCount
    )

    if preview.ignoredWishlistCount > 0 then
        message = message .. " " .. string.format(
            Sx.GetString("IMPORT_WISHLIST_IGNORED"),
            preview.ignoredWishlistCount
        )
    end

    setStatus(frame, message, false)
    Sx.Print(message)
end

local function commitImport(frame, replaceActive)
    if not frame.preview then
        showError(frame, "IMPORT_NO_PREVIEW")
        return
    end

    local replaceListId
    if replaceActive then
        local profile, profileError = Sx.Profiles.GetActive()
        if not profile then
            showError(frame, profileError)
            return
        end

        local activeList, listError = Sx.Profiles.GetActiveList(profile)
        if not activeList then
            showError(frame, listError)
            return
        end

        replaceListId = activeList.id
    end

    local imported, errorCode = Sx.Profiles.CommitList(frame.preview, replaceListId)
    if not imported then
        showError(frame, errorCode)
        return
    end

    local successKey = replaceActive and "IMPORT_SUCCESS_REPLACE" or "IMPORT_SUCCESS_NEW"
    local successMessage = string.format(Sx.GetString(successKey), imported.name)

    resetPreview(frame, true)
    setStatus(frame, successMessage, false)
    Sx.Print(successMessage)

    if Sx.UI.MainWindow then
        Sx.UI.MainWindow.Refresh()
    end
end

local function createButton(parent, width, text)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 26)
    button:SetFrameLevel(parent:GetFrameLevel() + 20)
    button:SetText(text)
    return button
end

local function setButtonAction(button, action)
    -- OnClick is unreliable for this template in the target Classic client.
    -- Mouse-down is handled directly and the local flag mirrors disabled state.
    button:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and button.sxEnabled ~= false then
            action()
        end
    end)
end

local function createDialog()
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = CreateFrame("Frame", "SxUpgradesImportDialog", UIParent, template)
    frame:SetSize(760, 560)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)

    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        frame:SetBackdropColor(0.04, 0.045, 0.05, 0.98)
        frame:SetBackdropBorderColor(0.70, 0.52, 0.18, 1)
    else
        local background = frame:CreateTexture(nil, "BACKGROUND")
        background:SetAllPoints()
        background:SetTexture("Interface\\Buttons\\WHITE8X8")
        background:SetVertexColor(0.04, 0.045, 0.05, 0.98)
    end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -16)
    title:SetText(Sx.GetString("IMPORT_TITLE"))
    title:SetTextColor(0.95, 0.76, 0.28)

    local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", -4, -4)
    closeButton:SetScript("OnClick", function()
        frame:Hide()
    end)

    local instructions = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    instructions:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    instructions:SetPoint("RIGHT", frame, "RIGHT", -22, 0)
    instructions:SetJustifyH("LEFT")
    instructions:SetText(Sx.GetString("IMPORT_INSTRUCTIONS"))

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", instructions, "BOTTOMLEFT", 2, -12)
    scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -40, 112)

    local editBox = CreateFrame("EditBox", nil, scroll)
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject(ChatFontNormal)
    editBox:SetWidth(690)
    editBox:SetHeight(350)
    editBox:SetTextInsets(8, 8, 8, 8)
    editBox:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    editBox:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        setStatus(frame, Sx.GetString("IMPORT_CHECKING"), false)
        runSafely(frame, previewImport)
    end)
    editBox:SetScript("OnTextChanged", function(self)
        self:SetHeight(math.max(350, self:GetNumLines() * 15 + 20))

        if frame.suppressTextChanged then
            return
        end

        if frame.preview and trimText(self:GetText()) == frame.previewText then
            return
        end


        resetPreview(frame, false)
        setStatus(frame, "", false)
    end)
    scroll:SetScrollChild(editBox)
    frame.editBox = editBox

    local statusFrame = CreateFrame("Frame", nil, frame)
    statusFrame:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 68)
    statusFrame:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 68)
    statusFrame:SetHeight(40)
    statusFrame:SetFrameLevel(frame:GetFrameLevel() + 20)

    local status = statusFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetAllPoints()
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    frame.status = status

    local previewButton = createButton(frame, 120, Sx.GetString("IMPORT_PREVIEW_ACTION"))
    previewButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 24)
    setButtonAction(previewButton, function()
        setStatus(frame, Sx.GetString("IMPORT_CHECKING"), false)
        runSafely(frame, previewImport)
    end)
    frame.previewButton = previewButton

    local importNewButton = createButton(frame, 150, Sx.GetString("IMPORT_NEW_ACTION"))
    importNewButton:SetPoint("LEFT", previewButton, "RIGHT", 12, 0)
    setButtonAction(importNewButton, function()
        runSafely(frame, function()
            commitImport(frame, false)
        end)
    end)
    frame.importNewButton = importNewButton

    local replaceButton = createButton(frame, 170, Sx.GetString("IMPORT_REPLACE_ACTION"))
    replaceButton:SetPoint("LEFT", importNewButton, "RIGHT", 12, 0)
    setButtonAction(replaceButton, function()
        runSafely(frame, function()
            commitImport(frame, true)
        end)
    end)
    frame.replaceButton = replaceButton

    frame:SetScript("OnShow", function()
        resetPreview(frame, true)
        setStatus(frame, "", false)
        frame.editBox:SetFocus()
    end)

    frame:SetScript("OnHide", function()
        resetPreview(frame, true)
        frame.editBox:ClearFocus()
    end)

    setButtonEnabled(importNewButton, false)
    setButtonEnabled(replaceButton, false)
    frame:Hide()

    table.insert(UISpecialFrames, frame:GetName())
    return frame
end

function ImportDialog.Show()
    if not ImportDialog.frame then
        ImportDialog.frame = createDialog()
    end

    ImportDialog.frame:Show()
end
