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
local DETAIL_MIN_HEIGHT = 48
local DETAIL_ROW_GAP = 4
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

local function createScrollArea(column)
    local scroll = CreateFrame("ScrollFrame", nil, column)
    scroll:SetPoint("TOPLEFT", 8, -(tonumber(column.contentTopInset) or 44))
    scroll:SetPoint("BOTTOMRIGHT", -8, 8)
    scroll:EnableMouseWheel(true)

    local content = CreateFrame("Frame", nil, scroll)
    local width = math.max(120, math.floor((column:GetWidth() or 140) - 18))
    content:SetWidth(width)
    content:SetHeight(1)
    scroll:SetScrollChild(content)

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, content:GetHeight() - self:GetHeight())
        local nextOffset = self:GetVerticalScroll() - delta * 42
        nextOffset = math.max(0, math.min(maximum, nextOffset))
        self:SetVerticalScroll(nextOffset)
    end)

    return {
        scroll = scroll,
        content = content,
        width = width,
    }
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

local function getSlotRowHeight(view)
    local availableHeight = view.slotArea.scroll:GetHeight() or 0
    if availableHeight <= 0 then
        return SLOT_ROW_DEFAULT_HEIGHT
    end

    local gapsHeight = (#SLOT_DEFINITIONS - 1) * SLOT_ROW_GAP
    local rowHeight = (availableHeight - gapsHeight) / #SLOT_DEFINITIONS
    return math.max(SLOT_ROW_MIN_HEIGHT, math.min(SLOT_ROW_MAX_HEIGHT, rowHeight))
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

    for index, definition in ipairs(SLOT_DEFINITIONS) do
        local button = view.slotButtons[index] or createSlotButton(view, index)
        local groups = bySlot[definition.key]
        local itemCount = #groups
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
        button:SetLabel(Sx.GetString(definition.localeKey))
        button.count:SetText(tostring(itemCount))
        button.count:SetTextColor(unpack(itemCount > 0 and Theme.colors.gold or Theme.colors.muted))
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
            button.icon:Show()
        else
            button.icon:Hide()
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

local function buildRecommendationDetails(group)
    local details = {}

    for _, membership in ipairs(group.memberships) do
        local entry = membership.entry or {}

        if type(entry.gems) == "table" then
            for _, gem in ipairs(entry.gems) do
                if type(gem) == "table" then
                    details[#details + 1] = {
                        kind = "GEM",
                        itemID = gem.itemID,
                        importedName = gem.importedName,
                        fallbackID = gem.itemID,
                        listId = membership.listId,
                        listName = membership.listName,
                        color = membership.listColor,
                    }
                end
            end
        end

        if type(entry.enchant) == "table" then
            local enchant = entry.enchant
            details[#details + 1] = {
                kind = "ENCHANT",
                itemID = enchant.itemID,
                spellID = enchant.spellID,
                importedName = enchant.importedName,
                fallbackID = enchant.enchantID or enchant.spellID or enchant.itemID,
                listId = membership.listId,
                listName = membership.listName,
                color = membership.listColor,
            }
        end
    end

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

    local marker = Theme.CreateSolidTexture(detailRow, "ARTWORK", Theme.colors.muted)
    marker:SetSize(10, 10)
    marker:SetPoint("LEFT", 10, 0)
    detailRow.marker = marker

    local icon = detailRow:CreateTexture(nil, "ARTWORK")
    icon:SetSize(34, 34)
    icon:SetPoint("TOPLEFT", 28, -7)
    icon:SetTexture(DEFAULT_ITEM_ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    detailRow.icon = icon

    local name = detailRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 72, -6)
    name:SetJustifyH("LEFT")
    if name.SetJustifyV then
        name:SetJustifyV("TOP")
    end
    if name.SetWordWrap then
        name:SetWordWrap(true)
    end
    detailRow.name = name

    local listName = detailRow:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    listName:SetJustifyH("LEFT")
    if listName.SetJustifyV then
        listName:SetJustifyV("TOP")
    end
    if listName.SetWordWrap then
        listName:SetWordWrap(true)
    end
    detailRow.listName = listName
    detailRow.detailIndex = index

    detailRow:SetScript("OnEnter", function(self)
        Theme.SetBackdropColors(self, Theme.colors.rowHover, Theme.colors.border)
        Sx.Game.ShowEnhancementTooltip(self, self.itemID, self.spellID)
    end)
    detailRow:SetScript("OnLeave", function(self)
        Theme.SetBackdropColors(self, Theme.colors.panelAlt, Theme.colors.borderMuted)
        Sx.Game.HideItemTooltip(self)
    end)
    detailRow:SetScript("OnHide", function(self)
        Sx.Game.HideItemTooltip(self)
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

local function refreshEnhancementRow(view, detailRow, detail, yOffset)
    local color = type(detail.color) == "table" and detail.color or Theme.colors.text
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
    detailRow.marker:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1, 1)
    detailRow.icon:SetTexture(icon)
    detailRow.name:SetWidth(view.itemArea.width - 100)
    detailRow.name:SetText(name)
    detailRow.name:SetTextColor(unpack(Theme.colors.text))
    detailRow:Show()

    local nameHeight = 13
    if detailRow.name.GetStringHeight then
        nameHeight = math.max(13, math.ceil(detailRow.name:GetStringHeight() or 13))
    end
    detailRow.listName:ClearAllPoints()
    detailRow.listName:SetPoint("TOPLEFT", 72, -(9 + nameHeight))
    detailRow.listName:SetWidth(view.itemArea.width - 100)
    detailRow.listName:SetText(detail.listName or detail.listId or "?")
    detailRow.listName:SetTextColor(color[1] or 1, color[2] or 1, color[3] or 1)
    local listHeight = 11
    if detailRow.listName.GetStringHeight then
        listHeight = math.max(11, math.ceil(detailRow.listName:GetStringHeight() or 11))
    end
    local rowHeight = math.max(DETAIL_MIN_HEIGHT, 16 + nameHeight + listHeight)

    detailRow:SetHeight(rowHeight)
    Theme.SetBackdropColors(detailRow, Theme.colors.panelAlt, Theme.colors.borderMuted)
    detailRow:Show()
    return rowHeight
end

local function setItemRowVisual(row, hovered)
    local selected = row.isExpanded == true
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

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(42, 42)
    icon:SetPoint("TOPLEFT", 8, -8)
    icon:SetTexture(DEFAULT_ITEM_ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.icon = icon

    local name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", 58, -9)
    name:SetPoint("TOPRIGHT", -36, -9)
    name:SetJustifyH("LEFT")
    if name.SetWordWrap then
        name:SetWordWrap(false)
    end
    if name.SetMaxLines then
        name:SetMaxLines(1)
    end
    row.itemName = name

    local meta = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    meta:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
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
    row.itemName:SetText(itemName)
    row.itemName:SetTextColor(red, green, blue)

    local uniqueColors = getUniqueListColors(group)
    row.meta:SetText(string.format(
        Sx.GetString("MAIN_ITEM_META"),
        group.itemID
    ))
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
    local bySlot, uniqueItemCount = collectGear(profile)
    view.bySlot = bySlot
    refreshSlotRows(view, bySlot, uniqueItemCount)
    refreshItemRows(view, bySlot)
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
