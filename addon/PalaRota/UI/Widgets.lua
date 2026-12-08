local _, ns = ...
-- Ortak bilesenler: doku, gradyan, yuvarlak dolgu, ikon, cip, butonlar, ayrac, ilerleme halkasi, yuvarlanan sayi.

local W = {}
ns.W = W
local T, M, A = ns.Theme, ns.Media, ns.Anim

function W.Tex(parent, path, layer, sub, blend)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    if path then t:SetTexture(path) end
    if blend then t:SetBlendMode(blend) end
    return t
end

function W.Color(tex, hex, a)
    local r, g, b = T.hex(T.C[hex] or T.DIFF[hex] or hex)
    tex:SetVertexColor(r, g, b, a or 1)
end

-- Dikey/yatay iki renkli gradyan (Retail: SetGradient + CreateColor)
function W.Gradient(tex, orient, hex1, a1, hex2, a2)
    local r1, g1, b1 = T.hex(T.C[hex1] or hex1)
    local r2, g2, b2 = T.hex(T.C[hex2] or hex2)
    if not tex:GetTexture() then tex:SetTexture(M.WHITE) end
    tex:SetGradient(orient, CreateColor(r1, g1, b1, a1 or 1), CreateColor(r2, g2, b2, a2 or 1))
end

-- 9 dilimli yuvarlak dolgu: round_rNN dokusu, kose yaricapi korunur
function W.Round(parent, radius, layer, sub)
    local file = radius >= 10 and M.gen.round_r20 or (radius >= 7 and M.gen.round_r16 or M.gen.round_r10)
    local m = radius >= 10 and 20 or (radius >= 7 and 16 or 10)
    local t = W.Tex(parent, file, layer, sub)
    t:SetTextureSliceMargins(m, m, m, m)
    t:SetTextureSliceMode(0)
    return t
end

function W.Icon(parent, name, size, hex, layer)
    local t = W.Tex(parent, M.icon[name] or M.icon["icon-goto"], layer or "ARTWORK", 2)
    t:SetSize(size, size)
    if hex then W.Color(t, hex) end
    return t
end

-- Dolu daire (durum noktasi, rota duragi zemini)
function W.Disc(parent, size, hex, a, layer)
    local t = W.Tex(parent, M.gen.disc_128, layer or "ARTWORK", 1)
    t:SetSize(size, size)
    W.Color(t, hex, a)
    return t
end

-- Etiket cipi: tag t-gold / t-ok / t-pal / t-warn / t-mute / t-xp
local CHIP = {
    gold = { "#FFDF94", "#F5C461", 0.12, 0.5 }, ok = { "#8BE7A4", "#73DB8F", 0.10, 0.45 },
    pal = { "#F8A9CB", "#F58CBA", 0.12, 0.5 }, warn = { "#FFC876", "#FAB852", 0.10, 0.45 },
    mute = { "#CCC3B0", "#4A4033", 0.03, 1 }, xp = { "#D3BBFA", "#9E6BE6", 0.15, 0.5 }, bad = { "#F7988D", "#F2786B", 0.10, 0.45 },
}
function W.Chip(parent, text, style)
    local c = CreateFrame("Frame", nil, parent)
    c:SetHeight(19)
    c.edge = W.Round(c, 9, "BACKGROUND", 1); c.edge:SetAllPoints()
    c.fill = W.Round(c, 9, "BACKGROUND", 2); c.fill:SetPoint("TOPLEFT", 1, -1); c.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    c.text = T.Text(c, "chip"); c.text:SetPoint("CENTER", 0, 0)
    function c:Set(txt, st)
        local s = CHIP[st] or CHIP.gold
        self.text:SetText(txt)
        self.text:SetTextColor(T.hex(s[1]))
        W.Color(self.edge, s[2], s[4])
        local r, g, b = T.hex(s[2]); self.fill:SetVertexColor(r * 0.25 + 0.08 * (1 - s[3]), g * 0.25 + 0.07 * (1 - s[3]), b * 0.25 + 0.06 * (1 - s[3]), 0.95)
        self:SetWidth(math.ceil(self.text:GetStringWidth()) + 16)
    end
    c:Set(text or "", style)
    return c
end

-- Altin buton (tablo #9: parlama 3.6 sn)
function W.GoldButton(parent, text, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(30)
    b.edge = W.Round(b, 5, "BACKGROUND", 1); b.edge:SetAllPoints(); W.Color(b.edge, "#6E4E1C")
    b.fill = W.Round(b, 5, "BACKGROUND", 2); b.fill:SetPoint("TOPLEFT", 1, -1); b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    W.Gradient(b.fill, "VERTICAL", "#B07A2C", 1, "#FFE19A", 1)
    b.hi = W.Tex(b, M.WHITE, "BORDER", 3); b.hi:SetPoint("TOPLEFT", 3, -1); b.hi:SetPoint("TOPRIGHT", -3, -1); b.hi:SetHeight(1); b.hi:SetVertexColor(1, 1, 1, 0.5)
    -- kayan parlama: kirpilmis kaplama icinde
    b.clip = CreateFrame("Frame", nil, b); b.clip:SetPoint("TOPLEFT", 2, -2); b.clip:SetPoint("BOTTOMRIGHT", -2, 2); b.clip:SetClipsChildren(true)
    b.shine = W.Tex(b.clip, M.fx.sweep_band, "OVERLAY", 1, "ADD"); b.shine:SetSize(40, 34); b.shine:SetPoint("RIGHT", b.clip, "LEFT", 0, 0); b.shine:SetVertexColor(1, 1, 1, 0.55)
    b:SetScript("OnSizeChanged", function(self, w)
        if self.sweep then self.sweep:Stop() end
        self.sweep = A.Sweep(self.shine, w + 60, 3.6, 0.55)
    end)
    b.text = T.Text(b, "button"); b.text:SetPoint("CENTER", 0, 0); b.text:SetTextColor(T.hex("#1E150A"))
    b.text:SetText(text or "")
    b:SetScript("OnEnter", function(self) W.Gradient(self.fill, "VERTICAL", "#C08A35", 1, "#FFEBB8", 1) end)
    b:SetScript("OnLeave", function(self) W.Gradient(self.fill, "VERTICAL", "#B07A2C", 1, "#FFE19A", 1) end)
    b:SetScript("OnMouseDown", function(self) self.text:SetPoint("CENTER", 0, -1) end)
    b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER", 0, 0); A.Ripple(self) end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

-- Ikincil buton (koyu, altin yazi)
function W.SoftButton(parent, text, onClick, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(30)
    b.edge = W.Round(b, 5, "BACKGROUND", 1); b.edge:SetAllPoints(); W.Color(b.edge, "#5A4628")
    b.fill = W.Round(b, 5, "BACKGROUND", 2); b.fill:SetPoint("TOPLEFT", 1, -1); b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    W.Gradient(b.fill, "VERTICAL", "#1A1612", 1, "#2E2820", 1)
    if icon then
        b.icon = W.Icon(b, icon, 13, "#C9A55E"); b.icon:SetPoint("CENTER")
    else
        b.text = T.Text(b, "button"); b.text:SetPoint("CENTER", 0, 0); b.text:SetTextColor(T.hex("#F3DFAE")); b.text:SetText(text or "")
    end
    b:SetScript("OnEnter", function(self)
        W.Color(self.edge, "#E2A945")
        if self.text then self.text:SetTextColor(T.hex("#FFF3D6")) end
        if self.icon then W.Color(self.icon, "#FFE6A3") end
        if self.tip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self)
        W.Color(self.edge, "#5A4628")
        if self.text then self.text:SetTextColor(T.hex("#F3DFAE")) end
        if self.icon then W.Color(self.icon, "#C9A55E") end
        GameTooltip:Hide()
    end)
    b:SetScript("OnMouseUp", function(self) A.Ripple(self) end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

function W.IconButton(parent, icon, size, tip, onClick)
    local b = W.SoftButton(parent, nil, onClick, icon)
    b:SetSize(size or 24, size or 24)
    b.icon:SetSize((size or 24) * 0.5, (size or 24) * 0.5)
    b.tip = tip
    return b
end

-- Susleme ayrac: cizgi · elmas · BASLIK · elmas · cizgi
function W.Ornament(parent, text)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(14)
    f.text = T.Text(f, "label", "goldLabel"); f.text:SetPoint("CENTER")
    f.d1 = W.Tex(f, M.WHITE, "ARTWORK", 2); f.d1:SetSize(5, 5); f.d1:SetRotation(math.rad(45)); f.d1:SetPoint("RIGHT", f.text, "LEFT", -7, 0)
    W.Gradient(f.d1, "VERTICAL", "#B8862F", 1, "#FFEDBE", 1)
    f.d2 = W.Tex(f, M.WHITE, "ARTWORK", 2); f.d2:SetSize(5, 5); f.d2:SetRotation(math.rad(45)); f.d2:SetPoint("LEFT", f.text, "RIGHT", 7, 0)
    W.Gradient(f.d2, "VERTICAL", "#B8862F", 1, "#FFEDBE", 1)
    f.l1 = W.Tex(f, M.WHITE, "ARTWORK", 1); f.l1:SetHeight(1); f.l1:SetPoint("LEFT", 0, 0); f.l1:SetPoint("RIGHT", f.d1, "LEFT", -6, 0)
    W.Gradient(f.l1, "HORIZONTAL", "#F5C461", 0, "#F5C461", 0.55)
    f.l2 = W.Tex(f, M.WHITE, "ARTWORK", 1); f.l2:SetHeight(1); f.l2:SetPoint("LEFT", f.d2, "RIGHT", 6, 0); f.l2:SetPoint("RIGHT", 0, 0)
    W.Gradient(f.l2, "HORIZONTAL", "#F5C461", 0.55, "#F5C461", 0)
    function f:Set(s) self.text:SetText(string.upper(s)) end
    f:Set(text or "")
    return f
end

-- Ilerleme halkasi: iz halkasi + Cooldown "swipe" (halka dokusu) ile doluluk.
-- p: 0..1. Animasyonlu deger degisimi (tablo #, 400 ms ease-out; hedef degisiminde 0'dan 700 ms).
function W.Ring(parent, size, stroke)
    local r = CreateFrame("Frame", nil, parent)
    r:SetSize(size, size)
    local ringFile = size >= 50 and M.gen.ring_128_8 or M.gen.ring_64_6
    r.bg = W.Disc(r, size - 2, "#120F0B", 1, "BACKGROUND"); r.bg:SetPoint("CENTER")
    r.track = W.Tex(r, ringFile, "BORDER", 1); r.track:SetAllPoints(); W.Color(r.track, "#2E2820")
    r.cd = CreateFrame("Cooldown", nil, r, "CooldownFrameTemplate")
    r.cd:SetAllPoints()
    r.cd:SetSwipeTexture(ringFile)
    r.cd:SetDrawEdge(false); r.cd:SetDrawBling(false)
    if r.cd.SetHideCountdownNumbers then r.cd:SetHideCountdownNumbers(true) end
    r.cd:SetReverse(true)
    r.cd:SetUseCircularEdge(true)
    r.value, r.shown = 0, 0
    local D = 1000
    local function Draw(p)
        p = math.max(0, math.min(1, p))
        if p <= 0.001 then r.cd:Hide() return end
        r.cd:Show()
        local now = GetTime()
        r.cd:SetCooldown(now - (1 - p) * D, D)
        if r.cd.Pause then r.cd:Pause() end
    end
    function r:SetColor(hex)
        local cr, cg, cb = T.hex(T.C[hex] or hex)
        self.cd:SetSwipeColor(cr, cg, cb, 1)
        self.color = hex
    end
    function r:SetValue(p, fromZero)
        self.value = p
        if A.Reduced() then self.shown = p; Draw(p) return end
        local start = fromZero and 0 or self.shown
        local dur = fromZero and 0.7 or 0.4
        local t0 = GetTime()
        self:SetScript("OnUpdate", function(s)
            local k = math.min(1, (GetTime() - t0) / dur)
            local e = 1 - (1 - k) ^ 3
            s.shown = start + (p - start) * e
            Draw(s.shown)
            if k >= 1 then s:SetScript("OnUpdate", nil) end
        end)
    end
    r:SetColor("#F2786B")
    return r
end

-- Yuvarlanan sayi: eski deger yukari cikip solar, yenisi alttan gelir (tablo #15, 320 ms)
function W.Roll(parent, role, hex)
    local f = CreateFrame("Frame", nil, parent)
    f:SetClipsChildren(true)
    f.a = T.Text(f, role, hex); f.b = T.Text(f, role, hex)
    f.a:SetPoint("LEFT"); f.b:SetPoint("LEFT")
    f.cur = f.a
    f.b:SetAlpha(0)
    local h = (select(2, f.a:GetFont())) or 12
    f:SetHeight(h + 4)
    function f:Set(text)
        text = tostring(text)
        if self.value == text then return end
        local first = self.value == nil
        self.value = text
        local old, new = self.cur, (self.cur == self.a) and self.b or self.a
        new:SetText(text)
        self:SetWidth(math.max(old:GetStringWidth(), new:GetStringWidth()) + 8)
        self.cur = new
        if first or A.Reduced() then old:SetAlpha(0); new:SetAlpha(1); return end
        local dy = h + 2
        local t0 = GetTime()
        self:SetScript("OnUpdate", function(s)
            local k = math.min(1, (GetTime() - t0) / 0.32)
            local e = 1 - (1 - k) ^ 3
            old:ClearAllPoints(); old:SetPoint("LEFT", 0, dy * e); old:SetAlpha(1 - e)
            new:ClearAllPoints(); new:SetPoint("LEFT", 0, -dy * (1 - e)); new:SetAlpha(e)
            if k >= 1 then s:SetScript("OnUpdate", nil) end
        end)
    end
    return f
end
