local _, Sx = ...

Sx.UI = Sx.UI or {}
Sx.UI.BossView = Sx.UI.BossView or {}

local BossView = Sx.UI.BossView
local Widgets = Sx.UI.Widgets
local Theme = Sx.Theme

local INSTANCE_ROW_HEIGHT = 34
local BOSS_ROW_HEIGHT = 32
local ITEM_ROW_HEIGHT = 58
local ITEM_NAME_FONT_SIZE = 16
local ITEM_META_FONT_SIZE = 14
local ROW_GAP = 4
local MAX_LIST_MARKERS = 6
local DEFAULT_ITEM_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local BOSS_ICON = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"

local function getSourceFontSize()
    return Sx.DB.GetFontSize("sourceNames") or 14
end

local function getSectionRowHeight()
    return math.max(INSTANCE_ROW_HEIGHT, getSourceFontSize() + 16)
end

local function getBossRowHeight()
    return math.max(BOSS_ROW_HEIGHT, getSourceFontSize() + 14)
end

local SLOT_LOCALE_KEYS = {
    HEAD = "SLOT_HEAD",
    NECK = "SLOT_NECK",
    SHOULDER = "SLOT_SHOULDER",
    BACK = "SLOT_BACK",
    CHEST = "SLOT_CHEST",
    WRIST = "SLOT_WRIST",
    HANDS = "SLOT_HANDS",
    WAIST = "SLOT_WAIST",
    LEGS = "SLOT_LEGS",
    FEET = "SLOT_FEET",
    FINGER = "SLOT_FINGER",
    TRINKET = "SLOT_TRINKET",
    MAIN_HAND = "SLOT_MAIN_HAND",
    OFF_HAND = "SLOT_OFF_HAND",
    RANGED = "SLOT_RANGED",
}

local OTHER_TYPE_ORDER = {
    "CRAFT",
    "QUEST",
    "VENDOR",
    "REPUTATION",
    "PVP",
    "OTHER",
    "UNKNOWN",
}

local OTHER_TYPE_LOCALE_KEYS = {
    UNKNOWN = "MAIN_SOURCE_UNKNOWN",
    CRAFT = "MAIN_SOURCE_CRAFT",
    QUEST = "MAIN_SOURCE_QUEST",
    VENDOR = "MAIN_SOURCE_VENDOR",
    REPUTATION = "MAIN_SOURCE_REPUTATION",
    PVP = "MAIN_SOURCE_PVP",
    OTHER = "MAIN_SOURCE_OTHER",
}

local refreshRows

local function getScrollAreaWidth(scroll, column, measuredWidth)
    local width = tonumber(measuredWidth) or 0
    if width <= 0 then
        width = scroll:GetWidth() or 0
    end
    if width <= 0 then
        width = (column:GetWidth() or 0) - 16
    end
    if width <= 0 then
        width = 260
    end

    return math.max(180, math.floor(width))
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

local function getBackdropTemplate()
    return BackdropTemplateMixin and "BackdropTemplate" or nil
end

local function createCountBadge(parent)
    local badge = CreateFrame("Frame", nil, parent, getBackdropTemplate())
    badge:SetSize(44, 24)
    badge:SetPoint("RIGHT", -6, 0)
    Theme.ApplyBackdrop(badge, Theme.colors.panelAlt, Theme.colors.borderMuted)

    local count = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("CENTER")
    badge.count = count
    return badge, count
end

local function getOwnedCount(remainingCount, totalCount)
    local remaining = math.max(0, tonumber(remainingCount) or 0)
    local total = math.max(0, tonumber(totalCount) or 0)
    return math.max(0, total - math.min(total, remaining)), total
end

local function getProgressColor(ownedCount, totalCount)
    if totalCount > 0 and ownedCount >= totalCount then
        return Theme.colors.success
    end
    if ownedCount > 0 then
        return Theme.colors.gold
    end
    return Theme.colors.muted
end

local function refreshCountBadge(row, remainingCount, totalCount, fontSize)
    local ownedCount, total = getOwnedCount(remainingCount, totalCount)
    local badgeWidth = math.max(44, math.ceil((fontSize or 14) * 3.1))
    row.countBadge:SetWidth(badgeWidth)
    row.countBadge:SetHeight(math.max(24, (fontSize or 14) + 8))
    Widgets.SetFontSize(row.count, fontSize or 14)
    row.count:SetText(string.format("%d/%d", ownedCount, total))
    row.count:SetTextColor(unpack(getProgressColor(ownedCount, total)))
    return badgeWidth
end

local function createScrollArea(column)
    local scroll = CreateFrame("ScrollFrame", nil, column)
    scroll:SetPoint("TOPLEFT", 8, -44)
    scroll:SetPoint("BOTTOMRIGHT", -8, 8)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseDown", function(_, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
    end)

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

    scroll:SetScript("OnSizeChanged", function(_, measuredWidth)
        if not syncScrollAreaWidth(area, measuredWidth) then
            return
        end

        local view = BossView.view
        if view and view.area == area and not view.isRefreshing then
            view.isRefreshing = true
            refreshRows(view)
            view.isRefreshing = false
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

local function groupMemberships(memberships)
    local groups = {}
    local byItemID = {}

    for _, membership in ipairs(memberships or {}) do
        local itemID = type(membership) == "table" and membership.itemID or nil
        if type(itemID) == "number" then
            local group = byItemID[itemID]
            if not group then
                group = {
                    itemID = itemID,
                    membership = membership,
                    memberships = {},
                    listColors = {},
                    seenLists = {},
                }
                byItemID[itemID] = group
                groups[#groups + 1] = group
            end

            group.memberships[#group.memberships + 1] = membership
            local listKey = membership.listId or membership.listName or "?"
            if not group.seenLists[listKey] then
                group.seenLists[listKey] = true
                group.listColors[#group.listColors + 1] = membership.listColor
            end
        end
    end

    return groups
end

local function getNeedGroups(need)
    if type(need) ~= "table" or type(need.memberships) ~= "table" then
        return {}
    end

    return groupMemberships(need.memberships)
end

local function getNeedCounts(need)
    if type(need) ~= "table" then
        return 0, 0
    end

    if type(need.memberships) ~= "table" then
        local count = tonumber(need.count) or 0
        return count, count
    end

    local groups = getNeedGroups(need)
    local remaining = 0
    for _, group in ipairs(groups) do
        if not (Sx.Owned and Sx.Owned.IsOwned(group.itemID)) then
            remaining = remaining + 1
        end
    end

    return remaining, #groups
end

local function getInstanceNeedCounts(instanceKey, instance)
    local remaining = 0
    local total = 0

    for _, boss in ipairs(instance.bosses) do
        local need = Sx.Index.GetBossNeed(instanceKey, boss.key)
        local bossRemaining, bossTotal = getNeedCounts(need)
        remaining = remaining + bossRemaining
        total = total + bossTotal
    end

    return remaining, total
end

local function collectInstanceSections()
    local sections = {}
    local instances = Sx.Sources.GetInstances() or {}

    for _, record in ipairs(instances) do
        local count, totalCount = getInstanceNeedCounts(record.key, record.data)
        if totalCount > 0 then
            sections[#sections + 1] = {
                key = record.key,
                instance = record.data,
                count = count,
                totalCount = totalCount,
            }
        end
    end

    return sections
end

local function getOtherSectionLabel(sourceType)
    local localeKey = OTHER_TYPE_LOCALE_KEYS[sourceType]
    if localeKey then
        return Sx.GetString(localeKey)
    end
    return sourceType or Sx.GetString("MAIN_SOURCE_UNKNOWN")
end

local function collectOtherSections()
    local sections = {}
    local otherNeeds = Sx.Index.GetOtherNeeds() or {}
    local consumedTypes = {}

    local function addSection(sourceType)
        local typeNeeds = otherNeeds[sourceType]
        if type(typeNeeds) ~= "table" then
            return
        end

        local needRecords = {}
        local total = 0
        local totalCount = 0
        for signature, need in pairs(typeNeeds) do
            if type(need) == "table" and type(need.memberships) == "table" then
                local remainingCount, needTotalCount = getNeedCounts(need)
                needRecords[#needRecords + 1] = {
                    signature = signature,
                    source = need.source,
                    groups = getNeedGroups(need),
                }
                total = total + remainingCount
                totalCount = totalCount + needTotalCount
            end
        end

        if totalCount == 0 then
            return
        end

        table.sort(needRecords, function(left, right)
            return left.signature < right.signature
        end)
        sections[#sections + 1] = {
            key = sourceType,
            label = getOtherSectionLabel(sourceType),
            count = total,
            totalCount = totalCount,
            needs = needRecords,
        }
        consumedTypes[sourceType] = true
    end

    for _, sourceType in ipairs(OTHER_TYPE_ORDER) do
        addSection(sourceType)
    end

    local remainingTypes = {}
    for sourceType in pairs(otherNeeds) do
        if not consumedTypes[sourceType] then
            remainingTypes[#remainingTypes + 1] = sourceType
        end
    end
    table.sort(remainingTypes)
    for _, sourceType in ipairs(remainingTypes) do
        addSection(sourceType)
    end

    return sections
end

local function setSectionVisual(row, hovered)
    local needed = (row.needCount or 0) > 0
    local background = needed and Theme.colors.row or Theme.colors.panelAlt
    local border = needed and Theme.colors.border or Theme.colors.borderMuted
    if hovered then
        background = Theme.colors.rowHover
        border = Theme.colors.gold
    end
    Theme.SetBackdropHovered(row, hovered)
    Theme.SetBackdropColors(
        row,
        background,
        border
    )
    Theme.SetBackdropColors(row.countBadge, background, border)
end

local function createSectionRow(view, index)
    local row = CreateFrame("Button", nil, view.area.content, getBackdropTemplate())
    row:SetHeight(INSTANCE_ROW_HEIGHT)
    row:EnableMouse(true)
    Theme.ApplyBackdrop(row, Theme.colors.row, Theme.colors.borderMuted)

    local arrow = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    arrow:SetPoint("LEFT", 10, 0)
    arrow:SetWidth(16)
    arrow:SetTextColor(unpack(Theme.colors.gold))
    row.arrow = arrow

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", 32, 0)
    label:SetPoint("RIGHT", -42, 0)
    label:SetJustifyH("LEFT")
    if label.SetWordWrap then
        label:SetWordWrap(false)
    end
    if label.SetMaxLines then
        label:SetMaxLines(1)
    end
    row.label = label

    local countBadge, count = createCountBadge(row)
    count:SetTextColor(unpack(Theme.colors.gold))
    row.countBadge = countBadge
    row.count = count

    row:SetScript("OnEnter", function(self)
        setSectionVisual(self, true)
        Widgets.ShowTextTooltip(self, self.fullLabel, "ANCHOR_LEFT")
    end)
    row:SetScript("OnLeave", function(self)
        setSectionVisual(self, false)
        Widgets.HideTextTooltip()
    end)
    row:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
        if mouseButton ~= "LeftButton" or not self.sectionKey then
            return
        end

        if self.sectionKind == "INSTANCE" then
            view.expandedInstances[self.sectionKey] = not view.expandedInstances[self.sectionKey]
        else
            view.expandedOther[self.sectionKey] = not view.expandedOther[self.sectionKey]
        end
        refreshRows(view)
    end)

    view.sectionRows[index] = row
    return row
end

local function refreshSectionRow(view, row, section, sectionKind, yOffset)
    local expanded = sectionKind == "INSTANCE"
        and view.expandedInstances[section.key]
        or view.expandedOther[section.key]

    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.area.content, "TOPLEFT", 0, -yOffset)
    row:SetPoint("TOPRIGHT", view.area.content, "TOPRIGHT", 0, -yOffset)
    row:SetHeight(getSectionRowHeight())
    row.sectionKey = section.key
    row.sectionKind = sectionKind
    row.needCount = section.count or 0
    row.targetCount = section.totalCount or 0
    row.arrow:SetText(expanded and "v" or ">")
    local color = row.needCount > 0 and Theme.colors.gold or Theme.colors.muted
    row.arrow:SetTextColor(unpack(color))
    local fullLabel = sectionKind == "INSTANCE"
        and (Sx.Sources.GetLocalizedName(section.instance) or section.key)
        or section.label
    row.fullLabel = fullLabel
    local sourceFontSize = getSourceFontSize()
    local badgeWidth = refreshCountBadge(row, row.needCount, row.targetCount, sourceFontSize)
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", 32, 0)
    row.label:SetPoint("RIGHT", -(badgeWidth + 12), 0)
    Widgets.SetFontSize(row.label, sourceFontSize)
    row.label:SetText(fullLabel)
    row.label:SetTextColor(unpack(row.needCount > 0 and Theme.colors.text or Theme.colors.muted))
    setSectionVisual(row, false)
    row:Show()
end

local function setBossRowVisual(row, hovered)
    local needed = (row.needCount or 0) > 0
    local expanded = row.isExpanded == true
    local background = needed and Theme.colors.row or Theme.colors.panelAlt
    local border = needed and Theme.colors.border or Theme.colors.borderMuted

    if hovered and (row.targetCount or 0) > 0 then
        background = Theme.colors.rowHover
        border = Theme.colors.gold
    elseif expanded and needed then
        background = Theme.colors.rowActive
        border = Theme.colors.gold
    end

    Theme.SetBackdropHovered(row, hovered)
    Theme.SetBackdropColors(row, background, border)
    Theme.SetBackdropColors(row.countBadge, background, border)
end

local function createBossRow(view, index)
    local row = CreateFrame("Button", nil, view.area.content, getBackdropTemplate())
    row:SetHeight(BOSS_ROW_HEIGHT)
    row:EnableMouse(true)
    Theme.ApplyBackdrop(row, Theme.colors.panelAlt, Theme.colors.borderMuted)

    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(15, 15)
    icon:SetPoint("LEFT", 8, 0)
    icon:SetTexture(BOSS_ICON)
    row.icon = icon

    local expand = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    expand:SetPoint("LEFT", icon, "RIGHT", 3, 0)
    expand:SetWidth(12)
    row.expand = expand

    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", expand, "RIGHT", 3, 0)
    label:SetPoint("RIGHT", -42, 0)
    label:SetJustifyH("LEFT")
    if label.SetWordWrap then
        label:SetWordWrap(false)
    end
    if label.SetMaxLines then
        label:SetMaxLines(1)
    end
    row.label = label

    local countBadge, count = createCountBadge(row)
    row.countBadge = countBadge
    row.count = count

    row:SetScript("OnEnter", function(self)
        setBossRowVisual(self, true)
        Widgets.ShowTextTooltip(self, self.fullLabel, "ANCHOR_LEFT")
    end)
    row:SetScript("OnLeave", function(self)
        setBossRowVisual(self, false)
        Widgets.HideTextTooltip()
    end)
    row:SetScript("OnMouseDown", function(self, mouseButton)
        if mouseButton == "LeftButton" and Sx.UI.ListSelector then
            Sx.UI.ListSelector.Hide()
        end
        if mouseButton ~= "LeftButton" or not self.bossStateKey or (self.targetCount or 0) == 0 then
            return
        end

        view.expandedBosses[self.bossStateKey] = not view.expandedBosses[self.bossStateKey]
        refreshRows(view)
    end)

    view.bossRows[index] = row
    return row
end

local function refreshBossRow(view, row, instanceKey, boss, need, yOffset)
    local needCount, targetCount = getNeedCounts(need)
    local stateKey = instanceKey .. "\031" .. boss.key
    local expanded = targetCount > 0 and view.expandedBosses[stateKey] == true
    local color = needCount > 0 and Theme.colors.gold or Theme.colors.muted

    if targetCount == 0 then
        view.expandedBosses[stateKey] = nil
    end

    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.area.content, "TOPLEFT", 10, -yOffset)
    row:SetPoint("TOPRIGHT", view.area.content, "TOPRIGHT", 0, -yOffset)
    row:SetHeight(getBossRowHeight())
    row.instanceKey = instanceKey
    row.bossKey = boss.key
    row.bossStateKey = stateKey
    row.needCount = needCount
    row.targetCount = targetCount
    row.isExpanded = expanded
    local sourceFontSize = getSourceFontSize()
    local badgeWidth = refreshCountBadge(row, needCount, targetCount, sourceFontSize)
    local bossIconSize = math.max(12, math.min(30, sourceFontSize + 2))
    row.icon:SetSize(bossIconSize, bossIconSize)
    row.icon:SetVertexColor(color[1], color[2], color[3], needCount > 0 and 1 or 0.55)
    row.expand:SetText(targetCount > 0 and (expanded and "v" or ">") or "")
    row.expand:SetTextColor(unpack(color))
    row.fullLabel = Sx.Sources.GetLocalizedName(boss) or boss.key
    row.label:ClearAllPoints()
    row.label:SetPoint("LEFT", row.expand, "RIGHT", 3, 0)
    row.label:SetPoint("RIGHT", -(badgeWidth + 12), 0)
    Widgets.SetFontSize(row.label, sourceFontSize)
    row.label:SetText(row.fullLabel)
    row.label:SetTextColor(unpack(color))
    setBossRowVisual(row, false)
    row:Show()

    return expanded, stateKey
end

local function getMembershipMeta(membership, source)
    local values = {}
    local slotLocaleKey = SLOT_LOCALE_KEYS[membership.slot]
    if slotLocaleKey then
        values[#values + 1] = Sx.GetString(slotLocaleKey)
    end
    if source and source.name then
        values[#values + 1] = source.name
    elseif source and source.profession then
        values[#values + 1] = source.profession
    end

    values[#values + 1] = Sx.GetString("MAIN_ENHANCEMENT_LISTS")
    return table.concat(values, " • ")
end

local function setItemRowVisual(row, hovered)
    local background = row.isOwned and Theme.colors.panelAlt or Theme.colors.row
    local border = Theme.colors.borderMuted
    if hovered then
        background = Theme.colors.rowHover
        border = Theme.colors.gold
    end
    Theme.SetBackdropHovered(row, hovered)
    Theme.SetBackdropColors(
        row,
        background,
        border
    )
end

local function createItemRow(view, index)
    local row = CreateFrame("Button", nil, view.area.content, getBackdropTemplate())
    row:SetHeight(ITEM_ROW_HEIGHT)
    row:EnableMouse(true)
    Theme.ApplyBackdrop(row, Theme.colors.row, Theme.colors.borderMuted)

    local ownedStatus = Widgets.CreateOwnedStatus(row)
    ownedStatus:SetSize(30, 30)
    ownedStatus.icon:SetSize(30, 30)
    ownedStatus:SetPoint("LEFT", 18, 0)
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
    name:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -12)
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
    meta:SetJustifyH("LEFT")
    meta:SetTextColor(unpack(Theme.colors.muted))
    if meta.SetWordWrap then
        meta:SetWordWrap(false)
    end
    if meta.SetMaxLines then
        meta:SetMaxLines(1)
    end
    local itemMetaFont, _, itemMetaFlags = meta:GetFont()
    if itemMetaFont then
        meta:SetFont(itemMetaFont, ITEM_META_FONT_SIZE, itemMetaFlags or "")
    end
    row.meta = meta

    row.listMarkers = {}
    for markerIndex = 1, MAX_LIST_MARKERS do
        local marker = Theme.CreateSolidTexture(row, "ARTWORK", Theme.colors.muted)
        marker:SetSize(8, 8)
        marker:Hide()
        row.listMarkers[markerIndex] = marker
    end

    row:SetScript("OnEnter", function(self)
        setItemRowVisual(self, true)
        Sx.Game.ShowItemTooltip(self, self.itemID, "ANCHOR_LEFT")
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
        if mouseButton ~= "LeftButton" or not self.itemID then
            return
        end

        local itemLink = Sx.Game.GetItemLink(self.itemID)
        if itemLink then
            Sx.Game.HandleModifiedItemClick(itemLink)
        else
            Sx.Game.RequestItemData(self.itemID)
        end
    end)

    view.itemRows[index] = row
    return row
end

local function refreshItemRow(view, row, group, source, yOffset)
    local membership = group.membership
    local itemID = membership.itemID
    local itemInfo = Sx.Game.GetItemDisplayInfo(itemID)
    local itemName
    local icon = DEFAULT_ITEM_ICON
    local red, green, blue = unpack(Theme.colors.text)

    if not itemInfo and not view.failedItems[itemID] and not view.pendingItems[itemID] then
        view.pendingItems[itemID] = true
        Sx.Game.RequestItemData(itemID)
        itemInfo = Sx.Game.GetItemDisplayInfo(itemID)
    end

    if itemInfo then
        itemName = itemInfo.name
        icon = itemInfo.icon or icon
        red, green, blue = Sx.Game.GetItemQualityColor(itemInfo.quality)
        view.pendingItems[itemID] = nil
        view.failedItems[itemID] = nil
    elseif view.failedItems[itemID] then
        itemName = string.format(Sx.GetString("MAIN_ITEM_UNAVAILABLE"), itemID)
    else
        itemName = string.format(Sx.GetString("MAIN_ITEM_LOADING"), itemID)
    end

    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", view.area.content, "TOPLEFT", 26, -yOffset)
    row:SetPoint("TOPRIGHT", view.area.content, "TOPRIGHT", 0, -yOffset)
    row.itemID = itemID
    row.icon:SetTexture(icon)
    Theme.SetBackdropColors(row.iconBorder, { 0, 0, 0, 0 }, { red, green, blue, 1 })
    Widgets.RefreshOwnedStatus(row.ownedStatus, itemID)
    local itemNameSize = Sx.DB.GetFontSize("itemNames") or ITEM_NAME_FONT_SIZE
    local itemMetaSize = math.max(8, itemNameSize - 2)
    local textBlockHeight = itemNameSize + 4 + itemMetaSize
    local textTopOffset = math.floor((ITEM_ROW_HEIGHT - textBlockHeight) / 2)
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
    row.itemName:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -textTopOffset)
    row.meta:ClearAllPoints()
    row.meta:SetPoint("TOPLEFT", row.itemName, "BOTTOMLEFT", 0, -4)
    local isOwned = Sx.Owned and Sx.Owned.IsOwned(itemID) == true
    row.isOwned = isOwned
    if row.icon.SetDesaturated then
        row.icon:SetDesaturated(isOwned)
    end
    row.icon:SetAlpha(isOwned and 0.45 or 1)
    row.iconBorder:SetAlpha(isOwned and 0.45 or 1)
    row.itemName:SetText(itemName)
    if isOwned then
        row.itemName:SetTextColor(unpack(Theme.colors.muted))
    else
        row.itemName:SetTextColor(red, green, blue)
    end
    row.meta:SetText(getMembershipMeta(membership, source))
    row.meta:SetAlpha(isOwned and 0.55 or 1)
    for markerIndex, marker in ipairs(row.listMarkers) do
        local listColor = group.listColors[markerIndex]
        if type(listColor) == "table" then
            marker:ClearAllPoints()
            marker:SetPoint("LEFT", row.meta, "RIGHT", 6 + (markerIndex - 1) * 12, 0)
            marker:SetVertexColor(
                listColor[1] or 1,
                listColor[2] or 1,
                listColor[3] or 1,
                isOwned and 0.4 or 1
            )
            marker:Show()
        else
            marker:Hide()
        end
    end
    setItemRowVisual(row, false)
    row:Show()
end

local function renderOtherItems(view, section, yOffset, itemIndex)
    for _, needRecord in ipairs(section.needs) do
        for _, group in ipairs(needRecord.groups) do
            local row = view.itemRows[itemIndex] or createItemRow(view, itemIndex)
            refreshItemRow(view, row, group, needRecord.source, yOffset)
            yOffset = yOffset + ITEM_ROW_HEIGHT + ROW_GAP
            itemIndex = itemIndex + 1
        end
    end

    return yOffset, itemIndex
end

refreshRows = function(view)
    syncScrollAreaWidth(view.area)

    for _, row in ipairs(view.sectionRows) do
        row:Hide()
    end
    for _, row in ipairs(view.bossRows) do
        row:Hide()
    end
    for _, row in ipairs(view.itemRows) do
        row:Hide()
    end

    local instanceSections = collectInstanceSections()
    local otherSections = collectOtherSections()
    if #instanceSections == 0 and #otherSections == 0 then
        view.column.empty:SetText(Sx.GetString("MAIN_EMPTY_SOURCES"))
        view.column.empty:Show()
        view.area.scroll:Hide()
        return
    end

    if not view.expansionInitialized then
        if instanceSections[1] then
            view.expandedInstances[instanceSections[1].key] = true
        elseif otherSections[1] then
            view.expandedOther[otherSections[1].key] = true
        end
        view.expansionInitialized = true
    end

    view.column.empty:Hide()
    view.area.scroll:Show()

    local yOffset = 0
    local sectionRowHeight = getSectionRowHeight()
    local bossRowHeight = getBossRowHeight()
    local sectionIndex = 1
    local bossIndex = 1
    local itemIndex = 1

    for _, section in ipairs(instanceSections) do
        local sectionRow = view.sectionRows[sectionIndex] or createSectionRow(view, sectionIndex)
        refreshSectionRow(view, sectionRow, section, "INSTANCE", yOffset)
        sectionIndex = sectionIndex + 1
        yOffset = yOffset + sectionRowHeight + ROW_GAP

        if view.expandedInstances[section.key] then
            for _, boss in ipairs(section.instance.bosses) do
                local need = Sx.Index.GetBossNeed(section.key, boss.key)
                local bossRow = view.bossRows[bossIndex] or createBossRow(view, bossIndex)
                local expanded = refreshBossRow(view, bossRow, section.key, boss, need, yOffset)
                bossIndex = bossIndex + 1
                yOffset = yOffset + bossRowHeight + ROW_GAP

                if expanded and need and type(need.memberships) == "table" then
                    for _, group in ipairs(getNeedGroups(need)) do
                        local itemRow = view.itemRows[itemIndex] or createItemRow(view, itemIndex)
                        refreshItemRow(view, itemRow, group, nil, yOffset)
                        itemIndex = itemIndex + 1
                        yOffset = yOffset + ITEM_ROW_HEIGHT + ROW_GAP
                    end
                end
            end
        end
    end

    for _, section in ipairs(otherSections) do
        local sectionRow = view.sectionRows[sectionIndex] or createSectionRow(view, sectionIndex)
        refreshSectionRow(view, sectionRow, section, "OTHER", yOffset)
        sectionIndex = sectionIndex + 1
        yOffset = yOffset + sectionRowHeight + ROW_GAP

        if view.expandedOther[section.key] then
            yOffset, itemIndex = renderOtherItems(view, section, yOffset, itemIndex)
        end
    end

    setContentHeight(view.area, yOffset - ROW_GAP)
end

function BossView.Create(column)
    if BossView.view then
        return true, nil
    end
    if not column then
        return nil, "MAIN_WINDOW_FAILED"
    end

    BossView.view = {
        column = column,
        area = createScrollArea(column),
        sectionRows = {},
        bossRows = {},
        itemRows = {},
        expandedInstances = {},
        expandedBosses = {},
        expandedOther = {},
        pendingItems = {},
        failedItems = {},
    }
    return true, nil
end

function BossView.Refresh(profile)
    local view = BossView.view
    if not view or view.isRefreshing then
        return
    end

    view.isRefreshing = true
    if type(profile) ~= "table" then
        view.column.empty:SetText(Sx.GetString("MAIN_EMPTY_SOURCES"))
        view.column.empty:Show()
        view.area.scroll:Hide()
    else
        refreshRows(view)
    end
    view.isRefreshing = false
end

function BossView.OnItemDataReceived(itemID, success)
    local view = BossView.view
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
        BossView.Refresh(Sx.Profiles.GetActive())
    end
end
