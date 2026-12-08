local _, ns = ...
-- Premium panel cercevesi (HANDOFF 4.2), alttan uste:
-- 1 dis golge · 2 altin kenar (gradyan) · 3 zemin + parsomen · 4 ust isik · 5 alt kararma · 9 kakma koseler · 10 madalyon

local F = {}
ns.Frame = F
local T, M, A, W = ns.Theme, ns.Media, ns.Anim, ns.W

-- big: buyuk panel (kose 36 px); kucuk paneller 20 px
function F.Panel(parent, name, big)
    local f = CreateFrame("Frame", name, parent or UIParent)
    f:SetFrameStrata("MEDIUM")

    -- 1) dis golge: panelden 18 px tasar
    f.shadow = W.Tex(f, M.icon.shadow, "BACKGROUND", -8)
    f.shadow:SetPoint("TOPLEFT", -18, 14); f.shadow:SetPoint("BOTTOMRIGHT", 18, -22)
    f.shadow:SetTextureSliceMargins(24, 24, 24, 24); f.shadow:SetTextureSliceMode(0)
    f.shadow:SetVertexColor(0, 0, 0, 0.65)

    -- 2) altin kenar: yuvarlak dolgu, dikey gradyan (acik ust -> koyu alt). 1.5 px gorunur.
    f.edge = W.Round(f, 9, "BACKGROUND", -6); f.edge:SetAllPoints()
    W.Gradient(f.edge, "VERTICAL", "#6E4E1C", 1, "#FFEDBE", 1)
    f.edge2 = W.Round(f, 9, "BACKGROUND", -5); f.edge2:SetAllPoints()
    W.Gradient(f.edge2, "VERTICAL", "#C99A45", 0.0, "#D9A84A", 0.55)

    -- 3) zemin
    f.fill = W.Round(f, 8, "BACKGROUND", -4); f.fill:SetPoint("TOPLEFT", 1.5, -1.5); f.fill:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    W.Color(f.fill, "#14120F", 0.96)
    f.parch = W.Tex(f, M.fx.panel_parchment_tile, "BACKGROUND", -3)
    f.parch:SetPoint("TOPLEFT", 4, -4); f.parch:SetPoint("BOTTOMRIGHT", -4, 4)
    f.parch:SetHorizTile(true); f.parch:SetVertTile(true); f.parch:SetAlpha(0.55)

    -- 4) ust isik (ADD, altin %13), 5) alt kararma
    f.topLight = W.Tex(f, M.fx.glow_soft, "BACKGROUND", -2, "ADD")
    f.topLight:SetPoint("TOP", 0, 30); f.topLight:SetHeight(160)
    f.topLight:SetPoint("LEFT", -20, 0); f.topLight:SetPoint("RIGHT", 20, 0)
    W.Color(f.topLight, "#F5C461", 0.13)
    f.bottomDark = W.Tex(f, M.fx.glow_soft, "BACKGROUND", -1)
    f.bottomDark:SetPoint("BOTTOM", 0, -40); f.bottomDark:SetHeight(180)
    f.bottomDark:SetPoint("LEFT", 0, 0); f.bottomDark:SetPoint("RIGHT", 0, 0)
    f.bottomDark:SetVertexColor(0, 0, 0, 0.45)

    -- ic ust parlak cizgi (inset 0 1px rgba(255,233,176,.14))
    f.innerHi = W.Tex(f, M.WHITE, "BORDER", 1)
    f.innerHi:SetPoint("TOPLEFT", 8, -2); f.innerHi:SetPoint("TOPRIGHT", -8, -2); f.innerHi:SetHeight(1)
    f.innerHi:SetVertexColor(1, 0.91, 0.69, 0.14)

    -- 9) kakma koseler
    local cs = big and 36 or 20
    local out = big and 6 or 5
    f.corners = {}
    for _, c in ipairs({ { "corner_tl", "TOPLEFT", -out, out }, { "corner_tr", "TOPRIGHT", out, out }, { "corner_bl", "BOTTOMLEFT", -out, -out }, { "corner_br", "BOTTOMRIGHT", out, -out } }) do
        local t = W.Tex(f, M.fx[c[1]], "OVERLAY", 6)
        t:SetSize(cs, cs); t:SetPoint(c[2], c[3], c[4])
        f.corners[#f.corners + 1] = t
    end

    -- Panel acilisi: 0.96 -> 1 + opaklik (tablo #11) + kisa parlama (#12)
    f.flash = W.Tex(f, M.fx.glow_soft, "OVERLAY", 7, "ADD")
    f.flash:SetPoint("TOPLEFT", -20, 20); f.flash:SetPoint("BOTTOMRIGHT", 20, -20)
    W.Color(f.flash, "#FFECBE", 0.5); f.flash:SetAlpha(0)
    f.openAG = f:CreateAnimationGroup()
    local s = f.openAG:CreateAnimation("Scale"); s:SetScaleFrom(0.96, 0.96); s:SetScaleTo(1, 1); s:SetDuration(0.3); s:SetSmoothing("OUT")
    local a = f.openAG:CreateAnimation("Alpha"); a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.3); a:SetSmoothing("OUT")
    function f:PlayOpen()
        if A.Reduced() then A.Fade(self, 0, 1, 0.15) return end
        self.openAG:Stop(); self.openAG:Play()
        local fa = self.flash.__ag or self.flash:CreateAnimationGroup()
        self.flash.__ag = fa
        if not fa.a1 then
            fa.a1 = fa:CreateAnimation("Alpha"); fa.a1:SetFromAlpha(0); fa.a1:SetToAlpha(1); fa.a1:SetDuration(0.12); fa.a1:SetStartDelay(0.06); fa.a1:SetOrder(1)
            fa.a2 = fa:CreateAnimation("Alpha"); fa.a2:SetFromAlpha(1); fa.a2:SetToAlpha(0); fa.a2:SetDuration(0.28); fa.a2:SetOrder(2)
            fa:SetScript("OnFinished", function() f.flash:SetAlpha(0) end)
        end
        fa:Stop(); fa:Play()
    end
    return f
end

-- Baslik bandi: koyu altin gradyan, alt kenarda ortasi parlak altin cizgi, yildiz tozu supurmesi, suzulen zerreler
function F.Header(f, height)
    local h = CreateFrame("Frame", nil, f)
    h:SetPoint("TOPLEFT", 1.5, -1.5); h:SetPoint("TOPRIGHT", -1.5, -1.5); h:SetHeight(height)
    h:SetClipsChildren(true)
    h.bg = W.Tex(h, M.WHITE, "BACKGROUND", 1); h.bg:SetAllPoints()
    h.bg:SetGradient("VERTICAL", CreateColor(30 / 255, 25 / 255, 18 / 255, 0.15), CreateColor(70 / 255, 52 / 255, 24 / 255, 0.6))
    -- alt cizgi: iki yarim gradyan, ortasi parlak
    local l1 = W.Tex(f, M.WHITE, "ARTWORK", 3); l1:SetHeight(1); l1:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, 0); l1:SetPoint("TOPRIGHT", h, "BOTTOM", 0, 0)
    W.Gradient(l1, "HORIZONTAL", "#F5C461", 0, "#F5C461", 1)
    local l2 = W.Tex(f, M.WHITE, "ARTWORK", 3); l2:SetHeight(1); l2:SetPoint("TOPLEFT", h, "BOTTOM", 0, 0); l2:SetPoint("TOPRIGHT", h, "BOTTOMRIGHT", 0, 0)
    W.Gradient(l2, "HORIZONTAL", "#F5C461", 1, "#F5C461", 0)
    -- yildiz tozu: band-stars maskesi uzerinde kayan isik bandi (tablo #7, 6 sn)
    h.stars = W.Tex(h, M.icon["band-stars"], "BORDER", 1, "ADD"); h.stars:SetAllPoints(); W.Color(h.stars, "#FFE6A3", 0.18)
    h.sweep = W.Tex(h, M.fx.sweep_band, "BORDER", 2, "ADD"); h.sweep:SetSize(160, height); h.sweep:SetPoint("RIGHT", h, "LEFT", 0, 0)
    W.Color(h.sweep, "#FFE6A3", 0.6)
    local mask = h:CreateMaskTexture()
    mask:SetTexture(M.icon["band-stars"], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mask:SetAllPoints(h)
    h.sweep:AddMaskTexture(mask)
    h:SetScript("OnSizeChanged", function(self, w)
        if self.sw then self.sw:Stop() end
        self.sw = A.Sweep(self.sweep, w + 160, 6, 1)
    end)
    -- suzulen toz zerreleri (tablo #6)
    for i = 1, 5 do
        local d = W.Tex(h, M.fx.dust, "ARTWORK", 4, "ADD")
        local sz = math.random(4, 7)
        d:SetSize(sz, sz); d:SetPoint("BOTTOMLEFT", math.random(20, 300), math.random(-4, 10))
        W.Color(d, "#FFE7A8", 0.9)
        A.Drift(d, math.random(60, 90), math.random(60, 90) / 10, math.random(0, 90) / 10)
    end
    return h
end

-- Madalyon (48 px): konik altin halka + koyu cekirdek + amblem + donen isik kesiti (tablo #10, 5 sn)
function F.Medallion(parent, size)
    local m = CreateFrame("Button", nil, parent)
    m:SetSize(size, size)
    m.shadow = W.Disc(m, size + 8, "#000000", 0.7, "BACKGROUND"); m.shadow:SetPoint("CENTER", 0, -3)
    m.ring = W.Tex(m, M.gen.medal_ring_192, "BORDER", 1); m.ring:SetAllPoints()
    m.core = W.Disc(m, size - 6, "#1B150D", 1, "ARTWORK"); m.core:SetPoint("CENTER")
    m.coreHi = W.Tex(m, M.fx.glow_soft, "ARTWORK", 2, "ADD"); m.coreHi:SetSize(size * 0.8, size * 0.8); m.coreHi:SetPoint("CENTER", 0, size * 0.12)
    W.Color(m.coreHi, "#5A4422", 0.8)
    -- donen isik kesiti: cekirdek maskesiyle kirpilir
    m.slice = W.Tex(m, M.fx.sweep_band, "ARTWORK", 3, "ADD"); m.slice:SetSize(size * 0.35, size * 1.4); m.slice:SetPoint("CENTER", 0, 0)
    W.Color(m.slice, "#FFF0C8", 0.35)
    local mk = m:CreateMaskTexture(); mk:SetTexture(M.gen.disc_128, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mk:SetSize(size - 6, size - 6); mk:SetPoint("CENTER")
    m.slice:AddMaskTexture(mk)
    m.spin = CreateFrame("Frame", nil, m); m.spin:SetAllPoints()
    A.Spin(m.slice, 5, true)
    m.emblem = W.Icon(m, "emblem", size * 0.62, "#F5C461", "OVERLAY"); m.emblem:SetPoint("CENTER")
    m:SetScript("OnEnter", function(self) W.Color(self.emblem, "#FFF3CF") end)
    m:SetScript("OnLeave", function(self) W.Color(self.emblem, "#F5C461") end)
    return m
end
