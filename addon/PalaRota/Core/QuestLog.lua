local _, ns = ...
local LOC = ns.L
-- Gorev kaydi: anlik goruntu + fark. HANDOFF 2.1: hedef ilerledi / hedef bitti (Imza 1) / gorev hazir (Imza 2).
-- Tek kaynak: C_QuestLog (Forever = Retail istemcisi). Tamamlanan gorevler: IsQuestFlaggedCompleted.

local L = { quests = {}, order = {} }
ns.Log = L
local listeners = {}

function L.OnChange(fn) listeners[#listeners + 1] = fn end
local function Emit(kind, ...)
    for _, fn in ipairs(listeners) do
        local ok, err = pcall(fn, kind, ...)
        if not ok then geterrorhandler()(err) end
    end
end

local OBJ_TYPE = { monster = "kill", item = "collect", object = "use", event = "goto", log = "goto", reputation = "talk", player = "kill" }

local function Read()
    local quests, order = {}, {}
    local header
    local n = C_QuestLog.GetNumQuestLogEntries() or 0
    for i = 1, n do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                header = info.title
            elseif info.questID and info.questID > 0 and not info.isHidden then
                local id = info.questID
                local objs = {}
                for j, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                    objs[j] = {
                        text = o.text, type = o.type, kind = OBJ_TYPE[o.type] or "goto",
                        done = o.finished and true or false,
                        have = o.numFulfilled or 0, need = o.numRequired or 0,
                    }
                end
                local complete = C_QuestLog.IsComplete(id) and true or false
                -- hedefi olmayan "konus/teslim et" gorevi: hazir say (teslim NPC'sine git)
                if #objs == 0 then complete = true end
                local xp = GetQuestLogRewardXP and GetQuestLogRewardXP(id) or 0
                quests[id] = {
                    id = id, title = info.title, level = info.level, header = header, index = i, xp = xp,
                    complete = complete, failed = info.isFailed or (C_QuestLog.IsFailed and C_QuestLog.IsFailed(id)) or false,
                    objectives = objs,
                }
                order[#order + 1] = id
            end
        end
    end
    return quests, order
end

-- Ilerleme orani (0..1): hedeflerin ortalamasi
function L.Progress(q)
    if q.complete then return 1 end
    local sum, cnt = 0, 0
    for _, o in ipairs(q.objectives) do
        cnt = cnt + 1
        if o.done then sum = sum + 1 elseif o.need and o.need > 0 then sum = sum + math.min(1, o.have / o.need) end
    end
    return cnt > 0 and sum / cnt or 0
end

-- "6/10" bicimi: ilk bitmemis sayili hedef
function L.CountText(q)
    if q.complete then
        local o = q.objectives[1]
        return o and o.need > 0 and ("%d/%d"):format(o.need, o.need) or LOC["Hazır"]
    end
    for _, o in ipairs(q.objectives) do
        if not o.done and o.need and o.need > 0 then return ("%d/%d"):format(o.have, o.need) end
    end
    return ""
end

function L.Refresh()
    local new, order = Read()
    local old = L.quests
    for id, q in pairs(new) do
        local p = old[id]
        if not p then
            if L.ready then Emit("accepted", q) end
        else
            for j, o in ipairs(q.objectives) do
                local po = p.objectives[j]
                if po then
                    if o.done and not po.done then Emit("objectiveDone", q, j)
                    elseif o.have ~= po.have then Emit("objectiveProgress", q, j, po.have) end
                end
            end
            if q.complete and not p.complete then Emit("ready", q) end
        end
    end
    for id, p in pairs(old) do
        if not new[id] then Emit("removed", p) end
    end
    L.quests, L.order = new, order
    L.ready = true
    L.LearnXP()
    Emit("refresh")
end

-- XP: kayittaki gorevler kesin (oyun soyler). Alinmamis gorevler icin tahmin: ayni gorev seviyesindeki
-- gozlemlenen XP'lerin ortalamasi (oyuncu seviyesi farki kucukken gecerli). Teslim edilenin gercek XP'si saklanir.
function L.LearnXP()
    local db = ns.db
    if not db then return end
    db.xpLvl = db.xpLvl or {}
    local plvl = UnitLevel("player")
    for _, q in pairs(L.quests) do
        if q.xp and q.xp > 0 and q.level and q.level >= plvl - 4 then
            local e = db.xpLvl[q.level] or { sum = 0, n = 0, seen = {} }
            if not e.seen[q.id] then
                e.seen[q.id] = true; e.sum = e.sum + q.xp; e.n = e.n + 1
                db.xpLvl[q.level] = e
            end
        end
    end
end

-- Alinmamis gorev icin XP: once teslimde kaydedilen gercek deger, yoksa seviye ortalamasi. (deger, kesin mi)
function L.EstimateXP(id, qlvl)
    local db = ns.db
    local seen = db and db.xpSeen and db.xpSeen[id]
    if seen then return seen, true end
    local t = db and db.xpLvl
    if not t or not qlvl then return nil end
    for d = 0, 2 do
        for _, lv in ipairs(d == 0 and { qlvl } or { qlvl - d, qlvl + d }) do
            local e = t[lv]
            if e and e.n > 0 then
                -- komsu seviyeden: seviye basina ~%5 olcekle
                return math.floor(e.sum / e.n * (1 + 0.05 * (qlvl - lv)) / 10 + 0.5) * 10, false
            end
        end
    end
    return nil
end

-- Tamamlanan gorevler (oturum boyunca onbellek + teslim olaylari)
local doneCache = {}
function L.IsDone(id)
    if not id then return false end
    local d = doneCache[id]
    if d == nil then
        d = C_QuestLog.IsQuestFlaggedCompleted(id) and true or false
        doneCache[id] = d
    end
    return d
end

local pending
local function Schedule()
    if pending then return end
    pending = true
    C_Timer.After(0.2, function() pending = false; L.Refresh() end)
end

ns.On("QUEST_LOG_UPDATE", Schedule)
ns.On("QUEST_ACCEPTED", Schedule)
ns.On("QUEST_TURNED_IN", function(_, id, xp)
    if id then doneCache[id] = true end
    if id and xp and xp > 0 and ns.db then ns.db.xpSeen = ns.db.xpSeen or {}; ns.db.xpSeen[id] = xp end
    Emit("turnedIn", id)
    Schedule()
end)
ns.On("QUEST_REMOVED", Schedule)
ns.On("PLAYER_ENTERING_WORLD", function() wipe(doneCache); Schedule() end)
