local addonName, Sx = ...

local DEFAULT_LOCALE = "enUS"
local FALLBACK_VERSION = "0.11.0"

Sx.name = addonName
Sx.version = GetAddOnMetadata and GetAddOnMetadata(addonName, "Version") or FALLBACK_VERSION
Sx.Events = Sx.Events or {}

local localeName = GetLocale and GetLocale() or DEFAULT_LOCALE
Sx.L = Sx.Locales[localeName] or Sx.Locales[DEFAULT_LOCALE]

function Sx.GetString(key)
    local fallback = Sx.Locales[DEFAULT_LOCALE]
    return Sx.L[key] or fallback[key] or key
end

function Sx.Print(message)
    local text = "|cffffc247Sx Upgrades:|r " .. tostring(message)

    if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        DEFAULT_CHAT_FRAME:AddMessage(text)
        return
    end

    print(text)
end
