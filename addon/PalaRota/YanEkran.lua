local _, rota = ...

-- TinuMap ikinci ekran koprusu. PalaRota'nin gorev kaydi ve motoru tek veri kaynagi kalir.
-- Surum 1 alanlari (quests[].id/title/level/zone/done/failed/objectives/point) aynen korunur;
-- surum 2 ekleri: quests[].xp/diff/group/now/goal, now (SIMDI karti), sug (burada alinabilir),
-- goals (hedef esyalar). Eski TinuMap ek alanlari yok sayar. Mesafe gonderilmez: serit degisen her
-- metni yeniden yollar, mesafeyi uygulama konumdan kendisi hesaplar.

local function Clean(s)
    if type(s) ~= "string" then return s end
    return (s:gsub("|T.-|t%s*", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function Point(p)
    if p and p.map and p.x and p.y and p.x >= 0 and p.x <= 1 and p.y >= 0 and p.y <= 1 then
        return { map = p.map, x = math.floor(p.x * 10000 + 0.5), y = math.floor(p.y * 10000 + 0.5) }
    end
end

local function Goals()
    local G, L = rota.Gear, rota.Log
    if not (G and G.GOALS and G.GoalState) then return nil end
    local out = {}
    for _, g in ipairs(G.GOALS) do
        local st = G.GoalState(g)
        local row = { item = g.item, name = g.name, what = g.what, level = g.level, state = st, steps = {} }
        if g.npc then
            local count = G.GoalCount or function() return 0 end
            row.kind = "drop"
            row.source = g.npcName .. " · " .. g.zone
            row.zone = g.zone
            row.done = st == "done"
            row.steps[1] = { text = g.haveName, done = st == "done" or count(g.have) > 0 }
            row.steps[2] = { text = g.needName .. " (" .. g.npcName .. ", " .. g.zone .. ")", done = st == "done" or count(g.need) > 0 }
            row.steps[3] = { text = "İki parçayı birleştir", done = st == "done" }
        else
            row.kind = "quest"
            row.source = g.start
            row.done = st == "done"
            local db = rota.DB
            for _, q in ipairs(g.quests) do
                local d = db and db.Q[q]
                local inLog = L and L.quests and L.quests[q]
                row.steps[#row.steps + 1] = { id = q, text = d and d[1] or ("#" .. q), done = L and L.IsDone(q) or false, active = inLog and true or nil }
            end
        end
        out[#out + 1] = row
    end
    return out
end

PalaRotaYanEkran = function()
    local log, live = rota.Log, rota.Live
    if not log or not log.ready or not live then return nil end
    local view = live.view
    local byId = {}
    if view and view.list then for _, e in ipairs(view.list) do byId[e.id] = e end end
    local E, G = rota.Engine, rota.Gear
    local nowId = view and view.now and view.now.id

    local quests = {}
    for _, id in ipairs(log.order) do
        local q = log.quests[id]
        local work = live.works[id]
        local row = { id = id, title = q.title, level = q.level, zone = q.header, done = q.complete, failed = q.failed }
        local objectives = {}
        for _, objective in ipairs(q.objectives) do
            objectives[#objectives + 1] = { text = objective.text, done = objective.done, kind = objective.kind, have = objective.have, need = objective.need }
        end
        row.objectives = objectives
        row.point = Point(work and (work.point or work.wp))
        -- surum 2
        local e = byId[id]
        row.xp = (q.xp and q.xp > 0) and q.xp or nil
        row.diff = (e and e.diff) or (E and E.Difficulty and E.Difficulty(q.level)) or nil
        row.group = e and e.group or nil
        row.now = (id == nowId) or nil
        local g = G and G.GoalFor and G.GoalFor(id)
        row.goal = g and g.name or nil
        quests[#quests + 1] = row
    end

    local snap = { v = 2, quests = quests }

    local n = view and view.now
    if n and (n.id or n.pickup) then
        local qid = n.id or n.pickup
        local w = n.id and live.works[n.id]
        local p = (w and (w.point or w.wp)) or (live.pickW and live.pickW.point)
        local d = n.pickup and rota.DB and rota.DB.Q[n.pickup]
        snap.now = {
            id = n.id, pickup = n.pickup,
            title = n.id and log.quests[n.id] and log.quests[n.id].title or (d and d[1]) or Clean(n.name),
            task = Clean(n.obj), count = n.count, pct = n.pct and math.floor(n.pct * 100 + 0.5) or 0,
            reason = n.reason, type = n.type,
            zone = Clean(n.zoneOther) or (type(n.dist) == "string" and n.dist or nil),
            route = Clean(n.route),
            point = Point(p),
            goal = (G and G.GoalFor and G.GoalFor(qid) and G.GoalFor(qid).name) or nil,
        }
    end

    if live.sugList then
        local sug = {}
        for _, s in ipairs(live.sugList) do
            local xp = log.EstimateXP and log.EstimateXP(s.id, s.level) or nil
            local g = G and G.GoalFor and G.GoalFor(s.id)
            sug[#sug + 1] = {
                id = s.id, title = s.name, level = s.level, npc = s.npc,
                xp = xp,
                diff = E and E.Difficulty and E.Difficulty(s.level) or nil,
                point = s.point and Point(s.point) or nil, goal = g and g.name or nil,
            }
        end
        snap.sug = sug
    end

    local ok, goals = pcall(Goals)
    if ok and goals then snap.goals = goals end
    -- surum 3: rehberlerin (TinuBiS zincirleri, T0.5) yapilmis gorevleri. Yalniz yapilmis olanlar gider.
    local ok2, done = pcall(function()
        local ids, seen = {}, {}
        local function add(id) if id and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
        local T = rota.DB and rota.DB.T05
        for _, part in ipairs(T and T.parts or {}) do for _, st in ipairs(part.steps) do for _, id in ipairs(st.ids) do add(id) end end end
        local B = _G.TinuBiS_API
        if B and B.QuestIds then for _, id in ipairs(B.QuestIds()) do add(id) end end
        local out = {}
        for _, id in ipairs(ids) do if log.IsDone(id) then out[#out + 1] = id end end
        table.sort(out)
        return out
    end)
    if ok2 and done then snap.done = done end
    -- T0.5 rol adlari (oyuncunun sinifi): false = item henuz yuklenmedi
    local ok3, tier = pcall(function() return rota.Guides and rota.Guides.TierRoles and rota.Guides.TierRoles() end)
    if ok3 and tier then snap.tier = tier end
    return snap
end
