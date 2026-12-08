local _, ns = ...
-- Motor: gorev -> hedef konumlari (Locate), gosterilecek hedefin secimi (Pick), bolgede alinabilir gorevler (Suggest).
-- Ilke (HANDOFF 2): ekrani oyuncunun gorev kaydi belirler; rota yalniz oneridir; hicbir sey adim sirasina kilitlenmez.

local E = {}
ns.Engine = E
local Z, L = ns.Zones, ns.Log

local function DB() return ns.DB end

-- Bir varligin (NPC/obje) kumelenmis konumlari
local function NpcPoints(id)
    local n = DB().N[id]; return n and Z.Spawns(n[4]), n and n[1]
end
local function ObjPoints(id)
    local o = DB().O[id]; return o and Z.Spawns(o[2]), o and o[1]
end

local function Lower(s) return s and s:lower() or "" end

-- Hedef metninde adi gecen varligi sec; yoksa sirayla
local function PickByName(list, text, nameOf)
    local t = Lower(text)
    for _, id in ipairs(list or {}) do
        local nm = nameOf(id)
        if nm and nm ~= "" and t:find(Lower(nm), 1, true) then return id end
    end
    return nil
end

-- Bir gorev hedefinin konum adaylari: { label, kind, points }
local function ObjectiveTargets(q, j, o)
    local d = DB().Q[q.id]
    if not d then return nil end
    local objM, objO, objI = d[10], d[11], d[12]
    local out = {}
    if o.type == "monster" and objM then
        local id = PickByName(objM, o.text, function(x) local n = DB().N[x]; return n and n[1] end) or objM[math.min(j, #objM)]
        local pts, nm = NpcPoints(id)
        if pts then out[#out + 1] = { label = nm, kind = "kill", points = pts } end
    elseif o.type == "item" and objI then
        local id = PickByName(objI, o.text, function(x) local it = DB().I[x]; return it and it[1] end) or objI[math.min(j, #objI)]
        local it = DB().I[id]
        if it then
            for _, nid in ipairs(it[2] or {}) do
                local pts, nm = NpcPoints(nid)
                if pts then out[#out + 1] = { label = nm, kind = "kill", item = it[1], points = pts } end
                if #out >= 4 then break end
            end
            for _, oid in ipairs(it[3] or {}) do
                local pts, nm = ObjPoints(oid)
                if pts then out[#out + 1] = { label = nm, kind = "collect", item = it[1], points = pts } end
                if #out >= 6 then break end
            end
        end
    elseif o.type == "object" and objO then
        local id = PickByName(objO, o.text, function(x) local ob = DB().O[x]; return ob and ob[1] end) or objO[math.min(j, #objO)]
        local pts, nm = ObjPoints(id)
        if pts then out[#out + 1] = { label = nm, kind = "use", points = pts } end
    end
    return #out > 0 and out or nil
end

-- Konumu bilinmeyen NPC zindan icindeyse: zindan girisini hedef yap ("Icinde: <zindan>")
local function InsideTarget(nid, qzone, kind)
    local n = DB().N[nid]
    local D = Z.Dungeon(n and n[5]) or Z.Dungeon(qzone)
    if not D then return nil end
    local ent = Z.DungeonEntrance(D)
    if not ent or not ent.map then return nil end
    local dname = Z.AreaName(D[1]) or D[2]
    return { label = n and n[1] or dname, kind = kind, npc = nid, inside = dname,
        points = { { map = ent.map, x = ent.x, y = ent.y, r = 0.012, n = 1, area = D[5] } } }
end
E.InsideTarget = InsideTarget

-- Teslim yeri: bitiren NPC/obje
local function TurnInTargets(qid)
    local d = DB().Q[qid]
    if not d then return nil end
    local out = {}
    for _, nid in ipairs(d[8] or {}) do
        if ns.IsFoeNpc and ns.IsFoeNpc(nid) then nid = nil end   -- karsi tarafin NPC'si hic onerilmez
        local pts, nm
        if nid then pts, nm = NpcPoints(nid) end
        if not nid then
        elseif pts and #pts > 0 then out[#out + 1] = { label = nm, kind = "turnin", npc = nid, points = pts }
        else
            local it = InsideTarget(nid, d[16], "turnin")
            if it then out[#out + 1] = it end
        end
    end
    for _, oid in ipairs(d[9] or {}) do
        local pts, nm = ObjPoints(oid)
        if pts then out[#out + 1] = { label = nm, kind = "turnin", points = pts } end
    end
    return #out > 0 and out or nil
end
E.TurnInTargets = TurnInTargets

function E.GiverTargets(qid)
    local d = DB().Q[qid]
    if not d then return nil end
    local out = {}
    for _, nid in ipairs(d[5] or {}) do
        if ns.IsFoeNpc and ns.IsFoeNpc(nid) then nid = nil end   -- karsi tarafin NPC'si hic onerilmez
        local pts, nm
        if nid then pts, nm = NpcPoints(nid) end
        if not nid then
        elseif pts and #pts > 0 then out[#out + 1] = { label = nm, kind = "accept", npc = nid, points = pts }
        else
            local it = InsideTarget(nid, d[16], "accept")
            if it then out[#out + 1] = it end
        end
    end
    for _, oid in ipairs(d[6] or {}) do
        local pts, nm = ObjPoints(oid)
        if pts then out[#out + 1] = { label = nm, kind = "accept", points = pts } end
    end
    return #out > 0 and out or nil
end

-- Oyunun kendi yol noktasi (baska bolge/kita icin "once su ucusa git" tarifi)
local function GameWaypoint(qid)
    if not C_QuestLog.GetNextWaypoint then return nil end
    local ok, map, x, y = pcall(C_QuestLog.GetNextWaypoint, qid)
    if ok and map and x then
        local text = C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(qid)
        return { map = map, x = x, y = y, text = text }
    end
end

-- En yakin nokta: { map, x, y, r, dist, angle, other(bolge disi) }
-- Baska bolgedeki hedefte dist nil olur: arayuz dev yarda yerine bolge adini gosterir.
local function Nearest(targets)
    local pm = Z.Player()
    local root = Z.ZoneRoot(pm)
    local best, bestT
    for _, t in ipairs(targets or {}) do
        for _, p in ipairs(t.points) do
            if p.map then
                local dist, ang = Z.DistanceTo(p.map, p.x, p.y)
                local score = dist or (1e6 + (p.map == pm and 0 or 1e5) - (p.n or 0))
                if not best or score < best.score then
                    best = { map = p.map, x = p.x, y = p.y, r = p.r, dist = dist, angle = ang, score = score, area = p.area, inside = t.inside }
                    bestT = t
                end
            end
        end
    end
    if best and best.dist and root and best.map ~= pm and Z.ZoneRoot(best.map) ~= root then
        -- ayni kitada baska bolge: mesafe/yon kalsin (ok ve harita cizgisi calissin), arayuz bolge adini da gosterir
        best.far = true
    end
    if best then best.other = (best.map ~= pm) and not best.dist end
    return best, bestT
end
E.Nearest = Nearest

-- Bir log gorevinin "simdiki isi": teslim ya da ilk bitmemis hedefin en yakin noktasi
function E.Work(q)
    if q.complete then
        local tg = TurnInTargets(q.id)
        local p, t = Nearest(tg)
        return { kind = "turnin", label = t and t.label, point = p, targets = tg, wp = (not p or p.other) and GameWaypoint(q.id) or nil }
    end
    local bestP, bestT, bestJ, all = nil, nil, nil, {}
    for j, o in ipairs(q.objectives) do
        if not o.done then
            local tg = ObjectiveTargets(q, j, o)
            if tg then
                for _, t in ipairs(tg) do t.obj = j; all[#all + 1] = t end
                local p, t = Nearest(tg)
                if p and (not bestP or p.score < bestP.score) then bestP, bestT, bestJ = p, t, j end
            end
        end
    end
    local o = bestJ and q.objectives[bestJ] or q.objectives[1]
    local kind = bestT and bestT.kind or (o and o.kind) or "goto"
    return { kind = kind, label = bestT and bestT.label, item = bestT and bestT.item, point = bestP, objIndex = bestJ, objText = o and o.text,
        targets = all, wp = (not bestP or bestP.other) and GameWaypoint(q.id) or nil }
end

-- Hedef secimi (HANDOFF 2 sozde kodu)
function E.Pick(works)
    local pin = ns.char and ns.char.pin
    if pin and works[pin] then return pin, "pinned" end
    local pm = Z.Player()
    local best, bestScore, reason
    for id, w in pairs(works) do
        local p = w.point
        if p then
            -- once ayni bolge, sonra mesafe; teslime hazir olana 50 yd avantaj
            local same = p.map == pm
            local score = (same and 0 or 1e7) + (p.dist or 5e6)
            if w.kind == "turnin" and same then score = score - 50 end
            if not best or score < bestScore then best, bestScore, reason = id, score, (w.kind == "turnin" and "ready" or "nearest") end
        end
    end
    return best, reason
end

-- Alinabilir mi: seviye penceresi, kayitta/yapilmis degil, onkosullar tamam
local function Avail(id, d, lvl)
    local req, qlvl, maxL = d[3] or 1, d[2] or 1, d[18]
    if not (req <= lvl and qlvl >= lvl - 7 and qlvl <= lvl + 4 and (not maxL or maxL >= lvl) and not L.quests[id] and not L.IsDone(id)) then return false end
    -- preSingle: biri yeterli · preGroup: hepsi gerekli · exclusiveTo: biri yapildiysa alinamaz
    if d[13] then local ok = false; for _, p in ipairs(d[13]) do if L.IsDone(p) then ok = true break end end; if not ok then return false end end
    if d[14] then for _, p in ipairs(d[14]) do if not L.IsDone(p) then return false end end end
    if d[15] then for _, p in ipairs(d[15]) do if L.IsDone(p) or L.quests[p] then return false end end end
    return true
end

-- Bir haritadaki alinabilir gorevlerin verenleri (harita katmani). { {id, name, level, targets}, ... }
function E.AvailableOn(map)
    local db = DB()
    if not db or not map then return {} end
    local lvl = UnitLevel("player")
    local out = {}
    for id, d in pairs(db.Q) do
        if Avail(id, d, lvl) then
            local tg = E.GiverTargets(id)
            local mine
            for _, t in ipairs(tg or {}) do
                for _, p in ipairs(t.points) do if p.map == map or Z.Project(p.map, p.x, p.y, map) then mine = true break end end
                if mine then break end
            end
            if mine then out[#out + 1] = { id = id, name = d[1], level = d[2], targets = tg } end
        end
    end
    return out
end

-- Teshis (/rota harita bilgi): bu haritada vereni olan gorevler neden gorunmuyor
function E.MapDiag(map)
    local db = DB()
    if not db or not map then return nil end
    local lvl = UnitLevel("player")
    local r = { lvl = lvl, map = map, shown = 0, total = 0, done = 0, inLog = 0, low = 0, high = 0, pre = 0, lows = {}, highs = {} }
    for id, d in pairs(db.Q) do
        local tg = E.GiverTargets(id)
        local here
        for _, t in ipairs(tg or {}) do
            for _, p in ipairs(t.points) do if p.map == map then here = true break end end
            if here then break end
        end
        if here then
            r.total = r.total + 1
            local qlvl, req = d[2] or 1, d[3] or 1
            if L.quests[id] then r.inLog = r.inLog + 1
            elseif L.IsDone(id) then r.done = r.done + 1
            elseif req > lvl or qlvl > lvl + 4 then r.high = r.high + 1; r.highs[#r.highs + 1] = qlvl
            elseif qlvl < lvl - 7 or (d[18] and d[18] < lvl) then r.low = r.low + 1; r.lows[#r.lows + 1] = qlvl
            elseif Avail(id, d, lvl) then r.shown = r.shown + 1
            else r.pre = r.pre + 1 end
        end
    end
    return r
end

-- Bulunulan bolgede alinabilir gorevler (oneri katmani)
local classSet
function E.Suggest(limit)
    local db = DB()
    if not db then return {} end
    local pm = Z.Player()
    local lvl = UnitLevel("player")
    local out = {}
    for id, d in pairs(db.Q) do
        if Avail(id, d, lvl) then
            do
                local tg = E.GiverTargets(id)
                local p, t = Nearest(tg)
                if p and p.map == pm and p.dist then
                    out[#out + 1] = { id = id, name = d[1], level = d[2], npc = t.label, dist = p.dist, point = p }
                end
            end
        end
    end
    -- once hedef esya zinciri (Lightforged Blade gibi), sonra paladin sinif gorevleri, sonra yakinlik
    if not classSet then
        classSet = {}
        for _, c in ipairs(db.C or {}) do classSet[c[1]] = true end
    end
    local G = ns.Gear
    for _, e in ipairs(out) do
        e.prio = (G and G.GoalFor and G.GoalFor(e.id) and 2) or (classSet[e.id] and 1) or 0
    end
    table.sort(out, function(a, b)
        if a.prio ~= b.prio then return a.prio > b.prio end
        return a.dist < b.dist
    end)
    while #out > (limit or 4) do table.remove(out) end
    return out
end

-- Gorev zorluk rengi anahtari (oyunun mantigi: seviye farki)
function E.Difficulty(qlvl)
    local lvl = UnitLevel("player")
    local d = (qlvl or lvl) - lvl
    if d >= 5 then return "red" elseif d >= 3 then return "orange" elseif d >= -2 then return "yellow" end
    local gray = (GetQuestGreenRange and GetQuestGreenRange()) or 8
    if -d <= gray then return "green" end
    return "gray"
end
