-- SmartStart: Inspired by OpenXP's SmartStart (GPL-3.0)
-- Inspects player level, current zone, active quest log, and completed quests
-- to pick the best-matching leveling guide and jump straight to the right step.
local _, addon = ...

local L = addon.locale.Get
local fmt = string.format

local SmartStart = {}
addon.smartStart = SmartStart

local QUEST_TAGS = {
    accept = true,
    complete = true,
    finish = true,
    turnin = true,
}

local function isTurnedIn(id)
    if not id then return false end
    if addon.IsQuestTurnedIn then
        return addon.IsQuestTurnedIn(id) and true or false
    end
    return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end

local function isOnQuest(id)
    if not id then return false end
    return C_QuestLog and C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) or false
end

local function isComplete(id)
    if not id then return false end
    if addon.IsQuestComplete then
        return addon.IsQuestComplete(id) and true or false
    end
    return C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) or false
end

local function isQuestElementSatisfied(tag, id)
    if isTurnedIn(id) then return true end
    if tag == "accept" then
        return isOnQuest(id)
    elseif tag == "complete" or tag == "finish" then
        return isOnQuest(id) and isComplete(id)
    end
    return false
end

local function parseLevelRange(guide)
    local name = (guide and (guide.displayname or guide.name)) or ""
    local lo, hi = name:match("(%d+)%s*%-%s*(%d+)")
    return tonumber(lo), tonumber(hi)
end

-- Extract raw quest IDs from a guide's raw text or parsed steps without forcing full parse of every guide
local function scoreGuideCandidate(guide, playerLevel, playerZone, playerRace)
    local lo, hi = parseLevelRange(guide)
    if not lo or not hi then return -1000 end

    local score = 0
    if playerLevel >= lo and playerLevel <= hi then
        score = score + 100
        -- Prefer tighter ranges that bracket the player closely
        local mid = (lo + hi) * 0.5
        score = score - math.abs(playerLevel - mid) * 2
    else
        local dist = playerLevel < lo and (lo - playerLevel) or (playerLevel - hi)
        score = score - dist * 25
    end

    -- Race starter match (critical for levels 1-14)
    if guide.defaultFor then
        local df = tostring(guide.defaultFor):lower()
        if playerRace and df:find(playerRace:lower(), 1, true) then
            score = score + 60
        elseif playerLevel <= 14 then
            score = score - 45
        end
    end

    -- Zone name match in guide title
    if playerZone and playerZone ~= "" then
        local gName = (guide.name or ""):lower()
        if gName:find(playerZone:lower(), 1, true) then
            score = score + 40
        end
    end

    -- Bonus for quests in this guide that are currently in the player's quest log
    -- and mild progress signal from quests already turned in
    if guide.steps and type(guide.steps) == "table" then
        local onQuestHits, turnedInHits, totalQuests = 0, 0, 0
        local seen = {}
        for _, step in ipairs(guide.steps) do
            if step.elements then
                for _, el in ipairs(step.elements) do
                    local qid = el.questId
                    if qid and QUEST_TAGS[el.tag] and not seen[qid] then
                        seen[qid] = true
                        totalQuests = totalQuests + 1
                        if isOnQuest(qid) then
                            onQuestHits = onQuestHits + 1
                        elseif isTurnedIn(qid) then
                            turnedInHits = turnedInHits + 1
                        end
                    end
                end
            end
        end
        score = score + onQuestHits * 15
        if totalQuests > 0 then
            local ratio = turnedInHits / totalQuests
            if ratio >= 0.95 then
                score = score - 80 -- Already basically finished this chapter
            elseif ratio > 0.1 then
                score = score + 15 -- Mid-way through this chapter
            end
        end
    end

    return score
end

-- Find the first step in a loaded guide that still has unfinished required work
function SmartStart:FindBestStep(guide)
    if not guide or not guide.steps or #guide.steps == 0 then return 1 end

    local bestStep = 1
    for i, step in ipairs(guide.steps) do
        if not step.hidewindow and step.elements then
            local hasQuestGoal = false
            local allSatisfied = true
            for _, el in ipairs(step.elements) do
                if el.questId and QUEST_TAGS[el.tag] and not el.textOnly and not el.skipIfMissing then
                    hasQuestGoal = true
                    if not isQuestElementSatisfied(el.tag, el.questId) then
                        allSatisfied = false
                        break
                    end
                end
            end
            if hasQuestGoal then
                if allSatisfied then
                    bestStep = math.min(i + 1, #guide.steps)
                else
                    return i
                end
            end
        end
    end
    return bestStep
end

function SmartStart:PickBestGuide(groupName)
    local targetGroup = groupName or addon.defaultGroup
    if not targetGroup then return nil end

    local guides = addon.GetActiveGuidesInGroup and addon.GetActiveGuidesInGroup(targetGroup) or {}
    if #guides == 0 then return nil end

    local playerLevel = UnitLevel("player") or addon.player.level or 1
    local playerZone = GetRealZoneText and GetRealZoneText() or ""
    local playerRace = addon.player and addon.player.race or select(2, UnitRace("player"))

    local bestGuide, bestScore = nil, -math.huge
    for _, guide in ipairs(guides) do
        local s = scoreGuideCandidate(guide, playerLevel, playerZone, playerRace)
        if s > bestScore then
            bestScore = s
            bestGuide = guide
        end
    end
    return bestGuide
end

function SmartStart:Run(groupName)
    local guide = self:PickBestGuide(groupName)
    if not guide then
        addon.comms.PrettyPrint(L("Smart Start could not find a matching guide for your character."))
        return false
    end

    -- Unpause if currently paused before starting a new guide
    if addon.isPaused and addon.SetGuidePaused then
        addon:SetGuidePaused(false, true)
    end

    -- Load the guide so its steps and quest IDs are fully parsed
    addon:LoadGuide(guide)

    local loaded = addon.currentGuide
    local targetStep = self:FindBestStep(loaded)
    if targetStep and addon.SetStep and targetStep ~= addon.GetGuideProgress() then
        addon.SetStep(targetStep)
    end

    addon.comms.PrettyPrint(L("Smart Start loaded %s (step %d)"), loaded and loaded.name or guide.name, targetStep or 1)
    return true
end
