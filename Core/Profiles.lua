local _, Sx = ...

Sx.Profiles = Sx.Profiles or {}

local LIST_COLORS = {
    { 0.60, 0.30, 0.90 },
    { 0.38, 0.70, 0.18 },
    { 0.20, 0.52, 0.88 },
    { 0.90, 0.70, 0.24 },
}

local function validateProfile(profile)
    if type(profile) ~= "table" then
        return nil, "INVALID_PROFILE"
    end

    if profile.lists ~= nil and type(profile.lists) ~= "table" then
        return nil, "INVALID_PROFILE"
    end

    if profile.activeListId ~= nil and type(profile.activeListId) ~= "string" then
        return nil, "INVALID_PROFILE"
    end

    return true, nil
end

local function rebuildRuntimeIndex(profile)
    if not Sx.Index or type(Sx.Index.Rebuild) ~= "function" then
        return nil, "INDEX_NOT_READY"
    end

    return Sx.Index.Rebuild(profile)
end

function Sx.Profiles.EnsureCurrent()
    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local snapshot, errorCode = Sx.Game.GetCharacterSnapshot()
    if not snapshot then
        return nil, errorCode
    end

    local account = Sx.DB.GetAccount()
    local character = Sx.DB.GetCharacter()
    local current = account.profiles[snapshot.id]

    if current ~= nil then
        local valid
        valid, errorCode = validateProfile(current)
        if not valid then
            return nil, errorCode
        end
    end

    local nextProfile = Sx.DB.Copy(current or {})
    nextProfile.id = snapshot.id
    nextProfile.displayName = snapshot.displayName
    nextProfile.class = snapshot.class or nextProfile.class
    nextProfile.faction = snapshot.faction or nextProfile.faction
    nextProfile.game = snapshot.game
    nextProfile.lists = nextProfile.lists or {}

    local rebuilt
    rebuilt, errorCode = rebuildRuntimeIndex(nextProfile)
    if not rebuilt then
        return nil, errorCode
    end

    -- One assignment preserves the previous profile if validation fails above.
    account.profiles[snapshot.id] = nextProfile
    character.activeProfileId = snapshot.id
    Sx.Profiles.currentProfileId = snapshot.id

    return nextProfile, nil
end

function Sx.Profiles.GetActive()
    if not Sx.DB.IsReady() then
        return nil, "DB_NOT_READY"
    end

    local account = Sx.DB.GetAccount()
    local character = Sx.DB.GetCharacter()
    local profileId = character.activeProfileId

    if type(profileId) ~= "string" or profileId == "" then
        return nil, "PROFILE_NOT_READY"
    end

    local profile = account.profiles[profileId]
    if not profile then
        return nil, "PROFILE_NOT_READY"
    end

    return profile, nil
end

function Sx.Profiles.GetListCount(profile)
    if type(profile) ~= "table" or type(profile.lists) ~= "table" then
        return 0
    end

    local count = 0
    for _ in pairs(profile.lists) do
        count = count + 1
    end

    return count
end

local function createListId(lists)
    local sequence = 1
    local listId = "list-" .. sequence

    while lists[listId] ~= nil do
        sequence = sequence + 1
        listId = "list-" .. sequence
    end

    return listId
end

local function createList(normalized, listId, previousList, colorIndex)
    local enabled = true
    local color = LIST_COLORS[colorIndex]

    if previousList then
        enabled = previousList.enabled ~= false
        if type(previousList.color) == "table" then
            color = previousList.color
        end
    end

    return {
        id = listId,
        name = normalized.name,
        phase = normalized.phase,
        enabled = enabled,
        color = Sx.DB.Copy(color),
        importedAt = Sx.Game.GetTimestamp(),
        provider = normalized.provider,
        adapterVersion = normalized.adapterVersion,
        targetClass = normalized.character and normalized.character.gameClass or nil,
        specialization = normalized.specialization,
        entries = Sx.DB.Copy(normalized.entries),
    }
end

local function getFirstListId(lists)
    local listIds = {}
    for listId, list in pairs(lists or {}) do
        if type(listId) == "string" and type(list) == "table" then
            listIds[#listIds + 1] = listId
        end
    end

    table.sort(listIds)
    return listIds[1]
end

function Sx.Profiles.GetActiveList(profile)
    profile = profile or Sx.Profiles.GetActive()
    if type(profile) ~= "table" or type(profile.lists) ~= "table" then
        return nil, "PROFILE_NOT_READY"
    end

    if type(profile.activeListId) ~= "string" then
        return nil, "LIST_NOT_FOUND"
    end

    local list = profile.lists[profile.activeListId]
    if type(list) ~= "table" then
        return nil, "LIST_NOT_FOUND"
    end

    return list, nil
end

function Sx.Profiles.CommitList(normalized, replaceListId)
    if type(normalized) ~= "table"
        or type(normalized.name) ~= "string"
        or type(normalized.entries) ~= "table"
        or #normalized.entries == 0 then
        return nil, "COMMIT_FAILED"
    end

    local profile, errorCode = Sx.Profiles.GetActive()
    if not profile then
        return nil, errorCode
    end

    local targetClass = normalized.character and normalized.character.gameClass or nil
    if type(targetClass) == "string"
        and type(profile.class) == "string"
        and string.upper(targetClass) ~= string.upper(profile.class) then
        return nil, "IMPORT_CLASS_MISMATCH"
    end
    if type(targetClass) == "string"
        and (type(normalized.specialization) ~= "string"
            or normalized.specialization == "") then
        return nil, "INVALID_SPECIALIZATION"
    end

    local nextProfile = Sx.DB.Copy(profile)
    local listId = replaceListId
    local previousList

    if listId ~= nil then
        if type(listId) ~= "string" or type(nextProfile.lists[listId]) ~= "table" then
            return nil, "LIST_NOT_FOUND"
        end
        previousList = nextProfile.lists[listId]
    else
        listId = createListId(nextProfile.lists)
    end

    local colorIndex = (Sx.Profiles.GetListCount(nextProfile) % #LIST_COLORS) + 1
    local nextList = createList(normalized, listId, previousList, colorIndex)

    nextProfile.lists[listId] = nextList
    nextProfile.activeListId = listId

    local rebuilt
    rebuilt, errorCode = rebuildRuntimeIndex(nextProfile)
    if not rebuilt then
        return nil, errorCode
    end

    local account = Sx.DB.GetAccount()
    account.profiles[nextProfile.id] = nextProfile
    Sx.Profiles.currentProfileId = nextProfile.id

    return nextList, nil
end

function Sx.Profiles.SetListEnabled(listId, enabled)
    if type(listId) ~= "string" or (enabled ~= true and enabled ~= false) then
        return nil, "INVALID_LIST_STATE"
    end

    local profile, errorCode = Sx.Profiles.GetActive()
    if not profile then
        return nil, errorCode
    end

    local nextProfile = Sx.DB.Copy(profile)
    local nextList = nextProfile.lists[listId]
    if type(nextList) ~= "table" then
        return nil, "LIST_NOT_FOUND"
    end

    nextList.enabled = enabled

    local rebuilt
    rebuilt, errorCode = rebuildRuntimeIndex(nextProfile)
    if not rebuilt then
        return nil, errorCode
    end

    local account = Sx.DB.GetAccount()
    account.profiles[nextProfile.id] = nextProfile
    Sx.Profiles.currentProfileId = nextProfile.id

    return nextList, nil
end

function Sx.Profiles.SetListsEnabled(listIds, enabled)
    if type(listIds) ~= "table" or (enabled ~= true and enabled ~= false) then
        return nil, "INVALID_LIST_STATE"
    end

    local profile, errorCode = Sx.Profiles.GetActive()
    if not profile then
        return nil, errorCode
    end

    local nextProfile = Sx.DB.Copy(profile)
    local seen = {}
    local listCount = 0

    for _, listId in ipairs(listIds) do
        if type(listId) ~= "string" or seen[listId] then
            return nil, "INVALID_LIST_STATE"
        end
        seen[listId] = true

        local list = nextProfile.lists[listId]
        if type(list) ~= "table" then
            return nil, "LIST_NOT_FOUND"
        end

        list.enabled = enabled
        listCount = listCount + 1
    end

    if listCount == 0 then
        return nil, "INVALID_LIST_STATE"
    end

    local rebuilt
    rebuilt, errorCode = rebuildRuntimeIndex(nextProfile)
    if not rebuilt then
        return nil, errorCode
    end

    local account = Sx.DB.GetAccount()
    account.profiles[nextProfile.id] = nextProfile
    Sx.Profiles.currentProfileId = nextProfile.id

    return nextProfile, nil
end

function Sx.Profiles.DeleteList(listId)
    if type(listId) ~= "string" or listId == "" then
        return nil, "LIST_NOT_FOUND"
    end

    local profile, errorCode = Sx.Profiles.GetActive()
    if not profile then
        return nil, errorCode
    end

    local nextProfile = Sx.DB.Copy(profile)
    local deletedList = nextProfile.lists[listId]
    if type(deletedList) ~= "table" then
        return nil, "LIST_NOT_FOUND"
    end

    nextProfile.lists[listId] = nil
    if nextProfile.activeListId == listId then
        nextProfile.activeListId = getFirstListId(nextProfile.lists)
    end

    local rebuilt
    rebuilt, errorCode = rebuildRuntimeIndex(nextProfile)
    if not rebuilt then
        return nil, errorCode
    end

    local account = Sx.DB.GetAccount()
    account.profiles[nextProfile.id] = nextProfile
    Sx.Profiles.currentProfileId = nextProfile.id

    return deletedList, nil
end
