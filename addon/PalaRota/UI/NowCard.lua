local _, ns = ...
local LOC = ns.L
-- SIMDI karti (HANDOFF 5.1 madde 5): halka + ikon, gorev adi, hedef, buyuk ilerleme, mesafe,
-- neden cipi, baska bolge / konum yok kutusu, rota zinciri, Sabitle / Sonraki / Harita.
-- Sureklilik: cerceve kosucusu (tablo #1, 5 sn, alt kenar 2.5 sn gecikmeli) + kenar nefesi (#2, 2.6 sn).

local N = {}
ns.NowCard = N
local T, M, A, W = ns.Theme, ns.Media, ns.Anim, ns.W

local REASON = ns.LT{ nearest = { LOC["En yakın"], "gold" }, ready = { LOC["Teslime hazır"], "ok" }, pinned = { LOC["Sen seçtin"], "pal" }, pickup = { LOC["Yeni görev"], "gold" }, bis = { "TinuBiS", "pal" } }

function N.Create(parent, width)
    local c = CreateFrame("Frame", nil, parent)
    c:SetWidth(width)

    -- kenar: 1 px altin gradyan + nefes
    c.edge = W.Round(c, 7, "BACKGROUND", 1); c.edge:SetAllPoints()
    W.Gradient(c.edge, "VERTICAL", "#6E4E1C", 0.6, "#FFE9B0", 0.7)
    c.glowEdge = W.Round(c, 7, "BACKGROUND", 2); c.glowEdge:SetPoint("TOPLEFT", -1, 1); c.glowEdge:SetPoint("BOTTOMRIGHT", 1, -1)
    W.Color(c.glowEdge, "#F5C461", 0.7)
    A.Breathe(c.glowEdge, 0.25, 0.7, 2.6)
    c.fill = W.Round(c, 6, "BACKGROUND", 3); c.fill:SetPoint("TOPLEFT", 1, -1); c.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    W.Color(c.fill, "#1E1A15", 1)
    c.tint = W.Tex(c, M.fx.glow_soft, "BACKGROUND", 4, "ADD"); c.tint:SetSize(220, 160); c.tint:SetPoint("CENTER", c, "TOPLEFT", 20, -10)

    -- cerceve kosucusu: kirpilmis kaplama, ust ve alt kenarda frame_runner
    c.run = CreateFrame("Frame", nil, c); c.run:SetAllPoints(); c.run:SetClipsChildren(true); c.run:SetFrameLevel(c:GetFrameLevel() + 5)
    c.rt = W.Tex(c.run, M.fx.frame_runner, "OVERLAY", 1, "ADD"); c.rt:SetHeight(8)
    c.rb = W.Tex(c.run, M.fx.frame_runner, "OVERLAY", 1, "ADD"); c.rb:SetHeight(8); c.rb:SetTexCoord(1, 0, 1, 0)
    W.Color(c.rt, "#FFE6A3", 0.9); W.Color(c.rb, "#FFE6A3", 0.9)
    c:SetScript("OnSizeChanged", function(self, w)
        local rw = w * 0.3
        self.rt:SetWidth(rw); self.rb:SetWidth(rw)
        self.rt:ClearAllPoints(); self.rt:SetPoint("CENTER", self.run, "TOPLEFT", -rw / 2, 0)
        self.rb:ClearAllPoints(); self.rb:SetPoint("CENTER", self.run, "BOTTOMRIGHT", rw / 2, 0)
        if self.agT then self.agT:Stop(); self.agB:Stop() end
        self.agT = A.Sweep(self.rt, w + rw, 5, 1, 0)
        self.agB = A.Sweep(self.rb, -(w + rw), 5, 1, 2.5)
    end)

    local P = 12
    -- sol: halka + ikon + arkasinda nefes alan parlama
    c.ringGlow = W.Tex(c, M.fx.glow_soft, "ARTWORK", 0, "ADD"); c.ringGlow:SetSize(92, 92)
    c.ring = W.Ring(c, 64, 4); c.ring:SetPoint("TOPLEFT", P, -P)
    c.ringGlow:SetPoint("CENTER", c.ring, "CENTER")
    A.Breathe(c.ringGlow, 0.15, 0.35, 2.4)
    c.icon = W.Icon(c.ring, "icon-kill", 24, "#F2786B", "OVERLAY"); c.icon:SetPoint("CENTER")

    -- orta: metinler
    c.reason = W.Chip(c, LOC["En yakın"], "gold"); c.reason:SetPoint("TOPRIGHT", -P, -P)
    c.title = T.Text(c, "nowTitle", "questTitle"); c.title:SetPoint("TOPLEFT", c.ring, "TOPRIGHT", 12, -2); c.title:SetPoint("RIGHT", c.reason, "LEFT", -6, 0)
    c.obj = T.Text(c, "body", "textDim"); c.obj:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -2); c.obj:SetPoint("RIGHT", -P, 0)
    c.count = W.Roll(c, "nowCount", "textCream"); c.count:SetPoint("TOPLEFT", c.obj, "BOTTOMLEFT", 0, -4)
    c.meta = T.Text(c, "meta", "textDim"); c.meta:SetPoint("BOTTOMLEFT", c.count, "BOTTOMRIGHT", 8, 3)

    -- baska bolge / konum yok kutusu
    c.box = CreateFrame("Frame", nil, c); c.box:SetPoint("TOPLEFT", P, -(P + 64 + 10)); c.box:SetPoint("RIGHT", -P, 0); c.box:SetHeight(40)
    c.box.edge = W.Round(c.box, 5, "BACKGROUND", 1); c.box.edge:SetAllPoints()
    c.box.fill = W.Round(c.box, 5, "BACKGROUND", 2); c.box.fill:SetPoint("TOPLEFT", 1, -1); c.box.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    c.box.icon = W.Icon(c.box, "icon-fly", 14, "#FFC876"); c.box.icon:SetPoint("TOPLEFT", 10, -9)
    c.box.t1 = T.Text(c.box, "label"); c.box.t1:SetPoint("TOPLEFT", 30, -8); c.box.t1:SetPoint("RIGHT", -8, 0)
    c.box.t2 = T.Text(c.box, "meta", "textDim"); c.box.t2:SetPoint("TOPLEFT", c.box.t1, "BOTTOMLEFT", 0, -2); c.box.t2:SetPoint("RIGHT", -8, 0)

    -- rota zinciri: simdi -> sonraki iki durak
    c.chain = CreateFrame("Frame", nil, c); c.chain:SetHeight(46); c.chain:SetPoint("LEFT", P, 0); c.chain:SetPoint("RIGHT", -P, 0)
    c.chainLine = W.Tex(c.chain, M.WHITE, "BACKGROUND", 1); c.chainLine:SetHeight(1); c.chainLine:SetPoint("TOPLEFT", -6, 6); c.chainLine:SetPoint("TOPRIGHT", 6, 6)
    c.chainLine:SetVertexColor(1, 0.91, 0.69, 0.08)
    c.stops = {}
    for i = 1, 3 do
        local s = CreateFrame("Frame", nil, c.chain); s:SetSize(56, 40)
        s.bg = W.Disc(s, 26, "#1A1612", 1, "ARTWORK"); s.bg:SetPoint("TOP", 0, 0)
        s.ring = W.Tex(s, M.gen.ring_64_6, "ARTWORK", 2); s.ring:SetSize(26, 26); s.ring:SetPoint("TOP", 0, 0)
        s.glow = W.Tex(s, M.fx.glow_soft, "ARTWORK", 0, "ADD"); s.glow:SetSize(44, 44); s.glow:SetPoint("CENTER", s.ring, "CENTER")
        s.icon = W.Icon(s, "icon-kill", 12, "#F2786B", "OVERLAY"); s.icon:SetPoint("CENTER", s.ring, "CENTER")
        s.label = T.Text(s, "small", "textDim"); s.label:SetPoint("TOP", s.ring, "BOTTOM", 0, -3); s.label:SetJustifyH("CENTER")
        c.stops[i] = s
    end
    c.dashes = {}
    for seg = 1, 2 do
        c.dashes[seg] = {}
        for k = 1, 6 do
            local d = W.Tex(c.chain, M.WHITE, "ARTWORK", 1); d:SetSize(4, 1.5)
            c.dashes[seg][k] = d
        end
    end

    -- butonlar
    c.btnPin = W.GoldButton(c, LOC["Sabitle"])
    c.btnNext = W.SoftButton(c, LOC["Sonraki"]); c.btnNext:SetWidth(78)
    c.btnMap = W.IconButton(c, "icon-goto", 30, LOC["Haritada göster"])

    function c:Layout(hasBox)
        self.box:SetShown(hasBox)
        local y = P + 64 + 10 + (hasBox and ((self.boxH or 40) + 8) or 0)
        self.chain:ClearAllPoints(); self.chain:SetPoint("TOPLEFT", P, -(y + 2)); self.chain:SetPoint("RIGHT", -P, 0)
        y = y + 2 + 46 + 4
        self.btnPin:ClearAllPoints(); self.btnPin:SetPoint("TOPLEFT", P, -y); self.btnPin:SetPoint("RIGHT", self.btnNext, "LEFT", -6, 0)
        self.btnMap:ClearAllPoints(); self.btnMap:SetPoint("TOPRIGHT", -P, -y)
        self.btnNext:ClearAllPoints(); self.btnNext:SetPoint("TOPRIGHT", self.btnMap, "TOPLEFT", -6, 0)
        self:SetHeight(y + 30 + P)
        -- duraklar ve kesikli cizgiler
        local w = self.chain:GetWidth()
        if w and w > 0 then
            local xs = { 0, w / 2 - 28, w - 56 }
            for i, s in ipairs(self.stops) do s:ClearAllPoints(); s:SetPoint("TOPLEFT", self.chain, "TOPLEFT", xs[i], -12) end
            for seg = 1, 2 do
                local x0, x1 = xs[seg] + 28 + 15, xs[seg + 1] + 28 - 15
                local n = #self.dashes[seg]
                for k, d in ipairs(self.dashes[seg]) do
                    local x = x0 + (x1 - x0) * (k - 0.5) / n
                    d:ClearAllPoints(); d:SetPoint("CENTER", self.chain, "TOPLEFT", x, -25)
                    d:SetVertexColor(T.hex(seg == 1 and "#F5C461" or "#6E5A36"))
                end
            end
        end
    end
    c:SetScript("OnShow", function(self) self:Layout(self.box:IsShown()) end)
    -- genislik ilk karede 0 olabilir: zincir genisligi belli olunca duraklari yerlestir
    c.chain:SetScript("OnSizeChanged", function() c:Layout(c.box:IsShown()) end)

    -- veri: { name, obj, count, pct, meta, type, reason, zoneOther, route, unknown, hint, chain = { {type,label}, ... } }
    function c:SetTarget(d, animate)
        local ty = T.TYPE[d.type] or T.TYPE.unknown
        local function apply()
            self.title:SetText(d.name or "")
            self.obj:SetText(d.obj or "")
            self.count:Set(d.count or "")
            self.meta:SetText(d.meta or "")
            self.icon:SetTexture(M.icon[ty.icon]); W.Color(self.icon, ty.color)
            self.ring:SetColor(ty.color); self.ring:SetValue(d.pct or 0, animate)
            W.Color(self.ringGlow, ty.color, 1)
            W.Color(self.tint, ty.color, 0.12)
            local r = REASON[d.reason or "nearest"]; self.reason:Set(r[1], r[2])
            local hasBox = false
            self.boxH = 40
            if d.info and d.info ~= "" then
                -- alinacak gorevin icerigi (ne istiyor, nerede)
                hasBox = true
                W.Color(self.box.edge, "#F5C461", 0.3); W.Color(self.box.fill, "#1C1810", 1)
                self.box.icon:Hide(); self.box.t1:SetPoint("TOPLEFT", 10, -8)
                self.box.t1:SetText(LOC["Görevin içeriği"] .. (d.zoneOther and (" · " .. d.zoneOther) or "")); self.box.t1:SetTextColor(T.hex("#FFD673"))
                self.box.t2:SetText(d.info)
                self.boxH = math.max(40, 26 + math.ceil(self.box.t2:GetStringHeight() or 12))
                self.box:SetHeight(self.boxH)
            elseif d.zoneOther then
                hasBox = true
                W.Color(self.box.edge, "#FAB852", 0.35); W.Color(self.box.fill, "#211A10", 1)
                self.box.icon:Show(); self.box.t1:SetPoint("TOPLEFT", 30, -8)
                self.box.t1:SetText(LOC["Başka bölge · "] .. d.zoneOther); self.box.t1:SetTextColor(T.hex("#FFC876"))
                self.box.t2:SetText(d.route or "")
                self.box:SetHeight(40)
            elseif d.unknown then
                hasBox = true
                W.Color(self.box.edge, "#5A4F3E", 1); W.Color(self.box.fill, "#1C1914", 1)
                self.box.icon:Hide(); self.box.t1:SetPoint("TOPLEFT", 10, -8)
                self.box.t1:SetText(LOC["Konum bilinmiyor"]); self.box.t1:SetTextColor(T.hex("#CCC3B0"))
                self.box.t2:SetText(d.hint or "")
                self.box:SetHeight(40)
            end
            for i, s in ipairs(self.stops) do
                local st = d.chain and d.chain[i]
                s:SetShown(st ~= nil)
                if st then
                    local sty = T.TYPE[st.type] or T.TYPE.unknown
                    s.icon:SetTexture(M.icon[sty.icon])
                    local col = i == 1 and sty.color or "#8A7550"
                    W.Color(s.icon, col); W.Color(s.ring, i == 1 and sty.color or "#6E5A36")
                    W.Color(s.glow, sty.color, i == 1 and 0.45 or 0)
                    s.label:SetText(i == 1 and LOC["şimdi"] or st.label)
                    s:SetAlpha(i == 1 and 1 or (i == 2 and 0.9 or 0.65))
                end
            end
            self:Layout(hasBox)
            if self.onLayout then self.onLayout() end
        end
        if animate and not A.Reduced() then
            -- hedef degisimi: ust bolum sagdan 24 px kayarak gelir (tablo #14)
            apply()
            for _, r in ipairs({ self.title, self.obj, self.count, self.meta, self.reason }) do A.SlideIn(r, 24, 0, 0.22, 0.12) end
        else
            apply()
        end
    end

    return c
end
