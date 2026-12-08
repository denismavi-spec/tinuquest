local _, ns = ...
local LOC = ns.L
-- Harita katmani: secili gorevin hedefleri.
--  Buyuk harita: av/toplama alanlari (renkli hale), teslim/veren NPC igneleri, oyuncudan hedefe kesikli rota.
--  Minimap: hedefe dogru noktali yol (". . . ."), hedef gorus alanindaysa igne, disindaysa kenarda isaret.

local MO = {}
ns.MapOverlay = MO
local T, M, W = ns.Theme, ns.Media, ns.W
local Z = ns.Zones

local KIND_COLOR = { kill = "#F2786B", collect = "#C7ADFF", use = "#C7ADFF", turnin = "#73DB8F", accept = "#FFD673", ["goto"] = "#F5AD85" }
local KIND_ICON = { kill = "icon-kill", collect = "icon-collect", use = "icon-interact", turnin = "icon-turnin", accept = "icon-accept", ["goto"] = "icon-goto" }

local state -- { work, giver, name } secili gorev icin

---------------------------------------------------------------------------
-- Buyuk harita
---------------------------------------------------------------------------
local canvas, pool = nil, { areas = {}, pins = {}, dots = {}, dotsBg = {} }

-- Haritanin cizim yuzeyi (oyunun kendi tuvali). Olcu her cizimde ondan okunur ve katmana yazilir:
-- yalniz SetAllPoints'e guvenmek, MapUtils kapaliyken katmani 0x0 birakiyordu (18.11.2026).
local function MapChild()
    if not WorldMapFrame then return nil end
    return (WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas()) or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
end

local function Canvas()
    local child = MapChild()
    if not child then return nil end
    if not canvas then
        canvas = CreateFrame("Frame", nil, child)
    elseif canvas:GetParent() ~= child then
        canvas:SetParent(child)
    end
    local cw, ch = child:GetSize()
    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
    if cw and cw > 0 and ch and ch > 0 then canvas:SetSize(cw, ch) end
    canvas:SetFrameLevel(child:GetFrameLevel() + 400)
    canvas:Show()
    return canvas
end

local function Get(list, make)
    list.n = (list.n or 0) + 1
    local o = list[list.n]
    if not o then o = make(); list[list.n] = o end
    o:Show()
    return o
end

local function ResetPools()
    for _, l in pairs(pool) do
        for i = 1, #l do l[i]:Hide() end
        l.n = 0
    end
end

local function MakeArea()
    local t = canvas:CreateTexture(nil, "ARTWORK", nil, 1)
    t:SetTexture(M.fx.glow_soft); t:SetBlendMode("ADD")
    return t
end

local function MakePin()
    local p = CreateFrame("Frame", nil, canvas)
    p:SetFrameLevel(canvas:GetFrameLevel() + 5)
    p.glow = W.Tex(p, M.fx.glow_soft, "BACKGROUND", 0, "ADD")
    p.bg = W.Tex(p, M.gen.disc_128, "ARTWORK", 1)
    p.ring = W.Tex(p, M.gen.ring_64_6, "ARTWORK", 2)
    p.icon = W.Tex(p, nil, "OVERLAY", 1)
    p.label = T.Text(p, "chip", "textCream"); p.label:SetPoint("TOP", p, "BOTTOM", 0, -2)
    p.label:SetShadowOffset(1, -1); p.label:SetShadowColor(0, 0, 0, 1)
    p:EnableMouse(true)
    p:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.tip[1], 1, 0.88, 0.54)
        for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 0.8, 0.76, 0.69, true) end
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- alinabilir gorev (!) iğnesi: tiklayinca ok o gorevin verenine doner
    p:SetScript("OnMouseUp", function(self, btn)
        if self.qid and ns.Live and ns.Live.SetPickup then
            if btn == "RightButton" then ns.Live.SetPickup(nil) else ns.Live.SetPickup(self.qid) end
        elseif self.pinq and ns.Live and ns.Live.SetPin then
            if IsShiftKeyDown() and ns.Journal then ns.Journal.Toggle(self.pinq)
            elseif btn == "RightButton" then ns.Live.SetPin(nil) else ns.Live.SetPin(self.pinq) end
        end
    end)
    return p
end

local function MakeDotBg()
    local t = canvas:CreateTexture(nil, "OVERLAY", nil, 1)
    t:SetTexture(M.gen.disc_128)
    return t
end

local function MakeDot()
    local t = canvas:CreateTexture(nil, "OVERLAY", nil, 2)
    t:SetTexture(M.gen.disc_128)
    return t
end

-- Kayittaki diger gorevler + alinabilirler (harita basina onbellek, 3 sn)
local availCache = { map = nil, t = 0, list = {} }
local function AvailFor(map)
    local now = GetTime()
    if availCache.map ~= map or now - availCache.t > 3 then
        availCache.map, availCache.t = map, now
        local ok, list = pcall(ns.Engine.AvailableOn, map)
        availCache.list = ok and list or {}
    end
    return availCache.list
end
ns.Log.OnChange(function(kind) if kind == "refresh" then availCache.t = 0 end end)

local mapBtn, mapMenu, BuildMapToggle -- harita ac/kapa paneli (asagida)

-- oyunun gorev zorluk renkleri
local DIFF_HEX = { red = "ff4040", orange = "ff8040", yellow = "ffd200", green = "40c040", gray = "a0a0a0" }

local KIND_VERB = ns.LT{ kill = LOC["Öldür"], collect = LOC["Topla"], use = LOC["Kullan"], talk = LOC["Konuş"], ["goto"] = LOC["Git"], turnin = LOC["Teslim et"], accept = LOC["Görevi verir"] }

local lastDraw = { t = 0, msg = LOC["henüz çizilmedi"] }
local function DrawMapRaw()
    if not Canvas() or not WorldMapFrame:IsShown() then return end
    if not mapBtn then BuildMapToggle() end
    ResetPools()
    local shown = WorldMapFrame:GetMapID()
    local child = MapChild()
    local w, h = child:GetSize()
    if not w or w <= 0 then w, h = canvas:GetWidth(), canvas:GetHeight() end
    if not w or w <= 0 then lastDraw.msg = (LOC["tuval boyutu %s x %s"]):format(tostring(w), tostring(h)); return end
    local scale = (WorldMapFrame.ScrollContainer.GetCanvasScale and WorldMapFrame.ScrollContainer:GetCanvasScale()) or 1
    local inv = 1 / math.max(scale, 0.01)

    local function Place(obj, x, y, sz)
        obj:ClearAllPoints(); obj:SetPoint("CENTER", canvas, "TOPLEFT", x * w, -y * h)
        if sz then obj:SetSize(sz, sz) end
    end

    local nearest
    -- o: { small = ikincil katman, title = gorev adi (ipucu) }
    local function Targets(list, kindOverride, tipExtra, o)
        o = o or {}
        for _, t in ipairs(list or {}) do
            local kind = kindOverride or t.kind
            -- teslim yeri ama gorev henuz bitmedi: oyundaki gibi gri "?"
            local col = o.pending and "#ABA59A" or o.col or (KIND_COLOR[kind] or "#F5AD85")
            for _, p0 in ipairs(t.points or {}) do
                -- bolge haritasi: aynen; kita/dunya gorunumu: bolge noktasi ust haritaya yansitilir
                local px, py = Z.Project(p0.map, p0.x, p0.y, shown)
                local far = p0.map ~= shown
                local p = px and { x = px, y = py, r = p0.r, n = p0.n } or nil
                if p then
                    -- alan: kume yaricapi (harita genisligine gore), en az 34 px
                    if not far and kind ~= "turnin" and kind ~= "accept" and (p.n or 1) > 1 then
                        local a = Get(pool.areas, MakeArea)
                        local sz = math.max((o.small and 26 or 34) * inv, p.r * 2.6 * w)
                        Place(a, p.x, p.y, sz); W.Color(a, col, o.small and 0.22 or 0.55)
                    end
                    local pin = Get(pool.pins, MakePin)
                    pin:SetFrameLevel(canvas:GetFrameLevel() + (o.small and 3 or 8))
                    pin:SetAlpha(((o.small and not o.avail) or o.pending) and 0.85 or 1)
                    local s = (o.size or (o.avail and 20 or (o.small and 15 or 22))) * inv * (far and 0.7 or 1)
                    pin:SetSize(s, s); Place(pin, p.x, p.y)
                    pin.glow:SetSize(s * 2.2, s * 2.2); pin.glow:SetPoint("CENTER"); W.Color(pin.glow, col, 0.45)
                    pin.bg:SetSize(s, s); pin.bg:SetPoint("CENTER"); W.Color(pin.bg, "#1A1612", 0.95)
                    pin.ring:SetSize(s, s); pin.ring:SetPoint("CENTER"); W.Color(pin.ring, col)
                    pin.icon:SetTexture(M.icon[o.icon or KIND_ICON[kind] or "icon-goto"]); pin.icon:SetSize(s * 0.55, s * 0.55); pin.icon:SetPoint("CENTER"); W.Color(pin.icon, col)
                    pin.label:SetText((not far and not o.small and (kind == "turnin" or kind == "accept")) and (t.label or "") or "")
                    pin.label:SetScale(inv)
                    local tip
                    if t.tip then
                        tip = t.tip
                    elseif o.title then
                        tip = { o.title, (KIND_VERB[kind] or "") .. ": " .. (t.label or "?") }
                    else
                        tip = { t.label or "?" }
                    end
                    if not t.tip then
                        if t.item then tip[#tip + 1] = LOC["Düşürür: "] .. t.item end
                        -- hedefin ilerlemesi (kayittaki gorev): "• 6/10 Harpy Feather"
                        local ob = o.quest and t.obj and o.quest.objectives[t.obj]
                        if ob and ob.text then tip[#tip + 1] = (ob.done and "|cff73db8f✓ " or "• ") .. ob.text .. (ob.done and "|r" or "") end
                        if tipExtra then tip[#tip + 1] = tipExtra end
                        if o.qid then tip[#tip + 1] = LOC["|cffffd673Tıkla: ok bu görevi verene döner|r"] end
                        if o.pinq then tip[#tip + 1] = LOC["|cffffd673Tıkla: ok bu göreve döner · Shift+tık: görev kartı|r"] end
                    end
                    pin.tip = tip
                    pin.qid = t.qid or o.qid
                    pin.pinq = o.pinq
                end
            end
        end
    end

    -- ikincil katman: alinabilir gorevler (!) ve kayittaki diger gorevler
    if not ns.db.mapAvailOff then
        local groups, gl = {}, {}
        for _, a in ipairs(AvailFor(shown)) do
            for _, t in ipairs(a.targets or {}) do
                for _, p0 in ipairs(t.points or {}) do
                    local px, py = Z.Project(p0.map, p0.x, p0.y, shown)
                    if px then
                        local k = math.floor(px * 300) .. ":" .. math.floor(py * 300)
                        local g = groups[k]
                        if not g then
                            g = { label = t.label, quests = {}, seen = {}, points = { { map = shown, x = px, y = py, n = 1, r = 0 } } }
                            groups[k] = g; gl[#gl + 1] = g
                        end
                        if not g.seen[a.id] then g.seen[a.id] = true; g.quests[#g.quests + 1] = a end
                    end
                end
            end
        end
        for _, g in ipairs(gl) do
            table.sort(g.quests, function(x, y) return (x.level or 0) < (y.level or 0) end)
            local tip = { g.label or "?" }
            for _, a in ipairs(g.quests) do
                local hex = DIFF_HEX[ns.Engine.Difficulty and ns.Engine.Difficulty(a.level) or "yellow"] or "ffd673"
                tip[#tip + 1] = ("|cff%s[%s]|r %s"):format(hex, a.level or "?", a.name or "?")
            end
            tip[#tip + 1] = LOC["|cffffd673Tıkla: ok "] .. (#g.quests > 1 and LOC["ilk göreve"] or LOC["bu göreve"]) .. LOC[" döner|r"]
            g.tip, g.qid = tip, g.quests[1].id
            Targets({ g }, "accept", nil, { small = true, avail = true, icon = "icon-accept", size = #g.quests > 1 and 22 or 20 })
        end
    end
    if not ns.db.mapLogOff and ns.Live and ns.Live.works then
        for id, wk in pairs(ns.Live.works) do
            if not state or id ~= state.id then
                local q = ns.Log.quests[id]
                if q and q.complete then
                    Targets(wk.targets, "turnin", LOC["|cff73db8fHazır · teslim et|r"], { title = q.title, pinq = id, col = "#FFD673", size = 20 })
                else
                    Targets(wk.targets, nil, nil, { small = true, title = q and q.title, quest = q, pinq = id })
                end
            end
        end
    end
    if not state or ns.db.mapFocusOff then return end

    local w0 = state.work
    if w0 then
        Targets(w0.targets)
        if w0.kind ~= "turnin" then Targets(ns.Engine.TurnInTargets(state.id), "turnin", LOC["Teslim yeri · önce hedefleri bitir"], { pending = true }) end
        nearest = w0.point
    end
    if state.giver then Targets(state.giver, "accept", LOC["Görevi verir"]) end

    -- oyuncudan en yakin hedefe kesikli rota: ikisi de gosterilen haritaya izdusurulebiliyorsa
    -- (ayni bolge, kita haritasi ya da hedef baska bolgede ama ayni kitada)
    if nearest and nearest.map then
        local tx, ty = Z.Project(nearest.map, nearest.x, nearest.y, shown, true)
        local pm, ppx, ppy = Z.Player()
        local px, py
        if pm then px, py = Z.Project(pm, ppx, ppy, shown) end
        if tx and px then
            local dx, dy = (tx - px) * w, (ty - py) * h
            local len = math.sqrt(dx * dx + dy * dy)
            local step = math.max(16 * inv, len / 120)
            local n = math.floor(len / step)
            for i = 1, n - 1 do
                local d = Get(pool.dots, MakeDot)
                local k = i / n
                local qx, qy = px + (tx - px) * k, py + (ty - py) * k
                if qx < 0 or qx > 1 or qy < 0 or qy > 1 then d:Hide(); break end
                d:SetSize(8 * inv, 8 * inv)
                d:ClearAllPoints(); d:SetPoint("CENTER", canvas, "TOPLEFT", px * w + dx * k, -(py * h + dy * k))
                W.Color(d, "#FFC94A", 1)
                -- koyu kontur: acik renkli harita zemininde de secilsin
                local o = Get(pool.dotsBg, MakeDotBg)
                o:SetSize(11 * inv, 11 * inv)
                o:ClearAllPoints(); o:SetPoint("CENTER", d, "CENTER")
                W.Color(o, "#1A1206", 0.9)
            end
        end
    end
end

local function DrawMap()
    lastDraw.msg = LOC["tamam"]
    local ok, err = pcall(DrawMapRaw)
    lastDraw.t = GetTime()
    if not ok then
        lastDraw.msg = LOC["HATA: "] .. tostring(err)
        if not lastDraw.reported then lastDraw.reported = true; geterrorhandler()(err) end
    end
end

---------------------------------------------------------------------------
-- Minimap: noktali yol
---------------------------------------------------------------------------
local mm, mmDots, mmPin = nil, {}, nil
local function BuildMinimap()
    if mm or not Minimap then return end
    mm = CreateFrame("Frame", nil, Minimap)
    mm:SetAllPoints(Minimap)
    mm:SetFrameLevel(Minimap:GetFrameLevel() + 6)
    for i = 1, 24 do
        local d = mm:CreateTexture(nil, "OVERLAY", nil, 1)
        d:SetTexture(M.gen.disc_128); d:SetSize(4, 4); d:Hide()
        mmDots[i] = d
    end
    mmPin = CreateFrame("Frame", nil, mm); mmPin:SetSize(16, 16)
    mmPin.glow = W.Tex(mmPin, M.fx.glow_soft, "BACKGROUND", 0, "ADD"); mmPin.glow:SetSize(30, 30); mmPin.glow:SetPoint("CENTER")
    mmPin.bg = W.Tex(mmPin, M.gen.disc_128, "ARTWORK", 1); mmPin.bg:SetAllPoints(); W.Color(mmPin.bg, "#1A1612", 0.95)
    mmPin.ring = W.Tex(mmPin, M.gen.ring_64_6, "ARTWORK", 2); mmPin.ring:SetAllPoints()
    mmPin.icon = W.Tex(mmPin, nil, "OVERLAY", 1); mmPin.icon:SetSize(9, 9); mmPin.icon:SetPoint("CENTER")
    mmPin:Hide()
end

local function DrawMinimap()
    if not mm then BuildMinimap() end
    if not mm then return end
    for _, d in ipairs(mmDots) do d:Hide() end
    mmPin:Hide()
    local p = state and state.work and state.work.point
    if ns.db.minimapOff or not p or not p.map then return end
    local pm, px, py = Z.Player()
    if not pm then return end
    local c1, x1, y1 = Z.World(pm, px, py)
    local c2, x2, y2 = Z.World(p.map, p.x, p.y)
    if not c1 or c1 ~= c2 then return end
    local north, west = x2 - x1, y2 - y1
    local radius = (C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()) or 200
    local half = Minimap:GetWidth() / 2
    local ppy = half / radius
    -- ekran: sag = dogu (-bati), yukari = kuzey; donen minimapte oyuncu yonune gore cevir
    local sx, sy = -west * ppy, north * ppy
    if GetCVar("rotateMinimap") == "1" then
        local f = -(GetPlayerFacing() or 0)
        local c, s = math.cos(f), math.sin(f)
        sx, sy = sx * c - sy * s, sx * s + sy * c
    end
    local len = math.sqrt(sx * sx + sy * sy)
    if len < 1 then return end
    local ux, uy = sx / len, sy / len
    local inside = len <= half * 0.9
    local stop = inside and (len - 9) or (half * 0.86)
    local ty = T.TYPE[(state.work.kind == "use" and "collect") or state.work.kind] or T.TYPE.unknown
    local i, dist = 0, 9
    while dist < stop and i < #mmDots do
        i = i + 1
        local d = mmDots[i]
        d:ClearAllPoints(); d:SetPoint("CENTER", mm, "CENTER", ux * dist, uy * dist)
        W.Color(d, "#FFE6A3", 0.9); d:Show()
        dist = dist + 9
    end
    local ex, ey = inside and sx or ux * half * 0.9, inside and sy or uy * half * 0.9
    mmPin:ClearAllPoints(); mmPin:SetPoint("CENTER", mm, "CENTER", ex, ey)
    W.Color(mmPin.ring, ty.color); W.Color(mmPin.glow, ty.color, 0.6)
    mmPin.icon:SetTexture(M.icon[ty.icon]); W.Color(mmPin.icon, ty.color)
    mmPin:SetAlpha(inside and 1 or 0.75)
    mmPin:Show()
end

---------------------------------------------------------------------------
-- Buyuk harita: Questie benzeri ac/kapa paneli (sag ust kose)
--  Alinabilir gorevler (!) · Kayittaki gorevlerin hedefleri · Secili gorev
---------------------------------------------------------------------------
local LAYERS = ns.LT{
    { key = "mapAvailOff", label = LOC["Alınabilir görevler"], hint = LOC["Seviyene uygun görevlerin verenleri (!)"], icon = "icon-accept", col = "#FFD673" },
    { key = "mapLogOff", label = LOC["Görevlerin hedefleri"], hint = LOC["Kayıttaki görevler ne istiyor: av, toplama, teslim yerleri"], icon = "icon-kill", col = "#F2786B" },
    { key = "mapFocusOff", label = LOC["Seçili görev ve rota"], hint = LOC["Takip edilen görevin hedefleri ve kesikli rota"], icon = "icon-goto", col = "#F5AD85" },
    { key = "revealOff", label = LOC["Haritanın tamamı açık"], hint = LOC["Keşfetmediğin yerler de normal renkte görünür"], icon = "search", col = "#8BE7A4", reveal = true },
}
BuildMapToggle = function()
    if mapBtn or not WorldMapFrame or not WorldMapFrame.ScrollContainer then return end
    local host = WorldMapFrame.ScrollContainer
    -- sol ust (sag ust kosede baska eklentilerin ikon seridi var): yazili rozet
    -- ust cerceve WorldMapFrame (kaydirma cercevesine cocuk eklemek tuvalin olcusunu bozabiliyor)
    mapBtn = CreateFrame("Button", nil, WorldMapFrame)
    mapBtn:SetSize(112, 26)
    mapBtn:SetPoint("TOPLEFT", host, "TOPLEFT", 36, -8)
    mapBtn:SetFrameStrata("HIGH")
    mapBtn.bg = W.Round(mapBtn, 8, "BACKGROUND", 0); mapBtn.bg:SetAllPoints(); W.Color(mapBtn.bg, "#1A1612", 0.94)
    mapBtn.ring = W.Round(mapBtn, 8, "ARTWORK", 0); mapBtn.ring:SetPoint("BOTTOMLEFT", 0, 0); mapBtn.ring:SetPoint("BOTTOMRIGHT", 0, 0); mapBtn.ring:SetHeight(2); W.Color(mapBtn.ring, "#F5C461", 0.9)
    mapBtn.icon = W.Tex(mapBtn, M.icon.emblem, "OVERLAY", 1); mapBtn.icon:SetSize(18, 18); mapBtn.icon:SetPoint("LEFT", 6, 0)
    mapBtn.txt = T.Text(mapBtn, "body", "textCream"); mapBtn.txt:SetPoint("LEFT", mapBtn.icon, "RIGHT", 6, 0); mapBtn.txt:SetText("TinuQuest")
    mapBtn.arrow = T.Text(mapBtn, "chip", "textCream"); mapBtn.arrow:SetPoint("RIGHT", -8, 0)

    mapMenu = CreateFrame("Frame", nil, WorldMapFrame)
    mapMenu:SetFrameStrata("HIGH")
    mapMenu:SetPoint("TOPLEFT", mapBtn, "BOTTOMLEFT", 0, -4)
    mapMenu:SetSize(230, 16 + #LAYERS * 30)
    mapMenu:EnableMouse(true)
    mapMenu.bg = W.Round(mapMenu, 8, "BACKGROUND", 0); mapMenu.bg:SetAllPoints(); W.Color(mapMenu.bg, "#1A1612", 0.94)
    local title = T.Text(mapMenu, "chip", "textCream"); title:SetPoint("TOPLEFT", 10, -6); title:SetText(LOC["TINUQUEST · HARİTA"])
    mapMenu.rows = {}
    for i, L in ipairs(LAYERS) do
        local r = CreateFrame("Button", nil, mapMenu)
        r:SetSize(214, 26); r:SetPoint("TOPLEFT", 8, -14 - (i - 1) * 30)
        r.box = W.Round(r, 6, "ARTWORK", 0); r.box:SetSize(16, 16); r.box:SetPoint("LEFT", 2, 0)
        r.check = r:CreateTexture(nil, "OVERLAY"); r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        r.check:SetSize(20, 20); r.check:SetPoint("CENTER", r.box, "CENTER", 1, 0)
        r.ic = W.Icon(r, L.icon, 14, L.col, "OVERLAY"); r.ic:SetPoint("LEFT", r.box, "RIGHT", 8, 0)
        r.txt = T.Text(r, "body", "textCream"); r.txt:SetPoint("LEFT", r.ic, "RIGHT", 6, 0); r.txt:SetText(L.label)
        r:SetScript("OnClick", function(self)
            ns.db[L.key] = not ns.db[L.key]
            availCache.t = 0
            if L.reveal and ns.RevealMap then ns.RevealMap.Refresh() end
            self:Sync(); DrawMap()
        end)
        function r:Sync()
            local on = not ns.db[L.key]
            self.check:SetShown(on)
            W.Color(self.box, on and "#3A3024" or "#2A241C", 1)
            self:SetAlpha(on and 1 or 0.6)
        end
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(L.label, 1, 0.88, 0.54)
            GameTooltip:AddLine(L.hint, 0.8, 0.76, 0.69, true)
            local other = L.reveal and ns.RevealMap and ns.RevealMap.OtherAddon()
            if other then GameTooltip:AddLine(other .. LOC[" haritayı zaten açıyor; TinuQuest çizmiyor. "] .. other .. LOC["'in harita açmasını kapatırsan TinuQuest devralır."], 1, 0.78, 0.46, true) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        mapMenu.rows[i] = r
    end
    local function Sync()
        for _, r in ipairs(mapMenu.rows) do r:Sync() end
        mapBtn.arrow:SetText(mapMenu:IsShown() and "–" or "+")
    end
    mapMenu:SetScript("OnShow", Sync)
    mapMenu:SetShown(ns.db.mapMenuOpen and true or false)
    Sync()

    mapBtn:SetScript("OnClick", function()
        mapMenu:SetShown(not mapMenu:IsShown())
        ns.db.mapMenuOpen = mapMenu:IsShown()
        mapBtn.arrow:SetText(mapMenu:IsShown() and "–" or "+")
    end)
    mapBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(LOC["TinuQuest harita katmanları"], 1, 0.88, 0.54)
        local n = 0
        for _, L in ipairs(LAYERS) do if not ns.db[L.key] then n = n + 1 end end
        GameTooltip:AddLine((LOC["%d / %d katman açık · tıkla: aç/kapa"]):format(n, #LAYERS), 0.8, 0.76, 0.69)
        GameTooltip:Show()
    end)
    mapBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
MO.BuildMapToggle = BuildMapToggle
function MO.MapToggleFrames() return mapBtn, mapMenu end -- test/hata ayiklama
function MO.DebugDraw()
    local last = (LOC["son çizim %.0f sn önce: %s"]):format(GetTime() - (lastDraw.t or 0), lastDraw.msg or "?")
    local c = canvas
    local n, vis = pool.pins.n or 0, 0
    for i = 1, n do if pool.pins[i]:IsVisible() then vis = vis + 1 end end
    local p = pool.pins[1]
    local info = { last = last, pins = n, visible = vis, dots = pool.dots.n or 0, areas = pool.areas.n or 0,
        canvas = c and ("%dx%d lv%d %s a%.2f"):format(c:GetWidth() or 0, c:GetHeight() or 0, c:GetFrameLevel() or 0, c:IsVisible() and "gorunur" or "GIZLI", (c:GetEffectiveAlpha() or 1)) or LOC["yok"] }
    if p then
        local _, rel, _, x, y = p:GetPoint(1)
        info.pin1 = ("%.0fx%.0f lv%d %s a%.2f @%.0f,%.0f strata %s"):format(p:GetWidth() or 0, p:GetHeight() or 0, p:GetFrameLevel() or 0,
            p:IsVisible() and "gorunur" or "GIZLI", (p:GetEffectiveAlpha() or 1), x or -1, y or -1, tostring(p:GetFrameStrata()))
    end
    return info
end
function MO.DebugPins() local o = {} for i = 1, (pool.pins.n or 0) do local p = pool.pins[i]; o[#o + 1] = { tip = p.tip, qid = p.qid, pinq = p.pinq } end return o end

---------------------------------------------------------------------------
function MO.Set(id, work, giver)
    state = (id or work or giver) and { id = id, work = work, giver = giver } or nil
    DrawMap()
    DrawMinimap()
end

-- harita acikken ve minimap icin periyodik yenileme (oyuncu hareket eder, harita yakinlasir)
local acc, accMap = 0, 0
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt; accMap = accMap + dt
    -- minimap: yalniz hedef varken, ~7 kez/sn; buyuk harita: acikken 4 kez/sn
    if acc >= 0.15 then acc = 0; if state and state.work and state.work.point then DrawMinimap() elseif mmPin and mmPin:IsShown() then DrawMinimap() end end
    if accMap >= 0.25 then
        accMap = 0
        if WorldMapFrame and WorldMapFrame:IsShown() then DrawMap() end
    end
end)
