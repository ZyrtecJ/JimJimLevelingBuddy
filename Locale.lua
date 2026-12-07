local addonName, addon = ...

addon = LibStub("AceAddon-3.0"):NewAddon(addon, addonName, "AceEvent-3.0")

addon.locale = {}

local function noop(text) return text end

addon.locale.Get = noop

function addon.locale.AddGenericTranslation()
    -- English-only build: no translation table needed
end

function addon.GetCreatureName(name)
    return name
end
