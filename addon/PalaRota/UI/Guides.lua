local _, ns = ...
local LOC = ns.L
-- Rehberler (Gorev Defteri sekmeleri): 2 Rehberler (Esya / Zindan / Sinif) · 3 Bolge plani · 4 Zindanlar.
-- Esya rehberi: yuva cipleri (+ Ozet), Ret/Holy, seviyeye gore yuva basina en iyi 5 alternatif (Gorev / Zindan / Elit).

local GU = {}
ns.Guides = GU
local T, M, A, W = ns.Theme, ns.Media, ns.Anim, ns.W
local G = ns.Gear

local page, host, slotKey, picked = nil, nil, "summary", nil
-- Elle yazilmis Turkce notlar (T0.5, Sv 60 verisi): yalniz Turkce arayuzde; diger dillerde oyunun gorev hedefi gosterilir
local function TrNote(s) if s and ns.IsTR() then return s end return nil end
local bv, ShowB                      -- liste+ayrinti gorunumu (asagida)

local KIND = ns.LT{ q = { LOC["Görev"], "gold" }, d = { LOC["Zindan"], "xp" }, e = { LOC["Elit"], "warn" } }

local function Pct(g)
    if not g then return "—", "#A8987A" end
    local p = math.floor(g * 100 + (g >= 0 and 0.5 or -0.5))
    if p > 0 then return ("+%%%d"):format(p), "#8BE7A4" elseif p < 0 then return ("−%%%d"):format(-p), "#F7988D" end
    return "=", "#A8987A"
end

local function Row(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(46)
    r.edge = W.Round(r, 6, "BACKGROUND", 1); r.edge:SetAllPoints(); W.Color(r.edge, "#F5C461", 0.1)
    r.fill = W.Round(r, 6, "BACKGROUND", 2); r.fill:SetPoint("TOPLEFT", 1, -1); r.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(r.fill, "#1A1611", 1)
    r.icon = W.Tex(r, nil, "ARTWORK", 1); r.icon:SetSize(30, 30); r.icon:SetPoint("LEFT", 8, 0)
    r.name = T.Text(r, "rowName"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1); r.name:SetWidth(200)
    r.sub = T.Text(r, "small", "textMute"); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetWidth(200)
    r.kind = W.Chip(r, "", "gold"); r.kind:SetPoint("LEFT", 250, 0)
    r.where = T.Text(r, "small", "place"); r.where:SetPoint("LEFT", 320, 0); r.where:SetWidth(210); r.where:SetWordWrap(true)
    r.req = T.Text(r, "rowMeta", "textDim"); r.req:SetPoint("LEFT", 540, 0)
    r.gain = T.Text(r, "rowMeta"); r.gain:SetPoint("RIGHT", -12, 0)
    r:SetScript("OnEnter", function(self)
        W.Color(self.edge, "#F5C461", 0.5)
        if self.itemId then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.itemId); GameTooltip:Show() end
    end)
    r:SetScript("OnLeave", function(self) W.Color(self.edge, "#F5C461", self.sel and 0.6 or 0.1); GameTooltip:Hide() end)
    return r
end

local function Build(win)
    page = CreateFrame("Frame", nil, win)
    page:SetPoint("TOPLEFT", 14, -92); page:SetPoint("BOTTOMRIGHT", -14, 14)
    -- alt sekmeler
    page.sub = {}
    local sx = 0
    for i, name in ipairs({ LOC["Eşya rehberi"], LOC["Zindan rehberi"], LOC["Sınıf rehberi"], LOC["Hyjal"], LOC["T0.5 Seti"], LOC["Paladin 60"] }) do
        local c = W.Chip(page, name, i == 1 and "gold" or "mute"); c:SetPoint("TOPLEFT", sx, 0)
        c:EnableMouse(true); c:SetScript("OnMouseUp", function() GU.Sub(i) end)
        page.sub[i] = c; sx = sx + c:GetWidth() + 8
    end
    -- Paladin 60 yalniz paladinde (diger siniflarda bu veri yok; sahte veri gosterme)
    if ns.Class.token ~= "PALADIN" and page.sub[6] then page.sub[6]:Hide() end
    -- spec secici
    page.specRet = W.Chip(page, "Ret", "gold"); page.specRet:SetPoint("TOPRIGHT", -60, 0); page.specRet:EnableMouse(true)
    page.specHoly = W.Chip(page, "Holy", "mute"); page.specHoly:SetPoint("LEFT", page.specRet, "RIGHT", 6, 0); page.specHoly:EnableMouse(true)
    -- sinifin yollari (paladin: Ret / Holy); tek yollu sinifta ikinci cip gizli
    page.specRet:SetScript("OnMouseUp", function() local s = G.SpecPair(); if s then G.SetSpec(s.key) end; GU.Render() end)
    page.specHoly:SetScript("OnMouseUp", function() local _, s = G.SpecPair(); if s then G.SetSpec(s.key) end; GU.Render() end)
    -- yuva cipleri
    page.slots = {}
    local x = 0
    local all = { { key = "summary", label = LOC["Özet"] } }
    for _, s in ipairs(G.SLOTS) do all[#all + 1] = s end
    for _, s in ipairs(all) do
        local c = W.Chip(page, s.label, "mute"); c:SetPoint("TOPLEFT", x, -30)
        c:EnableMouse(true); c:SetScript("OnMouseUp", function() slotKey = s.key; picked = nil; GU.Render() end)
        c.key, c.label = s.key, s.label; page.slots[#page.slots + 1] = c
        x = x + c:GetWidth() + 5
    end
    page.title = W.Ornament(page, ""); page.title:SetPoint("TOPLEFT", 0, -60); page.title:SetPoint("RIGHT", page, "RIGHT", -290, 0)
    -- liste kaydirilir (Ozet 14 yuvaya kadar satir verebilir; pencereden tasmasin)
    local sc = CreateFrame("ScrollFrame", nil, page)
    sc:SetPoint("TOPLEFT", 0, -82); sc:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -290, 0)
    sc:SetClipsChildren(true)
    page.list = CreateFrame("Frame", nil, sc); page.list:SetSize(500, 10)
    sc:SetScrollChild(page.list)
    sc:SetScript("OnSizeChanged", function(s, w) if w and w > 0 then page.list:SetWidth(w) end end)
    sc:EnableMouseWheel(true)
    sc:SetScript("OnMouseWheel", function(s, delta)
        local max = math.max(0, page.list:GetHeight() - s:GetHeight())
        s:SetVerticalScroll(math.min(max, math.max(0, s:GetVerticalScroll() - delta * 52)))
    end)
    page.scroll = sc
    page.rows = {}
    page.empty = T.Text(page.list, "body", "textMute"); page.empty:SetPoint("TOP", 0, -40); page.empty:SetWordWrap(true); page.empty:SetWidth(500)
    -- sag: secili
    local d = CreateFrame("Frame", nil, page)
    d:SetPoint("TOPRIGHT", 0, -60); d:SetPoint("BOTTOMRIGHT"); d:SetWidth(276)
    d.bg = W.Round(d, 6, "BACKGROUND", 1); d.bg:SetAllPoints(); W.Color(d.bg, "#100E0B", 0.55)
    d.head = W.Ornament(d, LOC["Seçili · en iyi seçim"]); d.head:SetPoint("TOPLEFT", 10, -10); d.head:SetPoint("RIGHT", -10, 0)
    d.icon = W.Tex(d, nil, "ARTWORK", 1); d.icon:SetSize(52, 52); d.icon:SetPoint("TOP", 0, -36)
    d.glow = W.Tex(d, M.fx.glow_gold, "BACKGROUND", 2, "ADD"); d.glow:SetSize(130, 130); d.glow:SetPoint("CENTER", d.icon, "CENTER"); W.Color(d.glow, "#F5C461", 0.35)
    d.name = T.Text(d, "nowTitle"); d.name:SetPoint("TOP", d.icon, "BOTTOM", 0, -8); d.name:SetWidth(250); d.name:SetJustifyH("CENTER")
    d.gain = W.Chip(d, "", "ok"); d.gain:SetPoint("TOP", d.name, "BOTTOM", 0, -6)
    d.how = W.Ornament(d, LOC["Nasıl alınır"]); d.how:SetPoint("TOPLEFT", 10, -150); d.how:SetPoint("RIGHT", -10, 0)
    d.steps = T.Text(d, "body", "textDim"); d.steps:SetPoint("TOPLEFT", 14, -172); d.steps:SetWidth(248); d.steps:SetWordWrap(true); d.steps:SetJustifyV("TOP")
    d.btnMap = W.GoldButton(d, LOC["Haritada göster"]); d.btnMap:SetPoint("BOTTOMLEFT", 12, 12); d.btnMap:SetPoint("BOTTOMRIGHT", -12, 12)
    page.detail = d
    -- diger sekmeler icin
    page.soon = T.Text(page, "panelTitle", "textMute"); page.soon:SetPoint("CENTER", 0, -20)
    page:Hide()
    G.OnLoaded(function()
        if not page:IsShown() then return end
        if bv and bv:IsShown() then if bv.cur then pcall(ShowB, bv.cur) end else GU.Render() end
    end)
end

local function Steps(e, src)
    if src.kind == "q" then
        local lines = {}
        lines[#lines + 1] = (LOC["1. |cffffe08a%s|r görevini al (Sv %s)."]):format(src.name, src.level or "?")
        if src.npc then lines[#lines + 1] = (LOC["2. Veren: |cff94c9ff%s|r%s."]):format(src.npc, src.zone and (" · " .. src.zone) or "") end
        lines[#lines + 1] = (LOC["%d. Görevi tamamla, ödül olarak bu eşyayı seç."]):format(#lines + 1)
        return table.concat(lines, "\n")
    end
    local lines = {}
    if src.kind == "d" then lines[#lines + 1] = (LOC["1. |cff94c9ff%s|r zindanına gir (grup)."]):format(src.zone or "?")
    else lines[#lines + 1] = (LOC["1. |cfff5ad85%s|r bölgesine git."]):format(src.zone or "?") end
    lines[#lines + 1] = (LOC["2. |cfff2786b%s|r'ı yen."]):format(src.npc or "?")
    lines[#lines + 1] = LOC["3. Düşme şansı: rastgele; birkaç deneme gerekebilir."]
    return table.concat(lines, "\n")
end

local function ShowDetail(e)
    local d = page.detail
    if not e then d:Hide() return end
    d:Show()
    picked = e
    local r = e.r
    d.icon:SetTexture(r.icon)
    local qr, qg, qb = C_Item.GetItemQualityColor(r.q or 1)
    d.name:SetText(r.name or "?"); d.name:SetTextColor(qr, qg, qb)
    local txt = Pct(e.gain)
    d.gain:Set(txt .. " " .. G.SpecLabel(G.Spec()), e.gain and e.gain > 0 and "ok" or "bad")
    local src = G.Source(e)
    d.steps:SetText(Steps(e, src))
    d.btnMap:SetScript("OnClick", function()
        local targets
        if src.kind == "q" then targets = ns.Engine.GiverTargets(src.quest)
        else
            local n = ns.DB.N[src.npcId]
            local pts = n and ns.Zones.Spawns(n[4])
            targets = pts and { { label = src.npc, kind = "kill", points = pts } }
        end
        if not targets then return end
        ns.MapOverlay.Set(nil, nil, targets)
        local p = ns.Engine.Nearest(targets)
        ns.Journal.PeekMap(p and p.map)
    end)
end

local function FillRow(r, e, label)
    r.itemId = e.r.id
    r.icon:SetTexture(e.r.icon)
    local qr, qg, qb = C_Item.GetItemQualityColor(e.r.q or 1)
    r.name:SetText((e.goal and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t " or "") .. (e.r.name or "?")); r.name:SetTextColor(qr, qg, qb)
    r.sub:SetText((label or "") .. (e.soon and LOC[" · |cffffc876yakında|r"] or ""))
    local src = G.Source(e)
    local k = KIND[src.kind] or KIND.e
    r.kind:Set(k[1], k[2])
    if src.kind == "q" then r.where:SetText(src.name .. (src.zone and (" · " .. src.zone) or ""))
    else r.where:SetText((src.zone or "?") .. " · " .. (src.npc or "?")) end
    r.req:SetText(LOC["Sv "] .. (e.req or "?")); r.req:SetTextColor(T.hex(e.soon and "#FFC876" or "#CCC3B0"))
    local t, c = Pct(e.gain); r.gain:SetText(t); r.gain:SetTextColor(T.hex(c))
    r:SetScript("OnClick", function()
        for _, x in ipairs(page.rows) do x.sel = false; W.Color(x.edge, "#F5C461", 0.1) end
        r.sel = true; W.Color(r.edge, "#F5C461", 0.6)
        ShowDetail(e)
    end)
end

local function RenderInner()
    if not page then return end
    local spec = G.Spec()
    local specs = G.Specs()
    local s1, s2 = G.SpecPair()
    specs = { s1, s2 }
    page.specRet:Set(specs[1].label, spec == specs[1].key and "gold" or "mute")
    page.specRet:SetShown(#specs > 1)
    if specs[2] then page.specHoly:Set(specs[2].label, spec == specs[2].key and "gold" or "mute") end
    page.specHoly:SetShown(specs[2] ~= nil)
    for _, c in ipairs(page.slots) do c:Set(c.label or c.text:GetText(), c.key == slotKey and "gold" or "mute") end
    local x = 0
    for _, c in ipairs(page.slots) do c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -30); x = x + c:GetWidth() + 5 end
    local lvl = UnitLevel("player")
    for _, r in ipairs(page.rows) do r:Hide() end
    local entries, loading = {}, false
    if slotKey == "summary" then
        page.title:Set((LOC["Seviye %d için en iyi yükseltmeler (%s)"]):format(lvl, G.SpecLabel(spec)))
        for _, s in ipairs(G.SLOTS) do
            local list, ld = G.Best(s, spec, lvl, 1)
            loading = loading or ld
            if list[1] and list[1].gain and list[1].gain > 0.01 then entries[#entries + 1] = { e = list[1], label = s.label } end
        end
        table.sort(entries, function(a, b) return a.e.gain > b.e.gain end)
    else
        local slot
        for _, s in ipairs(G.SLOTS) do if s.key == slotKey then slot = s end end
        page.title:Set((LOC["%s · seviye %d–%d için 5 alternatif (%s)"]):format(slot.label, lvl, lvl + 2, G.SpecLabel(spec)))
        local list, ld = G.Best(slot, spec, lvl, 5)
        loading = ld
        local _, eqLink = G.Equipped(slot, spec)
        for i, e in ipairs(list) do entries[#entries + 1] = { e = e, label = (i == 1 and LOC["En iyi"] or (i .. LOC[". alternatif"])) } end
        if eqLink then page.eqLink = eqLink end
    end
    local y = 0
    for i, it in ipairs(entries) do
        local r = page.rows[i] or Row(page.list); page.rows[i] = r
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", page.list, "RIGHT", 0, 0)
        FillRow(r, it.e, it.label)
        r.sel = false; W.Color(r.edge, "#F5C461", 0.1)
        r:Show()
        y = y + 52
    end
    page.list:SetHeight(math.max(10, y))
    page.scroll:SetVerticalScroll(0)
    page.empty:SetShown(#entries == 0)
    page.empty:SetText(loading and LOC["Eşya bilgileri oyundan yükleniyor..."] or LOC["Bu seviyede giydiğinden iyisi bulunamadı. Seviye atladıkça yeni adaylar gelir."])
    ShowDetail(entries[1] and entries[1].e)
    if entries[1] and page.rows[1] then page.rows[1].sel = true; W.Color(page.rows[1].edge, "#F5C461", 0.6) end
end

-- Hata olursa bos ekran yerine sohbete yaz
function GU.Render()
    local ok, err = xpcall(RenderInner, debugstack)
    if not ok then ns.Print(LOC["|cfff2786bHATA (Rehberler):|r "] .. tostring(err):sub(1, 300)) end
end

----------------------------------------------------------------------------------------------------
-- Liste + ayrinti gorunumu (Zindanlar, Sinif rehberi, Bolge plani)
----------------------------------------------------------------------------------------------------
local Z, L = ns.Zones, ns.Log
local LW = 372                       -- sol liste genisligi
local bKind = "dungeons"

local function C(hex, s) return "|cff" .. hex:sub(2) .. tostring(s) .. "|r" end
local function QualHex(q)
    local r, g, b = C_Item.GetItemQualityColor(q or 1)
    return ("#%02x%02x%02x"):format(math.floor((r or 1) * 255), math.floor((g or 1) * 255), math.floor((b or 1) * 255))
end

local DUNGEONS = Z.DUNGEONS
local DUNGEON_SET = {}
for _, d in ipairs(DUNGEONS) do DUNGEON_SET[d[1]] = true end

-- Gorev durumu: done | log | ok | pre (onkosul eksik) | low (seviye) | na
local STATE = ns.LT{
    done = { LOC["tamamlandı"], "#8F8676", "mute" }, log = { LOC["kayıtta"], "#94C9FF", "ok" }, ok = { LOC["alınabilir"], "#FFE08A", "gold" },
    pre = { LOC["önkoşul var"], "#C9B48A", "mute" }, low = { LOC["seviye düşük"], "#F7988D", "warn" }, na = { LOC["alınamaz"], "#6E675C", "mute" },
}
local function QState(qid, lvl)
    local d = ns.DB.Q[qid]
    if L.IsDone(qid) then return "done" end
    if L.quests[qid] then return "log" end
    if not d then return "na" end
    if d[18] and lvl > d[18] then return "na" end
    if (d[3] or 0) > lvl then return "low", d[3] end
    for _, p in ipairs(d[14] or {}) do if not L.IsDone(p) then return "pre", p end end
    if d[13] and #d[13] > 0 then
        local any = false
        for _, p in ipairs(d[13]) do if L.IsDone(p) then any = true break end end
        if not any then return "pre", d[13][1] end
    end
    for _, x in ipairs(d[15] or {}) do if L.IsDone(x) or L.quests[x] then return "na" end end
    return "ok"
end

local function QName(qid) local d = ns.DB.Q[qid]; return d and d[1] or ("#" .. qid) end
local function Giver(qid)
    local db = ns.DB
    local d = db.Q[qid]
    local n = d and ns.OwnNpc(d[5]) and db.N[ns.OwnNpc(d[5])]
    local o = not n and d and d[6] and d[6][1] and db.O[d[6][1]]
    local who = (n and n[1]) or (o and o[1])
    local zone = d and d[16] and d[16] > 0 and Z.AreaName(d[16])
    return who, zone
end

local function QLine(qid, lvl)
    local d = ns.DB.Q[qid]
    local st, extra = QState(qid, lvl)
    local s = STATE[st]
    local tail = s[1]
    if st == "low" then tail = (LOC["Sv %d'de"]):format(extra) elseif st == "pre" then tail = LOC["önce: "] .. QName(extra) end
    local who, zone = Giver(qid)
    local line = ("%s %s  %s"):format(C(st == "done" and "#8F8676" or "#FFE08A", QName(qid)), C("#9E9584", LOC["(Sv "] .. (d and d[2] or "?") .. ")"), C(s[2], tail))
    if who and st ~= "done" then line = line .. "\n    " .. C("#9E9584", LOC["Veren: "]) .. C("#94C9FF", who) .. (zone and C("#9E9584", " · " .. zone) or "") end
    return line, st
end

local ORDER = { log = 1, ok = 2, pre = 3, low = 4, na = 5, done = 6 }

local Entrance = Z.DungeonEntrance

local function BRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(50)
    r.edge = W.Round(r, 6, "BACKGROUND", 1); r.edge:SetAllPoints(); W.Color(r.edge, "#F5C461", 0.1)
    r.fill = W.Round(r, 6, "BACKGROUND", 2); r.fill:SetPoint("TOPLEFT", 1, -1); r.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(r.fill, "#1A1611", 1)
    r.name = T.Text(r, "rowName"); r.name:SetPoint("TOPLEFT", 12, -9); r.name:SetWidth(LW - 130); r.name:SetWordWrap(false)
    r.sub = T.Text(r, "small", "textMute"); r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.sub:SetWidth(LW - 120); r.sub:SetWordWrap(false)
    r.chip = W.Chip(r, "", "gold"); r.chip:SetPoint("TOPRIGHT", -10, -8)
    r.meta = T.Text(r, "small", "textDim"); r.meta:SetPoint("TOPRIGHT", -12, -32); r.meta:SetJustifyH("RIGHT")
    r:SetScript("OnEnter", function(self) W.Color(self.edge, "#F5C461", 0.5) end)
    r:SetScript("OnLeave", function(self) W.Color(self.edge, "#F5C461", self.sel and 0.6 or 0.1) end)
    return r
end

local function BuildB()
    bv = CreateFrame("Frame", nil, page)
    bv.head = W.Ornament(bv, ""); bv.head:SetPoint("TOPLEFT", 0, 0); bv.head:SetWidth(LW)
    local sc = CreateFrame("ScrollFrame", nil, bv)
    sc:SetPoint("TOPLEFT", 0, -22); sc:SetPoint("BOTTOMLEFT", 0, 0); sc:SetWidth(LW)
    bv.list = CreateFrame("Frame", nil, sc); bv.list:SetSize(LW, 10); sc:SetScrollChild(bv.list)
    sc:EnableMouseWheel(true)
    sc:SetScript("OnMouseWheel", function(s, delta)
        local max = math.max(0, bv.list:GetHeight() - s:GetHeight())
        s:SetVerticalScroll(math.min(max, math.max(0, s:GetVerticalScroll() - delta * 56)))
    end)
    bv.scroll = sc
    bv.rows = {}
    bv.empty = T.Text(bv.list, "body", "textMute"); bv.empty:SetPoint("TOP", 0, -30); bv.empty:SetWidth(LW - 20); bv.empty:SetWordWrap(true)
    -- sag: ayrinti
    local d = CreateFrame("Frame", nil, bv)
    d:SetPoint("TOPLEFT", LW + 14, 0); d:SetPoint("BOTTOMRIGHT")
    d.bg = W.Round(d, 6, "BACKGROUND", 1); d.bg:SetAllPoints(); W.Color(d.bg, "#100E0B", 0.55)
    d.title = T.Text(d, "nowTitle"); d.title:SetPoint("TOPLEFT", 16, -14); d.title:SetPoint("RIGHT", -16, 0); d.title:SetJustifyH("LEFT")
    d.chip = W.Chip(d, "", "gold"); d.chip:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -6)
    d.sub = T.Text(d, "small", "textDim"); d.sub:SetPoint("LEFT", d.chip, "RIGHT", 8, 0); d.sub:SetPoint("RIGHT", d, "RIGHT", -16, 0); d.sub:SetJustifyH("LEFT")
    d.line = W.Tex(d, M.WHITE, "ARTWORK", 1); d.line:SetHeight(1); d.line:SetPoint("TOPLEFT", 14, -62); d.line:SetPoint("TOPRIGHT", -14, -62)
    W.Gradient(d.line, "HORIZONTAL", "#F5C461", 0.45, "#F5C461", 0)
    local ds = CreateFrame("ScrollFrame", nil, d)
    ds:SetPoint("TOPLEFT", 16, -70); ds:SetPoint("BOTTOMRIGHT", -12, 50)
    d.c = CreateFrame("Frame", nil, ds); d.c:SetSize(380, 10); ds:SetScrollChild(d.c)
    ds:SetScript("OnSizeChanged", function(s, w) if w and w > 0 then d.c:SetWidth(w); d.body:SetWidth(w - 6) end end)
    ds:EnableMouseWheel(true)
    ds:SetScript("OnMouseWheel", function(s, delta)
        local max = math.max(0, d.c:GetHeight() - s:GetHeight())
        s:SetVerticalScroll(math.min(max, math.max(0, s:GetVerticalScroll() - delta * 40)))
    end)
    d.scroll = ds
    d.body = T.Text(d.c, "body", "textDim"); d.body:SetPoint("TOPLEFT", 0, 0); d.body:SetWidth(374)
    d.body:SetJustifyH("LEFT"); d.body:SetJustifyV("TOP"); d.body:SetWordWrap(true); d.body:SetSpacing(4)
    d.btn = W.GoldButton(d, LOC["Haritada göster"]); d.btn:SetPoint("BOTTOMLEFT", 14, 12); d.btn:SetPoint("BOTTOMRIGHT", -14, 12)
    bv.detail = d
end

local function ShowOnMap(targets)
    if not targets or #targets == 0 then return end
    -- ayni NPC birden cok gorev veriyorsa tek igne
    local seen, uniq = {}, {}
    for _, t in ipairs(targets) do
        local k = (t.label or "") .. ":" .. tostring(t.npc or "")
        if not seen[k] then seen[k] = true; uniq[#uniq + 1] = t end
    end
    ns.MapOverlay.Set(nil, nil, uniq)
    local p = ns.Engine.Nearest(uniq)
    ns.Journal.PeekMap(p and p.map)
end

-- Ikon tablosu (set parcalari, gereken esyalar): grid = { { label, color, note, cells = { {id, sub, have} } } }
-- Hucre: ikon (kalite cercevesi) + ✓ (sende) + alt yazi; uzerine gelince item tooltip'i, Shift+tik sohbete link.
local CELL_H, LABEL_W = 62, 74
local function GridCell(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(40, CELL_H)
    c.border = W.Round(c, 5, "BACKGROUND", 1); c.border:SetSize(34, 34); c.border:SetPoint("TOP", 0, 0)
    c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(30, 30); c.icon:SetPoint("CENTER", c.border, "CENTER")
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.check = T.Text(c, "rowName", "#8BE7A4"); c.check:SetPoint("TOPRIGHT", c.border, "TOPRIGHT", 4, 4); c.check:SetText("✓")
    c.sub = T.Text(c, "small", "textMute"); c.sub:SetPoint("TOP", c.border, "BOTTOM", 0, -3)
    c.sub:SetJustifyH("CENTER"); c.sub:SetWordWrap(true); c.sub:SetMaxLines(2)
    c:SetScript("OnEnter", function(self)
        if not self.id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(self.id)
        if self.tip then GameTooltip:AddLine(self.tip, 0.94, 0.79, 0.52, true) end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c:SetScript("OnClick", function(self)
        if self.id and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            local _, link = C_Item.GetItemInfo(self.id)
            if link then ChatEdit_InsertLink(link) end
        end
    end)
    return c
end

local function RenderGrid(d, grid, top)
    d.gridRows = d.gridRows or {}
    for _, r in ipairs(d.gridRows) do r:Hide() end
    if not grid then return 0 end
    local w = math.max(300, d.c:GetWidth())
    local y = 0
    for i, row in ipairs(grid) do
        local r = d.gridRows[i]
        if not r then
            r = CreateFrame("Frame", nil, d.c)
            r.label = T.Text(r, "label", "goldLabel"); r.label:SetPoint("TOPLEFT", 0, -4); r.label:SetWidth(LABEL_W - 6)
            r.label:SetJustifyH("LEFT"); r.label:SetWordWrap(true)
            r.note = T.Text(r, "small", "textDim"); r.note:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -3); r.note:SetWidth(LABEL_W - 6)
            r.note:SetJustifyH("LEFT"); r.note:SetWordWrap(true)
            r.cells = {}
            d.gridRows[i] = r
        end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -(top + y)); r:SetSize(w, CELL_H)
        r.label:SetText(row.label or ""); r.label:SetTextColor(T.hex(row.color or "#E9C984"))
        r.note:SetText(row.note or "")
        local n = math.max(1, #row.cells)
        local cw = math.min(60, (w - LABEL_W) / math.max(n, 8))
        for _, c in ipairs(r.cells) do c:Hide() end
        for j, cell in ipairs(row.cells) do
            local c = r.cells[j] or GridCell(r); r.cells[j] = c
            c:ClearAllPoints(); c:SetPoint("TOPLEFT", LABEL_W + (j - 1) * cw, 0); c:SetWidth(cw)
            c.sub:SetWidth(cw - 2)
            c.id, c.tip = cell.id, cell.tip
            c.icon:SetTexture((C_Item.GetItemIconByID and C_Item.GetItemIconByID(cell.id)) or 134400)
            local q = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(cell.id)
            local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 3]
            if qc then c.border:SetVertexColor(qc.r, qc.g, qc.b, 0.9) else W.Color(c.border, "#0070DD") end
            c.check:SetShown(cell.have and true or false)
            c.icon:SetDesaturated(cell.dim and true or false)
            c.sub:SetText(cell.sub or "")
            c:Show()
        end
        r:Show()
        y = y + CELL_H + 6
    end
    return y
end

function ShowB(e)
    local d = bv.detail
    bv.cur = e
    if not e then d:Hide() return end
    d:Show()
    local info = e.detail()
    d.title:SetText(info.title or ""); d.title:SetTextColor(T.hex(info.titleColor or "#FFF3D6"))
    d.chip:Set(info.chip or "", info.chipStyle or "gold"); d.chip:SetShown(info.chip ~= nil)
    d.sub:SetText(info.sub or "")
    local gh = RenderGrid(d, info.grid, 0)
    d.body:ClearAllPoints(); d.body:SetPoint("TOPLEFT", 0, -(gh > 0 and gh + 6 or 0))
    d.body:SetText(info.body or "")
    d.c:SetHeight(math.max(10, gh + d.body:GetStringHeight() + 18))
    d.scroll:SetVerticalScroll(0)
    d.btn.text:SetText(info.btn or LOC["Haritada göster"])
    d.btn:SetShown(info.targets ~= nil)
    d.btn:SetScript("OnClick", function()
        ShowOnMap(info.targets)
        -- yon oku, SIMDI karti ve TinuMap de ayni hedefe doner
        local api = _G.TinuQuest_API
        if not api then return end
        local ok = info.quest and api.Goto({ quest = info.quest, title = info.title })
        if not ok and info.targets then
            local p, t = ns.Engine.Nearest(info.targets)
            if p then api.Goto({ map = p.map, x = p.x, y = p.y, label = (t and t.label) or info.title, title = info.title }) end
        end
    end)
end

-- Saglayicilar: { name, color, sub, chip, chipStyle, meta, detail() }
local P = {}

function P.dungeons()
    local lvl = UnitLevel("player")
    local spec = G.Spec()
    local out = {}
    for _, D in ipairs(DUNGEONS) do
        local area = D[1]
        local name = Z.AreaName(area) or D[2]
        local fit = (lvl >= D[3] - 2 and lvl <= D[4]) and 1 or (lvl < D[3] - 2 and 2 or 3)
        local qs = ns.DB.DQ and ns.DB.DQ[area] or {}
        local nOpen = 0
        for _, q in ipairs(qs) do local st = QState(q, lvl); if st == "ok" or st == "log" then nOpen = nOpen + 1 end end
        local ez = Z.AreaName(D[5]) or "?"
        out[#out + 1] = {
            sort = fit * 100 + (fit == 3 and (60 - D[4]) or D[3]),
            name = name, color = fit == 1 and "#FFF3D6" or (fit == 2 and "#C9B48A" or "#8F8676"),
            sub = (LOC["Sv %d–%d · giriş: %s"]):format(D[3], D[4], ez),
            chip = fit == 1 and LOC["Uygun"] or (fit == 2 and (LOC["Sv "] .. (D[3] - 2) .. "+") or LOC["Geçti"]),
            chipStyle = fit == 1 and "ok" or (fit == 2 and "warn" or "mute"),
            meta = nOpen > 0 and (nOpen .. LOC[" görev"]) or "",
            detail = function()
                local ent = Entrance(D)
                local lines = {}
                local dist = ent.map and Z.DistanceTo(ent.map, ent.x, ent.y)
                lines[#lines + 1] = C("#E9C984", LOC["GİRİŞ"]) .. "\n" .. C("#F5AD85", ez) .. (" (%d, %d)"):format(ent.x * 100 + 0.5, ent.y * 100 + 0.5)
                    .. (dist and C("#9E9584", (" · ~%d yd"):format(dist)) or "") .. (ent.approx and C("#9E9584", LOC[" · yaklaşık"]) or "")
                -- gorevler
                local ql = {}
                for _, q in ipairs(qs) do local l, st = QLine(q, lvl); ql[#ql + 1] = { l = l, o = ORDER[st] or 9, lv = (ns.DB.Q[q] or {})[2] or 0 } end
                table.sort(ql, function(a, b) if a.o ~= b.o then return a.o < b.o end return a.lv < b.lv end)
                lines[#lines + 1] = "\n" .. C("#E9C984", (LOC["GÖREVLER (%d)"]):format(#ql))
                if #ql == 0 then lines[#lines + 1] = C("#9E9584", LOC["Bu zindan için kayıtlı görev yok."]) end
                for _, x in ipairs(ql) do lines[#lines + 1] = x.l end
                -- hedef parca (Sul'thraze gibi)
                for _, gl in ipairs(G.GoalDungeonNote and G.GoalDungeonNote(area) or {}) do lines[#lines + 1] = "\n" .. gl end
                -- ganimet
                local loot, loading = G.Loot(area, spec, 60)
                lines[#lines + 1] = "\n" .. C("#E9C984", (LOC["%s İÇİN GANİMET (%s)"]):format(ns.Class.upper, G.SpecLabel(spec)))
                if #loot == 0 then lines[#lines + 1] = C("#9E9584", loading and LOC["Eşya bilgileri yükleniyor..."] or LOC["Uygun düşüş bulunamadı."]) end
                local bosses, seen = {}, {}
                for i, l in ipairs(loot) do
                    if i <= 8 then
                        local t, col = Pct(l.gain)
                        lines[#lines + 1] = ("%s  %s  %s"):format(C(QualHex(l.r.q), l.r.name or "?"), C("#9E9584", (l.npc or "?") .. LOC[" · Sv "] .. (l.req or "?")), C(col, t))
                    end
                    if l.npc and not seen[l.npc] then seen[l.npc] = true; bosses[#bosses + 1] = l.npc end
                end
                if #bosses > 0 then lines[#lines + 1] = "\n" .. C("#E9C984", "BOSSLAR") .. "\n" .. C("#F2786B", table.concat(bosses, " · ")) end
                return {
                    title = name, chip = (LOC["Sv %d–%d"]):format(D[3], D[4]), chipStyle = fit == 1 and "ok" or "mute",
                    sub = ez .. (dist and (" · ~%d yd"):format(dist) or ""),
                    body = table.concat(lines, "\n"), btn = LOC["Girişi haritada göster"],
                    targets = ent.map and { { label = name .. LOC[" girişi"], kind = "goto", points = { { map = ent.map, x = ent.x, y = ent.y, r = 0.012, n = 1, area = D[5] } } } } or nil,
                }
            end,
        }
    end
    table.sort(out, function(a, b) return a.sort < b.sort end)
    return out, (LOC["Zindanlar · seviye %d"]):format(lvl)
end

function P.class()
    local lvl = UnitLevel("player")
    local _, _, rid = UnitRace("player")
    local rbit = rid and 2 ^ (rid - 1) or 0
    local out, seen = {}, {}
    for _, c in ipairs(ns.DB.C or {}) do
        local qid, races = c[1], c[2]
        local d = ns.DB.Q[qid]
        local mine = races == 0 or rbit == 0 or math.floor(races / rbit) % 2 == 1
        if d and mine then
            local key = d[1] .. ":" .. (d[2] or 0)
            if not seen[key] or L.quests[qid] or L.IsDone(qid) then
                seen[key] = true
                local st, extra = QState(qid, lvl)
                local s = STATE[st]
                local who, zone = Giver(qid)
                out[#out + 1] = {
                    sort = (d[2] or 0) * 100000 + qid,
                    key = key,
                    name = d[1], color = st == "done" and "#8F8676" or "#FFE08A",
                    sub = (LOC["Sv %s · %s"]):format(d[2] or "?", who or zone or "?"),
                    chip = s[1], chipStyle = s[3],
                    meta = st == "low" and (LOC["Sv "] .. extra) or "",
                    detail = function()
                        local lines = {}
                        if who then lines[#lines + 1] = C("#E9C984", LOC["VEREN"]) .. "\n" .. C("#94C9FF", who) .. (zone and C("#9E9584", " · " .. zone) or "") end
                        local en = ns.OwnNpc(d[8]) and ns.DB.N[ns.OwnNpc(d[8])]
                        if en then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["TESLİM"]) .. "\n" .. C("#94C9FF", en[1]) end
                        if d[19] then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["HEDEF"]) .. "\n" .. d[19] end
                        local pre = {}
                        for _, p in ipairs(d[14] or {}) do pre[#pre + 1] = p end
                        for _, p in ipairs(d[13] or {}) do pre[#pre + 1] = p end
                        if #pre > 0 then
                            lines[#lines + 1] = "\n" .. C("#E9C984", LOC["ÖNKOŞUL"])
                            for _, p in ipairs(pre) do lines[#lines + 1] = QName(p) .. "  " .. C(L.IsDone(p) and "#8BE7A4" or "#F7988D", L.IsDone(p) and LOC["tamam"] or LOC["yapılmadı"]) end
                        end
                        if d[17] and ns.DB.Q[d[17]] then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["ZİNCİRDE SONRAKİ"]) .. "\n" .. QName(d[17]) end
                        local targets
                        if st == "log" then
                            local q = L.quests[qid]
                            targets = (q and q.complete) and ns.Engine.TurnInTargets(qid) or nil
                        else
                            targets = ns.Engine.GiverTargets(qid)
                        end
                        return {
                            title = d[1], titleColor = "#FFE08A", chip = s[1], chipStyle = s[3],
                            sub = (LOC["Görev Sv %s · şart Sv %s"]):format(d[2] or "?", d[3] or "?"),
                            body = table.concat(lines, "\n"), btn = st == "log" and LOC["Teslim yerini göster"] or LOC["Vereni haritada göster"],
                            targets = targets,
                        }
                    end,
                }
            end
        end
    end
    -- ayni ad + seviye: kayitta/yapilmis olan kalsin
    local final, byKey = {}, {}
    table.sort(out, function(a, b) return a.sort < b.sort end)
    for _, e in ipairs(out) do
        local prev = byKey[e.key]
        if not prev then byKey[e.key] = e; final[#final + 1] = e
        elseif e.chip ~= STATE.ok[1] and prev.chip == STATE.ok[1] then
            for i, x in ipairs(final) do if x == prev then final[i] = e end end
            byKey[e.key] = e
        end
    end
    return final, ns.Class.name .. LOC[" sınıf görevleri · ırkına göre"]
end

function P.zones()
    local lvl = UnitLevel("player")
    local pm = Z.Player()
    local agg = {}
    for qid, d in pairs(ns.DB.Q) do
        local zone = d[16]
        if zone and zone > 0 and not DUNGEON_SET[zone] and not Z.Dungeon(zone) then
            local st = QState(qid, lvl)
            local lv = d[2] or lvl
            if (st == "ok" and lv >= lvl - 5 and lv <= lvl + 3) or st == "log" then
                local a = agg[zone]
                if not a then a = { zone = zone, ok = {}, log = {}, min = lv, max = lv, xp = 0 }; agg[zone] = a end
                table.insert(st == "log" and a.log or a.ok, qid)
                a.min = math.min(a.min, lv); a.max = math.max(a.max, lv)
                local xp = (st == "log" and L.quests[qid] and L.quests[qid].xp) or L.EstimateXP(qid, lv)
                a.xp = a.xp + (xp or 0)
            end
        end
    end
    local out = {}
    for zone, a in pairs(agg) do
        local name = (zone > 0 and Z.AreaName(zone)) or ("#" .. zone)
        local pseudo = Z.IsPseudoZone(zone, zone > 0 and Z.AreaName(zone) or nil)
        local here = not pseudo and pm and Z.MapForArea(zone) == pm
        out[#out + 1] = {
            pseudo = pseudo,
            sort = -(#a.ok + #a.log * 0.6 + (here and 0.5 or 0)),
            name = name, color = pseudo and "#A8987A" or (here and "#8BE7A4" or "#FFF3D6"),
            sub = (pseudo and LOC["Bölge dışı · "] or "") .. (here and LOC["Buradasın · "] or "") .. (LOC["Sv %d–%d · kayıtta %d"]):format(a.min, a.max, #a.log),
            chip = #a.ok .. LOC[" yeni"], chipStyle = #a.ok > 0 and "gold" or "mute",
            meta = a.xp > 0 and (LOC["~%d xp"]):format(a.xp) or "",
            detail = function()
                local lines = {}
                local function block(title, list)
                    if #list == 0 then return end
                    table.sort(list, function(x, y) return ((ns.DB.Q[x] or {})[2] or 0) < ((ns.DB.Q[y] or {})[2] or 0) end)
                    lines[#lines + 1] = (#lines > 0 and "\n" or "") .. C("#E9C984", title .. " (" .. #list .. ")")
                    for _, q in ipairs(list) do lines[#lines + 1] = (QLine(q, lvl)) end
                end
                block("KAYITTA", a.log)
                block(LOC["ALINABİLİR"], a.ok)
                local targets = {}
                for _, q in ipairs(a.ok) do
                    for _, t in ipairs(ns.Engine.GiverTargets(q) or {}) do if #targets < 24 then targets[#targets + 1] = t end end
                end
                return {
                    title = name, chip = #a.ok .. LOC[" yeni görev"], chipStyle = "gold",
                    sub = (LOC["kayıtta %d · Sv %d–%d%s"]):format(#a.log, a.min, a.max, a.xp > 0 and (LOC[" · ~%d xp"]):format(a.xp) or ""),
                    body = table.concat(lines, "\n"), btn = LOC["Görev verenleri haritada göster"],
                    targets = #targets > 0 and targets or nil,
                }
            end,
        }
    end
    -- cografi bolgeler once; Crafting / sinif / meslek gibi sahte bolgeler en altta ayri grup
    local geo, extra = {}, {}
    for _, e in ipairs(out) do table.insert(e.pseudo and extra or geo, e) end
    table.sort(geo, function(a, b) return a.sort < b.sort end)
    table.sort(extra, function(a, b) return a.sort < b.sort end)
    while #geo > 18 do table.remove(geo) end
    for i = 1, math.min(4, #extra) do geo[#geo + 1] = extra[i] end
    return geo, (LOC["Seviye %d için bölge planı"]):format(lvl)
end

-- Hyjal (Forever 1.60.1, Sv 55-60): giris, baslangic gorevleri, bolgedeki gorev merkezleri
local HYJAL, WINTERSPRING = 616, 618
-- disaridan Hyjal'e yollayan gorevler (veren Hyjal disinda)
local HY_BREAD = { 92859, 92842, 92020, 91952, 91877, 91882, 92009, 93269 }
local hyCache

local function InHyjal(nid)
    local n = ns.DB.N[nid]
    return n and (n[5] == HYJAL or (n[4] and n[4]:find("^" .. HYJAL .. ":") ~= nil) or (n[4] and n[4]:find(";" .. HYJAL .. ":") ~= nil))
end

local function HyjalHubs()
    if hyCache then return hyCache end
    local hubs, byNpc = {}, {}
    for qid, d in pairs(ns.DB.Q) do
        local g = ns.OwnNpc(d[5])
        if g and InHyjal(g) then
            local h = byNpc[g]
            if not h then h = { npc = g, quests = {} }; byNpc[g] = h; hubs[#hubs + 1] = h end
            h.quests[#h.quests + 1] = qid
        end
    end
    for _, h in ipairs(hubs) do
        table.sort(h.quests, function(a, b) return (ns.DB.Q[a][2] or 0) < (ns.DB.Q[b][2] or 0) end)
        h.lo, h.hi = 99, 0
        for _, q in ipairs(h.quests) do
            local ql = ns.DB.Q[q][2]
            if ql and ql > 0 then h.lo = math.min(h.lo, ql); h.hi = math.max(h.hi, ql) end
        end
        if h.lo == 99 then h.lo, h.hi = 55, 60 end
    end
    table.sort(hubs, function(a, b) if a.lo ~= b.lo then return a.lo < b.lo end return #a.quests > #b.quests end)
    hyCache = hubs
    return hubs
end

function P.hyjal()
    local lvl = UnitLevel("player")
    local out = {}
    -- 1) giris
    local wmap = Z.MapForArea(WINTERSPRING)
    out[#out + 1] = {
        name = LOC["Hyjal'e nasıl gidilir"], color = "#FFE08A",
        sub = LOC["Winterspring'in güneyi · Darkwhisper Gorge"], chip = lvl >= 55 and LOC["açık"] or (LOC["Sv 55"]), chipStyle = lvl >= 55 and "ok" or "warn",
        detail = function()
            local lines = {
                C("#E9C984", LOC["BÖLGE"]) .. LOC["\nMount Hyjal · Forever'a özel yeni bölge · görevler Sv 55–60, elitler ve zindanlar 60."],
                "\n" .. C("#E9C984", "YOL") .. LOC["\n1. Everlook'a uç (Winterspring). Uçuş noktası açık değilse Felwood'un kuzeyinden Timbermaw Hold tünelinden geç."],
                LOC["2. Everlook'ta Evie Whirlbrew'dan (60.8, 37.8) 'Shroud of the Winter Wilds' görevini al: 5 Winterspring Chimaera Fur + 5 Owl Feather. Ödül 3 Potion of Winterspring Shrouding (10 dk, yaratıklar seni zor fark eder, sadece Winterspring'de çalışır)."],
                LOC["3. Winterspring'in en güneyine in: Darkwhisper Gorge (haritada yaklaşık 50, 83). Geçitte 58-60 elit iblisler var: girmeden iksiri iç, kimseye bulaşmadan geç."],
                LOC["4. Geçidin sonundaki tünel Tainted Foothills'e çıkar. İlk iş oradaki uçuş noktasını aç (Hyjal 55.1, 82.5); bir daha geçitten yürümezsin. Üstte ikinci uçuş noktası: Summit of Eternity (68.6, 44.1)."],
                "\n" .. C("#E9C984", LOC["ÖNERİ"]) .. LOC["\nGörevler 54'te açılıyor ama oyuncular 55-57 arası girmeyi öneriyor; yolu kesen elitler yüzünden 57+ daha rahat. Başlangıç görevlerinden birini alıp git."],
                "\n" .. C("#E9C984", LOC["ZİNDANLAR"]) .. LOC["\nBarrow Deeps (10 kişi) · Hyjal Summit (20 kişi) · ikisi de 60."],
                "\n" .. C("#9E9584", LOC["Konum Darkwhisper Gorge'un klasik girişine göre yaklaşık; oyunda farklıysa haber ver."]),
            }
            return {
                title = "Mount Hyjal", titleColor = "#FFE08A", chip = LOC["Sv 55–60"], chipStyle = "gold",
                sub = LOC["Giriş: Winterspring · Darkwhisper Gorge"],
                body = table.concat(lines, "\n"), btn = LOC["Girişi haritada göster"],
                targets = wmap and { { label = LOC["Hyjal girişi (Darkwhisper Gorge)"], kind = "goto", points = { { map = wmap, x = 0.50, y = 0.83, r = 0.02, n = 1, area = WINTERSPRING } } } } or nil,
            }
        end,
    }
    -- 2) baslangic gorevleri
    for _, qid in ipairs(HY_BREAD) do
        local d = ns.DB.Q[qid]
        if d then
            local st = QState(qid, lvl)
            local s = STATE[st]
            local who = Giver(qid)
            local n = ns.OwnNpc(d[5]) and ns.DB.N[ns.OwnNpc(d[5])]
            local zone = n and Z.AreaName(n[5])
            out[#out + 1] = {
                name = LOC["Başlangıç: "] .. d[1], color = st == "done" and "#8F8676" or "#94C9FF",
                sub = (LOC["Sv %s · %s%s"]):format(d[2] or "?", who or "?", zone and (" · " .. zone) or ""),
                chip = s[1], chipStyle = s[3],
                detail = function()
                    local lines = {}
                    lines[#lines + 1] = C("#E9C984", LOC["VEREN"]) .. "\n" .. C("#94C9FF", who or "?") .. (zone and C("#9E9584", " · " .. zone) or "")
                    if d[19] then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["HEDEF"]) .. "\n" .. d[19] end
                    lines[#lines + 1] = "\n" .. C("#9E9584", LOC["Bu görev seni Hyjal'deki ilk görev vericiye yollar. Hepsini yapman gerekmez, sana en yakın olanı al."])
                    return {
                        title = d[1], titleColor = "#94C9FF", chip = s[1], chipStyle = s[3],
                        sub = (LOC["Görev Sv %s · Hyjal başlangıcı"]):format(d[2] or "?"),
                        body = table.concat(lines, "\n"), btn = LOC["Vereni haritada göster"],
                        targets = ns.Engine.GiverTargets(qid),
                    }
                end,
            }
        end
    end
    -- 3) Hyjal icindeki gorev merkezleri (ayni NPC'nin verdikleri)
    local total, done = 0, 0
    for _, h in ipairs(HyjalHubs()) do
        local n = ns.DB.N[h.npc]
        local ok, hd = 0, 0
        for _, q in ipairs(h.quests) do
            local st = QState(q, lvl)
            if st == "ok" then ok = ok + 1 elseif st == "done" then hd = hd + 1 end
        end
        total, done = total + #h.quests, done + hd
        out[#out + 1] = {
            name = n and n[1] or ("#" .. h.npc), color = hd == #h.quests and "#8F8676" or "#FFF3D6",
            sub = (LOC["%d görev · Sv %d–%d%s"]):format(#h.quests, h.lo, h.hi, hd > 0 and (" · " .. hd .. LOC[" yapıldı"]) or ""),
            chip = ok > 0 and (ok .. LOC[" alınabilir"]) or nil, chipStyle = "gold",
            detail = function()
                local ql = {}
                for _, q in ipairs(h.quests) do local l, st = QLine(q, lvl); ql[#ql + 1] = { l = l, o = ORDER[st] or 9, lv = (ns.DB.Q[q] or {})[2] or 0 } end
                table.sort(ql, function(a, b) if a.o ~= b.o then return a.o < b.o end return a.lv < b.lv end)
                local lines = { C("#E9C984", (LOC["GÖREVLER (%d)"]):format(#ql)) }
                for _, x in ipairs(ql) do lines[#lines + 1] = x.l end
                return {
                    title = n and n[1] or "?", titleColor = "#FFF3D6", chip = (LOC["Sv %d–%d"]):format(h.lo, h.hi), chipStyle = "gold",
                    sub = LOC["Mount Hyjal · görev verici"],
                    body = table.concat(lines, "\n"), btn = LOC["Haritada göster"],
                    targets = ns.Engine.GiverTargets(h.quests[1]),
                }
            end,
        }
    end
    return out, (LOC["Mount Hyjal · Sv 55–60 · %d/%d görev yapıldı"]):format(done, total)
end

-- T0.5 (Dungeon Set 2) zinciri: Data/T05.lua (tools/gen_t05.py). Adim -> sinifa uygun gorev, durum, harita.
local T05_ZONE_FALLBACK = { [25] = 1583, [10074] = 1583 }   -- Blackrock Mountain -> Spire girisi
local function T05Pick(st)
    local cands = {}
    for _, id in ipairs(st.ids) do if ns.DB.Q[id] then cands[#cands + 1] = id end end
    for _, id in ipairs(cands) do if L.quests[id] or L.IsDone(id) then return id end end
    if st.var then
        local want = ns.DB.T05.variant[st.var][ns.Class.token or "PALADIN"]
        for _, id in ipairs(cands) do
            local k = st.key[id]
            if k == want or (type(want) == "string" and type(k) == "string" and k:find(want, 1, true)) then return id end
        end
    end
    return cands[1]
end

local function T05Targets(qid, st)
    local out = {}
    local q = L.quests[qid]
    local t
    if q then
        local ok, w = pcall(ns.Engine.Work, q)
        t = ok and w and w.targets
    elseif not L.IsDone(qid) then
        t = ns.Engine.GiverTargets(qid)
    end
    for _, x in ipairs(t or {}) do out[#out + 1] = x end
    for _, nid in ipairs(st.npcs or {}) do
        local n = ns.DB.N[nid]
        local pts = n and Z.Spawns(n[4])
        if pts and #pts > 0 then out[#out + 1] = { label = n[1], kind = "goto", npc = nid, points = pts } end
    end
    local mapped = false
    for _, x in ipairs(out) do for _, p in ipairs(x.points or {}) do if p.map then mapped = true end end end
    if not mapped then
        local d = ns.DB.Q[qid]
        local area = st.area or (d and d[16])
        area = T05_ZONE_FALLBACK[area] or area
        for _, D in ipairs(DUNGEONS) do
            if D[1] == area then
                local ent = Entrance(D)
                if ent.map then
                    out = { { label = (Z.AreaName(D[1]) or D[2]) .. LOC[" girişi"], kind = "goto", points = { { map = ent.map, x = ent.x, y = ent.y, r = 0.012, n = 1, area = D[5] } } } }
                end
            end
        end
    end
    return #out > 0 and out or nil
end

local function T05Has(id)
    return (C_Item.GetItemCount and (C_Item.GetItemCount(id, true) or 0) > 0) or (C_Item.IsEquippedItem and C_Item.IsEquippedItem(id)) or false
end

-- Set tablosu: yuva sirasi ve T0.5'te o yuvayi veren gorev
local SET_ORDER = { INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 2, INVTYPE_CHEST = 3, INVTYPE_ROBE = 3, INVTYPE_WRIST = 4,
    INVTYPE_HAND = 5, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8 }
local SET_QUEST = { "Saving the Best for Last", "Anthion's Parting Words", "Saving the Best for Last", "An Earnest Proposition",
    "Just Compensation", "Just Compensation", "Anthion's Parting Words", "Anthion's Parting Words" }
local function SlotOrder(id)
    local _, _, _, loc = C_Item.GetItemInfoInstant(id)
    return SET_ORDER[loc or ""] or 9
end
local function SortBySlot(ids)
    local t = {}
    for _, id in ipairs(ids) do t[#t + 1] = id end
    table.sort(t, function(a, b) local x, y = SlotOrder(a), SlotOrder(b); if x ~= y then return x < y end return a < b end)
    return t
end

-- Rol: itemin statlarindan (sifa / tank / buyu / hasar). Item yuklu degilse nil.
local function RoleOf(ids)
    for _, id in ipairs(ids) do
        local st = C_Item.GetItemStats and C_Item.GetItemStats("item:" .. id)
        local heal, tank, caster
        for k in pairs(st or {}) do
            if k:find("HEALING") then heal = true end
            if k:find("DEFENSE") or k:find("PARRY") or k:find("DODGE") or k:find("BLOCK") then tank = true end
            if k:find("SPELL_POWER") or k:find("SPELL_DAMAGE") then caster = true end
        end
        local tip = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id)
        for _, line in ipairs(tip and tip.lines or {}) do
            local lt = (line.leftText or ""):lower()
            if lt:find("healing") then heal = true end
            if lt:find("defense") or lt:find("block") or lt:find("parry") or lt:find("dodge") then tank = true end
            if lt:find("damage and healing") or lt:find("spell damage") then caster = true end
        end
        if st or tip then
            if tank then return "Tank", "#94C9FF" end
            if heal then return LOC["Şifa"], "#8BE7A4" end
            if caster then return LOC["Büyü"], "#D3BBFA" end
            return LOC["Hasar"], "#F7988D"
        end
    end
    return nil
end

local function SetGrid(T, lvl)
    local cls = ns.Class.token or "PALADIN"
    local grid, have, total = {}, 0, 0
    local t0 = T.t0[cls] or {}
    local cells = {}
    local byId = {}
    for _, it in ipairs(t0) do byId[it.id] = it end
    local ids = {}
    for _, it in ipairs(t0) do ids[#ids + 1] = it.id end
    for _, id in ipairs(SortBySlot(ids)) do
        local it = byId[id]
        local h = T05Has(id)
        if h then have = have + 1 end
        local where = {}
        for _, a in ipairs(it.areas or {}) do where[#where + 1] = Z.AreaName(a) or ("#" .. a) end
        cells[#cells + 1] = { id = id, have = h, sub = it.boss or LOC["Trash"],
            tip = (it.boss and (it.boss .. " · ") or LOC["Trash · "]) .. table.concat(where, ", ") }
    end
    grid[#grid + 1] = { label = LOC["TIER 0"], color = "#E9C984", note = have .. "/" .. #t0, cells = cells }
    for i, blk in ipairs((T.sets or {})[cls] or {}) do
        local role, rc = RoleOf(blk)
        local cs, h5 = {}, 0
        for _, id in ipairs(SortBySlot(blk)) do
            local h = T05Has(id)
            if h then h5 = h5 + 1 end
            local q = SET_QUEST[SlotOrder(id)]
            cs[#cs + 1] = { id = id, have = h, sub = q, tip = q and (LOC["T0.5 görevi: "] .. q) }
        end
        total = total + h5
        grid[#grid + 1] = { label = LOC["TIER 0.5"], color = rc or "#F5C461", note = (role or (LOC["Varyant "] .. i)) .. " · " .. h5 .. "/8", cells = cs }
    end
    return grid, have, #t0
end

function P.tier05()
    local T = ns.DB.T05
    if not T then return {}, LOC["T0.5 verisi yok"] end
    local lvl = UnitLevel("player")
    local out = {}
    local doneAll, totalAll = 0, 0
    -- Set tablosu (T0 + Forever T0.5 rol varyantlari)
    do
        local _, have, n = SetGrid(T, lvl)
        out[#out + 1] = {
            name = LOC["SET PARÇALARI · "] .. ns.Class.name, color = "#FFE08A",
            sub = LOC["T0 ve T0.5 (her rol) · sende olanlar ✓"], chip = have .. "/" .. n .. " T0", chipStyle = have == n and "ok" or "gold",
            detail = function()
                local grid = SetGrid(T, lvl)
                return { title = LOC["Tier Setleri · "] .. ns.Class.name, titleColor = "#FFE08A", chip = "T0 → T0.5", chipStyle = "gold",
                    sub = LOC["İkonun üstüne gel: item bilgisi · Shift+tık: sohbete link"],
                    grid = grid,
                    body = C("#E9C984", "NASIL") .. LOC["\nT0 parçalarını (üst satır) zindanlardan topla. T0.5 zincirinde her görev, T0 parçasını alıp seçtiğin rolün T0.5 parçasını verir (alt satırlar: rol başına bir set). Zincirin adımları bu listenin altında; adıma tıkla, \"Haritada göster\" ok, harita ve TinuMap'i oraya çevirir."] }
            end,
        }
    end
    -- 0) T0 seti (yukseltilecek parcalar)
    local t0 = T.t0[ns.Class.token or "PALADIN"] or {}
    local have = 0
    for _, it in ipairs(t0) do if T05Has(it.id) then have = have + 1 end end
    out[#out + 1] = {
        name = LOC["Hazırlık: T0 setin ("] .. ns.Class.name .. ")", color = "#FFE08A",
        sub = LOC["Yükseltilecek 8 parça · nereden düşer"], chip = have .. "/8", chipStyle = have == 8 and "ok" or "gold",
        detail = function()
            local lines = { C("#E9C984", LOC["T0 PARÇALARI"]), C("#9E9584", LOC["Bileklik, kemer ve eldiven BoE (müzayededen alınabilir); diğerleri zindandan."]) }
            for _, it in ipairs(t0) do
                local _, _, _, loc = C_Item.GetItemInfoInstant(it.id)
                local slot = loc and _G[loc] or ""
                local where = {}
                for _, a in ipairs(it.areas or {}) do where[#where + 1] = Z.AreaName(a) or ("#" .. a) end
                local src = (it.boss and (it.boss .. " · ") or LOC["çöp yaratıklar · "]) .. table.concat(where, ", ")
                lines[#lines + 1] = ("%s %s  %s\n    %s"):format(T05Has(it.id) and C("#8BE7A4", "✓") or C("#6E675C", "·"),
                    C("#FFE08A", it.name), C("#9E9584", slot), C("#94C9FF", src))
            end
            lines[#lines + 1] = "\n" .. C("#E9C984", LOC["BAŞLAMA"]) .. ns.FX(LOC["\nSv 58+ ve T0 bilekliğin varsa Ironforge'da Deliana'dan başla. Bölüm 3 ve 4 için Argent Dawn'da Honored gerekir."])
            return { title = "T0.5 · Dungeon Set 2", titleColor = "#FFE08A", chip = have .. LOC["/8 T0 parça"], chipStyle = "gold",
                sub = LOC["4 bölüm · ~600-700 altın"], body = table.concat(lines, "\n") }
        end,
    }
    local n = 0
    for _, part in ipairs(T.parts) do
        local pd = 0
        for _, st in ipairs(part.steps) do
            for _, id in ipairs(st.ids) do if L.IsDone(id) then pd = pd + 1 break end end
        end
        doneAll, totalAll = doneAll + pd, totalAll + #part.steps
        out[#out + 1] = {
            name = LOC["BÖLÜM "] .. LOC[part.title], color = "#E9C984", sub = TrNote(ns.FX(part.note)),
            chip = pd .. "/" .. #part.steps, chipStyle = pd == #part.steps and "ok" or "mute",
            detail = function()
                local lines = { TrNote(ns.FX(part.note)) and (C("#E9C984", LOC["GEREKENLER"]) .. "\n" .. ns.FX(part.note)) or "", "\n" .. C("#E9C984", LOC["ADIMLAR"]) }
                for _, st in ipairs(part.steps) do
                    local qid = T05Pick(st)
                    if qid then lines[#lines + 1] = (QLine(qid, lvl)) end
                end
                return { title = LOC["Bölüm "] .. LOC[part.title], titleColor = "#E9C984", chip = pd .. "/" .. #part.steps .. LOC[" adım"], chipStyle = "gold",
                    sub = LOC["T0.5 zinciri"], body = table.concat(lines, "\n") }
            end,
        }
        for _, st in ipairs(part.steps) do
            n = n + 1
            local qid = T05Pick(st)
            local d = qid and ns.DB.Q[qid]
            if d then
                local stt, extra = QState(qid, lvl)
                local s = STATE[stt]
                local who, zone = Giver(qid)
                local num = n
                out[#out + 1] = {
                    name = ("%d. %s"):format(num, d[1]), color = stt == "done" and "#8F8676" or (stt == "log" and "#94C9FF" or "#FFF3D6"),
                    sub = (who or "?") .. (zone and (" · " .. zone) or ""),
                    chip = s[1], chipStyle = s[3], meta = stt == "low" and (LOC["Sv "] .. extra) or "",
                    detail = function()
                        local lines = { TrNote(ns.FX(st.note)) and (C("#E9C984", LOC["NE YAPILIR"]) .. "\n" .. ns.FX(st.note)) or "" }
                        if d[19] then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["GÖREV HEDEFİ"]) .. "\n" .. C("#9E9584", d[19]) end
                        if who then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["VEREN"]) .. "\n" .. C("#94C9FF", who) .. (zone and C("#9E9584", " · " .. zone) or "") end
                        local en = ns.OwnNpc(d[8]) and ns.DB.N[ns.OwnNpc(d[8])]
                        if en then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["TESLİM"]) .. "\n" .. C("#94C9FF", en[1]) end
                        if stt == "pre" then lines[#lines + 1] = "\n" .. C("#F7988D", LOC["Önce: "] .. QName(extra)) end
                        local q = L.quests[qid]
                        local need = T.need and T.need[qid]
                        local grid
                        if need then
                            local cs = {}
                            for _, id in ipairs(need) do
                                local n = C_Item.GetItemCount and C_Item.GetItemCount(id, true) or 0
                                cs[#cs + 1] = { id = id, have = n > 0, sub = n > 0 and (LOC["sende "] .. n) or LOC["yok"], dim = n == 0 }
                            end
                            grid = { { label = LOC["GEREKEN"], color = "#E9C984", note = LOC["eşyalar"], cells = cs } }
                        end
                        return {
                            title = d[1], titleColor = "#FFE08A", chip = s[1], chipStyle = s[3],
                            sub = (LOC["Adım %d · Bölüm %s"]):format(num, LOC[part.title]),
                            grid = grid, quest = (stt ~= "done") and qid or nil,
                            body = table.concat(lines, "\n"),
                            btn = q and (q.complete and LOC["Teslim yerini göster"] or LOC["Hedefleri haritada göster"]) or LOC["Haritada göster"],
                            targets = T05Targets(qid, st),
                        }
                    end,
                }
            end
        end
    end
    return out, (LOC["T0.5 seti · %s · %d/%d adım"]):format(ns.Class.name, doneAll, totalAll)
end

-- Sv 60 paladin gorevleri: Data/Pala60.lua (tools/gen_pala60.py). Charger zinciri, Forever'a ozel, sinif kitabi, raid.
local function P60Pick(st)
    local cands = {}
    for _, id in ipairs(st.ids) do if ns.DB.Q[id] then cands[#cands + 1] = id end end
    for _, id in ipairs(cands) do if L.quests[id] or L.IsDone(id) then return id end end
    return cands[1]
end

function P.pala60()
    local T = ns.DB.P60
    if not T then return {}, LOC["Sv 60 paladin verisi yok"] end
    if ns.Class.token ~= "PALADIN" then return {}, LOC["Bu rehber yalnız paladin içindir"] end
    local lvl = UnitLevel("player")
    local out = {}
    local doneAll, totalAll = 0, 0
    for _, part in ipairs(T.parts) do
        local steps = {}
        for _, st in ipairs(part.steps) do
            local qid = P60Pick(st)
            if qid then steps[#steps + 1] = { st = st, qid = qid } end
        end
        if #steps > 0 then
            local pd = 0
            for _, s in ipairs(steps) do if L.IsDone(s.qid) then pd = pd + 1 end end
            doneAll, totalAll = doneAll + pd, totalAll + #steps
            out[#out + 1] = {
                name = LOC["BÖLÜM "] .. LOC[part.title], color = "#E9C984", sub = TrNote(ns.FX(part.note)),
                chip = pd .. "/" .. #steps, chipStyle = pd == #steps and "ok" or "mute",
                detail = function()
                    local lines = { TrNote(ns.FX(part.note)) and (C("#E9C984", LOC["ÖZET"]) .. "\n" .. ns.FX(part.note)) or "", "\n" .. C("#E9C984", LOC["ADIMLAR"]) }
                    for _, s in ipairs(steps) do lines[#lines + 1] = (QLine(s.qid, lvl)) end
                    return { title = LOC[part.title], titleColor = "#E9C984", chip = pd .. "/" .. #steps .. LOC[" adım"], chipStyle = "gold",
                        sub = LOC["Sv 60 paladin"], body = table.concat(lines, "\n") }
                end,
            }
            for n, s in ipairs(steps) do
                local qid, st = s.qid, s.st
                local d = ns.DB.Q[qid]
                local stt, extra = QState(qid, lvl)
                local sx = STATE[stt]
                local who, zone = Giver(qid)
                if not who and st.area then
                    local dn = Z.AreaName(st.area)
                    for _, D in ipairs(DUNGEONS) do if not dn and D[1] == st.area then dn = D[2] end end
                    who = (dn or LOC["Zindan"]) .. LOC[" (düşen eşya)"]
                end
                out[#out + 1] = {
                    name = ("%d. %s"):format(n, d[1]), color = stt == "done" and "#8F8676" or (stt == "log" and "#94C9FF" or "#FFF3D6"),
                    sub = (who or "?") .. (zone and (" · " .. zone) or ""),
                    chip = sx[1], chipStyle = sx[3], meta = stt == "low" and (LOC["Sv "] .. extra) or "",
                    detail = function()
                        local lines = { TrNote(ns.FX(st.note)) and (C("#E9C984", LOC["NE YAPILIR"]) .. "\n" .. ns.FX(st.note)) or "" }
                        if d[19] then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["GÖREV HEDEFİ"]) .. "\n" .. C("#9E9584", d[19]) end
                        if who then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["VEREN"]) .. "\n" .. C("#94C9FF", who) .. (zone and C("#9E9584", " · " .. zone) or "") end
                        local en = ns.OwnNpc(d[8]) and ns.DB.N[ns.OwnNpc(d[8])]
                        if en then lines[#lines + 1] = "\n" .. C("#E9C984", LOC["TESLİM"]) .. "\n" .. C("#94C9FF", en[1]) end
                        if stt == "pre" then lines[#lines + 1] = "\n" .. C("#F7988D", LOC["Önce: "] .. QName(extra)) end
                        local q = L.quests[qid]
                        return {
                            title = d[1], titleColor = "#FFE08A", chip = sx[1], chipStyle = sx[3],
                            sub = (LOC["Adım %d · %s"]):format(n, LOC[part.title]),
                            quest = (stt ~= "done") and qid or nil,
                            body = table.concat(lines, "\n"),
                            btn = q and (q.complete and LOC["Teslim yerini göster"] or LOC["Hedefleri haritada göster"]) or LOC["Haritada göster"],
                            targets = T05Targets(qid, st),
                        }
                    end,
                }
            end
        end
    end
    return out, (LOC["Sv 60 paladin görevleri · %d/%d adım"]):format(doneAll, totalAll)
end

-- 55 ve 60 olunca bir kez haber ver
ns.On("PLAYER_LEVEL_UP", function(_, l)
    if l == 55 then ns.Print(LOC["Mount Hyjal açıldı (Sv 55–60). Görev Defteri → Rehberler → Hyjal: giriş yolu ve başlangıç görevleri."]) end
    if l == 60 and ns.Class.token == "PALADIN" then ns.Print(LOC["Sv 60! Charger epik bineği ve paladin görevleri: Görev Defteri → Rehberler → Paladin 60."]) end
end)

local function RenderBInner()
    local list, head = P[bKind]()
    bv.head:Set(head or "")
    for _, r in ipairs(bv.rows) do r:Hide() end
    local y = 0
    for i, e in ipairs(list) do
        local r = bv.rows[i] or BRow(bv.list); bv.rows[i] = r
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetWidth(LW)
        r.name:SetText(e.name); r.name:SetTextColor(T.hex(e.color or "#FFF3D6"))
        r.sub:SetText(e.sub or "")
        r.chip:Set(e.chip or "", e.chipStyle); r.chip:SetShown(e.chip ~= nil)
        r.meta:SetText(e.meta or "")
        r.sel = false; W.Color(r.edge, "#F5C461", 0.1)
        r:SetScript("OnClick", function()
            for _, x in ipairs(bv.rows) do x.sel = false; W.Color(x.edge, "#F5C461", 0.1) end
            r.sel = true; W.Color(r.edge, "#F5C461", 0.6)
            local ok, err = xpcall(ShowB, debugstack, e)
            if not ok then ns.Print(LOC["|cfff2786bHATA (Rehberler):|r "] .. tostring(err):sub(1, 300)) end
        end)
        r:Show()
        y = y + 56
    end
    bv.list:SetHeight(math.max(10, y))
    bv.scroll:SetVerticalScroll(0)
    bv.empty:SetShown(#list == 0)
    bv.empty:SetText(bKind == "zones" and LOC["Seviyene uygun açık görev bulunamadı."] or LOC["Liste boş."])
    ShowB(list[1])
    if list[1] and bv.rows[1] then bv.rows[1].sel = true; W.Color(bv.rows[1].edge, "#F5C461", 0.6) end
end

local function RenderB(kind, top)
    if not bv then BuildB() end
    bKind = kind
    bv:ClearAllPoints(); bv:SetPoint("TOPLEFT", 0, top or 0); bv:SetPoint("BOTTOMRIGHT")
    bv:Show()
    local ok, err = xpcall(RenderBInner, debugstack)
    if not ok then ns.Print(LOC["|cfff2786bHATA (Rehberler):|r "] .. tostring(err):sub(1, 300)) end
end

local function ItemsShown(on)
    for _, c in ipairs(page.slots) do c:SetShown(on) end
    page.title:SetShown(on); page.scroll:SetShown(on); page.detail:SetShown(on)
    page.specRet:SetShown(on); page.specHoly:SetShown(on)
end

function GU.Sub(i)
    page.subSel = i
    for k, c in ipairs(page.sub) do c:Set(c.text:GetText(), k == i and "gold" or "mute") end
    page.soon:Hide()
    ItemsShown(i == 1)
    if i == 1 then
        if bv then bv:Hide() end
        GU.Render()
    else
        RenderB(({ [2] = "dungeons", [3] = "class", [4] = "hyjal", [5] = "tier05", [6] = "pala60" })[i] or "class", -30)
    end
end

-- Journal.Tab'dan: 2 Rehberler, 3 Bolge plani, 4 Zindanlar
function GU.Show(win, tab)
    if not page then Build(win) end
    page:Show()
    page.soon:Hide()
    if tab == 2 then
        for _, c in ipairs(page.sub) do c:Show() end
        GU.Sub(page.subSel or 1)
        return
    end
    for _, c in ipairs(page.sub) do c:Hide() end
    ItemsShown(false)
    RenderB(tab == 3 and "zones" or "dungeons", 0)
end

function GU.Hide() if page then page:Hide() end end

-- TinuMap koprusu (YanEkran.lua): oyuncunun sinifinin T0.5 rol varyantlari, statlardan okunan rol adlari.
-- Yuklu olmayan item istenir; bir sonraki gonderimde rol gelir.
function GU.TierRoles()
    local T = ns.DB.T05
    local cls = ns.Class and ns.Class.token
    local sets = T and T.sets and cls and T.sets[cls]
    if not sets then return nil end
    local roles = {}
    for i, blk in ipairs(sets) do
        local r = RoleOf(blk)
        if not r and C_Item.RequestLoadItemDataByID then
            for _, id in ipairs(blk) do pcall(C_Item.RequestLoadItemDataByID, id) end
        end
        roles[i] = r or false
    end
    return { class = cls, roles = roles }
end
