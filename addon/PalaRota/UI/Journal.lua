local _, ns = ...
local LOC = ns.L
-- Gorev Defteri: sol liste (arama, suzgec, bolge gruplari) · orta gorev karti (veren/teslim, hedefler, ozet,
-- nasil gidilir, oduller) · sag konumlar + "Haritada goster". Sekmeler: Gorevler · Rehberler · Bolge plani · Zindanlar.

local J = {}
ns.Journal = J
local T, M, A, W, F = ns.Theme, ns.Media, ns.Anim, ns.W, ns.Frame
local foldState = {} -- defter bolge basliklari: true kapali, false acik, nil varsayilan
local L, E, Z = ns.Log, ns.Engine, ns.Zones

local WIN_W, WIN_H = 980, 640
local LEFT_W, MID_W = 300, 400
local win, sel, filter, search = nil, nil, "all", ""

local DIRS = ns.LT{ LOC["kuzey"], LOC["kuzeybatı"], LOC["batı"], LOC["güneybatı"], LOC["güney"], LOC["güneydoğu"], LOC["doğu"], LOC["kuzeydoğu"] }
local function Dir(ang)
    if not ang then return nil end
    local deg = math.deg(ang) % 360           -- 0 kuzey, 90 bati (dunya koordinati)
    return DIRS[math.floor((deg + 22.5) / 45) % 8 + 1]
end
local function Yd(d) return d and (LOC["%d yd"]):format(math.floor(d + 0.5)) end
-- yer adi: zindan icindeyse "Icinde: <zindan>", degilse harita adi
local function Where(p) return p and ((p.inside and (LOC["İçinde: %s"]):format(p.inside)) or (p.map and Z.MapName(p.map))) or nil end
-- sinif adiyla siralanan gorevler (oyunun "Paladin" basligi) en altta ayri baslikta
local function IsClassHead(hd) return hd and hd ~= "" and Z.IsClassName and Z.IsClassName(hd) end

---------------------------------------------------------------------------
-- Sol: liste
---------------------------------------------------------------------------
local function Row(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(42)
    r.sel = W.Tex(r, M.WHITE, "BACKGROUND", 1); r.sel:SetAllPoints()
    r.sel:SetGradient("HORIZONTAL", CreateColor(0.96, 0.77, 0.38, 0.18), CreateColor(0.96, 0.77, 0.38, 0))
    r.edge = W.Tex(r, M.WHITE, "BORDER", 1); r.edge:SetWidth(2); r.edge:SetPoint("TOPLEFT"); r.edge:SetPoint("BOTTOMLEFT"); W.Color(r.edge, "#F5C461")
    r.hov = W.Tex(r, M.WHITE, "BACKGROUND", 2); r.hov:SetAllPoints(); r.hov:SetColorTexture(1, 0.91, 0.69, 0.06); r.hov:Hide()
    r.pip = W.Disc(r, 8, "#F5C461", 1); r.pip:SetPoint("TOPLEFT", 12, -11)
    r.lvl = T.Text(r, "chip", "textDim"); r.lvl:SetPoint("TOPRIGHT", -44, -9)
    r.prog = T.Text(r, "rowMeta", "#E8DFCC"); r.prog:SetPoint("TOPRIGHT", -10, -9)
    r.name = T.Text(r, "rowName"); r.name:SetPoint("TOPLEFT", 28, -8); r.name:SetPoint("RIGHT", r.lvl, "LEFT", -6, 0)
    r.sub = T.Text(r, "small", "textMute"); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.sub:SetPoint("RIGHT", -10, 0)
    r:SetScript("OnEnter", function(self) self.hov:Show() end)
    r:SetScript("OnLeave", function(self) self.hov:Hide() end)
    return r
end

local function BuildLeft()
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", 14, -92); p:SetPoint("BOTTOMLEFT", 14, 14); p:SetWidth(LEFT_W)
    p.bg = W.Round(p, 6, "BACKGROUND", 1); p.bg:SetAllPoints(); W.Color(p.bg, "#100E0B", 0.55)
    -- arama
    local s = CreateFrame("EditBox", nil, p)
    s:SetSize(LEFT_W - 20, 26); s:SetPoint("TOPLEFT", 10, -10); s:SetAutoFocus(false)
    s.bg = W.Round(s, 9, "BACKGROUND", 1); s.bg:SetAllPoints(); W.Color(s.bg, "#1E1A15", 1)
    s.edge = W.Round(s, 9, "BACKGROUND", 0); s.edge:SetPoint("TOPLEFT", -1, 1); s.edge:SetPoint("BOTTOMRIGHT", 1, -1); W.Color(s.edge, "#5A4628", 1)
    s.icon = W.Icon(s, "search", 12, "#A8987A"); s.icon:SetPoint("LEFT", 10, 0)
    T.Font(s, "body", "text"); s:SetTextInsets(28, 8, 0, 0)
    s.ph = T.Text(s, "body", "textMute"); s.ph:SetPoint("LEFT", 28, 0); s.ph:SetText(LOC["Görev ara..."])
    s:SetScript("OnTextChanged", function(self) search = (self:GetText() or ""):lower(); self.ph:SetShown(search == ""); J.RenderList() end)
    s:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    -- suzgec cipleri
    p.chips = {}
    local defs = { { "all", LOC["Tümü"] }, { "ready", LOC["Hazır"] }, { "here", LOC["Burada"] }, { "other", LOC["Başka"] } }
    local x = 10
    for _, d in ipairs(defs) do
        local c = W.Chip(p, d[2], "mute"); c:SetPoint("TOPLEFT", x, -44)
        c:EnableMouse(true)
        c:SetScript("OnMouseUp", function() filter = d[1]; J.RenderList() end)
        c.key, c.label = d[1], d[2]
        p.chips[#p.chips + 1] = c
        x = x + c:GetWidth() + 6
    end
    -- liste (kaydirilir)
    p.scroll = CreateFrame("ScrollFrame", nil, p)
    p.scroll:SetPoint("TOPLEFT", 0, -72); p.scroll:SetPoint("BOTTOMRIGHT", 0, 6)
    p.list = CreateFrame("Frame", nil, p.scroll); p.list:SetSize(LEFT_W, 10)
    p.scroll:SetScrollChild(p.list)
    p.scroll:EnableMouseWheel(true)
    p.scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, p.list:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - d * 40)))
    end)
    p.rows, p.heads = {}, {}
    win.left = p
end

local function GroupOf(id, w)
    local q = L.quests[id]
    local p = w and w.point
    local pm = Z.Player()
    if q.complete and p then return "ready" end
    if p and p.map == pm then return "here" end
    return "other"
end

function J.RenderList()
    if not win then return end
    local p = win.left
    local counts = { all = 0, ready = 0, here = 0, other = 0 }
    local works = {}
    for _, id in ipairs(L.order) do
        local w = E.Work(L.quests[id]); works[id] = w
        local g = GroupOf(id, w)
        counts.all = counts.all + 1; counts[g] = counts[g] + 1
    end
    for _, c in ipairs(p.chips) do
        c:Set(("%s %d"):format(c.label, counts[c.key]), filter == c.key and "gold" or "mute")
    end
    local x = 10
    for _, c in ipairs(p.chips) do c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -44); x = x + c:GetWidth() + 6 end

    for _, r in ipairs(p.rows) do r:Hide() end
    for _, h in ipairs(p.heads) do h:Hide() end
    local y, ri, hi, lastHeader = 0, 0, 0, nil
    -- bolge basliklari: varsayilan kapali, yalniz bulundugun bolge acik. Tiklamalar oturum boyunca hatirlanir;
    -- aramada hepsi acik.
    local here = (GetZoneText and GetZoneText() or ""):lower()
    local CLASS_HEAD = LOC["Sınıf görevleri"]
    local function HeadOf(id)
        local hd = L.quests[id].header or ""
        return IsClassHead(hd) and CLASS_HEAD or hd
    end
    local function Closed(hd)
        local v = foldState[hd]
        if v == nil then
            -- secili gorevin bolgesi de acik gelir (Shift+tik ile acilinca gorunsun)
            local sq = sel and L.quests[sel]
            return hd:lower() ~= here and not (sq and HeadOf(sel) == hd)
        end
        return v
    end
    local function Match(id)
        local q = L.quests[id]
        local okF = filter == "all" or filter == GroupOf(id, works[id])
        local okS = search == "" or (q.title or ""):lower():find(search, 1, true)
        return okF and okS
    end
    local ordered, classIds = {}, {}
    for _, id in ipairs(L.order) do
        if HeadOf(id) == CLASS_HEAD then classIds[#classIds + 1] = id else ordered[#ordered + 1] = id end
    end
    for _, id in ipairs(classIds) do ordered[#ordered + 1] = id end
    local perHead = {}
    for _, id in ipairs(ordered) do
        if Match(id) then local hd = HeadOf(id); perHead[hd] = (perHead[hd] or 0) + 1 end
    end
    for _, id in ipairs(ordered) do
        local q, w = L.quests[id], works[id]
        if Match(id) then
            local hd = HeadOf(id)
            if hd ~= lastHeader then
                lastHeader = hd
                hi = hi + 1
                local h = p.heads[hi]
                if not h then
                    h = CreateFrame("Button", nil, p.list); h:SetHeight(22)
                    h.chev = W.Tex(h, M.icon["chevron-down"], "ARTWORK", 1); h.chev:SetSize(10, 10); h.chev:SetPoint("LEFT", 0, 0)
                    h.t = T.Text(h, "label", "goldLabel"); h.t:SetPoint("LEFT", h.chev, "RIGHT", 6, 0)
                    h.n = T.Text(h, "small", "textMute"); h.n:SetPoint("LEFT", h.t, "RIGHT", 6, 0)
                    h:SetScript("OnEnter", function(self) self.t:SetTextColor(T.hex("#FFE6A3")) end)
                    h:SetScript("OnLeave", function(self) self.t:SetTextColor(T.hex("#E9C984")) end)
                    p.heads[hi] = h
                end
                local closed = Closed(hd) and search == ""
                h.chev:SetTexture(M.icon[closed and "chevron-right" or "chevron-down"]); W.Color(h.chev, "#E9C984")
                h.t:SetText(hd == CLASS_HEAD and hd or string.upper(hd)); h.n:SetText(closed and ("(" .. (perHead[hd] or 0) .. ")") or "")
                h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                h:SetScript("OnClick", function(_, btn)
                    if btn == "RightButton" then
                        -- sag tik: hepsini kapat (biri bile aciksa) ya da hepsini ac
                        local anyOpen = false
                        for k in pairs(perHead) do if not Closed(k) then anyOpen = true break end end
                        for k in pairs(perHead) do foldState[k] = anyOpen end
                    else
                        foldState[hd] = not Closed(hd)
                    end
                    J.RenderList()
                end)
                h:ClearAllPoints(); h:SetPoint("TOPLEFT", 12, -(y + 4)); h:SetPoint("RIGHT", p.list, "RIGHT", -10, 0); h:Show()
                y = y + 26
            end
        end
        if Match(id) and not (Closed(HeadOf(id)) and search == "") then
            ri = ri + 1
            local r = p.rows[ri] or Row(p.list); p.rows[ri] = r
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", p.list, "RIGHT", 0, 0)
            r.name:SetText(q.title); r.name:SetTextColor(T.hex(T.DIFF[E.Difficulty(q.level)]))
            r.lvl:SetText(q.level or "")
            r.prog:SetText(L.CountText(q)); r.prog:SetTextColor(T.hex(q.complete and "#8BE7A4" or "#E8DFCC"))
            local pt = w.point
            local sub = q.complete and (LOC["Teslim · "] .. (w.label or "?")) or (w.item or w.label or (q.objectives[1] and q.objectives[1].text) or "")
            if pt and pt.dist then sub = sub .. " · " .. Yd(pt.dist) elseif pt and pt.map then sub = sub .. " · " .. (Where(pt) or "") end
            r.sub:SetText(sub)
            if q.complete then W.Color(r.pip, "#73DB8F") elseif pt then W.Gradient(r.pip, "VERTICAL", "#D39B3C", 1, "#FFE6A3", 1) else W.Color(r.pip, "#6E6556") end
            r.sel:SetShown(id == sel); r.edge:SetShown(id == sel)
            r:SetScript("OnClick", function() J.Select(id) end)
            r:Show()
            y = y + 42
        end
    end
    p.list:SetHeight(math.max(10, y + 6))
end

---------------------------------------------------------------------------
-- Orta: gorev karti
---------------------------------------------------------------------------
local function Section(parent, text)
    local o = W.Ornament(parent, text)
    return o
end

local function NpcCard(parent, title)
    local c = CreateFrame("Frame", nil, parent)
    c:SetSize((MID_W - 34) / 2, 46)
    c.edge = W.Round(c, 6, "BACKGROUND", 1); c.edge:SetAllPoints(); W.Color(c.edge, "#F5C461", 0.25)
    c.fill = W.Round(c, 6, "BACKGROUND", 2); c.fill:SetPoint("TOPLEFT", 1, -1); c.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(c.fill, "#1A1611", 1)
    c.icon = W.Icon(c, title == "VEREN" and "icon-accept" or "icon-turnin", 16, title == "VEREN" and "#FFD673" or "#73DB8F"); c.icon:SetPoint("LEFT", 10, 0)
    c.t = T.Text(c, "small", "textMute"); c.t:SetPoint("TOPLEFT", 34, -7); c.t:SetText(title)
    c.name = T.Text(c, "rowName", "npc"); c.name:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -1); c.name:SetPoint("RIGHT", -8, 0)
    c.sub = T.Text(c, "small", "textMute"); c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -1); c.sub:SetPoint("RIGHT", -8, 0)
    return c
end

local function BuildMid()
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", win.left, "TOPRIGHT", 14, 0); p:SetPoint("BOTTOMLEFT", win.left, "BOTTOMRIGHT", 14, 0); p:SetWidth(MID_W)
    p.scroll = CreateFrame("ScrollFrame", nil, p); p.scroll:SetAllPoints()
    p.c = CreateFrame("Frame", nil, p.scroll); p.c:SetSize(MID_W, 10); p.scroll:SetScrollChild(p.c)
    p.scroll:EnableMouseWheel(true)
    p.scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, p.c:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - d * 40)))
    end)
    local c = p.c
    c.ring = W.Ring(c, 52, 4); c.ring:SetPoint("TOPLEFT", 4, -2)
    c.icon = W.Icon(c.ring, "icon-kill", 20, "#F2786B", "OVERLAY"); c.icon:SetPoint("CENTER")
    c.title = T.Text(c, "panelTitle", "textCream"); T.Font(c.title, "panelTitle", "textCream"); c.title:SetPoint("TOPLEFT", c.ring, "TOPRIGHT", 12, -4); c.title:SetPoint("RIGHT", -4, 0)
    T.TitleShadow(c.title)
    c.chipLvl = W.Chip(c, "", "mute"); c.chipLvl:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -6)
    c.chipState = W.Chip(c, "", "gold"); c.chipState:SetPoint("LEFT", c.chipLvl, "RIGHT", 6, 0)
    c.chipXP = W.Chip(c, "", "xp"); c.chipXP:SetPoint("LEFT", c.chipState, "RIGHT", 6, 0)
    c.giver = NpcCard(c, LOC["VEREN"]); c.giver:SetPoint("TOPLEFT", 0, -64)
    c.ender = NpcCard(c, LOC["TESLİM"]); c.ender:SetPoint("LEFT", c.giver, "RIGHT", 8, 0)
    c.oObj = Section(c, LOC["Hedefler"])
    c.objs = {}
    c.oDesc = Section(c, LOC["Görev özeti"])
    c.desc = T.Text(c, "body", "textDim"); c.desc:SetWordWrap(true); c.desc:SetJustifyV("TOP"); c.desc:SetWidth(MID_W - 8)
    c.oHow = Section(c, LOC["Nasıl gidilir"])
    c.steps = {}
    c.oRew = Section(c, LOC["Ödüller"])
    c.rew = T.Text(c, "body", "text"); c.rew:SetWordWrap(true); c.rew:SetWidth(MID_W - 8)
    c.btnTrack = W.GoldButton(c, LOC["Takip et"])
    c.btnMap = W.SoftButton(c, LOC["Haritada göster"])
    win.mid = p
end

local function ObjLine(c, i)
    local o = c.objs[i]
    if o then return o end
    o = CreateFrame("Frame", nil, c); o:SetHeight(30)
    o.icon = W.Icon(o, "icon-kill", 12, "#F2786B"); o.icon:SetPoint("TOPLEFT", 2, -2)
    o.text = T.Text(o, "body", "text"); o.text:SetPoint("TOPLEFT", 20, -1); o.text:SetPoint("RIGHT", -50, 0)
    o.count = T.Text(o, "rowMeta", "goldLight"); o.count:SetPoint("TOPRIGHT", -2, -2)
    o.barBg = W.Round(o, 3, "ARTWORK", 1); o.barBg:SetHeight(5); o.barBg:SetPoint("TOPLEFT", 20, -19); o.barBg:SetPoint("RIGHT", -2, 0); W.Color(o.barBg, "#0B0A08", 1)
    o.bar = W.Tex(o, M.WHITE, "ARTWORK", 2); o.bar:SetHeight(5); o.bar:SetPoint("TOPLEFT", o.barBg, "TOPLEFT")
    c.objs[i] = o
    return o
end

local function StepLine(c, i)
    local s = c.steps[i]
    if s then return s end
    s = CreateFrame("Frame", nil, c); s:SetHeight(20)
    s.num = CreateFrame("Frame", nil, s); s.num:SetSize(18, 18); s.num:SetPoint("TOPLEFT", 0, 0)
    s.num.bg = W.Disc(s.num, 18, "#E2A945", 1); s.num.bg:SetPoint("CENTER")
    W.Gradient(s.num.bg, "VERTICAL", "#C99038", 1, "#FFE19A", 1)
    s.num.t = T.Text(s.num, "chip"); s.num.t:SetPoint("CENTER", 0, 0); s.num.t:SetTextColor(T.hex("#1E150A"))
    s.text = T.Text(s, "body", "textDim"); s.text:SetPoint("TOPLEFT", 26, -2); s.text:SetWidth(MID_W - 30); s.text:SetWordWrap(true)
    c.steps[i] = s
    return s
end

-- Gorev metni ve oduller: oyunun gorev kaydi secimiyle okunur
local function QuestText(id)
    local desc, obj
    if C_QuestLog.SetSelectedQuest then
        local prev = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
        C_QuestLog.SetSelectedQuest(id)
        desc, obj = GetQuestLogQuestText()
        if prev and prev ~= id then C_QuestLog.SetSelectedQuest(prev) end
    end
    return desc, obj
end

local function Rewards(id)
    local out = {}
    local ok = pcall(function()
        if C_QuestLog.SetSelectedQuest then C_QuestLog.SetSelectedQuest(id) end
        local nc = GetNumQuestLogChoices and GetNumQuestLogChoices(id, true) or 0
        for i = 1, nc do
            local name, _, _, quality = GetQuestLogChoiceInfo(i)
            if name then
                local r, g, b = C_Item.GetItemQualityColor(quality or 1)
                out[#out + 1] = ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, name) .. (i < nc and LOC["  |cff9e9584veya|r"] or "")
            end
        end
        local nr = GetNumQuestLogRewards and GetNumQuestLogRewards(id) or 0
        for i = 1, nr do
            local name, _, _, quality = GetQuestLogRewardInfo(i, id)
            if name then
                local r, g, b = C_Item.GetItemQualityColor(quality or 1)
                out[#out + 1] = ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, name)
            end
        end
        local money = GetQuestLogRewardMoney and GetQuestLogRewardMoney(id) or 0
        if money > 0 then out[#out + 1] = ns.Money(money) end
        local xp = GetQuestLogRewardXP and GetQuestLogRewardXP(id) or 0
        if xp > 0 then out[#out + 1] = ("|cffb48cf0%s XP|r"):format(BreakUpLargeNumbers(xp)) end
    end)
    if not ok then return "" end
    return table.concat(out, "\n")
end

local function NpcInfo(targets)
    local p, t = E.Nearest(targets)
    if not t then return "?", LOC["konum bilinmiyor"] end
    local where = p and (p.dist and (Yd(p.dist) .. (Dir(p.angle) and (" · " .. Dir(p.angle)) or "")) or Where(p)) or ""
    if p and p.inside and p.dist then where = (LOC["İçinde: %s"]):format(p.inside) .. " · " .. where end
    return t.label or "?", where
end

local function RenderDetailInner()
    if not win then return end
    local c = win.mid.c
    local q = sel and L.quests[sel]
    local onTab = (J.tab or 1) == 1
    win.mid:SetShown(onTab and q ~= nil); win.right:SetShown(onTab and q ~= nil)
    if not q or not onTab then return end
    local w = E.Work(q)
    local kind = (w.kind == "use" and "collect") or w.kind
    local ty = T.TYPE[kind] or T.TYPE.unknown
    c.icon:SetTexture(M.icon[ty.icon]); W.Color(c.icon, ty.color)
    c.ring:SetColor(ty.color); c.ring:SetValue(L.Progress(q))
    c.title:SetText(q.title)
    c.chipLvl:Set(LOC["Seviye "] .. (q.level or "?"), "mute")
    c.chipState:Set(q.complete and LOC["Teslime hazır"] or LOC["Devam ediyor"], q.complete and "ok" or "gold")
    c.chipXP:SetShown(q.xp and q.xp > 0)
    if q.xp and q.xp > 0 then c.chipXP:Set(BreakUpLargeNumbers(q.xp) .. " XP", "xp") end
    -- veren / teslim
    local gn, gw = NpcInfo(E.GiverTargets(q.id))
    c.giver.name:SetText(gn); c.giver.sub:SetText(gw)
    local en, ew = NpcInfo(E.TurnInTargets(q.id))
    c.ender.name:SetText(en); c.ender.sub:SetText(ew)

    local y = 64 + 46 + 14
    c.oObj:ClearAllPoints(); c.oObj:SetPoint("TOPLEFT", 0, -y); c.oObj:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    y = y + 22
    for _, o in ipairs(c.objs) do o:Hide() end
    for i, o in ipairs(q.objectives) do
        local l = ObjLine(c, i)
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", 0, -y); l:SetPoint("RIGHT", c, "RIGHT", 0, 0)
        local okind = (o.kind == "use" and "collect") or o.kind
        local oty = T.TYPE[okind] or T.TYPE.unknown
        l.icon:SetTexture(M.icon[o.done and "check" or oty.icon]); W.Color(l.icon, o.done and "#73DB8F" or oty.color)
        l.text:SetText(o.text or ""); l.text:SetTextColor(T.hex(o.done and "#9E9584" or "#F6F1E6"))
        l.count:SetText(o.need > 0 and ("%d/%d"):format(o.have, o.need) or (o.done and LOC["Tamam"] or ""))
        local frac = o.done and 1 or (o.need > 0 and o.have / o.need or 0)
        local bw = MID_W - 22
        l.bar:SetWidth(math.max(1, bw * frac))
        if o.done then W.Color(l.bar, "#73DB8F") else W.Gradient(l.bar, "HORIZONTAL", "#B07A2C", 1, "#FFE6A3", 1) end
        l:Show()
        y = y + 30
    end
    if #q.objectives == 0 then
        local l = ObjLine(c, 1); l:ClearAllPoints(); l:SetPoint("TOPLEFT", 0, -y); l:SetPoint("RIGHT", c, "RIGHT", 0, 0)
        l.icon:SetTexture(M.icon["icon-turnin"]); W.Color(l.icon, "#73DB8F"); l.text:SetText(LOC["Teslim et: "] .. en); l.count:SetText(""); l.bar:SetWidth(1); l:Show()
        y = y + 30
    end
    -- ozet
    local desc, objText = QuestText(q.id)
    y = y + 8
    c.oDesc:ClearAllPoints(); c.oDesc:SetPoint("TOPLEFT", 0, -y); c.oDesc:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    y = y + 22
    c.desc:ClearAllPoints(); c.desc:SetPoint("TOPLEFT", 2, -y)
    c.desc:SetText((objText and objText ~= "" and ("|cffffe6a3" .. objText .. "|r\n\n") or "") .. (desc or ""))
    y = y + c.desc:GetStringHeight() + 12
    -- nasil gidilir
    c.oHow:ClearAllPoints(); c.oHow:SetPoint("TOPLEFT", 0, -y); c.oHow:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    y = y + 24
    local steps = {}
    local p = w.point
    local pm = Z.Player()
    if w.wp and w.wp.text then steps[#steps + 1] = w.wp.text end
    if p and p.map and p.map ~= pm then steps[#steps + 1] = (LOC["%s bölgesine git."]):format(Z.MapName(p.map) or LOC["Hedef"]) end
    if p and p.inside then steps[#steps + 1] = (LOC["%s girişine git; hedef içeride."]):format(p.inside) end
    if p and p.dist then steps[#steps + 1] = (LOC["Hedef %s yönünde, %s uzakta."]):format(Dir(p.angle) or "?", Yd(p.dist)) end
    if q.complete then
        steps[#steps + 1] = (LOC["%s ile konuş ve görevi teslim et."]):format(en)
    else
        for _, o in ipairs(q.objectives) do
            if not o.done then
                local verb = ({ kill = LOC["Öldür"], collect = LOC["Topla"], use = LOC["Etkileşime gir"] })[o.kind] or LOC["Yap"]
                steps[#steps + 1] = ("%s: %s"):format(verb, o.text or "")
            end
        end
        steps[#steps + 1] = (LOC["Bitince %s'e dön."]):format(en)
    end
    for _, s in ipairs(c.steps) do s:Hide() end
    for i, txt in ipairs(steps) do
        local s = StepLine(c, i)
        s:ClearAllPoints(); s:SetPoint("TOPLEFT", 2, -y); s:SetPoint("RIGHT", c, "RIGHT", 0, 0)
        s.num.t:SetText(i); s.text:SetText(txt)
        local h = math.max(20, s.text:GetStringHeight() + 4)
        s:SetHeight(h); s:Show()
        y = y + h + 4
    end
    -- oduller
    local rw = Rewards(q.id)
    c.oRew:SetShown(rw ~= ""); c.rew:SetShown(rw ~= "")
    if rw ~= "" then
        y = y + 8
        c.oRew:ClearAllPoints(); c.oRew:SetPoint("TOPLEFT", 0, -y); c.oRew:SetPoint("RIGHT", c, "RIGHT", 0, 0)
        y = y + 22
        c.rew:ClearAllPoints(); c.rew:SetPoint("TOPLEFT", 2, -y); c.rew:SetText(rw)
        y = y + c.rew:GetStringHeight() + 12
    end
    -- butonlar
    y = y + 6
    local pinned = ns.char.pin == q.id
    c.btnTrack.text:SetText(pinned and LOC["Takip ediliyor"] or LOC["Takip et"])
    c.btnTrack:ClearAllPoints(); c.btnTrack:SetPoint("TOPLEFT", 0, -y); c.btnTrack:SetWidth(MID_W / 2 - 4)
    c.btnTrack:SetScript("OnClick", function() ns.Live.SetPin(pinned and nil or q.id); J.RenderDetail(); J.RenderList() end)
    c.btnMap:ClearAllPoints(); c.btnMap:SetPoint("LEFT", c.btnTrack, "RIGHT", 8, 0); c.btnMap:SetWidth(MID_W / 2 - 4)
    c.btnMap:SetScript("OnClick", function() J.ShowOnMap(q.id) end)
    y = y + 40
    c:SetHeight(y)
    J.RenderRight(q, w)
end

function J.RenderDetail()
    local ok, err = xpcall(RenderDetailInner, debugstack)
    if not ok then ns.Print(LOC["|cfff2786bHATA (Defter):|r "] .. tostring(err):sub(1, 300)) end
end

---------------------------------------------------------------------------
-- Sag: konumlar
---------------------------------------------------------------------------
local function BuildRight()
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", win.mid, "TOPRIGHT", 14, 0); p:SetPoint("BOTTOMRIGHT", -14, 14)
    p.bg = W.Round(p, 6, "BACKGROUND", 1); p.bg:SetAllPoints(); W.Color(p.bg, "#100E0B", 0.55)
    p.head = W.Ornament(p, LOC["Nerede"]); p.head:SetPoint("TOPLEFT", 10, -12); p.head:SetPoint("RIGHT", -10, 0)
    p.zone = T.Text(p, "panelTitle", "textCream"); p.zone:SetPoint("TOPLEFT", 12, -36); p.zone:SetPoint("RIGHT", -12, 0)
    p.lines = {}
    p.btn = W.GoldButton(p, LOC["Büyük haritada aç"])
    p.btn:SetPoint("BOTTOMLEFT", 12, 12); p.btn:SetPoint("BOTTOMRIGHT", -12, 12)
    p.note = T.Text(p, "small", "textMute"); p.note:SetPoint("BOTTOMLEFT", p.btn, "TOPLEFT", 0, 8); p.note:SetPoint("RIGHT", -12, 0)
    p.note:SetWordWrap(true)
    p.note:SetText(LOC["Haritada kırmızı haleler av, mor haleler toplama alanlarıdır. Kesikli çizgi senden hedefe giden yoldur; minimapte de noktalı yol çizilir."])
    win.right = p
end

local function LocLine(p, i)
    local l = p.lines[i]
    if l then return l end
    l = CreateFrame("Frame", nil, p); l:SetHeight(34)
    l.icon = W.Icon(l, "icon-kill", 14, "#F2786B"); l.icon:SetPoint("TOPLEFT", 0, -2)
    l.name = T.Text(l, "rowName", "text"); l.name:SetPoint("TOPLEFT", 22, 0); l.name:SetPoint("RIGHT", 0, 0)
    l.sub = T.Text(l, "small", "textMute"); l.sub:SetPoint("TOPLEFT", l.name, "BOTTOMLEFT", 0, -2); l.sub:SetPoint("RIGHT", 0, 0)
    p.lines[i] = l
    return l
end

function J.RenderRight(q, w)
    local p = win.right
    local pt = w.point
    p.zone:SetText(pt and pt.map and (Where(pt) or "") or LOC["Konum bilinmiyor"])
    for _, l in ipairs(p.lines) do l:Hide() end
    local y, i = 62, 0
    local function Add(targets, kindOverride)
        for _, t in ipairs(targets or {}) do
            if i >= 7 then return end
            local np = E.Nearest({ t })
            if np then
                i = i + 1
                local l = LocLine(p, i)
                l:ClearAllPoints(); l:SetPoint("TOPLEFT", 12, -y); l:SetPoint("RIGHT", -12, 0)
                local kind = kindOverride or ((t.kind == "use") and "collect" or t.kind)
                local ty = T.TYPE[kind] or T.TYPE.unknown
                l.icon:SetTexture(M.icon[ty.icon]); W.Color(l.icon, ty.color)
                l.name:SetText((t.label or "?") .. (t.item and (" |cff9e9584→ " .. t.item .. "|r") or ""))
                l.sub:SetText(np.dist and (Yd(np.dist) .. " · " .. (Dir(np.angle) or "")) or (Where(np) or ""))
                l:Show()
                y = y + 36
            end
        end
    end
    if not q.complete then Add(w.targets) end
    Add(E.TurnInTargets(q.id), "turnin")
    p.btn:SetScript("OnClick", function() J.ShowOnMap(q.id) end)
end

-- Buyuk haritayi gorevin bolgesinde ac, katmani bu goreve kilitle (pencere kapanana kadar)
function J.ShowOnMap(id)
    local q = L.quests[id]
    if not q then return end
    local w = E.Work(q)
    local map = (w.point and w.point.map) or (w.wp and w.wp.map) or Z.Player()
    ns.MapOverlay.Set(id, w)
    J.PeekMap(map)
end

-- Haritaya bak: katman kilitlenir, defter gizlenir; harita kapaninca defter ayni sekmeyle geri gelir
local hooked
function J.PeekMap(map)
    ns.Live.mapLocked = true
    if win and win:IsShown() then win.peek = true; win:Hide() end
    if not hooked and WorldMapFrame then
        hooked = true
        WorldMapFrame:HookScript("OnHide", function()
            if win and win.peek then
                win.peek = false
                win:Show()
            else
                ns.Live.mapLocked = false
            end
        end)
    end
    if not WorldMapFrame:IsShown() then ToggleWorldMap() end
    if map then WorldMapFrame:SetMapID(map) end
end

---------------------------------------------------------------------------
-- Pencere
---------------------------------------------------------------------------
local function Build()
    win = F.Panel(UIParent, "PalaRota2Journal", true)
    win:SetSize(WIN_W, WIN_H); win:SetPoint("CENTER", 0, 20)
    win:SetFrameStrata("HIGH"); win:SetToplevel(true)
    win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton"); win:SetClampedToScreen(true)
    win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
    tinsert(UISpecialFrames, "PalaRota2Journal")
    local h = F.Header(win, 78)
    win.medal = F.Medallion(win, 52); win.medal:SetPoint("TOPLEFT", 18, -13)
    win.title = T.Text(win, "panelTitle", "textCream"); win.title:SetFont(T.FONT.display, 22, ""); T.TitleShadow(win.title)
    win.title:SetPoint("TOPLEFT", win.medal, "TOPRIGHT", 12, -6); win.title:SetText(LOC["GÖREV DEFTERİ"])
    win.sub = T.Text(win, "meta", "subtle"); win.sub:SetPoint("TOPLEFT", win.title, "BOTTOMLEFT", 0, -3)
    -- sekmeler
    win.tabs = {}
    local tx = 360
    for i, name in ipairs({ LOC["Görevler"], LOC["Rehberler"], LOC["Bölge planı"], LOC["Zindanlar"] }) do
        local b = CreateFrame("Button", nil, win)
        b:SetSize(110, 30); b:SetPoint("TOPLEFT", tx, -26)
        b.t = T.Text(b, "label"); b.t:SetPoint("CENTER"); b.t:SetText(string.upper(name))
        b.line = W.Tex(b, M.WHITE, "ARTWORK", 1); b.line:SetHeight(2); b.line:SetPoint("BOTTOMLEFT", 10, 0); b.line:SetPoint("BOTTOMRIGHT", -10, 0)
        W.Gradient(b.line, "HORIZONTAL", "#F2786B", 1, "#94C9FF", 1)
        b:SetScript("OnClick", function() J.Tab(i) end)
        win.tabs[i] = b
        tx = tx + 116
    end
    win.close = W.IconButton(win, "close", 26, LOC["Kapat"], function() win:Hide() end); win.close:SetPoint("TOPRIGHT", -14, -24)
    BuildLeft(); BuildMid(); BuildRight()
    -- henuz yapilmayan sekmeler icin
    win.soon = T.Text(win, "panelTitle", "textMute"); win.soon:SetPoint("CENTER", 0, -20); win.soon:Hide()
    win:SetScript("OnHide", function(self) if not self.peek then ns.Live.mapLocked = false end end)
    -- yalniz Gorevler sekmesi aciksa yeniden ciz (diger sekmelerin ustune binmesin)
    L.OnChange(function(kind) if win:IsShown() and kind == "refresh" and J.tab == 1 then J.RenderList(); J.RenderDetail() end end)
end

function J.Tab(i)
    J.tab = i
    for k, b in ipairs(win.tabs) do
        b.line:SetShown(k == i); b.t:SetTextColor(T.hex(k == i and "#FFF3D6" or "#A8987A"))
    end
    local quests = i == 1
    win.left:SetShown(quests); win.mid:SetShown(quests and sel ~= nil); win.right:SetShown(quests and sel ~= nil)
    win.soon:SetShown(not quests)
    if not quests then
        if ns.Guides and ns.Guides.Show then win.soon:Hide(); ns.Guides.Show(win, i) else win.soon:SetText(LOC["Bu bölüm sırada: yakında"]) end
    elseif ns.Guides and ns.Guides.Hide then ns.Guides.Hide() end
end

function J.Select(id)
    sel = id
    J.RenderList(); J.RenderDetail()
    win.mid.scroll:SetVerticalScroll(0)
    if not A.Reduced() then A.SlideIn(win.mid.c, 16, 0, 0.22, 0) end
end

function J.Toggle(id)
    -- yeni olusturulan cerceve varsayilan olarak gorunur: ilk tikta "acik" sanip kapatmasin
    if not win then Build(); win:Hide() end
    if win:IsShown() and not id then win:Hide() return end
    win:Show(); win:PlayOpen()
    local lvl = UnitLevel("player")
    win.sub:SetText(("%s · " .. ns.Class.name .. LOC[" · seviye %d · kayıtta %d görev"]):format(UnitName("player"), lvl, #L.order))
    sel = id or sel or ns.char.pin or L.order[1]
    J.Tab(1)
    J.RenderList(); J.RenderDetail()
end
