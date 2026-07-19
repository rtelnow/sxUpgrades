local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.GearView = Sx.UI.GearView or {}

local GearView = Sx.UI.GearView
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local SLOT_ROW_DEFAULT_HEIGHT = 27
local SLOT_ROW_MIN_HEIGHT = 18
local SLOT_ROW_MAX_HEIGHT = 34
local SLOT_ROW_GAP = 3
local ITEM_BASE_HEIGHT = 58
local ITEM_ROW_GAP = 6
local ITEM_NAME_FONT_SIZE = 16
local ITEM_META_FONT_SIZE = 14
local DETAIL_MIN_HEIGHT = 48
local DETAIL_ROW_GAP = 4
local DETAIL_STATUS_SIZE = 27
local DETAIL_NAME_FONT_SIZE = 16
local DETAIL_META_FONT_SIZE = 14
local MAX_LIST_MARKERS = 6
local DEFAULT_ITEM_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local DEFAULT_GEM_ICON = "Interface\\Icons\\INV_Misc_Gem_01"
local DEFAULT_ENCHANT_ICON = "Interface\\Icons\\INV_Scroll_03"

local SLOT_DEFINITIONS = {
    { key = "HEAD", localeKey = "SLOT_HEAD" },
    { key = "NECK", localeKey = "SLOT_NECK" },
    { key = "SHOULDER", localeKey = "SLOT_SHOULDER" },
    { key = "BACK", localeKey = "SLOT_BACK" },
    { key = "CHEST", localeKey = "SLOT_CHEST" },
    { key = "WRIST", localeKey = "SLOT_WRIST" },
    { key = "HANDS", localeKey = "SLOT_HANDS" },
    { key = "WAIST", localeKey = "SLOT_WAIST" },
    { key = "LEGS", localeKey = "SLOT_LEGS" },
    { key = "FEET", localeKey = "SLOT_FEET" },
    { key = "FINGER", localeKey = "SLOT_FINGER" },
    { key = "TRINKET", localeKey = "SLOT_TRINKET" },
    { key = "MAIN_HAND", localeKey = "SLOT_MAIN_HAND" },
    { key = "OFF_HAND", localeKey = "SLOT_OFF_HAND" },
    { key = "RANGED", localeKey = "SLOT_RANGED" },
}

local refreshItemRows

local function getBackdropTemplate()
    return BackdropTemplateMixin and "BackdropTemplate" or nil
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

local function isKnownSlot(slotKey)
    for _, definition in ipairs(SLOT_DEFINITIONS) do
        if definition.key == slotKey then
            return true
        end
    end

    return false
end

local function collectGear(profile)
    local bySlot = {}
    local groupMaps = {}
    local uniqueItemCount = 0

    for _, definition in ipairs(SLOT_DEFINITIONS) do
        bySlot[definition.key] = {}
        groupMaps[definition.key] = {}
    end

    for _, list in ipairs(getSortedLists(profile)) do
        if list.enabled ~= false and type(list.entries) == "table" then
            for _, entry in ipairs(list.entries) do
                local itemID = type(entry) == "table" and Sx.Game.GetItemID(entry.itemID)
                local slot = type(entry) == "table" and entry.slot
                if itemID and isKnownSlot(slot) then
                    local group = groupMaps[slot][itemID]
                    if not group then
                        group = {
                            key = slot .. ":" .. itemID,
                            itemID = itemID,
                            slot = slot,
                            order = tonumber(entry.order) or 9999,
                            memberships = {},
                        }
                        groupMaps[slot][itemID] = group
                        bySlot[slot][#bySlot[slot] + 1] = group
                        uniqueItemCount = uniqueItemCount + 1
                    elseif tonumber(entry.order) and tonumber(entry.order) < group.order then
                        group.order = tonumber(entry.order)
                    end

                    group.memberships[#group.memberships + 1] = {
                        listId = list.id,
                        listName = list.name,
                        listColor = list.color,
                        entry = entry,
                    }
                end
            end
        end
    end

    for _, groups in pairs(bySlot) do
        table.sort(groups, function(left, right)
            if left.order == right.order then
                return left.itemID < right.itemID
            end
            return left.order < right.order
        end)
    end

    return bySlot, uniqueItemCount
end

local function getScrollAreaWidth(scroll, column, measuredWidth)
    local width = tonumber(measuredWidth) or 0
    if width <= 0 then
        width = scroll:GetWidth() or 0
    end
    if width <= 0 then
        width = (column:GetWidth() or 0) - 16
    end
    if width <= 0 then
        width = 140
    end

    return math.max(120, math.floor(width))
end

local function syncScrollAreaWidth(area, measuredWidth)
    local width = getScrollAreaWidth(area.scroll, area.column, measuredWidth)
    if area.width == width then
        return false
    end

    area.width = width
    area.content:SetWidth(width)
    return true
end

local function createScrollArea(column)
    local scroll = CreateFrame("ScrollFrame", nil, column)
    scroll:SetPoint("TOPLEFT", 8, -(tonumber(column.contentTopInset) or 44))
    scroll:SetPoint("BOTTOMRIGHT", -8, 8)
    scroll:EnableMouseWheel(true)

    local content = CreateFrame("Frame", nil, scroll)
    local width = getScrollAreaWidth(scroll, column)
    content:SetWidth(width)
    content:SetHeight(1)
    scroll:SetScrollChild(content)

    local area = {
        column = column,
        scroll = scroll,
        content = content,
        width = width,
    }

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, content:GetHeight() - self:GetHeight())
        local nextOffset = self:GetVerticalScroll() - delta * 42
        nextOffset = math.max(0, math.min(maximum, nextOffset))
        self:SetVerticalScroll(nextOffset)
    end)
    scroll:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
    end)

    scroll:SetScript("OnSizeChanged", function(_, measuredWidth)
        if not syncScrollAreaWidth(area, measuredWidth) then
            return
        end

        if GearView.view and not GearView.view.isRefreshing then
            GearView.OnSizeChanged()
        end
    end)

    return area
end

local function setContentHeight(area, height)
    height = math.max(1, height)
    area.content:SetHeight(height)

    local maximum = math.max(0, height - area.scroll:GetHeight())
    if area.scroll:GetVerticalScroll() > maximum then
        area.scroll:SetVerticalScroll(maximum)
    end
end

local function getFirstFilledSlot(bySlot)
    for _, definition in ipairs(SLOT_DEFINITIONS) do
        if #bySlot[definition.key] > 0 then
            return definition.key
        end
    end

    return nil
end

local function getOwnedGroupCount(groups)
    local ownedCount = 0
    for _, group in ipairs(groups or {}) do
        if Sx.Owned and Sx.Owned.IsOwned(group.itemID) then
            ownedCount = ownedCount + 1
        end
    end
    return ownedCount
end

local function getSlotRowHeight(view)
    local labelSize = Sx.DB.GetFontSize("slotLabels") or 14
    local configuredMinimum = labelSize + 8
    local availableHeight = view.slotArea.scroll:GetHeight() or 0
    if availableHeight <= 0 then
        return math.max(SLOT_ROW_DEFAULT_HEIGHT, configuredMinimum)
    end

    local gapsHeight = (#SLOT_DEFINITIONS - 1) * SLOT_ROW_GAP
    local rowHeight = (availableHeight - gapsHeight) / #SLOT_DEFINITIONS
    local minimum = math.max(SLOT_ROW_MIN_HEIGHT, configuredMinimum)
    local maximum = math.max(SLOT_ROW_MAX_HEIGHT, minimum)
    return math.max(minimum, math.min(maximum, rowHeight))
end

local function createSlotButton(view, index)
    local button = Widgets.CreateButton(
        view.slotArea.content,
        view.slotArea.width,
        SLOT_ROW_DEFAULT_HEIGHT,
        ""
    )
    button.label:ClearAllPoints()
    button.label:SetPoint("LEFT", 32, 0)
    button.label:SetPoint("RIGHT", -42, 0)
    button.label:SetJustifyH("LEFT")

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(21, 21)
    icon:SetPoint("LEFT", 4, 0)
    icon:SetTexture(DEFAULT_ITEM_ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon:Hide()
    button.icon = icon

    local count = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("RIGHT", -10, 0)
    count:SetTextColor(unpack(Theme.colors.muted))
    button.count = count
    button.slotIndex = index

    button:SetAction(function(self)
        view.selectedSlot = self.slotKey
        refreshItemRows(view, view.bySlot or {})
        for _, slotButton in ipairs(view.slotButtons) do
            local selected = slotButton.slotKey == view.selectedSlot
            slotButton:SetColors(
                selected and Theme.colors.rowHover or Theme.colors.row,
                selected and Theme.colors.gold or Theme.colors.borderMuted
            )
        end
    end)

    view.slotButtons[index] = button
    return button
end

local function refreshSlotRows(view, bySlot, uniqueItemCount)
    for _, button in ipairs(view.slotButtons) do
        button:Hide()
    end

    if uniqueItemCount == 0 then
        view.selectedSlot = nil
        view.leftColumn.empty:SetText(Sx.GetString("MAIN_NO_ENABLED_ITEMS"))
        view.leftColumn.empty:Show()
        view.slotArea.scroll:Hide()
        return
    end

    if not view.selectedSlot or not isKnownSlot(view.selectedSlot) then
        view.selectedSlot = getFirstFilledSlot(bySlot)
    end

    view.leftColumn.empty:Hide()
    view.slotArea.scroll:Show()

    local rowHeight = getSlotRowHeight(view)
    local iconSize = math.max(14, math.min(22, rowHeight - 5))
    local slotLabelSize = Sx.DB.GetFontSize("slotLabels") or 14
    local slotCountSize = slotLabelSize

    for index, definition in ipairs(SLOT_DEFINITIONS) do
        local button = view.slotButtons[index] or createSlotButton(view, index)
        local groups = bySlot[definition.key]
        local itemCount = #groups
        local ownedCount = getOwnedGroupCount(groups)
        local selected = definition.key == view.selectedSlot
        local firstGroup = groups[1]

        button:ClearAllPoints()
        button:SetPoint(
            "TOPLEFT",
            view.slotArea.content,
            "TOPLEFT",
            0,
            -((index - 1) * (rowHeight + SLOT_ROW_GAP))
        )
        button:SetWidth(view.slotArea.width)
        button:SetHeight(rowHeight)
        button.icon:SetSize(iconSize, iconSize)
        Widgets.SetFontSize(button.label, slotLabelSize)
        Widgets.SetFontSize(button.count, slotCountSize)
        local countInset = math.max(42, math.ceil(slotCountSize * 2.8))
        button.label:ClearAllPoints()
        button.label:SetPoint("LEFT", 32, 0)
        button.label:SetPoint("RIGHT", -countInset, 0)
        button:SetLabel(Sx.GetString(definition.localeKey))
        button.count:SetText(string.format("%d/%d", ownedCount, itemCount))
        local countColor = Theme.colors.muted
        if itemCount > 0 and ownedCount >= itemCount then
            countColor = Theme.colors.success
        elseif ownedCount > 0 then
            countColor = Theme.colors.gold
        end
        button.count:SetTextColor(unpack(countColor))
        if firstGroup then
            local itemInfo = Sx.Game.GetItemDisplayInfo(firstGroup.itemID)
            if not itemInfo
                and not view.failedItems[firstGroup.itemID]
                and not view.pendingItems[firstGroup.itemID] then
                view.pendingItems[firstGroup.itemID] = true
                Sx.Game.RequestItemData(firstGroup.itemID)
                itemInfo = Sx.Game.GetItemDisplayInfo(firstGroup.itemID)
            end
            button.icon:SetTexture(itemInfo and itemInfo.icon or DEFAULT_ITEM_ICON)
            button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            button.icon:Show()
        else
            local emptySlotTexture = Sx.Game.GetEmptyInventorySlotTexture(definition.key)
            button.icon:SetTexture(emptySlotTexture or DEFAULT_ITEM_ICON)
            button.icon:SetTexCoord(0, 1, 0, 1)
            button.icon:Show()
        end
        button.slotKey = definition.key
        button:SetEnabledState(true)
        button:SetAlpha((itemCount > 0 or selected) and 1 or 0.52)
        button:SetColors(
            selected and Theme.colors.rowHover or Theme.colors.row,
            selected and Theme.colors.gold or Theme.colors.borderMuted
        )
        button:Show()
    end

    setContentHeight(
        view.slotArea,
        #SLOT_DEFINITIONS * rowHeight + (#SLOT_DEFINITIONS - 1) * SLOT_ROW_GAP
    )
end

local function getRecommendationSortName(detail)
    local name = detail.importedName
    if (type(name) ~= "string" or name == "") and detail.itemID then
        name = Sx.Game.GetItemName(detail.itemID)
    end
    if (type(name) ~= "string" or name == "") and detail.spellID then
        local spellInfo = Sx.Game.GetSpellDisplayInfo(detail.spellID)
        name = spellInfo and spellInfo.name or nil
    end

    if type(name) ~= "string" or name == "" then
        name = tostring(detail.fallbackID or detail.itemID or detail.spellID or 0)
    end

    return string.lower(name)
end

local function getRecommendationKey(detail)
    if detail.kind == "GEM" then
        if detail.itemID then
            return "GEM:ITEM:" .. tostring(detail.itemID)
        end
    elseif detail.kind == "ENCHANT" then
        if detail.enchantID then
            return "ENCHANT:ENCHANT:" .. tostring(detail.enchantID)
        elseif detail.itemID then
            return "ENCHANT:ITEM:" .. tostring(detail.itemID)
        elseif detail.spellID then
            return "ENCHANT:SPELL:" .. tostring(detail.spellID)
        end
    end

    return (detail.kind or "UNKNOWN")
        .. ":NAME:"
        .. string.lower(tostring(detail.importedName or detail.fallbackID or "?"))
end

local function addRecommendationOccurrence(groups, order, detail, membership)
    local recommendationKey = getRecommendationKey(detail)
    local recommendation = groups[recommendationKey]
    if not recommendation then
        recommendation = {
            detail = detail,
            plans = {},
            planOrder = {},
            maxCount = 0,
        }
        groups[recommendationKey] = recommendation
        order[#order + 1] = recommendation
    end

    local entry = membership.entry or {}
    local planKey = tostring(membership.listId or membership.listName or "?")
        .. ":"
        .. tostring(entry.entryId or "?")
    local plan = recommendation.plans[planKey]
    if not plan then
        plan = {
            count = 0,
            listId = membership.listId,
            listName = membership.listName,
            color = membership.listColor,
        }
        recommendation.plans[planKey] = plan
        recommendation.planOrder[#recommendation.planOrder + 1] = plan
    end

    plan.count = plan.count + 1
    recommendation.maxCount = math.max(recommendation.maxCount, plan.count)
end

local function expandRecommendationGroups(groups)
    local details = {}

    for _, recommendation in ipairs(groups) do
        for occurrenceIndex = 1, recommendation.maxCount do
            local source = recommendation.detail
            local detail = {
                kind = source.kind,
                itemID = source.itemID,
                spellID = source.spellID,
                enchantID = source.enchantID,
                importedName = source.importedName,
                fallbackID = source.fallbackID,
                occurrenceIndex = occurrenceIndex,
                listColors = {},
            }
            local seenLists = {}

            for _, plan in ipairs(recommendation.planOrder) do
                local listKey = plan.listId or plan.listName or "?"
                if plan.count >= occurrenceIndex and not seenLists[listKey] then
                    seenLists[listKey] = true
                    detail.listColors[#detail.listColors + 1] = plan.color
                end
            end

            details[#details + 1] = detail
        end
    end

    return details
end

local function buildRecommendationDetails(group)
    local recommendationGroups = {}
    local recommendationOrder = {}

    for _, membership in ipairs(group.memberships) do
        local entry = membership.entry or {}

        if type(entry.gems) == "table" then
            for _, gem in ipairs(entry.gems) do
                if type(gem) == "table" then
                    addRecommendationOccurrence(recommendationGroups, recommendationOrder, {
                        kind = "GEM",
                        itemID = gem.itemID,
                        importedName = gem.importedName,
                        fallbackID = gem.itemID,
                    }, membership)
                end
            end
        end

        if type(entry.enchant) == "table" then
            local enchant = entry.enchant
            addRecommendationOccurrence(recommendationGroups, recommendationOrder, {
                kind = "ENCHANT",
                itemID = enchant.itemID,
                spellID = enchant.spellID,
                enchantID = enchant.enchantID,
                importedName = enchant.importedName,
                fallbackID = enchant.enchantID or enchant.spellID or enchant.itemID,
            }, membership)
        end
    end

    local details = expandRecommendationGroups(recommendationOrder)

    local kindOrder = {
        GEM = 1,
        ENCHANT = 2,
    }
    table.sort(details, function(left, right)
        local leftKind = kindOrder[left.kind] or 99
        local rightKind = kindOrder[right.kind] or 99
        if leftKind ~= rightKind then
            return leftKind < rightKind
        end

        local leftName = getRecommendationSortName(left)
        local rightName = getRecommendationSortName(right)
        if leftName ~= rightName then
            return leftName < rightName
        end

        return (left.fallbackID or 0) < (right.fallbackID or 0)
    end)

    return details
end

local function getUniqueListColors(group)
    local colors = {}
    local seen = {}

    for _, membership in ipairs(group.memberships) do
        local listId = membership.listId or membership.listName or "?"
        if not seen[listId] then
            seen[listId] = true
            colors[#colors + 1] = membership.listColor
        end
    end

    return colors
end

local function createEnhancementRow(row, index)
    local detailRow = CreateFrame("Frame", nil, row, getBackdropTemplate())
    detailRow:SetHeight(DETAIL_MIN_HEIGHT)
    detailRow:EnableMouse(true)
    Theme.ApplyBackdrop(detailRow, Theme.colors.panelAlt, Theme.colors.borderMuted)

    local enhancementStatus = Widgets.CreateOwnedStatus(detailRow)
    enhancementStatus:SetSize(DETAIL_STATUS_SIZE, DETAIL_STATUS_SIZE)
    enhancementStatus.icon:SetSize(DETAIL_STATUS_SIZE, DETAIL_STATUS_SIZE)
    enhancementStatus:SetPoint("LEFT", 8, 0)
    detailRow.enhancementStatus = enhancementStatus

    local icon = detailRow:CreateTexture(nil, "ARTWORK")
    icon:SetSize(34, 34)
    icon:SetPoint("LEFT", enhancementStatus, "RIGHT", 6, 0)
    icon:SetTexture(DEFAULT_ITEM_ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    detailRow.icon = icon

    local name = detailRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, 0)
    name:SetJustifyH("LEFT")
    if name.SetJustifyV then
        name:SetJustifyV("TOP")
    end
    if name.SetWordWrap then
        name:SetWordWrap(true)
    end
    local nameFont, _, nameFlags = name:GetFont()
    if nameFont then
        name:SetFont(nameFont, DETAIL_NAME_FONT_SIZE, nameFlags or "")
    end
    detailRow.name = name

    local listLabel = detailRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local metaFont, _, metaFlags = listLabel:GetFont()
    if metaFont then
        listLabel:SetFont(metaFont, DETAIL_META_FONT_SIZE, metaFlags or "")
    end
    listLabel:SetTextColor(unpack(Theme.colors.muted))
    listLabel:SetJustifyH("LEFT")
    detailRow.listLabel = listLabel

    detailRow.listMarkers = {}
    for markerIndex = 1, MAX_LIST_MARKERS do
        local marker = Theme.CreateSolidTexture(detailRow, "ARTWORK", Theme.colors.muted)
        marker:SetSize(8, 8)
        marker:Hide()
        detailRow.listMarkers[markerIndex] = marker
    end
    detailRow.detailIndex = index

    detailRow:SetScript("OnEnter", function(self)
        Theme.SetBackdropHovered(self, true)
        Theme.SetBackdropColors(self, Theme.colors.rowHover, Theme.colors.border)
        Sx.Game.ShowEnhancementTooltip(self, self.itemID, self.spellID)
    end)
    detailRow:SetScript("OnLeave", function(self)
        Theme.SetBackdropHovered(self, false)
        Theme.SetBackdropColors(self, Theme.colors.panelAlt, Theme.colors.borderMuted)
        Sx.Game.HideItemTooltip(self)
    end)
    detailRow:SetScript("OnHide", function(self)
        Sx.Game.HideItemTooltip(self)
    end)
    detailRow:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
    end)

    row.enhancementRows[index] = detailRow
    return detailRow
end

local function getEnhancementDisplay(view, detail)
    local name = detail.importedName
    local icon = detail.kind == "GEM" and DEFAULT_GEM_ICON or DEFAULT_ENCHANT_ICON

    if detail.itemID then
        local itemInfo = Sx.Game.GetItemDisplayInfo(detail.itemID)
        if not itemInfo
            and not view.failedItems[detail.itemID]
            and not view.pendingItems[detail.itemID] then
            view.pendingItems[detail.itemID] = true
            Sx.Game.RequestItemData(detail.itemID)
            itemInfo = Sx.Game.GetItemDisplayInfo(detail.itemID)
        end

        if itemInfo then
            name = name or itemInfo.name
            icon = itemInfo.icon or icon
            view.pendingItems[detail.itemID] = nil
            view.failedItems[detail.itemID] = nil
        end
    elseif detail.spellID then
        local spellInfo = Sx.Game.GetSpellDisplayInfo(detail.spellID)
        if spellInfo then
            name = name or spellInfo.name
            icon = spellInfo.icon or icon
        end
    end

    if type(name) ~= "string" or name == "" then
        name = string.format(
            Sx.GetString("MAIN_ENHANCEMENT_ID"),
            detail.fallbackID or detail.itemID or detail.spellID or 0
        )
    end

    if detail.kind == "ENCHANT" then
        name = string.gsub(name, "^Enchant%s+.-%s+%-%s+", "Enchant - ", 1)
    end

    return name, icon
end

local function refreshEnhancementRow(view, detailRow, detail, equippedState, yOffset)
    local name
    local icon = DEFAULT_ITEM_ICON

    name, icon = getEnhancementDisplay(view, detail)
    local formatKey = detail.kind == "GEM" and "MAIN_DETAIL_GEM" or "MAIN_DETAIL_ENCHANT"
    name = string.format(Sx.GetString(formatKey), name)

    detailRow:ClearAllPoints()
    detailRow:SetPoint("TOPLEFT", 8, -(ITEM_BASE_HEIGHT + yOffset))
    detailRow:SetWidth(view.itemArea.width - 16)
    detailRow.itemID = detail.itemID
    detailRow.spellID = detail.spellID
    detailRow.icon:SetTexture(icon)
    local maxNameWidth = math.max(60, view.itemArea.width - 110)
    detailRow.name:SetWidth(maxNameWidth)
    detailRow.name:SetText(name)
    detailRow.name:SetTextColor(unpack(Theme.colors.text))
    Widgets.RefreshEnhancementStatus(
        detailRow.enhancementStatus,
        Sx.Enhancements.GetRecommendationStatus(equippedState, detail)
    )
    detailRow:Show()

    local nameHeight = 13
    if detailRow.name.GetStringHeight then
        nameHeight = math.max(13, math.ceil(detailRow.name:GetStringHeight() or 13))
    end

    detailRow.listLabel:SetText(Sx.GetString("MAIN_ENHANCEMENT_LISTS"))
    local metaHeight = DETAIL_META_FONT_SIZE
    if detailRow.listLabel.GetStringHeight then
        metaHeight = math.max(
            DETAIL_META_FONT_SIZE,
            math.ceil(detailRow.listLabel:GetStringHeight() or DETAIL_META_FONT_SIZE)
        )
    end
    local textBlockHeight = nameHeight + 4 + metaHeight

    detailRow.name:ClearAllPoints()
    detailRow.name:SetPoint(
        "TOPLEFT",
        detailRow.icon,
        "RIGHT",
        6,
        math.floor(textBlockHeight / 2)
    )
    detailRow.listLabel:ClearAllPoints()
    detailRow.listLabel:SetPoint("TOPLEFT", detailRow.name, "BOTTOMLEFT", 0, -4)

    for markerIndex, marker in ipairs(detailRow.listMarkers) do
        local color = type(detail.listColors) == "table" and detail.listColors[markerIndex] or nil
        if type(color) == "table" then
            marker:ClearAllPoints()
            marker:SetPoint("LEFT", detailRow.listLabel, "RIGHT", 6 + (markerIndex - 1) * 12, 0)
            marker:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1, 1)
            marker:Show()
        else
            marker:Hide()
        end
    end
    local rowHeight = math.max(DETAIL_MIN_HEIGHT, textBlockHeight + 14)

    detailRow:SetHeight(rowHeight)
    Theme.SetBackdropHovered(detailRow, false)
    Theme.SetBackdropColors(detailRow, Theme.colors.panelAlt, Theme.colors.borderMuted)
    detailRow:Show()
    return rowHeight
end

local function setItemRowVisual(row, hovered)
    local selected = row.isExpanded == true
    Theme.SetBackdropHovered(row, hovered or selected)
    Theme.SetBackdropColors(
        row,
        (hovered or selected) and Theme.colors.rowHover or Theme.colors.row,
        selected and Theme.colors.gold or hovered and Theme.colors.border or Theme.colors.borderMuted
    )
end

local function createItemRow(view, index)
    local row = CreateFrame("Button", nil, view.itemArea.content, getBackdropTemplate())
    row:SetWidth(view.itemArea.width)
    row:SetHeight(ITEM_BASE_HEIGHT)
    row:EnableMouse(true)
    Theme.ApplyBackdrop(row, Theme.colors.row, Theme.colors.borderMuted)

    local ownedStatus = Widgets.CreateOwnedStatus(row)
    ownedStatus:SetSize(30, 30)
    ownedStatus.icon:SetSize(30, 30)
    ownedStatus:SetPoint("TOPLEFT", 8, -14)
    row.ownedStatus = ownedStatus

    local iconBorder = CreateFrame("Frame", nil, row, getBackdropTemplate())
    iconBorder:SetSize(44, 44)
    iconBorder:SetPoint("LEFT", ownedStatus, "RIGHT", 6, 0)
    Theme.ApplyBackdrop(iconBorder, { 0, 0, 0, 0 }, Theme.colors.borderMuted)
    row.iconBorder = iconBorder

    local icon = iconBorder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(38, 38)
    icon:SetPoint("CENTER")
    icon:SetTexture(DEFAULT_ITEM_ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.icon = icon

    local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", iconBorder, "RIGHT", 6, 17)
    name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -36, -12)
    name:SetJustifyH("LEFT")
    if name.SetWordWrap then
        name:SetWordWrap(false)
    end
    if name.SetMaxLines then
        name:SetMaxLines(1)
    end
    local itemNameFont, _, itemNameFlags = name:GetFont()
    if itemNameFont then
        name:SetFont(itemNameFont, ITEM_NAME_FONT_SIZE, itemNameFlags or "")
    end
    row.itemName = name

    local meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    meta:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -4)
    local itemMetaFont, _, itemMetaFlags = meta:GetFont()
    if itemMetaFont then
        meta:SetFont(itemMetaFont, ITEM_META_FONT_SIZE, itemMetaFlags or "")
    end
    meta:SetTextColor(unpack(Theme.colors.muted))
    row.meta = meta

    local expand = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    expand:SetPoint("TOPRIGHT", -12, -15)
    expand:SetTextColor(unpack(Theme.colors.gold))
    row.expand = expand

    row.markers = {}
    for markerIndex = 1, MAX_LIST_MARKERS do
        local marker = Theme.CreateSolidTexture(row, "ARTWORK", Theme.colors.muted)
        marker:SetSize(8, 8)
        marker:Hide()
        row.markers[markerIndex] = marker
    end

    row.enhancementRows = {}
    row.rowIndex = index

    row:SetScript("OnEnter", function(self)
        setItemRowVisual(self, true)
        Sx.Game.ShowItemTooltip(self, self.itemID)
    end)
    row:SetScript("OnLeave", function(self)
        setItemRowVisual(self, false)
        Sx.Game.HideItemTooltip(self)
    end)
    row:SetScript("OnHide", function(self)
        Sx.Game.HideItemTooltip(self)
    end)
    row:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
        if mouseButton ~= "LeftButton" or not self.groupKey or not self.canExpand then
            return
        end

        if view.expandedKey == self.groupKey then
            view.expandedKey = nil
        else
            view.expandedKey = self.groupKey
        end
        refreshItemRows(view, view.bySlot or {})
    end)

    view.itemRows[index] = row
    return row
end

local function refreshItemRow(view, row, group, yOffset)
    local itemInfo = Sx.Game.GetItemDisplayInfo(group.itemID)
    local itemName
    local icon = DEFAULT_ITEM_ICON
    local red, green, blue = unpack(Theme.colors.text)

    if not itemInfo
        and not view.failedItems[group.itemID]
        and not view.pendingItems[group.itemID] then
        view.pendingItems[group.itemID] = true
        Sx.Game.RequestItemData(group.itemID)
        itemInfo = Sx.Game.GetItemDisplayInfo(group.itemID)
    end

    if itemInfo then
        itemName = itemInfo.name
        icon = itemInfo.icon or icon
        red, green, blue = Sx.Game.GetItemQualityColor(itemInfo.quality)
        view.pendingItems[group.itemID] = nil
        view.failedItems[group.itemID] = nil
    elseif view.failedItems[group.itemID] then
        itemName = string.format(Sx.GetString("MAIN_ITEM_UNAVAILABLE"), group.itemID)
    else
        itemName = string.format(Sx.GetString("MAIN_ITEM_LOADING"), group.itemID)
    end

    local availableDetails = buildRecommendationDetails(group)
    local equippedState = Sx.Enhancements.GetEquippedState(group.slot, group.itemID)
    local canExpand = #availableDetails > 0
    if not canExpand and view.expandedKey == group.key then
        view.expandedKey = nil
    end
    local isExpanded = canExpand and view.expandedKey == group.key
    local details = isExpanded and availableDetails or {}

    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.itemArea.content, "TOPLEFT", 0, -yOffset)
    row:SetWidth(view.itemArea.width)
    row:SetHeight(ITEM_BASE_HEIGHT)
    row:Show()
    row.itemID = group.itemID
    row.groupKey = group.key
    row.canExpand = canExpand
    row.isExpanded = isExpanded
    row.icon:SetTexture(icon)
    Theme.SetBackdropColors(row.iconBorder, { 0, 0, 0, 0 }, { red, green, blue, 1 })
    Widgets.RefreshOwnedStatus(row.ownedStatus, group.itemID)
    local itemNameSize = Sx.DB.GetFontSize("itemNames") or ITEM_NAME_FONT_SIZE
    local itemMetaSize = math.max(8, itemNameSize - 2)
    local textBlockHeight = itemNameSize + 4 + itemMetaSize
    local textTopOffset = math.floor((ITEM_BASE_HEIGHT - textBlockHeight) / 2)
    Widgets.SetFontSize(row.itemName, itemNameSize)
    Widgets.SetFontSize(row.meta, itemMetaSize)
    row.itemName:ClearAllPoints()
    row.itemName:SetPoint(
        "TOPLEFT",
        row.iconBorder,
        "RIGHT",
        6,
        math.floor(textBlockHeight / 2)
    )
    row.itemName:SetPoint("TOPRIGHT", row, "TOPRIGHT", -36, -textTopOffset)
    row.meta:ClearAllPoints()
    row.meta:SetPoint("TOPLEFT", row.itemName, "BOTTOMLEFT", 0, -4)
    row.itemName:SetText(itemName)
    row.itemName:SetTextColor(red, green, blue)

    local uniqueColors = getUniqueListColors(group)
    row.meta:SetText(Sx.GetString("MAIN_ITEM_META"))
    row.expand:SetText(canExpand and (isExpanded and "-" or "+") or "")

    for markerIndex, marker in ipairs(row.markers) do
        local color = uniqueColors[markerIndex]
        if type(color) == "table" then
            marker:ClearAllPoints()
            marker:SetPoint("LEFT", row.meta, "RIGHT", 6 + (markerIndex - 1) * 12, 0)
            marker:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1, 1)
            marker:Show()
        else
            marker:Hide()
        end
    end

    for _, enhancementRow in ipairs(row.enhancementRows) do
        enhancementRow:Hide()
    end

    local detailOffset = 4
    for detailIndex, detailData in ipairs(details) do
        local enhancementRow = row.enhancementRows[detailIndex]
            or createEnhancementRow(row, detailIndex)
        local detailHeight = refreshEnhancementRow(
            view,
            enhancementRow,
            detailData,
            equippedState,
            detailOffset
        )
        detailOffset = detailOffset + detailHeight + DETAIL_ROW_GAP
    end

    local rowHeight = ITEM_BASE_HEIGHT
    if #details > 0 then
        rowHeight = rowHeight + detailOffset
    end
    row:SetHeight(rowHeight)

    setItemRowVisual(row, false)
    return rowHeight
end

refreshItemRows = function(view, bySlot)
    for _, row in ipairs(view.itemRows) do
        row:Hide()
    end

    local selectedSlot = view.selectedSlot
    local groups = selectedSlot and bySlot[selectedSlot] or nil
    local selectedDefinition
    for _, definition in ipairs(SLOT_DEFINITIONS) do
        if definition.key == selectedSlot then
            selectedDefinition = definition
            break
        end
    end

    if selectedDefinition then
        view.centerColumn.header:SetText(string.format(
            Sx.GetString("MAIN_ITEMS_FOR_SLOT"),
            Sx.GetString(selectedDefinition.localeKey)
        ))
    else
        view.centerColumn.header:SetText(Sx.GetString("MAIN_COLUMN_ITEMS"))
    end

    if not groups or #groups == 0 then
        view.centerColumn.empty:SetText(Sx.GetString("MAIN_EMPTY_ITEMS"))
        view.centerColumn.empty:Show()
        view.itemArea.scroll:Hide()
        return
    end

    view.centerColumn.empty:Hide()
    view.itemArea.scroll:Show()
    if view.lastRenderedSlot ~= selectedSlot then
        view.itemArea.scroll:SetVerticalScroll(0)
        view.lastRenderedSlot = selectedSlot
    end

    local yOffset = 0
    for index, group in ipairs(groups) do
        local row = view.itemRows[index] or createItemRow(view, index)
        local rowHeight = refreshItemRow(view, row, group, yOffset)
        yOffset = yOffset + rowHeight + ITEM_ROW_GAP
    end

    setContentHeight(view.itemArea, yOffset - ITEM_ROW_GAP)
end

function GearView.Create(leftColumn, centerColumn)
    if GearView.view then
        return true, nil
    end

    if not leftColumn or not centerColumn then
        return nil, "MAIN_WINDOW_FAILED"
    end

    GearView.view = {
        leftColumn = leftColumn,
        centerColumn = centerColumn,
        slotArea = createScrollArea(leftColumn),
        itemArea = createScrollArea(centerColumn),
        slotButtons = {},
        itemRows = {},
        pendingItems = {},
        failedItems = {},
    }

    return true, nil
end

function GearView.Refresh(profile)
    local view = GearView.view
    if not view or view.isRefreshing then
        return
    end

    view.isRefreshing = true
    syncScrollAreaWidth(view.slotArea)
    syncScrollAreaWidth(view.itemArea)
    local bySlot, uniqueItemCount = collectGear(profile)
    view.bySlot = bySlot
    view.uniqueItemCount = uniqueItemCount
    refreshSlotRows(view, bySlot, uniqueItemCount)
    refreshItemRows(view, bySlot)
    view.isRefreshing = false
end

function GearView.OnSizeChanged()
    local view = GearView.view
    if not view or view.isRefreshing or type(view.bySlot) ~= "table" then
        return
    end

    view.isRefreshing = true
    syncScrollAreaWidth(view.slotArea)
    syncScrollAreaWidth(view.itemArea)
    refreshSlotRows(view, view.bySlot, view.uniqueItemCount or 0)
    refreshItemRows(view, view.bySlot)
    view.isRefreshing = false
end

function GearView.OnItemDataReceived(itemID, success)
    local view = GearView.view
    itemID = Sx.Game.GetItemID(itemID)
    if not view or not itemID or not view.pendingItems[itemID] then
        return
    end

    view.pendingItems[itemID] = nil
    if success == false then
        view.failedItems[itemID] = true
    end

    local mainWindow = Sx.UI.MainWindow and Sx.UI.MainWindow.frame
    if mainWindow and mainWindow:IsShown() then
        local profile = Sx.Profiles.GetActive()
        GearView.Refresh(profile)
    end
end
