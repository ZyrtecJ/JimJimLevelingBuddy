-- SmartStart: Inspired by OpenXP's SmartStart (GPL-3.0)
-- Inspects player level, current zone, active quest log, completed quests, and
-- professions to pick the best-matching leveling guide, skip irrelevant steps,
-- and route area-to-area to complete multiple quests before batching turn-ins.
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

local function getHBD()
    if LibStub then
        local ok, lib = pcall(LibStub, "HereBeDragons-2.0", true)
        if ok and lib then return lib end
    end
end

local function isTurnedIn(id)
    if not id then return false end
    if addon.IsQuestTurnedIn then
        return addon.IsQuestTurnedIn(id) and true or false
    end
    return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(id) or false
end

local function isOnQuest(id)
    if not id then return false end
    if addon.IsOnQuest then
        return addon.IsOnQuest(id) and true or false
    end
    if C_QuestLog then
        if C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id) then return true end
        if C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id) ~= nil then return true end
    end
    return false
end

local function isComplete(id)
    if not id then return false end
    if addon.IsQuestComplete then
        return addon.IsQuestComplete(id) and true or false
    end
    return C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) or false
end

local function isUnlearnedProfession(el, step)
    if addon.IsUnlearnedProfessionQuest then
        return addon.IsUnlearnedProfessionQuest(el, step)
    end
    return false
end

local function isCamping101Quest(el, step)
    local text = (el and el.text) or ""
    if text:find("Camping 101:", 1, true) then
        return true
    end
    local title = (step and step.title) or ""
    if title:find("Camping 101:", 1, true) then
        return true
    end
    return false
end

local function hasUnmetXPReq(step, playerLevel)
    if not (step and step.elements and playerLevel) then return false end
    for _, el in ipairs(step.elements) do
        if el.tag == "xp" and not el.reverseLogic and el.level and playerLevel < el.level then
            return true
        end
    end
    return false
end

local function parseLevelRange(guide)
    local name = (guide and (guide.displayname or guide.name)) or ""
    local lo, hi = name:match("(%d+)%s*%-%s*(%d+)")
    return tonumber(lo), tonumber(hi)
end

local function getPrimaryStepCoord(step)
    if not (step and step.elements) then return nil end
    for _, el in ipairs(step.elements) do
        if el.wx and el.wy and el.instance then
            return el.wx, el.wy, el.instance, el.zone
        end
    end
    return nil
end

local function worldDist(HBD, inst1, x1, y1, inst2, x2, y2)
    if not (HBD and inst1 and x1 and y1 and inst2 and x2 and y2) then return nil end
    if inst1 ~= inst2 then return nil end
    local d = HBD:GetWorldDistance(inst1, x1, y1, x2, y2)
    return d
end

-- Build a live snapshot of all quests currently in the player's Quest Log
function SmartStart:GetQuestLogSnapshot()
    local snapshot = {
        onQuest = {},
        ready = {},
        incomplete = {},
        activeCount = 0,
        readyCount = 0,
        incompleteCount = 0,
    }

    local function recordQuest(qid)
        if not qid or qid <= 0 or snapshot.onQuest[qid] then return end
        snapshot.onQuest[qid] = true
        snapshot.activeCount = snapshot.activeCount + 1
        if isComplete(qid) then
            snapshot.ready[qid] = true
            snapshot.readyCount = snapshot.readyCount + 1
        else
            snapshot.incomplete[qid] = true
            snapshot.incompleteCount = snapshot.incompleteCount + 1
        end
    end

    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local numEntries = C_QuestLog.GetNumQuestLogEntries() or 0
        for i = 1, numEntries do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID and info.questID > 0 then
                recordQuest(info.questID)
            end
        end
    elseif _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
        local numEntries = _G.GetNumQuestLogEntries() or 0
        for i = 1, numEntries do
            local _, _, _, isHeader, _, _, _, questID = _G.GetQuestLogTitle(i)
            if not isHeader and questID and questID > 0 then
                recordQuest(questID)
            end
        end
    end

    return snapshot
end

local function isQuestElementSatisfied(tag, id, snapshot)
    if isTurnedIn(id) then return true end
    local active = (snapshot and snapshot.onQuest[id]) or isOnQuest(id)
    if tag == "accept" then
        return active
    elseif tag == "complete" or tag == "finish" then
        if not active then return false end
        return (snapshot and snapshot.ready[id]) or isComplete(id)
    end
    return false
end

local function scoreGuideCandidate(guide, playerLevel, playerZone, playerRace, snapshot)
    local lo, hi = parseLevelRange(guide)
    if not lo or not hi then return -1000 end

    local score = 0
    if playerLevel >= lo and playerLevel <= hi then
        score = score + 100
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

    -- Score based on live Quest Log matches and chapter progress
    if guide.steps and type(guide.steps) == "table" then
        local onQuestHits, incompleteHits, readyHits, turnedInHits, totalQuests = 0, 0, 0, 0, 0
        local seen = {}
        for _, step in ipairs(guide.steps) do
            if step.elements then
                for _, el in ipairs(step.elements) do
                    local qid = el.questId
                    if qid and QUEST_TAGS[el.tag] and not seen[qid] then
                        seen[qid] = true
                        totalQuests = totalQuests + 1
                        if (snapshot and snapshot.onQuest[qid]) or isOnQuest(qid) then
                            onQuestHits = onQuestHits + 1
                            if (snapshot and snapshot.ready[qid]) or isComplete(qid) then
                                readyHits = readyHits + 1
                            else
                                incompleteHits = incompleteHits + 1
                            end
                        elseif isTurnedIn(qid) then
                            turnedInHits = turnedInHits + 1
                        end
                    end
                end
            end
        end
        score = score + incompleteHits * 35 + readyHits * 25
        if totalQuests > 0 then
            local ratio = turnedInHits / totalQuests
            if ratio >= 0.95 and onQuestHits == 0 then
                score = score - 90 -- Already finished this chapter
            elseif ratio > 0.10 then
                score = score + 20 -- Mid-way through this chapter
            end
        end
        if onQuestHits > 0 and addon.currentGuide and addon.currentGuide.name == guide.name and
            addon.currentGuide.group == guide.group then
            score = score + 10
        end
    end

    return score
end

-- Build quest-accept occurrence map (first step index where each quest is accepted in guide)
local function buildAcceptIndex(steps)
    local acceptAt = {}
    for i, step in ipairs(steps) do
        if step and step.elements then
            for _, el in ipairs(step.elements) do
                if el.tag == "accept" and el.questId and not acceptAt[el.questId] then
                    acceptAt[el.questId] = i
                end
            end
        end
    end
    return acceptAt
end

-- Check if a quest has an .accept at or after stepIndex in guide.steps
local function hasAcceptAtOrAfter(steps, questId, stepIndex)
    for i = stepIndex, #steps do
        local s = steps[i]
        if s and s.elements then
            for _, el in ipairs(s.elements) do
                if el.tag == "accept" and el.questId == questId then
                    return true
                end
            end
        end
    end
    return false
end

-- Find the first step in a loaded guide that still has unfinished relevant work
function SmartStart:FindBestStep(guide)
    if not guide or not guide.steps or #guide.steps == 0 then return 1 end

    local snapshot = self:GetQuestLogSnapshot()
    local playerLevel = UnitLevel("player") or (addon.player and addon.player.level) or 1
    local steps = guide.steps
    local bestStep = 1

    for i, step in ipairs(steps) do
        if not step.hidewindow and step.elements and not hasUnmetXPReq(step, playerLevel) then
            local hasQuestGoal = false
            local allSatisfied = true
            for _, el in ipairs(step.elements) do
                if el.questId and QUEST_TAGS[el.tag] and not el.textOnly and not el.skipIfMissing then
                    if isUnlearnedProfession(el, step) then
                        -- Skip unlearned Camping 101 profession quests
                    elseif (el.tag == "complete" or el.tag == "finish" or el.tag == "turnin") and
                        isCamping101Quest(el, step) and
                        (snapshot.onQuest[el.questId] or isOnQuest(el.questId)) and
                        not (snapshot.ready[el.questId] or isComplete(el.questId)) then
                        -- Skip incomplete passive Camping 101 skill-up objectives
                    elseif (el.tag == "complete" or el.tag == "finish" or el.tag == "turnin") and
                        not isTurnedIn(el.questId) and
                        not (snapshot.onQuest[el.questId] or isOnQuest(el.questId)) and
                        not hasAcceptAtOrAfter(steps, el.questId, i) then
                        -- Passed earlier quest the player does not have in their log
                    else
                        hasQuestGoal = true
                        if not isQuestElementSatisfied(el.tag, el.questId, snapshot) then
                            allSatisfied = false
                            break
                        end
                    end
                end
            end
            if hasQuestGoal then
                if allSatisfied then
                    bestStep = math.min(i + 1, #steps)
                else
                    return i
                end
            end
        end
    end
    return bestStep
end

-- Cluster step entries geographically and greedily order nearest-next area.
-- Inside each cluster, steps retain their original guide order.
local function orderStepsByArea(entries, startX, startY, startInst, HBD, clusterRadius, weightMultiQuest, prereqStepMap)
    if #entries == 0 then
        return {}, 0, startX, startY, startInst
    end

    local clusters = {}
    local unclustered = {}
    local stepToCluster = {}

    for _, entry in ipairs(entries) do
        if entry.wx and entry.wy and entry.instance then
            local targetCluster
            for _, c in ipairs(clusters) do
                if c.instance == entry.instance then
                    local d = worldDist(HBD, c.instance, c.cx, c.cy, entry.instance, entry.wx, entry.wy)
                    if d and d <= clusterRadius then
                        targetCluster = c
                        break
                    end
                end
            end
            if not targetCluster then
                targetCluster = {
                    id = #clusters + 1,
                    instance = entry.instance,
                    sumX = 0,
                    sumY = 0,
                    cx = entry.wx,
                    cy = entry.wy,
                    entries = {},
                    questSet = {},
                    questCount = 0,
                }
                clusters[#clusters + 1] = targetCluster
            end
            targetCluster.entries[#targetCluster.entries + 1] = entry
            targetCluster.sumX = targetCluster.sumX + entry.wx
            targetCluster.sumY = targetCluster.sumY + entry.wy
            targetCluster.cx = targetCluster.sumX / #targetCluster.entries
            targetCluster.cy = targetCluster.sumY / #targetCluster.entries
            stepToCluster[entry.origIndex] = targetCluster.id

            for qid in pairs(entry.questIds) do
                if not targetCluster.questSet[qid] then
                    targetCluster.questSet[qid] = true
                    targetCluster.questCount = targetCluster.questCount + 1
                end
            end
        else
            unclustered[#unclustered + 1] = entry
        end
    end

    -- Translate step-level prerequisites to cluster-level prerequisites
    local clusterPrereqs = {}
    if prereqStepMap then
        for _, c in ipairs(clusters) do
            for _, e in ipairs(c.entries) do
                local prereqStep = prereqStepMap[e.origIndex]
                local prereqCid = prereqStep and stepToCluster[prereqStep]
                if prereqCid and prereqCid ~= c.id then
                    clusterPrereqs[c.id] = clusterPrereqs[c.id] or {}
                    clusterPrereqs[c.id][prereqCid] = true
                end
            end
        end
    end

    local visited = {}
    local ordered = {}
    local curX, curY, curInst = startX, startY, startInst
    local remaining = #clusters

    local function prereqsMet(cid)
        local reqs = clusterPrereqs[cid]
        if not reqs then return true end
        for reqId in pairs(reqs) do
            if not visited[reqId] then return false end
        end
        return true
    end

    while remaining > 0 do
        local bestIdx, bestScore
        -- First pass: respect prerequisite clusters
        for i, c in ipairs(clusters) do
            if not visited[i] and prereqsMet(i) then
                local d = worldDist(HBD, curInst, curX, curY, c.instance, c.cx, c.cy)
                local score
                if d then
                    score = weightMultiQuest and (d / (1 + 0.15 * math.min(math.max(c.questCount - 1, 0), 5))) or d
                else
                    -- Different continent or missing player pos: preserve original order with high fallback score
                    score = 1e9 + i
                end
                if not bestScore or score < bestScore then
                    bestScore = score
                    bestIdx = i
                end
            end
        end

        -- Failsafe: if a prerequisite cycle blocks all unvisited clusters, relax prereqs
        if not bestIdx then
            for i, c in ipairs(clusters) do
                if not visited[i] then
                    local d = worldDist(HBD, curInst, curX, curY, c.instance, c.cx, c.cy)
                    local score = d or (1e9 + i)
                    if not bestScore or score < bestScore then
                        bestScore = score
                        bestIdx = i
                    end
                end
            end
        end

        if not bestIdx then break end
        visited[bestIdx] = true
        remaining = remaining - 1

        local chosen = clusters[bestIdx]
        table.sort(chosen.entries, function(a, b) return a.origIndex < b.origIndex end)
        for _, e in ipairs(chosen.entries) do
            ordered[#ordered + 1] = e.step
        end
        curX, curY, curInst = chosen.cx, chosen.cy, chosen.instance
    end

    for _, e in ipairs(unclustered) do
        ordered[#ordered + 1] = e.step
    end

    return ordered, #clusters, curX, curY, curInst
end

-- Reorder the active guide clone to:
--   done -> local pickups/standing turn-ins -> area-by-area multi-quest objectives -> batched turn-in hubs -> rest of chapter
-- Returns startStep, summary (or startStep, nil when no reordering was needed).
function SmartStart:OptimizeRouteForQuestLog(guide)
    if not (guide and guide.steps and #guide.steps >= 2) or guide.empty then
        return nil, nil
    end

    -- Skip reordering for legacy guides using sticky/completewith/requires/label flow control
    for _, step in ipairs(guide.steps) do
        if step.sticky or step.completewith or step.requires or step.label then
            return self:FindBestStep(guide), nil
        end
    end

    local HBD = getHBD()
    local px, py, pInst
    if HBD and HBD.GetPlayerWorldPosition then
        px, py, pInst = HBD:GetPlayerWorldPosition()
    end

    local snapshot = self:GetQuestLogSnapshot()
    local playerLevel = UnitLevel("player") or (addon.player and addon.player.level) or 1
    local steps = guide.steps
    local acceptAt = buildAcceptIndex(steps)

    local analyses = {}
    local activeQuestMatched = {}
    local matchedActiveCount = 0
    local highestFrontier = 0

    for i, step in ipairs(steps) do
        local wx, wy, inst, zone = getPrimaryStepCoord(step)
        local a = {
            origIndex = i,
            step = step,
            wx = wx,
            wy = wy,
            instance = inst,
            zone = zone,
            acceptIds = {},
            objIds = {},
            turninIds = {},
            questIds = {},
            unaccepted = 0,
            activeObj = 0,
            readyTurnin = 0,
            pendingTurnin = 0,
            missingPassed = 0,
            satisfied = 0,
            unlearnedProf = 0,
            passiveSkillObj = 0,
            unmetXP = hasUnmetXPReq(step, playerLevel),
            hasQuestGoal = false,
        }

        if step.elements then
            for _, el in ipairs(step.elements) do
                local qid = el.questId
                if qid and QUEST_TAGS[el.tag] and not el.textOnly and not el.skipIfMissing then
                    a.hasQuestGoal = true
                    if snapshot.onQuest[qid] and not activeQuestMatched[qid] then
                        activeQuestMatched[qid] = true
                        matchedActiveCount = matchedActiveCount + 1
                    end

                    if isUnlearnedProfession(el, step) then
                        a.unlearnedProf = a.unlearnedProf + 1
                    elseif isTurnedIn(qid) then
                        a.satisfied = a.satisfied + 1
                    elseif el.tag == "accept" then
                        if snapshot.onQuest[qid] or isOnQuest(qid) then
                            a.satisfied = a.satisfied + 1
                        else
                            a.unaccepted = a.unaccepted + 1
                            a.acceptIds[qid] = true
                            a.questIds[qid] = true
                        end
                    elseif el.tag == "complete" or el.tag == "finish" then
                        if snapshot.onQuest[qid] or isOnQuest(qid) then
                            if snapshot.ready[qid] or isComplete(qid) then
                                a.satisfied = a.satisfied + 1
                            elseif isCamping101Quest(el, step) then
                                a.passiveSkillObj = a.passiveSkillObj + 1
                            else
                                a.activeObj = a.activeObj + 1
                                a.objIds[qid] = true
                                a.questIds[qid] = true
                            end
                        elseif acceptAt[qid] and acceptAt[qid] < i then
                            a.missingPassed = a.missingPassed + 1
                        else
                            a.pendingObj = (a.pendingObj or 0) + 1
                            a.objIds[qid] = true
                            a.questIds[qid] = true
                        end
                    elseif el.tag == "turnin" then
                        if snapshot.onQuest[qid] or isOnQuest(qid) then
                            if snapshot.ready[qid] or isComplete(qid) then
                                a.readyTurnin = a.readyTurnin + 1
                                a.turninIds[qid] = true
                                a.questIds[qid] = true
                            elseif isCamping101Quest(el, step) then
                                a.passiveSkillObj = a.passiveSkillObj + 1
                            else
                                a.pendingTurnin = a.pendingTurnin + 1
                                a.turninIds[qid] = true
                                a.questIds[qid] = true
                            end
                        elseif acceptAt[qid] and acceptAt[qid] < i then
                            a.missingPassed = a.missingPassed + 1
                        else
                            a.pendingTurnin = a.pendingTurnin + 1
                            a.turninIds[qid] = true
                            a.questIds[qid] = true
                        end
                    end
                end
            end
        end

        if a.activeObj > 0 or a.readyTurnin > 0 or a.satisfied > 0 then
            highestFrontier = i
        end

        analyses[i] = a
    end

    if matchedActiveCount == 0 then
        return self:FindBestStep(guide), nil
    end

    local used = {}
    local doneSteps = {}
    local phase1Entries = {}
    local phase2Entries = {}
    local phase3Entries = {}
    local phase4Steps = {}

    local plannedAcceptIds = {}
    local handoffUnlockStep = {}
    local phase2Prereq = {}

    -- Pass 1: Done steps, unlearned profession steps, passed unowned steps, and Phase 1 local hub steps
    for i, a in ipairs(analyses) do
        local dPlayer = worldDist(HBD, pInst, px, py, a.instance, a.wx, a.wy)
        local onlyUnlearned = a.unlearnedProf > 0 and a.unaccepted == 0 and a.activeObj == 0 and
                                  a.readyTurnin == 0 and a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and
                                  a.passiveSkillObj == 0
        local allDone = a.satisfied > 0 and a.unaccepted == 0 and a.activeObj == 0 and
                            a.readyTurnin == 0 and a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and
                            a.missingPassed == 0 and a.passiveSkillObj == 0
        local onlyMissingPassed = a.missingPassed > 0 and i <= highestFrontier and
                                      a.unaccepted == 0 and a.activeObj == 0 and
                                      a.readyTurnin == 0 and a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and
                                      a.passiveSkillObj == 0

        if onlyUnlearned or allDone or onlyMissingPassed then
            used[i] = true
            doneSteps[#doneSteps + 1] = a.step
        elseif a.readyTurnin > 0 and a.pendingTurnin == 0 and a.activeObj == 0 and
            a.passiveSkillObj == 0 and not a.unmetXP and dPlayer and dPlayer <= 120 then
            -- Already standing right at the NPC to turn in a completed quest (with no incomplete turn-ins)
            used[i] = true
            phase1Entries[#phase1Entries + 1] = a
            for qid in pairs(a.acceptIds) do
                plannedAcceptIds[qid] = true
            end
        elseif a.unaccepted > 0 and a.activeObj == 0 and a.pendingTurnin == 0 and a.readyTurnin == 0 and
            a.missingPassed == 0 and a.passiveSkillObj == 0 and not a.unmetXP and
            dPlayer and dPlayer <= 350 then
            -- Local hub pickup before heading out to batch field objectives
            used[i] = true
            phase1Entries[#phase1Entries + 1] = a
            for qid in pairs(a.acceptIds) do
                plannedAcceptIds[qid] = true
            end
        end
    end

    -- Pass 2: Active field objectives + in-field chain handoffs (turnin + immediate followup accept)
    for i, a in ipairs(analyses) do
        if not used[i] then
            if a.activeObj > 0 and not a.unmetXP then
                used[i] = true
                phase2Entries[#phase2Entries + 1] = a
            elseif a.readyTurnin > 0 and a.unaccepted > 0 and a.pendingTurnin == 0 and
                a.passiveSkillObj == 0 and not a.unmetXP then
                used[i] = true
                phase2Entries[#phase2Entries + 1] = a
                for qid in pairs(a.acceptIds) do
                    handoffUnlockStep[qid] = i
                end
            end
        end
    end

    -- Pass 2b: Pull in objectives unlocked by local Phase 1 pickups or Phase 2 chain handoffs
    for i, a in ipairs(analyses) do
        if not used[i] and (a.pendingObj or 0) > 0 then
            local unlockedBy
            local shouldPull = false
            for qid in pairs(a.objIds) do
                if plannedAcceptIds[qid] then
                    shouldPull = true
                elseif handoffUnlockStep[qid] then
                    shouldPull = true
                    unlockedBy = handoffUnlockStep[qid]
                end
            end
            if shouldPull then
                used[i] = true
                phase2Entries[#phase2Entries + 1] = a
                if unlockedBy then
                    phase2Prereq[i] = unlockedBy
                end
            end
        end
    end

    -- Pass 3: Batched hub turn-in sweep (ready turn-ins + pending turn-ins tied to active/planned quests)
    for i, a in ipairs(analyses) do
        if not used[i] and (a.readyTurnin > 0 or a.pendingTurnin > 0) and
            a.activeObj == 0 and (a.pendingObj or 0) == 0 and
            a.passiveSkillObj == 0 and not a.unmetXP then
            local allowed = a.readyTurnin > 0
            if not allowed then
                for qid in pairs(a.turninIds) do
                    if snapshot.onQuest[qid] or plannedAcceptIds[qid] or handoffUnlockStep[qid] then
                        allowed = true
                        break
                    end
                end
            end
            if allowed then
                used[i] = true
                phase3Entries[#phase3Entries + 1] = a
            end
        end
    end

    -- Pass 4: Remainder of chapter in original guide order
    for i, a in ipairs(analyses) do
        if not used[i] then
            used[i] = true
            phase4Steps[#phase4Steps + 1] = a.step
        end
    end

    if #phase1Entries + #phase2Entries + #phase3Entries == 0 then
        return self:FindBestStep(guide), nil
    end

    -- Order each phase geographically, chaining end coords from phase to phase
    local curX, curY, curInst = px, py, pInst
    local orderedPhase1, _, end1X, end1Y, end1Inst =
        orderStepsByArea(phase1Entries, curX, curY, curInst, HBD, 200, false)
    local orderedPhase2, phase2Areas, end2X, end2Y, end2Inst =
        orderStepsByArea(phase2Entries, end1X, end1Y, end1Inst, HBD, 260, true, phase2Prereq)
    local orderedPhase3, phase3Hubs =
        orderStepsByArea(phase3Entries, end2X, end2Y, end2Inst, HBD, 200, false)

    -- Final dependency safety check: ensure no Phase 1 or Phase 2 step turns in a quest
    -- whose objective step appears later in Phase 2.
    local stepToAnalysis = {}
    for _, a in ipairs(analyses) do
        stepToAnalysis[a.step] = a
    end
    local lastPhase2ObjPos = {}
    for idx, s in ipairs(orderedPhase2) do
        local a = stepToAnalysis[s]
        if a then
            for qid in pairs(a.objIds) do
                lastPhase2ObjPos[qid] = idx
            end
        end
    end

    local safePhase1 = {}
    local safePhase2 = {}
    local deferredTurnins = {}

    for _, s in ipairs(orderedPhase1) do
        local a = stepToAnalysis[s]
        local defer = false
        if a then
            for qid in pairs(a.turninIds) do
                if lastPhase2ObjPos[qid] then
                    defer = true
                    break
                end
            end
        end
        if defer then
            deferredTurnins[#deferredTurnins + 1] = s
        else
            safePhase1[#safePhase1 + 1] = s
        end
    end

    for idx, s in ipairs(orderedPhase2) do
        local a = stepToAnalysis[s]
        local defer = false
        if a then
            for qid in pairs(a.turninIds) do
                local objPos = lastPhase2ObjPos[qid]
                if objPos and objPos > idx then
                    defer = true
                    break
                end
            end
        end
        if defer then
            deferredTurnins[#deferredTurnins + 1] = s
        else
            safePhase2[#safePhase2 + 1] = s
        end
    end

    for _, s in ipairs(deferredTurnins) do
        orderedPhase3[#orderedPhase3 + 1] = s
    end

    local merged = {}
    for _, s in ipairs(doneSteps) do merged[#merged + 1] = s end
    for _, s in ipairs(safePhase1) do merged[#merged + 1] = s end
    for _, s in ipairs(safePhase2) do merged[#merged + 1] = s end
    for _, s in ipairs(orderedPhase3) do merged[#merged + 1] = s end
    for _, s in ipairs(phase4Steps) do merged[#merged + 1] = s end

    -- Failsafe: guarantee exact step preservation
    if #merged ~= #steps then
        return self:FindBestStep(guide), nil
    end

    guide.steps = merged
    for idx, s in ipairs(merged) do
        s.index = idx
    end

    local startStep = math.max(1, math.min(#doneSteps + 1, #merged))
    local summary = {
        matchedQuests = matchedActiveCount,
        pickupSteps = #safePhase1,
        fieldAreas = phase2Areas,
        turninHubs = phase3Hubs,
    }
    return startStep, summary
end

function SmartStart:PickBestGuide(groupName)
    local targetGroup = groupName or addon.defaultGroup
    if not targetGroup then return nil end

    local guides = addon.GetActiveGuidesInGroup and addon.GetActiveGuidesInGroup(targetGroup) or {}
    if #guides == 0 then return nil end

    local playerLevel = UnitLevel("player") or addon.player.level or 1
    local playerZone = GetRealZoneText and GetRealZoneText() or ""
    local playerRace = addon.player and addon.player.race or select(2, UnitRace("player"))
    local snapshot = self:GetQuestLogSnapshot()

    -- Ensure nearby candidate chapters are parsed so we can match active Quest Log IDs
    local zoneLower = playerZone:lower()
    for _, guide in ipairs(guides) do
        if not guide.steps and addon.FetchGuide then
            local lo, hi = parseLevelRange(guide)
            local inRange = lo and hi and playerLevel >= (lo - 6) and playerLevel <= (hi + 6)
            local zoneMatch = zoneLower ~= "" and (guide.name or ""):lower():find(zoneLower, 1, true)
            if inRange or zoneMatch then
                addon:FetchGuide(guide)
            end
        end
    end

    local bestGuide, bestScore = nil, -math.huge
    for _, guide in ipairs(guides) do
        local s = scoreGuideCandidate(guide, playerLevel, playerZone, playerRace, snapshot)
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

    -- Force route optimization during LoadGuide
    addon._forceSmartRoute = true
    addon._lastSmartRouteSummary = nil
    addon:LoadGuide(guide)
    addon._forceSmartRoute = nil

    local loaded = addon.currentGuide
    local targetStep = addon.GetGuideProgress and addon.GetGuideProgress() or 1
    local summary = addon._lastSmartRouteSummary

    if summary and summary.matchedQuests and summary.matchedQuests > 0 then
        addon.comms.PrettyPrint(
            L("Smart Sync loaded %s (step %d) — %d active quests across %d area(s), then %d turn-in hub(s)."),
            loaded and loaded.name or guide.name,
            targetStep,
            summary.matchedQuests,
            summary.fieldAreas or 0,
            summary.turninHubs or 0
        )
    else
        if loaded and (not targetStep or targetStep <= 1) then
            local fallbackStep = self:FindBestStep(loaded)
            if fallbackStep and addon.SetStep and fallbackStep ~= targetStep then
                addon.SetStep(fallbackStep)
                targetStep = fallbackStep
            end
        end
        addon.comms.PrettyPrint(L("Smart Sync loaded %s (step %d)"), loaded and loaded.name or guide.name, targetStep or 1)
    end
    return true
end
