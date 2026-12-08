local _, ns = ...
local LOC = ns.L
-- Imza anlari (HANDOFF 7) + bildirim seridi. Degerler spec/animasyon-tablosu.csv #19-#59.
-- Kuyruk: ayni anda tek sinematik an (seviye atlama, bolgeye giris); bildirimler en fazla 2, ust uste binmez.
--   1 Hedef tamam (#19-26) · 2 Teslime hazir (#27-32) · 3 Seviye atlama (#33-46) · 4 Bolgeye giris (#47-52) · 5 Varis (#53-59)

local MO = {}
ns.Moments = MO
local T, M, A, W = ns.Theme, ns.Media, ns.Anim, ns.W

local function Tex(parent, path, layer, blend, size)
    local t = W.Tex(parent, path, layer or "ARTWORK", 0, blend)
    if size then t:SetSize(size, size) end
    t:SetAlpha(0)
    return t
end

-- Tek seferlik animasyon grubu: { {type, from, to, dur, delay, smoothing, order} }
local function Play(region, steps, onDone)
    local ag = region:CreateAnimationGroup()
    for _, s in ipairs(steps) do
        local a = ag:CreateAnimation(s[1])
        if s[1] == "Alpha" then a:SetFromAlpha(s[2]); a:SetToAlpha(s[3])
        elseif s[1] == "Scale" then
            -- s.axis: "x" ya da "y" yalniz o eksende (isik sutunu dikey, yan cizgiler yatay buyur)
            local fx, fy, tx, ty = s[2], s[2], s[3], s[3]
            if s.axis == "x" then fy, ty = 1, 1 elseif s.axis == "y" then fx, tx = 1, 1 end
            a:SetScaleFrom(fx, fy); a:SetScaleTo(tx, ty); a:SetOrigin(s.origin or "CENTER", 0, 0)
        elseif s[1] == "Rotation" then a:SetDegrees(s[3] - s[2]); a:SetOrigin("CENTER", 0, 0)
        elseif s[1] == "Translation" then a:SetOffset(s[2], s[3]) end
        if a then
            a:SetDuration(s[4]); a:SetStartDelay(s[5] or 0)
            if s[6] then a:SetSmoothing(s[6]) end
            if s.order then a:SetOrder(s.order) end
        end
    end
    if ag.SetToFinalAlpha then ag:SetToFinalAlpha(true) end
    ag:SetScript("OnFinished", function() if onDone then onDone() end end)
    ag:Play()
    return ag
end

-- UTF-8 harfleri (Turkce cok baytli)
local function Letters(s)
    local out = {}
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do out[#out + 1] = ch end
    return out
end

-- Harf harf beliren baslik (tablo #42/#48: y 10->0, harf x 40 ms)
local function LetterTitle(parent, text, font, size, color, delay)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(size + 8)
    local x, fs = 0, {}
    for i, ch in ipairs(Letters(text)) do
        local f = holder:CreateFontString(nil, "OVERLAY")
        f:SetFont(font, size, ""); f:SetText(ch); f:SetTextColor(T.hex(color))
        f:SetShadowOffset(0, -3); f:SetShadowColor(0.14, 0.09, 0.02, 1)
        f:SetPoint("BOTTOMLEFT", x, 0)
        x = x + f:GetStringWidth() + size * 0.08
        f:SetAlpha(0)
        fs[i] = f
    end
    holder:SetWidth(x)
    for i, f in ipairs(fs) do
        local d = (delay or 0) + (i - 1) * 0.04
        if A.Reduced() then f:SetAlpha(1)
        else Play(f, { { "Translation", 0, 10, 0.001, d }, { "Translation", 0, -10, 0.4, d, "OUT" }, { "Alpha", 0, 1, 0.4, d, "OUT" } }) end
    end
    return holder
end

---------------------------------------------------------------------------
-- Bildirim seridi (en fazla 2)
---------------------------------------------------------------------------
local toasts = {}
local function LayoutToasts()
    for i, t in ipairs(toasts) do t:ClearAllPoints(); t:SetPoint("TOP", UIParent, "TOP", 0, -70 - (i - 1) * 50) end
end

function MO.Toast(text, icon, color)
    if #toasts >= 2 then local old = table.remove(toasts, 1); old:Hide() end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(420, 42); f:SetFrameStrata("HIGH")
    f.edge = W.Round(f, 7, "BACKGROUND", 1); f.edge:SetAllPoints(); W.Gradient(f.edge, "VERTICAL", "#6E4E1C", 0.9, "#FFE9B0", 0.9)
    f.fill = W.Round(f, 6, "BACKGROUND", 2); f.fill:SetPoint("TOPLEFT", 1, -1); f.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(f.fill, "#14120F", 0.96)
    f.med = W.Disc(f, 30, "#1B150D", 1, "ARTWORK"); f.med:SetPoint("LEFT", 8, 0)
    f.ring = W.Tex(f, M.gen.medal_ring_192, "ARTWORK", 1); f.ring:SetSize(32, 32); f.ring:SetPoint("CENTER", f.med, "CENTER")
    f.icon = W.Icon(f, icon or "emblem", 16, color or "#F5C461", "OVERLAY"); f.icon:SetPoint("CENTER", f.med, "CENTER")
    f.text = T.Text(f, "body", "textCream"); f.text:SetPoint("LEFT", f.med, "RIGHT", 10, 0); f.text:SetPoint("RIGHT", -12, 0); f.text:SetText(text)
    f.timer = W.Tex(f, M.WHITE, "OVERLAY", 2); f.timer:SetHeight(2); f.timer:SetPoint("BOTTOMLEFT", 8, 2); f.timer:SetWidth(404)
    W.Gradient(f.timer, "HORIZONTAL", "#F2786B", 0.8, "#94C9FF", 0.8)
    toasts[#toasts + 1] = f
    LayoutToasts()
    -- giris (#toast: y -12 -> 0), 3.6 sn bekle, cikis
    Play(f, { { "Alpha", 0, 1, 0.2, 0, "OUT" } })
    local t0 = GetTime()
    f:SetScript("OnUpdate", function(self)
        local k = (GetTime() - t0) / 3.6
        self.timer:SetWidth(math.max(1, 404 * (1 - k)))
        if k >= 1 then
            self:SetScript("OnUpdate", nil)
            Play(self, { { "Alpha", 1, 0, 0.3, 0, "IN" } }, function()
                self:Hide()
                for i, t in ipairs(toasts) do if t == self then table.remove(toasts, i) break end end
                LayoutToasts()
            end)
        end
    end)
end

---------------------------------------------------------------------------
-- Sinematik kuyruk
---------------------------------------------------------------------------
local queue, busy = {}, false
local function Next()
    if busy or #queue == 0 then return end
    busy = true
    local fn = table.remove(queue, 1)
    fn(function() busy = false; C_Timer.After(0.3, Next) end)
end
local function Enqueue(fn) queue[#queue + 1] = fn; Next() end

---------------------------------------------------------------------------
-- Imza 3: Seviye atlama
---------------------------------------------------------------------------
local function LevelCards(level)
    local cards = {}
    if level >= 10 then cards[#cards + 1] = { "icon-level", "#F5C461", LOC["+1 yetenek puanı"], LOC["Yetenek ağacını aç (N)"] } end
    -- bu seviyede acilan rehber gorevleri (veritabanindan)
    local n = 0
    if ns.DB then
        for _, d in pairs(ns.DB.Q) do if d[3] == level then n = n + 1 end end
    end
    if n > 0 then cards[#cards + 1] = { "icon-accept", "#FFD673", n .. LOC[" görev açıldı"], LOC["Bu seviyede alınabilir"] } end
    cards[#cards + 1] = { "icon-train", "#94C9FF", LOC["Eğitmene uğra"], LOC["Yeni büyü rütbeleri seni bekliyor"] }
    while #cards > 3 do table.remove(cards) end
    return cards
end

function MO.LevelUp(level)
    Enqueue(function(done)
        local f = CreateFrame("Button", nil, UIParent)
        f:SetAllPoints(UIParent); f:SetFrameStrata("FULLSCREEN_DIALOG")
        local cx, cy = 0, 60
        local dim = W.Tex(f, M.WHITE, "BACKGROUND", 0); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 1); dim:SetAlpha(0)
        local pillar = Tex(f, M.fx.light_pillar, "BORDER", "ADD"); pillar:SetSize(260, 900); pillar:SetPoint("BOTTOM", f, "CENTER", cx, cy - 80)
        local g1 = Tex(f, M.fx.godray, "BORDER", "ADD"); g1:SetSize(300, 820); g1:SetPoint("BOTTOM", f, "CENTER", cx, cy - 80); g1:SetRotation(math.rad(20))
        local g2 = Tex(f, M.fx.godray, "BORDER", "ADD"); g2:SetSize(300, 820); g2:SetPoint("BOTTOM", f, "CENTER", cx, cy - 80); g2:SetRotation(math.rad(-20))
        local rune = Tex(f, M.fx.rune_ring, "ARTWORK", "ADD", 340); rune:SetPoint("CENTER", cx, cy)
        local runeIn = Tex(f, M.fx.rune_ring_inner, "ARTWORK", "ADD", 250); runeIn:SetPoint("CENTER", cx, cy)
        local seal = Tex(f, M.fx.seal_open_sheet, "ARTWORK", "ADD", 300); seal:SetPoint("CENTER", cx, cy)
        local rays = Tex(f, M.fx.burst_rays, "OVERLAY", "ADD", 520); rays:SetPoint("CENTER", cx, cy)
        local burst = Tex(f, M.fx.burst_sheet, "OVERLAY", "ADD", 360); burst:SetPoint("CENTER", cx, cy)
        local flash = Tex(f, M.fx.glow_soft, "OVERLAY", "ADD", 600); flash:SetPoint("CENTER", cx, cy); W.Color(flash, "#FFF3D6", 1); flash:SetAlpha(0)
        for _, t in ipairs({ pillar, g1, g2, rune, runeIn, rays }) do W.Color(t, "#FFE6A3", 1) end
        local num = f:CreateFontString(nil, "OVERLAY"); num:SetFont(T.FONT.display, 84, ""); num:SetPoint("CENTER", cx, cy + 4)
        num:SetText(level); num:SetTextColor(T.hex("#FFF3D6")); num:SetShadowOffset(0, -3); num:SetShadowColor(0.14, 0.09, 0.02, 1); num:SetAlpha(0)
        local title = LetterTitle(f, LOC["SEVİYE ATLADIN"], T.FONT.display, 26, "#FFE6A3", 1.05)
        title:SetPoint("TOP", f, "CENTER", cx, cy - 120)
        local under = Tex(f, M.fx.title_underlight, "ARTWORK", "ADD"); under:SetSize(480, 60); under:SetPoint("CENTER", title, "CENTER", 0, -6); W.Color(under, "#F5C461", 1)

        if A.Reduced() then
            dim:SetAlpha(0.7); num:SetAlpha(1); seal:SetAlpha(1); A.Flipbook(seal, 4, 4, 16, 20, { holdLast = true }):Play()
        else
            Play(dim, { { "Alpha", 0, 0.8, 0.3, 0, "OUT" } })
            pillar:SetAlpha(1); Play(pillar, { { "Scale", 0.01, 1, 0.45, 0, "OUT", origin = "BOTTOM", axis = "y" }, { "Alpha", 0, 1, 0.45, 0, "OUT" } })
            Play(g1, { { "Alpha", 0, 0.9, 0.6, 0.15, "OUT" } }); Play(g2, { { "Alpha", 0, 0.9, 0.6, 0.25, "OUT" } })
            Play(rune, { { "Alpha", 0, 0.8, 0.4, 0.3, "OUT" } }); A.Spin(rune, 24, true)
            Play(runeIn, { { "Alpha", 0, 0.8, 0.4, 0.4, "OUT" } }); A.Spin(runeIn, 18, false)
            A.Flipbook(seal, 4, 4, 16, 20, { holdLast = true }):Play(0.3)
            Play(flash, { { "Alpha", 0, 1, 0.12, 0.85, "OUT", order = 1 }, { "Alpha", 1, 0, 0.5, 0, "IN", order = 2 } })
            A.Flipbook(burst, 4, 4, 16, 29):Play(0.95)
            Play(rays, { { "Scale", 0.4, 1.25, 1.3, 0.85, "OUT" }, { "Rotation", 0, 25, 1.3, 0.85, "OUT" }, { "Alpha", 0, 0.9, 0.4, 0.85, "OUT", order = 1 }, { "Alpha", 0.9, 0.35, 0.9, 0, "IN", order = 2 } })
            num:SetAlpha(1); A.PopIn(num, 1.0, 1.6)
            Play(under, { { "Alpha", 0, 0.8, 0.9, 1.5, "OUT" } })
            -- yukselen toz (#45)
            for i = 1, 26 do
                local d = Tex(f, M.fx.dust, "OVERLAY", "ADD", math.random(4, 8))
                d:SetPoint("CENTER", cx + math.random(-260, 260), cy - math.random(60, 200)); W.Color(d, "#FFE7A8", 1)
                A.Drift(d, 220, math.random(24, 39) / 10, math.random(6, 30) / 10)
            end
        end
        -- kartlar (#44)
        for i, c in ipairs(LevelCards(level)) do
            local k = CreateFrame("Frame", nil, f)
            k:SetSize(200, 64); k:SetPoint("TOP", f, "CENTER", cx + (i - 2) * 214, cy - 168)
            k.edge = W.Round(k, 7, "BACKGROUND", 1); k.edge:SetAllPoints(); W.Gradient(k.edge, "VERTICAL", "#6E4E1C", 0.9, "#FFE9B0", 0.9)
            k.fill = W.Round(k, 6, "BACKGROUND", 2); k.fill:SetPoint("TOPLEFT", 1, -1); k.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(k.fill, "#14120F", 0.96)
            k.icon = W.Icon(k, c[1], 22, c[2]); k.icon:SetPoint("LEFT", 12, 0)
            k.t1 = T.Text(k, "nowTitle", "textCream"); k.t1:SetPoint("TOPLEFT", 44, -13); k.t1:SetPoint("RIGHT", -8, 0); k.t1:SetText(c[3])
            k.t2 = T.Text(k, "meta", "textDim"); k.t2:SetPoint("TOPLEFT", k.t1, "BOTTOMLEFT", 0, -3); k.t2:SetPoint("RIGHT", -8, 0); k.t2:SetText(c[4])
            k:SetAlpha(0)
            local d = 1.55 + (i - 1) * 0.2
            if A.Reduced() then k:SetAlpha(1) else
                Play(k, { { "Translation", 0, 28, 0.001, d }, { "Translation", 0, -31, 0.3, d, "OUT", order = 1 }, { "Translation", 0, 3, 0.12, 0, "IN_OUT", order = 2 }, { "Alpha", 0, 1, 0.25, d, "OUT" } })
            end
        end

        local closed = false
        local function Close()
            if closed then return end
            closed = true
            Play(f, { { "Alpha", 1, 0, 0.3, 0, "IN" } }, function() f:Hide(); done() end)
        end
        f:SetScript("OnClick", Close)
        C_Timer.After(A.Reduced() and 2 or 3.6, Close)
        PlaySound(SOUNDKIT and SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_RANKUP or 43507)
    end)
end

---------------------------------------------------------------------------
-- Imza 4: Bolgeye giris
---------------------------------------------------------------------------
function MO.Zone(name, line1, line2)
    Enqueue(function(done)
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(900, 200); f:SetPoint("TOP", 0, -150); f:SetFrameStrata("HIGH")
        local title = LetterTitle(f, name, T.FONT.display, 58, "#FFF3D6", 0.35)
        title:SetPoint("TOP", f, "TOP", 0, 0)
        local under = Tex(f, M.fx.title_underlight, "BACKGROUND", "ADD"); under:SetSize(math.max(500, title:GetWidth() + 160), 90); under:SetPoint("CENTER", title, "CENTER", 0, -8); W.Color(under, "#F5C461", 1)
        local l1 = W.Tex(f, M.WHITE, "ARTWORK", 1); l1:SetSize(160, 1); l1:SetPoint("RIGHT", title, "LEFT", -24, 0); W.Gradient(l1, "HORIZONTAL", "#F5C461", 0, "#F5C461", 0.9); l1:SetAlpha(0)
        local l2 = W.Tex(f, M.WHITE, "ARTWORK", 1); l2:SetSize(160, 1); l2:SetPoint("LEFT", title, "RIGHT", 24, 0); W.Gradient(l2, "HORIZONTAL", "#F5C461", 0.9, "#F5C461", 0); l2:SetAlpha(0)
        local sweep = Tex(f, M.fx.glow_soft, "OVERLAY", "ADD"); sweep:SetSize(160, 120); sweep:SetPoint("CENTER", title, "LEFT", -60, 0); W.Color(sweep, "#FFF3D6", 0.8)
        local s1 = T.Text(f, "nowTitle", "goldLight"); s1:SetPoint("TOP", title, "BOTTOM", 0, -14); s1:SetText(line1 or ""); s1:SetAlpha(0)
        local s2 = T.Text(f, "body", "textDim"); s2:SetPoint("TOP", s1, "BOTTOM", 0, -6); s2:SetText(line2 or ""); s2:SetAlpha(0)
        if A.Reduced() then
            under:SetAlpha(0.8); l1:SetAlpha(1); l2:SetAlpha(1); s1:SetAlpha(1); s2:SetAlpha(1)
        else
            Play(l1, { { "Alpha", 0, 1, 0.5, 0.2, "OUT" }, { "Scale", 0.01, 1, 0.5, 0.2, "OUT", origin = "RIGHT", axis = "x" } })
            Play(l2, { { "Alpha", 0, 1, 0.5, 0.2, "OUT" }, { "Scale", 0.01, 1, 0.5, 0.2, "OUT", origin = "LEFT", axis = "x" } })
            Play(under, { { "Alpha", 0, 0.85, 0.4, 0.7, "OUT" } })
            sweep:SetAlpha(1)
            Play(sweep, { { "Alpha", 0, 1, 0.3, 0.8, "OUT", order = 1 }, { "Translation", title:GetWidth() + 120, 0, 1.4, 0.8, "IN_OUT" }, { "Alpha", 1, 0, 0.4, 1.0, "IN", order = 2 } })
            Play(s1, { { "Translation", 0, -14, 0.001, 1.5 }, { "Translation", 0, 14, 0.4, 1.5, "OUT" }, { "Alpha", 0, 1, 0.4, 1.5, "OUT" } })
            Play(s2, { { "Translation", 0, -14, 0.001, 1.75 }, { "Translation", 0, 14, 0.4, 1.75, "OUT" }, { "Alpha", 0, 1, 0.4, 1.75, "OUT" } })
        end
        C_Timer.After(3.4, function() Play(f, { { "Alpha", 1, 0, 0.5, 0, "IN" } }, function() f:Hide(); done() end) end)
    end)
end

---------------------------------------------------------------------------
-- Imza 1: Hedef tamam (SIMDI kartinda) · Imza 2: Teslime hazir
---------------------------------------------------------------------------
local function CardFx(card)
    if not card.fx then
        local fx = {}
        fx.burst = Tex(card, M.fx.burst_sheet, "OVERLAY", "ADD", 130); fx.burst:SetPoint("CENTER", card.ring, "CENTER")
        fx.rays = Tex(card, M.fx.burst_rays, "OVERLAY", "ADD", 150); fx.rays:SetPoint("CENTER", card.ring, "CENTER")
        fx.check = Tex(card, M.fx.check_draw_sheet, "OVERLAY", "ADD", 44); fx.check:SetPoint("CENTER", card.ring, "CENTER")
        fx.glow = Tex(card, M.fx.glow_gold, "ARTWORK", "ADD", 110); fx.glow:SetPoint("CENTER", card.ring, "CENTER")
        fx.sweep = Tex(card, M.fx.sweep_band, "OVERLAY", "ADD"); fx.sweep:SetSize(120, 120); fx.sweep:SetPoint("CENTER", card, "LEFT", -60, 0)
        fx.pulse = Tex(card, M.fx.pulse_ring, "OVERLAY", "ADD", 90); fx.pulse:SetPoint("CENTER", card.ring, "CENTER")
        fx.sparkle = Tex(card, M.fx.sparkle_sheet, "OVERLAY", "ADD", 90); fx.sparkle:SetPoint("CENTER", card.ring, "CENTER")
        fx.chip = W.Chip(card, LOC["Hedef tamam"], "ok"); fx.chip:SetPoint("BOTTOMRIGHT", card.ring, "BOTTOMRIGHT", 30, -6); fx.chip:SetAlpha(0)
        fx.fbBurst = A.Flipbook(fx.burst, 4, 4, 16, 30)
        fx.fbCheck = A.Flipbook(fx.check, 4, 3, 12, 24, { holdLast = false })
        fx.fbSpark = A.Flipbook(fx.sparkle, 8, 1, 8, 13)
        card.fx = fx
    end
    return card.fx
end

function MO.Objective(text)
    local p = _G.PalaRota2Tracker
    if p and p:IsShown() and p.now then
        local fx = CardFx(p.now)
        if not A.Reduced() then
            fx.sweep:SetAlpha(0.9); Play(fx.sweep, { { "Translation", p.now:GetWidth() + 120, 0, 0.45, 0.45, "IN_OUT" }, { "Alpha", 0.9, 0, 0.2, 0.75 } })
            fx.fbBurst:Play(0.6)
            Play(fx.rays, { { "Scale", 0.4, 1.25, 0.8, 0.6, "OUT" }, { "Rotation", 0, 25, 0.8, 0.6, "OUT" }, { "Alpha", 0, 1, 0.3, 0.6, "OUT", order = 1 }, { "Alpha", 1, 0, 0.5, 0, "IN", order = 2 } })
            fx.fbCheck:Play(0.7)
            Play(fx.glow, { { "Alpha", 0, 1, 0.35, 0.5, "OUT", order = 1 }, { "Alpha", 1, 0, 0.55, 0, "IN", order = 2 } })
            fx.chip:SetAlpha(1); A.PopIn(fx.chip, 1.0, 1.6)
            C_Timer.After(3, function() A.Fade(fx.chip, 1, 0, 0.3) end)
        end
    end
    MO.Toast((LOC["Hedef tamam · %s"]):format(text or ""), "check", "#73DB8F")
    PlaySound(SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 618)
end

function MO.TurnIn(title, npc, dist)
    local p = _G.PalaRota2Tracker
    if p and p:IsShown() and p.now and not A.Reduced() then
        local fx = CardFx(p.now)
        for i = 0, 1 do
            C_Timer.After(0.75 + i * 0.35, function()
                fx.pulse:SetAlpha(1)
                Play(fx.pulse, { { "Scale", 0.5, 1.9, 1.0, 0, "OUT" }, { "Alpha", 0.95, 0, 1.0, 0, "OUT" } })
            end)
        end
        fx.fbSpark:Play(0.8)
    end
    MO.Toast((LOC["Görev tamamlandı · teslim: |cff94c9ff%s|r%s"]):format(npc or "?", dist and (" (" .. dist .. ")") or ""), "icon-turnin", "#73DB8F")
    PlaySound(SOUNDKIT and SOUNDKIT.IG_QUEST_LOG_COMPLETE or 878)
end

-- Imza 5: varis (ok uzerinde; Arrow.lua muhur + nabiz halkasini kendisi oynatir, burada patlama)
function MO.Arrive()
    local a = _G.PalaRota2Arrow
    if not a or A.Reduced() then return end
    if not a.__burst then
        a.__burst = Tex(a, M.fx.burst_sheet, "OVERLAY", "ADD", 150); a.__burst:SetPoint("CENTER", a.rune, "CENTER")
        a.__fb = A.Flipbook(a.__burst, 4, 4, 16, 30)
    end
    a.__fb:Play(0.05)
end

---------------------------------------------------------------------------
-- Olaylar
---------------------------------------------------------------------------
ns.Log.OnChange(function(kind, q, j)
    if not (ns.db and ns.db.live) or ns.db.momentsOff then return end
    if kind == "objectiveDone" then
        local o = q.objectives[j]
        if not q.complete then MO.Objective(o and o.text) end
    elseif kind == "ready" then
        local tg = ns.Engine.TurnInTargets(q.id)
        local p, t = ns.Engine.Nearest(tg)
        MO.TurnIn(q.title, t and t.label, p and p.dist and (LOC["%d yd"]):format(p.dist))
    end
end)

ns.On("PLAYER_LEVEL_UP", function(_, level)
    if ns.db and not ns.db.momentsOff then MO.LevelUp(level) end
end)

local seenZone = {}
ns.On("ZONE_CHANGED_NEW_AREA", function()
    if not (ns.db and ns.db.live) or ns.db.momentsOff then return end
    C_Timer.After(1.5, function()
        local map = ns.Zones.Player()
        local name = map and ns.Zones.MapName(map)
        if not name then return end
        local last = seenZone[name]
        if last and GetTime() - last < 600 then return end -- 10 dk icinde tekrar gosterme
        seenZone[name] = GetTime()
        local here, sug = 0, ns.Engine.Suggest(20)
        for _, id in ipairs(ns.Log.order) do
            local w = ns.Engine.Work(ns.Log.quests[id])
            if w.point and w.point.map == map then here = here + 1 end
        end
        MO.Zone(name, (LOC["%d görev seni bekliyor"]):format(#sug), (LOC["Kayıtta bu bölgede %d görev"]):format(here))
    end)
end)
