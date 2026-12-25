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

local function isIgnoredRepeatable(id, inGuide)
    if addon.ShouldIgnoreRepeatableQuest then
        return addon.ShouldIgnoreRepeatableQuest(id, inGuide)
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

local function isClassTrainerElement(el)
    if not (el and el.tag == "trainer" and not el.textOnly) then return false end
    local text = type(el.text) == "string" and el.text or ""
    if text:find("Camping 101", 1, true) or text:find("has no ", 1, true) or
        text:find("Woo Ping", 1, true) or text:find("Buliwyf", 1, true) or
        text:find("Ilyenia", 1, true) then
        return false
    end
    return true
end

local function needsClassTraining(playerLevel)
    if not playerLevel or playerLevel < 2 then return false end
    local lastTrained = (JJLBCData and JJLBCData.lastTrainedLevel) or 1
    return math.floor(playerLevel / 2) > math.floor(lastTrained / 2)
end

local function isTrainerStepDone(step)
    return step and step.stepId and JJLBCData and JJLBCData.completedTrainerSteps and
               JJLBCData.completedTrainerSteps[step.stepId] and true or false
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
        if addon.ShouldIgnoreRepeatableQuest and addon.ShouldIgnoreRepeatableQuest(qid, false) and
            addon.HasCompletedQuestOnce and addon.HasCompletedQuestOnce(qid) then
            return
        end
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
                    elseif isIgnoredRepeatable(el.questId, true) then
                        -- Skip pure or already-completed repeatable quests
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
                elseif isClassTrainerElement(el) and needsClassTraining(playerLevel) and not isTrainerStepDone(step) then
                    hasQuestGoal = true
                    allSatisfied = false
                    break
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

-- Cluster steps into typed, dependency-safe objective areas and turn-in/pickup hubs,
-- order them into a smooth "Giant Circle" zone loop that turns in ready quests on the way,
-- and refine with dependency-respecting Or-opt-1 and 2-opt passes.
local function orderZoneLoop(entries, startX, startY, startInst, HBD, hardPrereqs, softPrereqs, endAnchor)
    if #entries == 0 then
        return {}, 0, 0
    end

    hardPrereqs = hardPrereqs or {}
    softPrereqs = softPrereqs or {}

    local function hasDirectEdge(idxA, idxB)
        return (hardPrereqs[idxB] and hardPrereqs[idxB][idxA]) or
                   (hardPrereqs[idxA] and hardPrereqs[idxA][idxB]) or
                   (softPrereqs[idxB] and softPrereqs[idxB][idxA]) or
                   (softPrereqs[idxA] and softPrereqs[idxA][idxB]) or false
    end

    local function hardPrereqKeyFor(origIdx)
        local reqs = hardPrereqs[origIdx]
        if not reqs then return "" end
        local keys = {}
        for k in pairs(reqs) do
            keys[#keys + 1] = k
        end
        if #keys == 0 then return "" end
        table.sort(keys)
        return table.concat(keys, ",")
    end

    local clusters = {}
    local unclustered = {}
    local stepToCluster = {}

    for _, entry in ipairs(entries) do
        local isObj = (entry.activeObj > 0 or (entry.pendingObj or 0) > 0)
        if entry.wx and entry.wy and entry.instance then
            local radius = isObj and 260 or 180
            local prereqKey = isObj and "" or hardPrereqKeyFor(entry.origIndex)
            local targetCluster
            for _, c in ipairs(clusters) do
                if c.instance == entry.instance and c.isObj == isObj and
                    (isObj or c.hardPrereqKey == prereqKey) then
                    local d = worldDist(HBD, c.instance, c.cx, c.cy, entry.instance, entry.wx, entry.wy)
                    if d and d <= radius then
                        local conflict = false
                        for _, m in ipairs(c.entries) do
                            if hasDirectEdge(entry.origIndex, m.origIndex) then
                                conflict = true
                                break
                            end
                        end
                        if not conflict then
                            targetCluster = c
                            break
                        end
                    end
                end
            end
            if not targetCluster then
                targetCluster = {
                    id = #clusters + 1,
                    instance = entry.instance,
                    isObj = isObj,
                    hardPrereqKey = prereqKey,
                    sumX = 0,
                    sumY = 0,
                    cx = entry.wx,
                    cy = entry.wy,
                    entries = {},
                    questSet = {},
                    questCount = 0,
                    minOrigIndex = entry.origIndex,
                    hasReadyTurnin = false,
                    hasPendingTurnin = false,
                    hasUnaccepted = false,
                }
                clusters[#clusters + 1] = targetCluster
            end
            targetCluster.entries[#targetCluster.entries + 1] = entry
            targetCluster.sumX = targetCluster.sumX + entry.wx
            targetCluster.sumY = targetCluster.sumY + entry.wy
            targetCluster.cx = targetCluster.sumX / #targetCluster.entries
            targetCluster.cy = targetCluster.sumY / #targetCluster.entries
            if entry.origIndex < targetCluster.minOrigIndex then
                targetCluster.minOrigIndex = entry.origIndex
            end
            if entry.readyTurnin > 0 then targetCluster.hasReadyTurnin = true end
            if entry.pendingTurnin > 0 then targetCluster.hasPendingTurnin = true end
            if entry.unaccepted > 0 then targetCluster.hasUnaccepted = true end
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

    -- Translate step-level hard prerequisites to cluster-level edges
    local clusterHardReqs = {}
    local clusterSoftReqs = {}

    for _, c in ipairs(clusters) do
        for _, e in ipairs(c.entries) do
            local reqs = hardPrereqs[e.origIndex]
            if reqs then
                for reqStep in pairs(reqs) do
                    local reqCid = stepToCluster[reqStep]
                    if reqCid and reqCid ~= c.id then
                        clusterHardReqs[c.id] = clusterHardReqs[c.id] or {}
                        clusterHardReqs[c.id][reqCid] = true
                    end
                end
            end
        end
    end

    -- Check if targetCid is reachable from startCid via existing prerequisite edges
    -- (i.e. startCid already depends directly or transitively on targetCid).
    local function canReach(startCid, targetCid)
        local seen = {}
        local stack = { startCid }
        while #stack > 0 do
            local cur = stack[#stack]
            stack[#stack] = nil
            if cur == targetCid then return true end
            if not seen[cur] then
                seen[cur] = true
                local h = clusterHardReqs[cur]
                if h then
                    for req in pairs(h) do
                        if not seen[req] then stack[#stack + 1] = req end
                    end
                end
                local s = clusterSoftReqs[cur]
                if s then
                    for req in pairs(s) do
                        if not seen[req] then stack[#stack + 1] = req end
                    end
                end
            end
        end
        return false
    end

    -- Translate soft prerequisites, dropping any edge that duplicates a hard edge or creates a cycle
    for _, c in ipairs(clusters) do
        for _, e in ipairs(c.entries) do
            local reqs = softPrereqs[e.origIndex]
            if reqs then
                for reqStep in pairs(reqs) do
                    local reqCid = stepToCluster[reqStep]
                    if reqCid and reqCid ~= c.id and
                        not (clusterHardReqs[c.id] and clusterHardReqs[c.id][reqCid]) and
                        not (clusterSoftReqs[c.id] and clusterSoftReqs[c.id][reqCid]) then
                        if not canReach(reqCid, c.id) then
                            clusterSoftReqs[c.id] = clusterSoftReqs[c.id] or {}
                            clusterSoftReqs[c.id][reqCid] = true
                        end
                    end
                end
            end
        end
    end

    local visited = {}
    local order = {}
    local curX, curY, curInst = startX, startY, startInst
    local dirX, dirY
    local remaining = #clusters

    local function reqsMet(reqMap)
        if not reqMap then return true end
        for reqId in pairs(reqMap) do
            if not visited[reqId] then return false end
        end
        return true
    end

    local function scoreCluster(c)
        local d = worldDist(HBD, curInst, curX, curY, c.instance, c.cx, c.cy)
        if not d then
            return 1e9 + c.minOrigIndex
        end

        local score
        if d <= 220 then
            score = d * 0.5
            if not c.isObj and c.hasUnaccepted then
                score = score - 40 -- grab nearby follow-ups before leaving town
            elseif c.isObj then
                score = score - 20 -- finish nearby area objectives
            end
        else
            score = d
            if c.isObj and c.questCount > 1 then
                score = score / (1 + 0.12 * math.min(c.questCount - 1, 5))
            end
            if not c.isObj and c.hasReadyTurnin and c.hasUnaccepted then
                score = score * 0.82 -- stop at handoff hubs on the way
            elseif not c.isObj and (c.hasReadyTurnin or c.hasPendingTurnin) and d <= 600 then
                score = score * 0.90 -- turn in nearby completed quests without big detours
            end
            if dirX and dirY and d > 1 and curInst == c.instance and curX and curY then
                local vx, vy = c.cx - curX, c.cy - curY
                local len = math.sqrt(vx * vx + vy * vy)
                if len > 1e-6 then
                    local ux, uy = vx / len, vy / len
                    local cosTheta = dirX * ux + dirY * uy
                    if cosTheta < -0.25 then
                        score = score * (1 + 0.30 * (-cosTheta)) -- penalize U-turns
                    elseif cosTheta > 0.25 then
                        score = score * 0.94 -- reward smooth forward circle
                    end
                end
            end
            if endAnchor and endAnchor.instance == c.instance then
                local dEnd = worldDist(HBD, c.instance, c.cx, c.cy, endAnchor.instance, endAnchor.wx, endAnchor.wy)
                if dEnd then
                    score = score - 0.22 * dEnd -- save stops near the next chapter phase for the end
                end
            end
        end

        return score
    end

    while remaining > 0 do
        local bestIdx, bestScore
        -- Prefer clusters satisfying both hard and soft prerequisites
        for i, c in ipairs(clusters) do
            if not visited[i] and reqsMet(clusterHardReqs[i]) and reqsMet(clusterSoftReqs[i]) then
                local s = scoreCluster(c)
                if not bestScore or s < bestScore then
                    bestScore = s
                    bestIdx = i
                end
            end
        end

        -- Fallback 1: relax soft prerequisites
        if not bestIdx then
            for i, c in ipairs(clusters) do
                if not visited[i] and reqsMet(clusterHardReqs[i]) then
                    local s = scoreCluster(c)
                    if not bestScore or s < bestScore then
                        bestScore = s
                        bestIdx = i
                    end
                end
            end
        end

        -- Fallback 2: relax hard prerequisites (cycle failsafe)
        if not bestIdx then
            for i, c in ipairs(clusters) do
                if not visited[i] then
                    local d = worldDist(HBD, curInst, curX, curY, c.instance, c.cx, c.cy)
                    local s = d or (1e9 + c.minOrigIndex)
                    if not bestScore or s < bestScore then
                        bestScore = s
                        bestIdx = i
                    end
                end
            end
        end

        if not bestIdx then break end
        visited[bestIdx] = true
        remaining = remaining - 1

        local chosen = clusters[bestIdx]
        order[#order + 1] = chosen

        if curInst == chosen.instance and curX and curY then
            local vx, vy = chosen.cx - curX, chosen.cy - curY
            local len = math.sqrt(vx * vx + vy * vy)
            if len > 50 then
                dirX, dirY = vx / len, vy / len
            end
        else
            dirX, dirY = nil, nil
        end
        curX, curY, curInst = chosen.cx, chosen.cy, chosen.instance
    end

    -- Dependency-respecting Or-opt-1 + 2-opt refinement pass
    if #order >= 3 and #order <= 40 and startX and startY and startInst then
        local function isValidOrder(seq)
            local pos = {}
            for idx, c in ipairs(seq) do
                pos[c.id] = idx
            end
            for idx, c in ipairs(seq) do
                local h = clusterHardReqs[c.id]
                if h then
                    for reqId in pairs(h) do
                        local p = pos[reqId]
                        if p and p >= idx then return false end
                    end
                end
                local s = clusterSoftReqs[c.id]
                if s then
                    for reqId in pairs(s) do
                        local p = pos[reqId]
                        if p and p >= idx then return false end
                    end
                end
            end
            return true
        end

        local function pathCost(seq)
            local first = seq[1]
            local dFirst = worldDist(HBD, startInst, startX, startY, first.instance, first.cx, first.cy)
            local cost = dFirst or 1e9
            if dFirst and dFirst <= 220 then
                cost = cost - 80 -- avoid walking away from a stop under the player's feet
            end
            for k = 1, #seq - 1 do
                local a, b = seq[k], seq[k + 1]
                local d = worldDist(HBD, a.instance, a.cx, a.cy, b.instance, b.cx, b.cy)
                cost = cost + (d or 1e9)
            end
            if endAnchor then
                local last = seq[#seq]
                local dEnd = worldDist(HBD, last.instance, last.cx, last.cy, endAnchor.instance, endAnchor.wx, endAnchor.wy)
                if dEnd then
                    cost = cost + 0.45 * dEnd
                end
            end
            return cost
        end

        local bestCost = pathCost(order)
        local m = #order
        for _ = 1, 4 do
            local improved = false
            -- Or-opt-1 relocation
            for i = 1, m do
                if improved then break end
                for j = 1, m do
                    if j ~= i then
                        local cand = {}
                        local item = order[i]
                        for k = 1, m do
                            if k ~= i then
                                cand[#cand + 1] = order[k]
                            end
                        end
                        table.insert(cand, j, item)
                        if isValidOrder(cand) then
                            local cCost = pathCost(cand)
                            if cCost + 15 < bestCost then
                                order = cand
                                bestCost = cCost
                                improved = true
                                break
                            end
                        end
                    end
                end
            end
            -- 2-opt segment reversal
            if not improved then
                for i = 1, m - 1 do
                    if improved then break end
                    for j = i + 1, m do
                        local cand = {}
                        for k = 1, i - 1 do cand[k] = order[k] end
                        for k = i, j do cand[k] = order[i + j - k] end
                        for k = j + 1, m do cand[k] = order[k] end
                        if isValidOrder(cand) then
                            local cCost = pathCost(cand)
                            if cCost + 15 < bestCost then
                                order = cand
                                bestCost = cCost
                                improved = true
                                break
                            end
                        end
                    end
                end
            end
            if not improved then break end
        end
    end

    local ordered = {}
    local fieldAreas, turninHubs = 0, 0
    for _, c in ipairs(order) do
        table.sort(c.entries, function(a, b) return a.origIndex < b.origIndex end)
        for _, e in ipairs(c.entries) do
            ordered[#ordered + 1] = e.step
        end
        if c.isObj then
            fieldAreas = fieldAreas + 1
        else
            turninHubs = turninHubs + 1
        end
    end

    table.sort(unclustered, function(a, b) return a.origIndex < b.origIndex end)
    for _, e in ipairs(unclustered) do
        ordered[#ordered + 1] = e.step
    end

    return ordered, fieldAreas, turninHubs
end

-- Reorder the active guide clone into a dependency-aware Giant-Circle zone loop:
--   done -> area objectives + on-the-way turn-ins/handoffs -> rest of chapter
-- Returns startStep, summary (or startStep, nil when no reordering was needed).
function SmartStart:OptimizeRouteForQuestLog(guide, savedStepIndex, preserveStepOnNoMatch)
    if not (guide and guide.steps and #guide.steps >= 2) or guide.empty then
        return nil, nil
    end

    -- Skip reordering for legacy guides using sticky/completewith/requires/label flow control
    for _, step in ipairs(guide.steps) do
        if step.sticky or step.completewith or step.requires or step.label then
            if preserveStepOnNoMatch then return nil, nil end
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
            unfinishedTrainer = 0,
            unmetXP = hasUnmetXPReq(step, playerLevel),
            hasQuestGoal = false,
        }

        if step.elements then
            local trainerPending = needsClassTraining(playerLevel) and not isTrainerStepDone(step)
            for _, el in ipairs(step.elements) do
                if trainerPending and isClassTrainerElement(el) then
                    a.unfinishedTrainer = a.unfinishedTrainer + 1
                end
                local qid = el.questId
                if qid and QUEST_TAGS[el.tag] and not el.textOnly and not el.skipIfMissing then
                    a.hasQuestGoal = true
                    if snapshot.onQuest[qid] and not activeQuestMatched[qid] then
                        activeQuestMatched[qid] = true
                        matchedActiveCount = matchedActiveCount + 1
                    end

                    if isUnlearnedProfession(el, step) then
                        a.unlearnedProf = a.unlearnedProf + 1
                    elseif isIgnoredRepeatable(qid, true) then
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
        if preserveStepOnNoMatch then return nil, nil end
        return self:FindBestStep(guide), nil
    end

    local used = {}
    local doneSteps = {}
    local loopEntries = {}
    local inLoop = {}
    local phase4Steps = {}

    local function isOnlyPassiveSkill(a)
        return a.passiveSkillObj > 0 and a.activeObj == 0 and a.readyTurnin == 0 and
                   a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and a.unaccepted == 0
    end

    local function isLocalPickupEligible(i, a)
        -- Do not pull pickups from ahead of the current chapter frontier
        if i > highestFrontier and not (savedStepIndex and i <= savedStepIndex) then
            return false
        end

        -- Do not pull a follow-up accept when the preceding step turns in a quest at the same NPC
        local prev = analyses[i - 1]
        if prev and prev.step and prev.step.elements then
            local dPrev = worldDist(HBD, prev.instance, prev.wx, prev.wy, a.instance, a.wx, a.wy)
            local sameNpc = (dPrev and dPrev <= 40) or
                                (a.step.title and prev.step.title and a.step.title ~= "" and
                                    a.step.title == prev.step.title)
            if sameNpc then
                for _, el in ipairs(prev.step.elements) do
                    if el.tag == "turnin" and el.questId and not isTurnedIn(el.questId) then
                        return false
                    end
                end
            end
        end

        -- When QuestieDB is loaded, skip pickups whose prerequisites/level are not yet met
        if addon.questieDB and type(addon.questieDB.GetQuest) == "function" and
            type(addon.questieDB.IsDoable) == "function" then
            for qid in pairs(a.acceptIds) do
                local okQ, q = pcall(addon.questieDB.GetQuest, addon.questieDB, qid)
                if okQ and q then
                    local okD, doable = pcall(addon.questieDB.IsDoable, addon.questieDB, qid)
                    if okD and not doable then
                        return false
                    end
                end
            end
        end

        return true
    end

    -- Pass 1: Done steps, unlearned profession steps, passed unowned steps, and initial loop seeds
    for i, a in ipairs(analyses) do
        local dPlayer = worldDist(HBD, pInst, px, py, a.instance, a.wx, a.wy)
        local onlyUnlearned = a.unlearnedProf > 0 and a.unaccepted == 0 and a.activeObj == 0 and
                                  a.readyTurnin == 0 and a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and
                                  a.passiveSkillObj == 0 and a.unfinishedTrainer == 0
        local allDone = a.satisfied > 0 and a.unaccepted == 0 and a.activeObj == 0 and
                            a.readyTurnin == 0 and a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and
                            a.missingPassed == 0 and a.passiveSkillObj == 0 and a.unfinishedTrainer == 0
        local onlyMissingPassed = a.missingPassed > 0 and i <= highestFrontier and
                                      a.unaccepted == 0 and a.activeObj == 0 and
                                      a.readyTurnin == 0 and a.pendingTurnin == 0 and (a.pendingObj or 0) == 0 and
                                      a.passiveSkillObj == 0 and a.unfinishedTrainer == 0
        local onlyPassiveSkill = isOnlyPassiveSkill(a)

        if onlyUnlearned or allDone or onlyMissingPassed then
            used[i] = true
            doneSteps[#doneSteps + 1] = a.step
        elseif a.activeObj > 0 and not a.unmetXP then
            used[i] = true
            loopEntries[#loopEntries + 1] = a
            inLoop[i] = a
        elseif a.readyTurnin > 0 and not onlyPassiveSkill and not a.unmetXP then
            used[i] = true
            loopEntries[#loopEntries + 1] = a
            inLoop[i] = a
        elseif a.pendingTurnin > 0 and a.activeObj == 0 and (a.pendingObj or 0) == 0 and
            not onlyPassiveSkill and not a.unmetXP then
            local hasActiveTurnin = false
            for qid in pairs(a.turninIds) do
                if snapshot.onQuest[qid] then
                    hasActiveTurnin = true
                    break
                end
            end
            if hasActiveTurnin then
                used[i] = true
                loopEntries[#loopEntries + 1] = a
                inLoop[i] = a
            end
        elseif a.unaccepted > 0 and a.activeObj == 0 and a.pendingTurnin == 0 and a.readyTurnin == 0 and
            a.missingPassed == 0 and not onlyPassiveSkill and not a.unmetXP and
            dPlayer and dPlayer <= 350 and isLocalPickupEligible(i, a) then
            used[i] = true
            loopEntries[#loopEntries + 1] = a
            inLoop[i] = a
        elseif a.unfinishedTrainer > 0 and not a.unmetXP and a.activeObj == 0 and a.pendingTurnin == 0 and
            ((dPlayer and dPlayer <= 350) or (i <= highestFrontier and a.satisfied > 0)) then
            used[i] = true
            loopEntries[#loopEntries + 1] = a
            inLoop[i] = a
        end
    end

    -- 1-hop same-zone chain expansion from quests accepted in the loop
    local acceptedInLoop = {}
    for _, a in ipairs(loopEntries) do
        for qid in pairs(a.acceptIds) do
            acceptedInLoop[qid] = acceptedInLoop[qid] or a
        end
    end

    -- Pass 2a: Pull in objectives unlocked by loop pickups/handoffs in the same zone
    for i, a in ipairs(analyses) do
        if not used[i] and (a.pendingObj or 0) > 0 and not a.unmetXP and not isOnlyPassiveSkill(a) then
            local unlocked = false
            for qid in pairs(a.objIds) do
                local src = acceptedInLoop[qid]
                if src and (not a.zone or not src.zone or a.zone == src.zone) then
                    unlocked = true
                    break
                end
            end
            if unlocked then
                used[i] = true
                loopEntries[#loopEntries + 1] = a
                inLoop[i] = a
                for qid in pairs(a.acceptIds) do
                    acceptedInLoop[qid] = acceptedInLoop[qid] or a
                end
            end
        end
    end

    -- Pass 2b: Pull in same-zone turn-in stops whose turn-ins are 100% covered by active or loop-accepted quests
    for i, a in ipairs(analyses) do
        if not used[i] and a.pendingTurnin > 0 and a.activeObj == 0 and (a.pendingObj or 0) == 0 and
            not a.unmetXP and not isOnlyPassiveSkill(a) then
            local allCovered = true
            local hasSameZoneAccepted = false
            local anyTurnin = false
            for qid in pairs(a.turninIds) do
                anyTurnin = true
                local src = acceptedInLoop[qid]
                if not (snapshot.onQuest[qid] or src) then
                    allCovered = false
                    break
                end
                if src and (not a.zone or not src.zone or a.zone == src.zone) then
                    hasSameZoneAccepted = true
                end
            end
            if anyTurnin and allCovered and hasSameZoneAccepted then
                used[i] = true
                loopEntries[#loopEntries + 1] = a
                inLoop[i] = a
            end
        end
    end

    -- Pass 3: Remainder of chapter in original guide order.
    -- When re-routing mid-chapter, keep upcoming steps (>= savedStepIndex) ahead of
    -- earlier skipped unaccepted steps so the loop finishes right into your next zone/hub.
    local stepToAnalysis = {}
    local aheadSteps = {}
    local skippedEarlierSteps = {}
    for i, a in ipairs(analyses) do
        stepToAnalysis[a.step] = a
        if not used[i] then
            used[i] = true
            if savedStepIndex and savedStepIndex > 1 and i < savedStepIndex then
                skippedEarlierSteps[#skippedEarlierSteps + 1] = a.step
            else
                aheadSteps[#aheadSteps + 1] = a.step
            end
        end
    end
    for _, s in ipairs(aheadSteps) do phase4Steps[#phase4Steps + 1] = s end
    for _, s in ipairs(skippedEarlierSteps) do phase4Steps[#phase4Steps + 1] = s end

    if #loopEntries == 0 then
        if preserveStepOnNoMatch then return nil, nil end
        return self:FindBestStep(guide), nil
    end

    -- Choose endAnchor from the first positioned phase4 step matching pInst (preferring majority zone of loopEntries)
    local zoneCounts = {}
    local majorityZone, majorityCount = nil, 0
    for _, a in ipairs(loopEntries) do
        if a.zone then
            local cnt = (zoneCounts[a.zone] or 0) + 1
            zoneCounts[a.zone] = cnt
            if cnt > majorityCount then
                majorityCount = cnt
                majorityZone = a.zone
            end
        end
    end

    local endAnchor, fallbackAnchor
    for _, s in ipairs(phase4Steps) do
        local a = stepToAnalysis[s]
        if a and a.wx and a.wy and a.instance and (not pInst or a.instance == pInst) then
            if not fallbackAnchor then
                fallbackAnchor = a
            end
            if majorityZone and a.zone == majorityZone then
                endAnchor = a
                break
            end
        end
    end
    endAnchor = endAnchor or fallbackAnchor

    -- Build hard and soft prerequisite maps across loopEntries
    local acceptStepByQuest = {}
    local objStepsByQuest = {}
    for _, a in ipairs(loopEntries) do
        for qid in pairs(a.acceptIds) do
            if not acceptStepByQuest[qid] or a.origIndex < acceptStepByQuest[qid] then
                acceptStepByQuest[qid] = a.origIndex
            end
        end
        for qid in pairs(a.objIds) do
            objStepsByQuest[qid] = objStepsByQuest[qid] or {}
            objStepsByQuest[qid][#objStepsByQuest[qid] + 1] = a.origIndex
        end
    end

    local hardPrereqs = {}
    local softPrereqs = {}
    local function addEdge(tbl, fromIdx, toIdx)
        if not fromIdx or not toIdx or fromIdx == toIdx then return end
        tbl[toIdx] = tbl[toIdx] or {}
        tbl[toIdx][fromIdx] = true
    end

    for _, a in ipairs(loopEntries) do
        for qid in pairs(a.objIds) do
            local accIdx = acceptStepByQuest[qid]
            if accIdx and accIdx ~= a.origIndex then
                addEdge(hardPrereqs, accIdx, a.origIndex)
            end
        end
        for qid in pairs(a.turninIds) do
            if not (snapshot.ready[qid] or isComplete(qid) or isTurnedIn(qid)) then
                local objs = objStepsByQuest[qid]
                if objs then
                    for _, objIdx in ipairs(objs) do
                        if objIdx ~= a.origIndex then
                            addEdge(hardPrereqs, objIdx, a.origIndex)
                        end
                    end
                end
            end
            local accIdx = acceptStepByQuest[qid]
            if accIdx and accIdx ~= a.origIndex then
                local dPlayerT = worldDist(HBD, pInst, px, py, a.instance, a.wx, a.wy)
                if a.readyTurnin == 0 then
                    addEdge(hardPrereqs, accIdx, a.origIndex)
                elseif not dPlayerT or dPlayerT > 250 then
                    -- Soft edge: batch courier follow-ups when not already standing next to the ready hub
                    addEdge(softPrereqs, accIdx, a.origIndex)
                end
            end
        end
    end

    local orderedLoop, fieldAreas, turninHubs =
        orderZoneLoop(loopEntries, px, py, pInst, HBD, hardPrereqs, softPrereqs, endAnchor)

    -- Final dependency safety check on orderedLoop: ensure no step turns in an incomplete quest
    -- before its latest objective step in orderedLoop.
    local maxPasses = #orderedLoop * 2
    local pass = 0
    while pass < maxPasses do
        pass = pass + 1
        local lastObjPos = {}
        for idx, s in ipairs(orderedLoop) do
            local a = stepToAnalysis[s]
            if a then
                for qid in pairs(a.objIds) do
                    lastObjPos[qid] = idx
                end
            end
        end
        local moved = false
        for idx, s in ipairs(orderedLoop) do
            local a = stepToAnalysis[s]
            if a then
                local targetPos = idx
                for qid in pairs(a.turninIds) do
                    if not (snapshot.ready[qid] or isComplete(qid) or isTurnedIn(qid)) then
                        local objPos = lastObjPos[qid]
                        if objPos and objPos > targetPos then
                            targetPos = objPos
                        end
                    end
                end
                if targetPos > idx then
                    table.remove(orderedLoop, idx)
                    table.insert(orderedLoop, targetPos, s)
                    moved = true
                    break
                end
            end
        end
        if not moved then break end
    end

    local merged = {}
    for _, s in ipairs(doneSteps) do merged[#merged + 1] = s end
    for _, s in ipairs(orderedLoop) do merged[#merged + 1] = s end
    for _, s in ipairs(phase4Steps) do merged[#merged + 1] = s end

    -- Failsafe: guarantee exact step preservation
    if #merged ~= #steps then
        if preserveStepOnNoMatch then return nil, nil end
        return self:FindBestStep(guide), nil
    end

    guide.steps = merged
    for idx, s in ipairs(merged) do
        s.index = idx
    end

    local startStep = math.max(1, math.min(#doneSteps + 1, #merged))
    local summary = {
        matchedQuests = matchedActiveCount,
        fieldAreas = fieldAreas,
        turninHubs = turninHubs,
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
            L("Smart Sync loaded %s (step %d) — %d active quests routed across %d area(s) and %d turn-in stop(s)."),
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

function SmartStart:InitLiveSync()
    if self._liveSyncFrame then return end
    if not CreateFrame then return end

    local liveSyncFrame = CreateFrame("Frame")
    self._liveSyncFrame = liveSyncFrame
    local lastAutoResync = 0
    local resyncScheduled = false
    local zoneCheckScheduled = false
    local incompleteCamping101 = {}

    local function isDialogOpen()
        local frames = { _G.GossipFrame, _G.QuestFrame, _G.MerchantFrame, _G.ClassTrainerFrame }
        for _, f in ipairs(frames) do
            if f and f:IsShown() then return true end
        end
        return false
    end

    local function canAutoSync()
        if not (addon.settings and addon.settings.profile and addon.settings.profile.smartQuestSync ~= false) then
            return false
        end
        if addon.isPaused or addon.isHidden then return false end
        if InCombatLockdown and InCombatLockdown() then return false end
        if IsInInstance and IsInInstance() then return false end
        local guide = addon.currentGuide
        if not (guide and not guide.empty and guide.steps and #guide.steps >= 2) then return false end
        for _, step in ipairs(guide.steps) do
            if step.sticky or step.completewith or step.requires or step.label then
                return false
            end
        end
        return true
    end

    local function isQuestOnActiveStep(qid)
        if not (qid and addon.RXPFrame and addon.RXPFrame.activeSteps) then return false end
        for _, step in pairs(addon.RXPFrame.activeSteps) do
            for _, el in pairs(step.elements or {}) do
                if el.questId == qid and QUEST_TAGS[el.tag] then
                    return true
                end
            end
        end
        return false
    end

    local function isQuestInGuide(guide, qid)
        if not (guide and guide.steps and qid) then return false end
        for _, step in ipairs(guide.steps) do
            for _, el in ipairs(step.elements or {}) do
                if el.questId == qid and QUEST_TAGS[el.tag] then
                    return true
                end
            end
        end
        return false
    end

    local function guideHasRemainingWorkInZone(guide, mapID)
        if not (guide and guide.steps and mapID) then return false end
        local snapshot = SmartStart:GetQuestLogSnapshot()
        for _, step in ipairs(guide.steps) do
            local inZone = false
            for _, el in ipairs(step.elements or {}) do
                if el.zone == mapID then
                    inZone = true
                    break
                end
            end
            if inZone then
                for _, el in ipairs(step.elements or {}) do
                    local qid = el.questId
                    if qid and QUEST_TAGS[el.tag] and not el.textOnly and not el.skipIfMissing then
                        if not isUnlearnedProfession(el, step) and
                            not isIgnoredRepeatable(qid, true) and
                            not isTurnedIn(qid) then
                            local inLog = snapshot.onQuest[qid] or isOnQuest(qid)
                            local ready = snapshot.ready[qid] or isComplete(qid)
                            if el.tag == "accept" and not inLog then
                                return true
                            elseif (el.tag == "complete" or el.tag == "finish") and inLog and not ready and
                                not isCamping101Quest(el, step) then
                                return true
                            elseif el.tag == "turnin" and inLog and ready then
                                return true
                            end
                        end
                    end
                end
            end
        end
        return false
    end

    local function scheduleSilentResync(delay, retried)
        if resyncScheduled or not (C_Timer and C_Timer.After) then return end
        local now = GetTime and GetTime() or 0
        if not retried and now - lastAutoResync < 5 then return end
        resyncScheduled = true
        C_Timer.After(delay or 1.5, function()
            resyncScheduled = false
            if not (addon.settings and addon.settings.profile and addon.settings.profile.smartQuestSync ~= false) then
                return
            end
            if addon.isPaused or addon.isHidden then return end
            if isDialogOpen() or (InCombatLockdown and InCombatLockdown()) then
                if not retried then
                    scheduleSilentResync(1.5, true)
                end
                return
            end
            if not canAutoSync() then return end
            local tNow = GetTime and GetTime() or 0
            if tNow - lastAutoResync < 5 then return end
            lastAutoResync = tNow
            addon:ReloadGuide(true)
        end)
    end

    liveSyncFrame:RegisterEvent("QUEST_ACCEPTED")
    liveSyncFrame:RegisterEvent("QUEST_TURNED_IN")
    liveSyncFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    liveSyncFrame:RegisterEvent("QUEST_LOG_UPDATE")

    liveSyncFrame:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" then
            if not canAutoSync() then return end
            local qid = event == "QUEST_ACCEPTED" and (arg2 or arg1) or arg1
            if qid and not isQuestOnActiveStep(qid) and isQuestInGuide(addon.currentGuide, qid) then
                scheduleSilentResync(1.5)
            end
        elseif event == "QUEST_LOG_UPDATE" then
            if not canAutoSync() then return end
            local guide = addon.currentGuide
            for _, step in ipairs(guide.steps) do
                for _, el in ipairs(step.elements or {}) do
                    local qid = el.questId
                    if qid and isCamping101Quest(el, step) and isOnQuest(qid) then
                        if isComplete(qid) then
                            if incompleteCamping101[qid] then
                                incompleteCamping101[qid] = nil
                                if not isQuestOnActiveStep(qid) then
                                    scheduleSilentResync(1.5)
                                end
                            end
                        else
                            incompleteCamping101[qid] = true
                        end
                    end
                end
            end
        elseif event == "ZONE_CHANGED_NEW_AREA" then
            if zoneCheckScheduled or not (C_Timer and C_Timer.After) then return end
            zoneCheckScheduled = true
            C_Timer.After(2.0, function()
                zoneCheckScheduled = false
                if not canAutoSync() then return end
                local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
                if not mapID then return end
                if guideHasRemainingWorkInZone(addon.currentGuide, mapID) then return end
                local tNow = GetTime and GetTime() or 0
                if tNow - lastAutoResync < 5 then return end
                local best = SmartStart:PickBestGuide()
                if best and (best.name ~= addon.currentGuide.name or best.group ~= addon.currentGuide.group) and
                    guideHasRemainingWorkInZone(best, mapID) then
                    lastAutoResync = tNow
                    SmartStart:Run()
                end
            end)
        end
    end)
end

SmartStart:InitLiveSync()
