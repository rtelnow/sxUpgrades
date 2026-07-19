local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.ImportDialog = Sx.UI.ImportDialog or {}

local ImportDialog = Sx.UI.ImportDialog
local showError

local function getSpecializationLabel(specialization)
    if type(specialization) ~= "string" then
        return Sx.GetString("IMPORT_SPECIALIZATION_CHOOSE")
    end
    return Sx.GetString("SPEC_" .. specialization)
end

local function hideSpecializationMenu(frame)
    if frame.specializationMenu then
        frame.specializationMenu:Hide()
    end
    if frame.specializationButtonArrow then
        frame.specializationButtonArrow:SetText("v")
    end
end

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
    frame.specializationRequired = false
    frame.specializationOptions = nil
    setButtonEnabled(frame.importNewButton, false)
    setButtonEnabled(frame.replaceButton, false)
    hideSpecializationMenu(frame)
    if frame.specializationPanel then
        frame.specializationPanel:Hide()
    end
    if frame.scroll then
        frame.scroll:ClearAllPoints()
        frame.scroll:SetPoint("TOPLEFT", frame.instructions, "BOTTOMLEFT", 2, -12)
        frame.scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -40, 112)
    end

    if clearText then
        frame.suppressTextChanged = true
        frame.editBox:SetText("")
        frame.suppressTextChanged = false
    end
end

local function setCommitButtonsForPreview(frame)
    local ready = frame.preview ~= nil
        and not (frame.specializationRequired and not frame.preview.specialization)
    setButtonEnabled(frame.importNewButton, ready)

    local profile = Sx.Profiles.GetActive()
    local activeList = profile and Sx.Profiles.GetActiveList(profile) or nil
    setButtonEnabled(frame.replaceButton, ready and activeList ~= nil)
end

local function refreshSpecializationSelector(frame)
    local visible = frame.specializationRequired == true
    if not visible then
        hideSpecializationMenu(frame)
        frame.specializationPanel:Hide()
        return
    end

    frame.scroll:ClearAllPoints()
    frame.scroll:SetPoint("TOPLEFT", frame.instructions, "BOTTOMLEFT", 2, -12)
    frame.scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -40, 166)
    frame.specializationButton:SetText(getSpecializationLabel(
        frame.preview and frame.preview.specialization
    ))

    for index, button in ipairs(frame.specializationOptionButtons) do
        local specialization = frame.specializationOptions[index]
        button.specialization = specialization
        button:SetText(getSpecializationLabel(specialization))
        if specialization then
            button:Show()
        else
            button:Hide()
        end
    end

    frame.specializationPanel:Show()
end

local function selectSpecialization(frame, specialization)
    local replacement, errorCode = Sx.Import.Sixty.WithSpecialization(
        frame.preview,
        specialization
    )
    if not replacement then
        showError(frame, errorCode)
        return
    end

    frame.preview = replacement
    hideSpecializationMenu(frame)
    refreshSpecializationSelector(frame)
    setCommitButtonsForPreview(frame)
    setStatus(frame, string.format(
        Sx.GetString("IMPORT_SPECIALIZATION_SELECTED"),
        getSpecializationLabel(replacement.specialization)
    ), false)
end

showError = function(frame, errorCode)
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
    frame.specializationOptions = Sx.Import.Sixty.GetSpecializations(
        normalized.character and normalized.character.gameClass
    )
    frame.specializationRequired = not normalized.specialization
        and #frame.specializationOptions > 0
    refreshSpecializationSelector(frame)
    setCommitButtonsForPreview(frame)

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

    if frame.specializationRequired then
        message = message .. " " .. Sx.GetString("IMPORT_SPECIALIZATION_REQUIRED")
    end

    setStatus(frame, message, false)
    Sx.Print(message)
end

local function commitImport(frame, replaceActive)
    if not frame.preview then
        showError(frame, "IMPORT_NO_PREVIEW")
        return
    end
    if frame.specializationRequired and not frame.preview.specialization then
        showError(frame, "INVALID_SPECIALIZATION")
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
    frame.instructions = instructions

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
        hideSpecializationMenu(frame)
        self:ClearFocus()
    end)
    editBox:SetScript("OnMouseDown", function()
        hideSpecializationMenu(frame)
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
    scroll:SetScript("OnMouseDown", function()
        hideSpecializationMenu(frame)
    end)
    frame.scroll = scroll
    frame.editBox = editBox

    local specializationPanel = CreateFrame("Frame", nil, frame, template)
    specializationPanel:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 18, 116)
    specializationPanel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -18, 116)
    specializationPanel:SetHeight(42)
    specializationPanel:SetFrameLevel(frame:GetFrameLevel() + 30)
    if specializationPanel.SetBackdrop then
        specializationPanel:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        specializationPanel:SetBackdropColor(0.10, 0.11, 0.12, 0.98)
        specializationPanel:SetBackdropBorderColor(0.70, 0.52, 0.18, 1)
    end
    frame.specializationPanel = specializationPanel

    local specializationLabel = specializationPanel:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontHighlight"
    )
    specializationLabel:SetPoint("LEFT", 12, 0)
    specializationLabel:SetText(Sx.GetString("IMPORT_SPECIALIZATION_LABEL"))

    local specializationButton = createButton(
        specializationPanel,
        260,
        Sx.GetString("IMPORT_SPECIALIZATION_CHOOSE")
    )
    specializationButton:SetPoint("RIGHT", -8, 0)
    specializationButton:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton ~= "LeftButton" then
            return
        end
        local shown = frame.specializationMenu:IsShown()
        hideSpecializationMenu(frame)
        if not shown then
            frame.specializationMenu:Show()
            frame.specializationButtonArrow:SetText("^")
        end
    end)
    frame.specializationButton = specializationButton

    local specializationButtonArrow = specializationButton:CreateFontString(
        nil,
        "OVERLAY",
        "GameFontNormal"
    )
    specializationButtonArrow:SetPoint("RIGHT", -10, 0)
    specializationButtonArrow:SetText("v")
    frame.specializationButtonArrow = specializationButtonArrow

    local specializationMenu = CreateFrame("Frame", nil, frame, template)
    specializationMenu:SetSize(260, 92)
    specializationMenu:SetPoint("BOTTOMRIGHT", specializationButton, "TOPRIGHT", 0, 4)
    specializationMenu:SetFrameLevel(frame:GetFrameLevel() + 50)
    if specializationMenu.SetBackdrop then
        specializationMenu:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true,
            tileSize = 16,
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        specializationMenu:SetBackdropColor(0.05, 0.055, 0.06, 1)
        specializationMenu:SetBackdropBorderColor(0.70, 0.52, 0.18, 1)
    end
    frame.specializationMenu = specializationMenu
    frame.specializationOptionButtons = {}

    for index = 1, 3 do
        local option = createButton(specializationMenu, 244, 26, "")
        option:SetPoint("TOP", 0, -(6 + (index - 1) * 28))
        option:SetScript("OnMouseDown", function(self, mouseButton)
            if mouseButton == "LeftButton" and self.specialization then
                selectSpecialization(frame, self.specialization)
            end
        end)
        frame.specializationOptionButtons[index] = option
    end
    specializationMenu:Hide()
    specializationPanel:Hide()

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
