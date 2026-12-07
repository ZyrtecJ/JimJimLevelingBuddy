local _, addon = ...

local _G = _G

local fmt, tostr = string.format, tostring
local GetNumGroupMembers, GetTime, pcall = _G.GetNumGroupMembers, _G.GetTime, _G.pcall
local UnitXP, UnitXPMax = _G.UnitXP, _G.UnitXPMax

local L = addon.locale.Get
local AceGUI = LibStub("AceGUI-3.0")

-- Local utility/dialog module (addon-to-addon comms removed; AceSerializer kept for local export/import)
addon.comms = addon:NewModule("Communications", "AceSerializer-3.0")

addon.comms.state = {
    rxpGroupDetected = false,
    updateFound = {guide = false, addon = false},
    group = {leader = nil, members = {}, hasRXP = false}
}

function addon.comms:Setup()
    -- Update Feedback Report into GuideWindow context menu, load order workaround
    if addon.RXPFrame and addon.RXPFrame.bottomMenu then
        for i, m in ipairs(addon.RXPFrame.bottomMenu) do
            if m.text == L("Give Feedback for step") then
                addon.RXPFrame.bottomMenu[i].func = addon.comms.OpenBugReport
                break
            end
        end
    end
end

function addon.comms:AnnounceStepEvent()
    -- Comms / party step announcements disabled
end

function addon.comms.BuildNotification(msg, ...) return fmt("{rt3} %s: %s", addon.title, fmt(msg, ...)) end

function addon.comms.PrettyPrint(msg, ...)
    if not msg then return end

    print(fmt("%s: %s", addon.title, fmt(msg, ...)))
end

addon.comms.debugThrottle = {}
function addon.comms.PrettyDebug(msg, ...)
    if not msg then return end
    if not addon.settings.profile.debug then return end

    msg = fmt(msg, ...)

    local now = GetTime()

    if not addon.comms.debugThrottle[msg] then
        addon.comms.debugThrottle[msg] = {last = now, throttled = false}
        print(fmt("%s (Debug): %s", addon.title, msg))

        return
    end

    local dt = addon.comms.debugThrottle[msg]

    local diff = now - dt.last

    if diff < 5 then
        if not dt.throttled then
            print(fmt("%s (Debug): ... %s", addon.title, msg))
            dt.throttled = true
        end

        return
    else
        dt.throttled = false
    end
    dt.last = now

    print(fmt("%s (Debug): %s", addon.title, msg))
end

function addon.comms.OpenBugReport(stepNumber)
    -- Came from dropdown menu
    if type(stepNumber) == "table" and stepNumber.arg1 then stepNumber = stepNumber.arg1 end

    local character = fmt("%s / %s / level %d (%.2f%%)", addon.player.race, addon.player.class, addon.player.level,
                          UnitXP("player") / UnitXPMax("player") * 100)

    local position = C_Map.GetPlayerMapPosition(C_Map.GetBestMapForUnit("player") or -1, "player")
    local zone = fmt("%s / %s / %.2f,%.2f", GetRealZoneText(), GetSubZoneText(), position and position.x * 100 or -1,
                     position and position.y * 100 or -1)

    local guide = "Inactive"

    if addon.currentGuide and addon.currentGuide.key then
        guide = fmt("%s v%d (%s)", addon.currentGuide.key, tonumber(addon.currentGuide.version) or 0,
                    (addon.currentGuide.guideId) or 'N/A')
    end

    stepNumber = stepNumber or addon.GetGuideProgress()
    local stepData = ""
    if addon.currentGuide and addon.currentGuide.steps and stepNumber then
        local step = addon.currentGuide.steps[stepNumber]
        if type(step) == "table" then
            local stepId = step.stepId or 0
            stepData = fmt("%s\nStep ID: %.0f\n", stepData, stepId)
            if step.elements then
                for s, e in pairs(step.elements) do
                    stepData = fmt("%s\nStep %d:%d", stepData, stepNumber, s)
                    if e.title then stepData = fmt("%s\n  title = %s", stepData, e.title) end

                    if e.text then stepData = fmt("%s\n  text = %s", stepData, e.text) end

                    if e.tag then stepData = fmt("%s\n  tag = %s", stepData, e.tag) end

                    if e.questId then stepData = fmt("%s\n  questId = %s", stepData, e.questId) end

                    if e.questIds and type(e.questIds) == "table" then
                        for _, id in pairs(e.questIds) do
                            stepData = fmt("%s\n  questId = %s", stepData, id)
                        end
                    end

                    if e.x and e.y then
                        stepData = fmt("%s\n  goto = %.2f / %.2f (%d/%d,%.4f,%.4f)", stepData, e.x, e.y, e.zone or 0,
                                       e.instance, e.wx, e.wy)
                    end

                    if e.targets then
                        stepData = fmt("%s\n  targets = %s", stepData, strjoin(', ', unpack(e.targets)))
                    end

                    if e.unitscan then
                        stepData = fmt("%s\n  unitscan = %s", stepData, strjoin(', ', unpack(e.unitscan)))
                    end

                    if e.completed then stepData = fmt("%s\n  completed = True", stepData) end
                end
            else
                stepData = fmt("%s\nNo active step elements", stepData, step)
            end
        elseif type(step) == "string" then
            stepData = fmt("%s\n%s", stepData, step)
        end

    else
        stepData = "N/A"
    end

    local af = addon.arrowFrame
    local sameContinent = 'N/A'

    if af.element and af.element.instance then
        local _, _, instance = LibStub("HereBeDragons-2.0"):GetPlayerWorldPosition()
        sameContinent = tostr(af.element.instance == instance)
    end

    local arrowData = af and fmt(
                          "  Shown: %s\n  Hidden by step: %s\n  Disabled: %s\n  Distance: %s\n  Same Continent: %s(%d)\n  Zone: %s\n  Coordinates (w): wy (%.02f) wx (%.02f); zy (%.03f) zx (%.03f)",
                          tostr(af:IsShown()), tostr(addon.hideArrow), tostr(addon.settings.profile.disableArrow),
                          af.distance or -1, sameContinent, af.element and af.element.instance or 0, af.element and af.element.zone or 'N/A',
                          af.element and af.element.wy or 0, af.element and af.element.wx or 0,
                          af.element and af.element.y or 0, af.element and af.element.x or 0) or 'N/A'

    local addonErrors = "\n"
    for _, entry in pairs(addon.settings.routingOptions) do
        local value = addon.settings.profile[entry]
        local str = tostring(value)
        if type(value) == "table" then
            for k, v in pairs(value) do
                local substr = tostring(v)
                if substr then addonErrors = addonErrors .. k .. ":" .. substr .. ", " end
            end
        elseif value ~= nil and str then
            addonErrors = addonErrors .. entry .. ":" .. str .. ", "
        end
    end
    if next(addon.errors) then addonErrors = "\nAddon Errors:\n" end

    for tag, list in pairs(addon.errors) do
        addonErrors = addonErrors .. tostring(tag) .. ':\n'
        for error, count in pairs(list) do addonErrors = fmt("%s(%d) %s\n", addonErrors, count, error) end
    end
    local errorFlags = ""
    if addon.lastEvent then errorFlags = "\nError Flags: " .. addon.lastCall .. addon.lastEvent end
    local content = fmt([[%s



%s
```
Character: %s
Zone: %s
Guide: %s
Addon: %s
XP Rate: %.1f
Locale: %s
Client Version: %s
BNet: %s

Current Step data
%s

Arrow data
%s
%s%s
```
]], L("Describe your issue:"), L("Do not edit below this line"), character or "Error", zone or "Error",
                        guide and guide:gsub("|", "||") or "Error", addon.release, addon.settings.profile.xprate,
                        GetLocale(), select(1, GetBuildInfo()), select(2, BNGetInfo()) ~= nil and "Online" or "Offline",
                        stepData, arrowData, addonErrors, errorFlags)

    local f = AceGUI:Create("Frame")

    f:SetLayout("Fill")
    f:EnableResize(true)
    f.statustext:GetParent():Hide()
    f:SetTitle(L("JimJimLevelingBuddy Feedback Form"))

    f.scrollContainer = AceGUI:Create("ScrollFrame")
    f.scrollContainer:SetLayout("Fill")
    f.scrollContainer:SetFullHeight(true)
    f:AddChild(f.scrollContainer)

    f.frame:SetBackdrop(addon.RXPFrame.backdrop.edge)
    f.frame:SetBackdropColor(unpack(addon.colors.background))

    local editbox = AceGUI:Create("MultiLineEditBox")
    editbox:SetLabel(L("Copy and paste this bug report form to share with JimJimLevelingBuddy support"))
    editbox:SetFullWidth(true)
    editbox:SetFullHeight(true)
    editbox:SetText(content)
    editbox:DisableButton(true)
    f.scrollContainer:AddChild(editbox)

    _G["JJLB_BUG_REPORT_WINDOW"] = f.frame
    tinsert(_G.UISpecialFrames, "JJLB_BUG_REPORT_WINDOW")
end

function addon.comms.OpenBrandedExport(title, description, content, width, height, acceptCallback)

    local f = AceGUI:Create("Frame")
    f:Hide()

    f:SetLayout("Fill")
    f:EnableResize(true)
    f.statustext:GetParent():Hide()
    f:SetTitle("JimJimLevelingBuddy: " .. title)

    f.frame:SetBackdrop(addon.RXPFrame.backdrop.edge)
    f.frame:SetBackdropColor(unpack(addon.colors.background))

    local editbox = AceGUI:Create("MultiLineEditBox")
    editbox:SetLabel(description)
    editbox:SetFullWidth(true)
    editbox:SetFullHeight(true)
    editbox:SetMaxLetters(0)
    editbox:SetText(content)

    if acceptCallback then
        editbox:SetCallback("OnEnterPressed", function(_, _, text)
            local success = pcall(acceptCallback, text)
            if success then editbox:SetText("") end
        end)
    else
        -- Fake read-only
        editbox:DisableButton(true)
        editbox:SetCallback("OnTextChanged", function() editbox:SetText(content) end)

        editbox.editBox:SetScript("OnMouseUp", function()
            editbox:HighlightText()

            -- Only highlight text on first enter
            editbox.editBox:SetScript("OnMouseUp", nil)
        end)
    end

    f:AddChild(editbox)

    local frameWidth = max(width or 0, f.titletext:GetWidth() * 1.5, editbox.label:GetStringWidth() * 1.1)

    f:SetWidth(frameWidth)
    f:SetHeight(height or 100)
    addon.SetResizeBounds(f.frame, frameWidth, height or 20)
    _G["JJLB_BRANDED_EXPORT"] = f.frame
    tinsert(_G.UISpecialFrames, "JJLB_BRANDED_EXPORT")

    f:SetCallback("OnClose", function() f:Release() end)

    f:DoLayout()
    f:Show()
end

function addon.comms:PrettyPrintTime(s)
    if not s or s <= 0 then return end

    local days = floor(s / 24 / 60 / 60)
    s = mod(s, 24 * 60 * 60)

    local hours = floor(s / 60 / 60)
    s = mod(s, 60 * 60)

    local minutes = floor(s / 60)
    s = mod(s, 60)

    local formattedString
    if days > 0 then
        formattedString = fmt("%d %s %d %s %d %s %d %s", days, days == 1 and L('day') or L('days'), hours,
                              hours == 1 and L('hour') or L('hours'), minutes,
                              minutes == 1 and L('minute') or L('minutes'), s, s == 1 and L('second') or L('seconds'))
    elseif hours > 0 then
        formattedString = fmt("%d %s %d %s %d %s", hours, hours == 1 and L('hour') or L('hours'), minutes,
                              minutes == 1 and L('minute') or L('minutes'), s, s == 1 and L('second') or L('seconds'))
    elseif minutes > 0 then
        formattedString = fmt("%d %s %d %s", minutes, minutes == 1 and L('minute') or L('minutes'), s,
                              s == 1 and L('second') or L('seconds'))
    else
        formattedString = fmt("%d %s", s, s == 1 and L('second') or L('seconds'))
    end

    return formattedString
end

function addon.comms:ConfirmChoice(lookup, prompt, confirmCallback, payload)

    StaticPopupDialogs[lookup] = {
        text = prompt,
        button1 = _G.YES,
        button2 = _G.NO,
        OnAccept = function() if confirmCallback then confirmCallback(payload) end end,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        showAlert = 1
    }

    _G.StaticPopup_Show(lookup)
end

function addon.comms:PopupNotification(lookup, prompt)

    StaticPopupDialogs[lookup] = {
        text = prompt,
        button1 = _G.OKAY,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        showAlert = 1
    }

    _G.StaticPopup_Show(lookup)
end

addon.comms.grouping = {}

function addon.comms.grouping:ShareQuest(questId)
    if not addon.settings.profile.shareQuests then return end

    if GetNumGroupMembers() <= 1 or UnitInBattleground("player") ~= nil then return end

    local questLogIndex, isPushable = addon.GetLogIndexForQuestID(questId)

    if not isPushable then return end

    if not questLogIndex then
        addon.comms.PrettyDebug("Quest ID not in quest log", questId)
        return
    end

    if _G.SelectQuestLogEntry then _G.SelectQuestLogEntry(questLogIndex) end

    return _G.QuestLogPushQuest(questLogIndex)
end

function addon.comms.grouping:CanBroadcastCurrentStep()
    return false
end

function addon.comms.grouping:BroadcastCurrentStep()
    return false
end
