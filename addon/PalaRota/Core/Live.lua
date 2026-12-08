local _, ns = ...
local LOC = ns.L
-- Canli mod: gorev kaydi + motor -> takip paneli. Mesafeler 0.5 sn'de bir; kayit degisince tam yenileme.

local V = {}
ns.Live = V
local Z, L, E = ns.Zones, ns.Log, ns.Engine

local works, current, lastTarget = {}, nil, nil
V.works = works -- harita katmani okur (ayni tablo; wipe ile korunur)
local RUN = 7 -- yd/sn (kosu)

local function Yd(d) return d and (LOC["%d yd"]):format(math.floor(d + 0.5)) end
local function Eta(d)
    if not d then return nil end
    local s = d / RUN
    if s < 60 then return LOC["~1 dk"] end
    return (LOC["~%d dk"]):format(math.floor(s / 60 + 0.5))
end

local KIND_VERB = ns.LT{ kill = LOC["Öldür"], collect = LOC["Topla"], use = LOC["Kullan"], talk = LOC["Konuş"], ["goto"] = LOC["Git"], turnin = LOC["Teslim et"] }

local function ZoneOf(p)
    if p and p.inside then return (LOC["İçinde: %s"]):format(p.inside) end
    return p and p.map and Z.MapName(p.map)
end

local function Build()
    local view = {}
    local pm = Z.Player()
    view.zone = pm and Z.MapName(pm) or GetZoneText()
    view.level = tostring(UnitLevel("player"))
    local cur, max = UnitXP("player"), UnitXPMax("player")
    view.xpPct = max > 0 and cur / max or 0
    local rest = GetXPExhaustion() or 0
    view.restedPct = max > 0 and math.min(1, rest / max) or 0
    view.xpLeft = (LOC["Sv %d'e %s XP"]):format(UnitLevel("player") + 1, BreakUpLargeNumbers(max - cur))

    -- islerin hesabi
    wipe(works)
    for _, id in ipairs(L.order) do
        local q = L.quests[id]
        if q then works[id] = E.Work(q) end
    end
    local pick, reason = E.Pick(works)
    current = pick

    -- liste
    local list = {}
    for _, id in ipairs(L.order) do
        local q, w = L.quests[id], works[id]
        local p = w.point
        local group
        if q.complete and p then group = "ready"
        elseif p and p.map == pm then group = "here"
        elseif p or w.wp then group = "other"
        else group = "unknown" end
        list[#list + 1] = {
            id = id, group = group, name = ns.Gear.Star(id, q.title), diff = E.Difficulty(q.level),
            prog = L.CountText(q), pct = L.Progress(q), xp = q.xp,
            dist = (p and p.dist and Yd(p.dist)) or ZoneOf(p) or (w.wp and Z.MapName(w.wp.map)) or "—",
            obj = w.objText, selected = (id == pick),
        }
    end
    view.list = list
    view.logCount = #L.order

    -- SIMDI
    if pick then
        local q, w = L.quests[pick], works[pick]
        local p = w.point
        local verb = KIND_VERB[w.kind] or LOC["Git"]
        local obj = w.kind == "turnin" and (LOC["Teslim et · "] .. (w.label or "?")) or (verb .. " · " .. (w.item or w.label or w.objText or ""))
        local chain = { { type = w.kind } }
        -- sonraki iki durak: ayni bolgede en yakin diger isler
        local others = {}
        for id, ow in pairs(works) do
            if id ~= pick and ow.point and ow.point.dist and not ow.point.other then others[#others + 1] = ow end
        end
        table.sort(others, function(a, b) return a.point.dist < b.point.dist end)
        for i = 1, math.min(2, #others) do chain[#chain + 1] = { type = others[i].kind, label = Yd(others[i].point.dist) } end
        view.now = {
            id = pick, name = ns.Gear.Star(pick, q.title), obj = obj, count = L.CountText(q), pct = L.Progress(q),
            meta = p and p.dist and (Yd(p.dist) .. " · " .. Eta(p.dist)) or (ZoneOf(p) or ""),
            type = (w.kind == "use" and "collect") or w.kind, short = w.kind == "turnin" and (LOC["Teslim · "] .. (w.label or "")) or (w.label or q.title),
            dist = p and p.dist and math.floor(p.dist + 0.5) or ZoneOf(p),
            reason = reason, chain = chain,
            zoneOther = p and (p.other or p.far) and ZoneOf(p) or (not p and w.wp and Z.MapName(w.wp.map)) or nil,
            route = w.wp and w.wp.text or nil,
            unknown = not p and not w.wp, hint = q.objectives[1] and q.objectives[1].text,
        }
    else
        view.now = { name = LOC["Görev kaydın boş"], obj = LOC["Yakındaki görevlerden birini seç"], count = "", pct = 0, type = "unknown", reason = "nearest", chain = {} }
    end

    -- oneriler
    local sug = {}
    if not V.sugAt or GetTime() - V.sugAt > 5 then V.sugList = E.Suggest(2); V.sugAt = GetTime() end
    for _, s in ipairs(V.sugList) do
        local xp, exact = L.EstimateXP(s.id, s.level)
        local xpText = xp and ((exact and "" or "~") .. BreakUpLargeNumbers(xp) .. " XP") or (LOC["Sv "] .. s.level)
        sug[#sug + 1] = { id = s.id, selected = (s.id == ns.char.pickup), name = ns.Gear.Star(s.id, s.name), sub = (LOC["Sv %d · %s · %s"]):format(s.level, s.npc or "?", Yd(s.dist)), xp = xpText, diff = E.Difficulty(s.level) }
    end
    view.sug = sug
    view.available = #sug

    -- secilen alinabilir gorev (! karti / harita iğnesi): ok verene doner; alininca ya da artik
    -- alinamazsa kendiliginden birakilir
    V.pickW = nil
    local pk = ns.char.pickup
    if pk and (L.quests[pk] or L.IsDone(pk)) then ns.char.pickup = nil; pk = nil end
    if pk then
        local d = ns.DB and ns.DB.Q[pk]
        local tg = d and E.GiverTargets(pk)
        local p, t = E.Nearest(tg)
        if p then
            local npc = t and t.label or "?"
            V.pickW = { kind = "accept", point = p, targets = tg, label = npc }
            view.now = {
                pickup = pk, name = ns.Gear.Star(pk, d[1]), obj = LOC["Görevi al · "] .. npc, count = "", pct = 0,
                meta = p.dist and (Yd(p.dist) .. " · " .. Eta(p.dist)) or (ZoneOf(p) or ""),
                type = "accept", short = LOC["Görev al · "] .. npc,
                dist = p.dist and math.floor(p.dist + 0.5) or ZoneOf(p),
                reason = "pickup", chain = { { type = "accept" } },
                zoneOther = (p.other or p.far) and ZoneOf(p) or nil,
                info = (ns.Offer and ns.Offer.Objectives and ns.Offer.Objectives(d)) or d[19],
            }
        else
            ns.char.pickup = nil
        end
    end
    -- TinuBiS hedefi (zindan girisi, satici, itibar NPC'si): oyuncu baska is secene kadar ok buraya doner
    local bt = ns.char.bisTarget
    if bt and not V.pickW then
        local map = bt.map or (bt.area and Z.MapForArea(bt.area))
        local tg = map and { { label = bt.label, kind = "goto", points = { { map = map, x = bt.x, y = bt.y, r = 0.012, n = 1 } } } }
        local p = tg and E.Nearest(tg)
        if p then
            V.pickW = { kind = "goto", point = p, targets = tg, label = bt.label }
            view.now = {
                pickup = "bis", name = bt.title or bt.label, obj = LOC["Git · "] .. bt.label, count = "", pct = 0,
                meta = p.dist and (Yd(p.dist) .. " · " .. Eta(p.dist)) or (ZoneOf(p) or ""),
                type = "goto", short = bt.label, dist = p.dist and math.floor(p.dist + 0.5) or ZoneOf(p),
                reason = "bis", chain = { { type = "goto" } }, zoneOther = (p.other or p.far) and ZoneOf(p) or nil,
                hint = bt.hint,
            }
        else
            ns.char.bisTarget = nil
        end
    end
    view.zoneRange = ""
    return view
end

-- Sabitleme oyunun "super takip" isaretiyle iki yonlu esit: takipcide secilen gorev burada "Sen sectin" olur,
-- burada sabitlenen gorev oyunun kendi isaretine de gecer.
local syncing = false
-- Alinabilir gorevi sec (ayni goreve tekrar tiklamak birakir)
function V.SetPickup(id)
    if id and ns.char.pickup == id then id = nil end
    ns.char.pickup = id
    if id then ns.char.bisTarget = nil end
    V.sugAt = nil
    V.Update(true)
end

function V.SetPin(id)
    ns.char.pickup = nil
    ns.char.bisTarget = nil
    ns.char.pin = id
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        syncing = true
        pcall(C_SuperTrack.SetSuperTrackedQuestID, id or 0)
        syncing = false
    end
    V.Update(true)
end

ns.On("SUPER_TRACKING_CHANGED", function()
    if syncing or not (ns.db and ns.db.live) then return end
    local id = C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID()
    if id and id > 0 and L.quests[id] and id ~= ns.char.pin then
        ns.char.pin = id
        V.Update(true)
    end
end)

local function OnPick(q, btn)
    if IsShiftKeyDown() then ns.Journal.Toggle(q.id) return end
    if btn == "RightButton" then
        V.SetPin((ns.char.pin ~= q.id) and q.id or nil)
    else
        V.SetPin(q.id)
    end
end

local function OnSug(d, btn)
    if btn == "RightButton" then V.SetPickup(nil) else V.SetPickup(d.id) end
end

function V.Update(full)
    if not ns.DB or not L.ready then return end
    -- sabitlenen gorev kayittan ciktiysa (teslim/birakildi) birak
    if ns.char.pin and not L.quests[ns.char.pin] then ns.char.pin = nil end
    local view = Build()
    V.view = view -- TinuMap koprusu (YanEkran.lua) okur
    local p = _G.PalaRota2Tracker
    if p and p.now then p.now.btnPin.text:SetText((ns.char.pin or ns.char.pickup or ns.char.bisTarget) and LOC["Bırak"] or LOC["Sabitle"]) end
    local nowKey = view.now.pickup and ("al:" .. view.now.pickup) or view.now.id
    local changed = nowKey ~= lastTarget
    lastTarget = nowKey
    ns.Tracker.Render(view, { animateTarget = changed and full, animateList = false, onPick = OnPick, onSug = OnSug })
    if (changed or full) and ns.ItemButtons then ns.ItemButtons.Update(current or false) end
    -- ok ve harita
    local w = current and works[current]
    if V.pickW then
        local p2, n = V.pickW.point, view.now
        ns.Arrow.SetTarget({
            key = "al:" .. tostring(n.pickup), name = n.short or n.name, type = "accept", pct = 0,
            map = p2.map, x = p2.x, y = p2.y,
            other = p2.other or (p2.map ~= ns.Zones.Player() and not p2.dist),
            zone = n.zoneOther,
        })
        if not V.mapLocked then ns.MapOverlay.Set(nil, V.pickW) end
    elseif w then
        local p, n = w.point, view.now
        ns.Arrow.SetTarget({
            key = tostring(current) .. ":" .. tostring(w.kind) .. ":" .. tostring(w.objIndex),
            name = n.short or n.name, type = n.type, pct = n.pct,
            map = p and p.map, x = p and p.x, y = p and p.y,
            other = (not p) or p.other or (p.map ~= ns.Zones.Player() and not p.dist),
            zone = n.zoneOther, route = n.route,
        })
        if not V.mapLocked then ns.MapOverlay.Set(current, w) end
    else
        ns.Arrow.SetTarget(nil)
        if not V.mapLocked then ns.MapOverlay.Set(nil) end
    end
end

-- Pin dugmeleri
local function WireButtons()
    local p = _G.PalaRota2Tracker
    if not p then return end
    p.now.btnPin:SetScript("OnClick", function()
        if ns.char.bisTarget then ns.char.bisTarget = nil; V.Update(true) return end
        if ns.char.pickup then V.SetPickup(nil) return end
        V.SetPin((not ns.char.pin) and current or nil)
    end)
    p.now.btnMap:SetScript("OnClick", function() if current then ns.Journal.ShowOnMap(current) end end)
    p.now.btnNext:SetScript("OnClick", function()
        -- siradaki: konumu bilinen isler arasinda secilinin ardindaki
        local ids = {}
        for _, id in ipairs(L.order) do if works[id] and works[id].point then ids[#ids + 1] = id end end
        for i, id in ipairs(ids) do if id == current then V.SetPin(ids[i % #ids + 1]) return end end
    end)
end

function V.Start()
    ns.db.live = true
    ns.Tracker.Show(true)
    WireButtons()
    if ns.ItemButtons then ns.ItemButtons.Init() end
    L.Refresh()
end

function V.Stop()
    ns.db.live = false
    ns.Tracker.Hide()
    ns.Arrow.SetTarget(nil)
    ns.MapOverlay.Set(nil)
end

L.OnChange(function(kind)
    if kind == "refresh" and ns.db and ns.db.live then V.Update(true) end
end)

-- mesafe guncellemesi: 0.5 sn
local acc = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.5 then return end
    acc = 0
    if ns.db and ns.db.live and ns.Tracker.IsShown() then V.Update(false) end
end)

-- Diger eklentiler icin (TinuBiS "Yol göster"): gorev ya da harita noktasina yonlendir.
--   TinuQuest_API.Goto({ quest = id, title = "..." })  kayittaysa sabitler, degilse verene goturur
--   TinuQuest_API.Goto({ area = alanID, x = 0..1, y = 0..1, label = "...", title = "...", hint = "..." })
-- Donus: true | false, neden
TinuQuest_API = { version = 1 }
function TinuQuest_API.Goto(t)
    if not (ns.db and ns.char and ns.DB and t) then return false, LOC["TinuQuest hazır değil"] end
    if not ns.db.live or not ns.Tracker.IsShown() then V.Start() end
    if t.quest then
        if L.quests[t.quest] then V.SetPin(t.quest) return true end
        if L.IsDone(t.quest) then return false, LOC["görev zaten yapılmış"] end
        if not ns.DB.Q[t.quest] then return false, LOC["görev bu karakter için yok"] end
        V.SetPickup(t.quest)
        if ns.char.pickup ~= t.quest then return false, LOC["görev vereninin yeri bilinmiyor"] end
        return true
    end
    if t.area or t.map then
        ns.char.pickup, ns.char.pin = nil, nil
        ns.char.bisTarget = { area = t.area, map = t.map, x = t.x, y = t.y, label = t.label or LOC["Hedef"], title = t.title, hint = t.hint }
        V.Update(true)
        if not ns.char.bisTarget then return false, LOC["harita konumu bulunamadı"] end
        return true
    end
    return false, LOC["hedef yok"]
end
function TinuQuest_API.Clear()
    if ns.char then ns.char.bisTarget = nil; V.Update(true) end
end
