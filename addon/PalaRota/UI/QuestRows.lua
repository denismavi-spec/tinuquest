local _, ns = ...
local LOC = ns.L
-- Gorev kaydim listesi (HANDOFF 5.1 madde 6) ve "Burada alinabilir" kartlari (madde 7).
-- Satir: durum noktasi · ad (zorluk rengi) · ilerleme · mesafe/bolge; altinda 2 px mikro cubuk.
-- Secili satir: soldan altin gradyan + 2 px sol altin kenar. Hover: 1 px kalkma + altin ince isik (tablo #16).

local Q = {}
ns.QuestRows = Q
local T, M, A, W = ns.Theme, ns.Media, ns.Anim, ns.W

local GROUPS = ns.LT{
    { key = "ready", title = LOC["Teslime hazır"], color = "#8BE7A4" },
    { key = "here", title = LOC["Bu bölgede"], color = "#A8987A" },
    { key = "other", title = LOC["Başka bölgelerde"], color = "#A8987A" },
    { key = "unknown", title = LOC["Konum bilinmiyor"], color = "#A8987A" },
}

local function Row(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(33)
    r.sel = W.Tex(r, M.WHITE, "BACKGROUND", 1); r.sel:SetAllPoints()
    r.sel:SetGradient("HORIZONTAL", CreateColor(0.96, 0.77, 0.38, 0.15), CreateColor(0.96, 0.77, 0.38, 0))
    r.selEdge = W.Tex(r, M.WHITE, "BORDER", 1); r.selEdge:SetWidth(2); r.selEdge:SetPoint("TOPLEFT"); r.selEdge:SetPoint("BOTTOMLEFT"); W.Color(r.selEdge, "#F5C461")
    r.hov = W.Tex(r, M.WHITE, "BACKGROUND", 2); r.hov:SetAllPoints()
    r.hov:SetGradient("HORIZONTAL", CreateColor(1, 0.91, 0.69, 0.09), CreateColor(1, 0.91, 0.69, 0.02)); r.hov:Hide()
    r.hovTop = W.Tex(r, M.WHITE, "BORDER", 2); r.hovTop:SetHeight(1); r.hovTop:SetPoint("TOPLEFT"); r.hovTop:SetPoint("TOPRIGHT"); r.hovTop:SetVertexColor(1, 0.89, 0.6, 0.35); r.hovTop:Hide()
    r.pip = W.Disc(r, 8, "#F5C461", 1, "ARTWORK"); r.pip:SetPoint("TOPLEFT", 12, -11)
    r.pipGlow = W.Tex(r, M.fx.glow_soft, "ARTWORK", 0, "ADD"); r.pipGlow:SetSize(22, 22); r.pipGlow:SetPoint("CENTER", r.pip, "CENTER")
    r.pipRing = W.Tex(r, M.gen.ring_64_6, "ARTWORK", 2); r.pipRing:SetSize(9, 9); r.pipRing:SetPoint("CENTER", r.pip, "CENTER"); W.Color(r.pipRing, "#6E6556")
    r.dist = T.Text(r, "meta", "textMute"); r.dist:SetPoint("TOPRIGHT", -14, -9); r.dist:SetWidth(66); r.dist:SetJustifyH("RIGHT")
    r.prog = T.Text(r, "rowMeta", "#E8DFCC"); r.prog:SetPoint("RIGHT", r.dist, "LEFT", -8, 0)
    r.xp = T.Text(r, "small", "#B48CF0"); r.xp:SetPoint("RIGHT", r.prog, "LEFT", -8, 0)
    r.name = T.Text(r, "rowName"); r.name:SetPoint("LEFT", r.pip, "RIGHT", 8, 0); r.name:SetPoint("RIGHT", r.xp, "LEFT", -6, 0)
    r.barBg = W.Tex(r, M.WHITE, "ARTWORK", 1); r.barBg:SetHeight(2); r.barBg:SetPoint("TOPLEFT", 28, -24); r.barBg:SetPoint("RIGHT", -14, 0); r.barBg:SetVertexColor(1, 1, 1, 0.06)
    r.bar = W.Tex(r, M.WHITE, "ARTWORK", 2); r.bar:SetHeight(2); r.bar:SetPoint("TOPLEFT", r.barBg, "TOPLEFT")
    r:SetScript("OnEnter", function(self)
        self.hov:Show(); self.hovTop:Show()
        if self.onEnter then self.onEnter(self) end
    end)
    r:SetScript("OnLeave", function(self) self.hov:Hide(); self.hovTop:Hide(); GameTooltip:Hide() end)
    r:SetScript("OnMouseUp", function(self) A.Ripple(self, 120) end)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.pulse = A.Breathe(r.pipGlow, 0.45, 1, 1.8)
    return r
end

-- Grup basligi: tiklayinca acilir/kapanir (durum ns.db.collapsed'da kalir)
local function GroupTitle(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(18)
    b.chev = W.Icon(b, "chevron-down", 10, "#A8987A"); b.chev:SetPoint("LEFT", 0, 0)
    b.text = T.Text(b, "label"); b.text:SetPoint("LEFT", b.chev, "RIGHT", 4, 0)
    b.count = T.Text(b, "small", "textMute"); b.count:SetPoint("LEFT", b.text, "RIGHT", 6, 0)
    b:SetScript("OnEnter", function(self) self.text:SetAlpha(1); W.Color(self.chev, "#FFE6A3") end)
    b:SetScript("OnLeave", function(self) W.Color(self.chev, "#A8987A") end)
    return b
end

-- Liste: veri = { {group="ready"|"here"|"other"|"unknown", name, diff, prog, pct, dist, selected, id}, ... }
function Q.Create(parent, width)
    local L = CreateFrame("Frame", nil, parent)
    L:SetWidth(width)
    L.rows, L.titles = {}, {}

    function L:Set(items, onPick, animate)
        for _, r in ipairs(self.rows) do r:Hide() end
        for _, t in ipairs(self.titles) do t:Hide() end
        local y, ri, ti, k = 0, 0, 0, 0
        local col = ns.db.collapsed
        for _, g in ipairs(GROUPS) do
            local cnt = 0
            for _, q in ipairs(items) do if q.group == g.key then cnt = cnt + 1 end end
            if cnt > 0 then
                ti = ti + 1
                local t = self.titles[ti] or GroupTitle(self); self.titles[ti] = t
                local closed = col[g.key]
                t:ClearAllPoints(); t:SetPoint("TOPLEFT", 12, -(y + 6)); t:SetPoint("RIGHT", -14, 0)
                t.text:SetText(g.title); t.text:SetTextColor(T.hex(g.color)); t.count:SetText(cnt)
                t.chev:SetTexture(ns.Media.icon[closed and "chevron-right" or "chevron-down"])
                t:SetScript("OnClick", function()
                    col[g.key] = not col[g.key]
                    if self.onToggle then self.onToggle() end
                end)
                t:Show()
                y = y + 24
                for _, q in ipairs(items) do
                    if q.group == g.key and not closed then
                        ri = ri + 1; k = k + 1
                        local r = self.rows[ri] or Row(self); self.rows[ri] = r
                        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", 0, 0)
                        r.name:SetText(q.name); r.name:SetTextColor(T.hex(T.DIFF[q.diff or "yellow"]))
                        r.prog:SetText(q.prog or ""); r.prog:SetTextColor(T.hex(g.key == "ready" and "#8BE7A4" or "#E8DFCC"))
                        r.xp:SetText(q.xp and q.xp > 0 and (BreakUpLargeNumbers(q.xp) .. " XP") or "")
                        r.dist:SetText(q.dist or ""); r.dist:SetTextColor(T.hex(g.key == "other" and "#F5AD85" or "#9E9584"))
                        -- durum noktasi
                        local ready, none = g.key == "ready", g.key == "unknown"
                        r.pip:SetShown(not none); r.pipRing:SetShown(none); r.pipGlow:SetShown(ready)
                        if ready then W.Color(r.pip, "#73DB8F"); W.Color(r.pipGlow, "#73DB8F", 1)
                        else W.Gradient(r.pip, "VERTICAL", "#D39B3C", 1, "#FFE6A3", 1) end
                        -- mikro cubuk (yalniz konumu bilinen)
                        local hasBar = g.key == "ready" or g.key == "here"
                        r.barBg:SetShown(hasBar); r.bar:SetShown(hasBar)
                        local w = (self:GetWidth() - 42)
                        r.bar:SetWidth(math.max(1, w * math.max(0.02, (ready and 1 or (q.pct or 0)))))
                        if ready then W.Color(r.bar, "#73DB8F") else W.Gradient(r.bar, "HORIZONTAL", "#B07A2C", 1, "#FFE6A3", 1) end
                        r:SetHeight(hasBar and 33 or 30)
                        -- secili
                        r.sel:SetShown(q.selected); r.selEdge:SetShown(q.selected)
                        r:SetScript("OnClick", function(_, btn) if onPick then onPick(q, btn) end end)
                        r.onEnter = function(self2)
                            GameTooltip:SetOwner(self2, "ANCHOR_LEFT")
                            GameTooltip:AddLine(q.name, T.hex(T.DIFF[q.diff or "yellow"]))
                            if q.obj then GameTooltip:AddLine(q.obj, 0.8, 0.76, 0.69) end
                            if q.dist then GameTooltip:AddLine(q.dist, 0.62, 0.58, 0.52) end
                            GameTooltip:Show()
                        end
                        r:Show()
                        if animate then A.SlideIn(r, 0, -6, 0.25, 0.12 + k * 0.04) end
                        y = y + r:GetHeight()
                    end
                end
            end
        end
        self:SetHeight(y + 6)
        return y + 6
    end
    return L
end

-- "Burada alinabilir": yan yana 2 kart (unlem, ad, NPC · mesafe, XP cipi)
function Q.Suggestions(parent, width)
    local S = CreateFrame("Frame", nil, parent)
    S:SetWidth(width)
    S.cards = {}
    for i = 1, 2 do
        local c = CreateFrame("Button", nil, S)
        c:SetHeight(52)
        c.edge = W.Round(c, 6, "BACKGROUND", 1); c.edge:SetAllPoints()
        c.fill = W.Round(c, 6, "BACKGROUND", 2); c.fill:SetPoint("TOPLEFT", 1, -1); c.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        c.tint = W.Tex(c, M.WHITE, "BACKGROUND", 3); c.tint:SetPoint("TOPLEFT", 1, -1); c.tint:SetPoint("BOTTOMRIGHT", -1, 1)
        c.tint:SetGradient("HORIZONTAL", CreateColor(0.96, 0.77, 0.38, 0.12), CreateColor(0.96, 0.77, 0.38, 0))
        c.icon = W.Icon(c, "icon-accept", 14, "#FFD673"); c.icon:SetPoint("TOPLEFT", 9, -9)
        c.name = T.Text(c, "rowName"); c.name:SetPoint("TOPLEFT", 28, -8); c.name:SetPoint("RIGHT", -8, 0)
        c.sub = T.Text(c, "small", "textMute"); c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2); c.sub:SetPoint("RIGHT", -8, 0)
        c.xp = W.Chip(c, "", "xp"); c.xp:SetPoint("BOTTOMLEFT", 26, 6); c.xp:SetHeight(15)
        c:SetScript("OnEnter", function(self)
            W.Color(self.edge, "#F5C461", 0.6)
            local d = self.d
            local q = d and d.id and ns.DB and ns.DB.Q[d.id]
            if not q then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(q[1], T.hex(T.DIFF[d.diff or "yellow"]))
            if d.sub then GameTooltip:AddLine(d.sub, 0.62, 0.58, 0.52) end
            local info = ns.Offer and ns.Offer.Objectives and ns.Offer.Objectives(q)
            if info and info ~= "" then GameTooltip:AddLine(" "); GameTooltip:AddLine(info, 0.9, 0.86, 0.78, true) end
            if q[19] and q[19] ~= info then GameTooltip:AddLine(" "); GameTooltip:AddLine(q[19], 0.8, 0.76, 0.69, true) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(d.selected and LOC["Sol tık: bırak"] or LOC["Sol tık: ok bu görevi verene döner"], 1, 0.84, 0.45)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function(self) W.Color(self.edge, "#F5C461", self.hl and 0.4 or 0.12); GameTooltip:Hide() end)
        c:SetScript("OnMouseUp", function(self) A.Ripple(self, 140) end)
        c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        c:SetScript("OnClick", function(self, btn) if self.d and S.onPick then S.onPick(self.d, btn) end end)
        S.cards[i] = c
    end
    function S:Set(list, onPick)
        self.onPick = onPick
        local w = (self:GetWidth() - 6) / 2
        local anySel = false
        for _, d in ipairs(list) do if d.selected then anySel = true end end
        for i, c in ipairs(self.cards) do
            local d = list[i]
            c:SetShown(d ~= nil)
            c.d = d
            if d then
                c:ClearAllPoints(); c:SetPoint("TOPLEFT", (i - 1) * (w + 6), 0); c:SetWidth(w)
                c.hl = d.selected or (i == 1 and not anySel)
                W.Color(c.edge, "#F5C461", c.hl and 0.4 or 0.12); W.Color(c.fill, "#1A1611", 1); c.tint:SetShown(c.hl)
                c.name:SetText(d.name); c.name:SetTextColor(T.hex(T.DIFF[d.diff or "yellow"]))
                c.sub:SetText(d.sub or "")
                c.xp:Set(d.xp or "", "xp")
            end
        end
        self:SetHeight(52)
    end
    return S
end
