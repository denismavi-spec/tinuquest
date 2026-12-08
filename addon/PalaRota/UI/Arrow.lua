local _, ns = ...
local LOC = ns.L
-- Yon oku HUD (HANDOFF 5.2): 56 px ok (hedef turu rengi) · arkasinda nefes alan hale (tablo #4, 2.2 sn)
-- · 96 px ilerleme halkasi · disinda 164 px run halkasi (tablo #3, 20 sn) · altinda kart: hedef, mesafe (yuvarlanan), sure.
-- 10 yd altinda "vardin" muhru (histerezis: 15 yd ustunde sifirlanir). Baska bolgede: kesikli turuncu halka + ucus ikonu + tarif.

local AR = {}
ns.Arrow = AR
local T, M, A, W = ns.Theme, ns.Media, ns.Anim, ns.W

local f
local arrived = false

local function Build()
    f = CreateFrame("Frame", "PalaRota2Arrow", UIParent)
    f:SetSize(170, 230)
    f:SetFrameStrata("MEDIUM")
    local d = ns.db.arrow or {}
    ns.db.arrow = d
    f:SetPoint(d.point or "TOP", UIParent, d.point or "TOP", d.x or 0, d.y or -120)
    f:SetScale(d.scale or 0.7)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) if not ns.db.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, _, x, y = self:GetPoint(1); d.point, d.x, d.y = p, x, y
    end)

    local cx, cy = 0, -82 -- okun merkezi (ust ortadan)
    f.rune = W.Tex(f, M.fx.rune_ring, "BACKGROUND", 1, "ADD"); f.rune:SetSize(164, 164); f.rune:SetPoint("CENTER", f, "TOP", cx, cy)
    W.Color(f.rune, "#F5C461", 0.55)
    A.Spin(f.rune, 20, true)
    f.halo = W.Tex(f, M.fx.arrow_halo, "BORDER", 1, "ADD"); f.halo:SetSize(120, 120); f.halo:SetPoint("CENTER", f.rune, "CENTER")
    A.Breathe(f.halo, 0.4, 1, 2.2, 0.92, 1.12)
    f.ring = W.Ring(f, 96, 4); f.ring:SetPoint("CENTER", f.rune, "CENTER")
    f.ring.bg:Hide()
    f.arrow = W.Tex(f, M.icon.Arrow, "ARTWORK", 3); f.arrow:SetSize(56, 56); f.arrow:SetPoint("CENTER", f.rune, "CENTER")
    -- vardin muhru
    f.seal = W.Tex(f, M.fx.arrive_seal, "OVERLAY", 2, "ADD"); f.seal:SetSize(70, 70); f.seal:SetPoint("CENTER", f.rune, "CENTER"); f.seal:SetAlpha(0)
    f.pulse = W.Tex(f, M.fx.pulse_ring, "OVERLAY", 1, "ADD"); f.pulse:SetSize(110, 110); f.pulse:SetPoint("CENTER", f.rune, "CENTER"); f.pulse:SetAlpha(0)
    -- baska bolge: kesikli halka + ucus ikonu
    f.dashed = W.Tex(f, M.gen.ring_dashed_128, "ARTWORK", 2); f.dashed:SetSize(80, 80); f.dashed:SetPoint("CENTER", f.rune, "CENTER"); W.Color(f.dashed, "#FAB852", 0.9)
    A.Spin(f.dashed, 14, false)
    f.fly = W.Icon(f, "icon-fly", 30, "#FFC876", "ARTWORK"); f.fly:SetPoint("CENTER", f.rune, "CENTER")

    -- kart
    local c = CreateFrame("Frame", nil, f)
    c:SetSize(170, 62); c:SetPoint("TOP", f, "TOP", 0, -170)
    c.edge = W.Round(c, 7, "BACKGROUND", 1); c.edge:SetAllPoints(); W.Gradient(c.edge, "VERTICAL", "#6E4E1C", 0.7, "#FFE9B0", 0.7)
    c.fill = W.Round(c, 6, "BACKGROUND", 2); c.fill:SetPoint("TOPLEFT", 1, -1); c.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(c.fill, "#14120F", 0.94)
    c.name = T.Text(c, "nowTitle", "questTitle"); c.name:SetPoint("TOP", 0, -7); c.name:SetWidth(156); c.name:SetJustifyH("CENTER")
    T.Font(c.name, "body", "questTitle")
    c.dist = T.Text(c, "nowCount", "goldLight"); c.dist:SetPoint("TOP", c.name, "BOTTOM", -18, -3)
    c.dist.Set = function(self, s) self:SetText(s) end
    c.sub = T.Text(c, "meta", "textDim"); c.sub:SetPoint("LEFT", c.dist, "RIGHT", 4, -1)
    c.route = T.Text(c, "meta", "textDim"); c.route:SetPoint("TOP", c.name, "BOTTOM", 0, -4); c.route:SetWidth(156); c.route:SetJustifyH("CENTER"); c.route:SetWordWrap(true)
    f.card = c
    f:Hide()
end

local function Arrive(on)
    if on == arrived then return end
    arrived = on
    if on then
        -- Imza 5 (kisa): ok soner, muhur yayla oturur, nabiz halkasi
        A.Fade(f.arrow, f.arrow:GetAlpha(), 0, 0.25)
        f.seal:SetAlpha(1); A.PopIn(f.seal, 0.1, 1.4)
        f.pulse:SetAlpha(1)
        local ag = f.pulse.__ag or f.pulse:CreateAnimationGroup()
        f.pulse.__ag = ag
        if not ag.s then
            ag.s = ag:CreateAnimation("Scale"); ag.s:SetScaleFrom(0.5, 0.5); ag.s:SetScaleTo(1.9, 1.9); ag.s:SetDuration(1); ag.s:SetSmoothing("OUT")
            ag.a = ag:CreateAnimation("Alpha"); ag.a:SetFromAlpha(0.95); ag.a:SetToAlpha(0); ag.a:SetDuration(1); ag.a:SetSmoothing("OUT")
            ag:SetLooping("REPEAT")
        end
        if not A.Reduced() then ag:Play() end
        if ns.Moments and ns.Moments.Arrive then ns.Moments.Arrive() end
    else
        A.Fade(f.arrow, 0, 1, 0.2)
        A.Fade(f.seal, f.seal:GetAlpha(), 0, 0.2)
        if f.pulse.__ag then f.pulse.__ag:Stop() end
        f.pulse:SetAlpha(0)
    end
end

function AR.SetScale(s)
    ns.db.arrow = ns.db.arrow or {}
    ns.db.arrow.scale = s
    if f then f:SetScale(s) end
end

-- t = { name, type, pct, map, x, y, other, zone, route } (Live'dan)
local target
function AR.SetTarget(t)
    if not f then Build() end
    local changed = (t and t.key) ~= (target and target.key)
    target = t
    if not t or ns.db.arrowOff then f:Hide() return end
    f:Show()
    local ty = T.TYPE[t.type] or T.TYPE.unknown
    local col = t.type == "turnin" and (ty.arrow or ty.color) or ty.color
    W.Color(f.arrow, col); W.Color(f.halo, col, 0.45)
    f.ring:SetColor(ty.color); f.ring:SetValue(t.pct or 0, changed)
    f.card.name:SetText(t.name or "")
    local other = t.other
    f.arrow:SetShown(not other); f.halo:SetShown(not other); f.ring:SetShown(not other)
    f.dashed:SetShown(other); f.fly:SetShown(other)
    f.card.dist:SetShown(not other); f.card.sub:SetShown(not other); f.card.route:SetShown(other)
    if other then
        f.card.route:SetText(("|cffffc876%s|r\n%s"):format(t.zone or LOC["Başka bölge"], t.route or ""))
        Arrive(false)
    end
    if changed then arrived = false; f.seal:SetAlpha(0); f.arrow:SetAlpha(1) end
end

-- Ok yonu ve mesafe: 20 Hz
local acc = 0
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt)
    acc = acc + dt
    if acc < 0.05 then return end
    acc = 0
    if not f or not f:IsShown() or not target or target.other or not target.map then return end
    local dist, ang = ns.Zones.DistanceTo(target.map, target.x, target.y)
    if not dist then return end
    local facing = GetPlayerFacing()
    if facing and ang then f.arrow:SetRotation(ang - facing) end
    f.card.dist:Set((LOC["%d yd"]):format(math.floor(dist + 0.5)))
    local s = dist / 7
    f.card.sub:SetText(s < 60 and LOC["· ~1 dk"] or (LOC["· ~%d dk"]):format(math.floor(s / 60 + 0.5)))
    if dist < 10 then Arrive(true) elseif dist > 15 then Arrive(false) end
end)
