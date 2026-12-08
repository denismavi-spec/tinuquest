local _, ns = ...
local LOC = ns.L
-- Ana takip paneli (HANDOFF 5.1): madalyon · baslik bandi (bolge, XP) · SIMDI · Gorev kaydim · Burada alinabilir.
-- Mini mod (280x44): madalyona tiklayinca.

local TR = {}
ns.Tracker = TR
local T, M, A, W, F = ns.Theme, ns.Media, ns.Anim, ns.W, ns.Frame
local WIDTH = 344
local HEADER_H = 118

local panel, mini

local function SavePos(f)
    local p, _, _, x, y = f:GetPoint(1)
    ns.db.tracker.point, ns.db.tracker.x, ns.db.tracker.y = p, x, y
end

local function Draggable(f)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) if not ns.db.locked then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePos(self); if self.other then self.other:ClearAllPoints(); self.other:SetPoint(self:GetPoint(1)) end end)
end

-- Kenardan boyutlandirma: sag alt kose = olcek (sol ust kose yerinde kalir), alt kenar = panel yuksekligi.
-- Sag tik (kose): olcek 1, (kenar): yukseklik varsayilan.
local function PinTopLeft(f, s)
    local us = UIParent:GetEffectiveScale()
    local ps = f:GetEffectiveScale()
    local l, t = f:GetLeft() * ps / us, f:GetTop() * ps / us
    f:SetScale(s)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", l / s, (t - UIParent:GetHeight()) / s)
end

local function Resizers(f)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(16, 16); grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetFrameLevel(f:GetFrameLevel() + 30)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:RegisterForClicks("RightButtonUp")
    grip:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(LOC["Sürükle: paneli büyüt / küçült"])
        GameTooltip:AddLine(LOC["Sağ tık: normal boyut"], 0.8, 0.8, 0.8); GameTooltip:Show()
    end)
    grip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    grip:SetScript("OnClick", function()
        PinTopLeft(f, 1); ns.db.scale = 1; SavePos(f)
        if f.other then f.other:SetScale(1); f.other:ClearAllPoints(); f.other:SetPoint(f:GetPoint(1)) end
    end)
    grip:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" or ns.db.locked then return end
        local us = UIParent:GetEffectiveScale()
        local x0 = GetCursorPosition() / us
        local s0 = ns.db.scale or 1
        local w0 = WIDTH * s0
        self:SetScript("OnUpdate", function()
            local x = GetCursorPosition() / us
            local sc = math.max(0.55, math.min(1.5, s0 * (w0 + (x - x0)) / w0))
            sc = math.floor(sc * 100 + 0.5) / 100
            if sc ~= f:GetScale() then PinTopLeft(f, sc) end
        end)
    end)
    grip:SetScript("OnMouseUp", function(self)
        if not self:GetScript("OnUpdate") then return end
        self:SetScript("OnUpdate", nil)
        ns.db.scale = f:GetScale(); SavePos(f)
        if f.other then f.other:SetScale(ns.db.scale); f.other:ClearAllPoints(); f.other:SetPoint(f:GetPoint(1)) end
    end)

    local edge = CreateFrame("Button", nil, f)
    edge:SetHeight(7); edge:SetPoint("BOTTOMLEFT", 24, 0); edge:SetPoint("BOTTOMRIGHT", -24, 0)
    edge:SetFrameLevel(f:GetFrameLevel() + 30)
    edge.hl = edge:CreateTexture(nil, "HIGHLIGHT"); edge.hl:SetPoint("BOTTOMLEFT", 0, 1); edge.hl:SetPoint("BOTTOMRIGHT", 0, 1); edge.hl:SetHeight(2)
    edge.hl:SetColorTexture(0.96, 0.77, 0.38, 0.6)
    edge:RegisterForClicks("RightButtonUp")
    edge:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(LOC["Sürükle: panel boyunu kısalt / uzat"])
        GameTooltip:AddLine(LOC["Sağ tık: varsayılan boy"], 0.8, 0.8, 0.8); GameTooltip:Show()
    end)
    edge:SetScript("OnLeave", function() GameTooltip:Hide() end)
    edge:SetScript("OnClick", function() ns.db.maxHeight = 620; TR.Relayout() end)
    edge:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" or ns.db.locked then return end
        local es = f:GetEffectiveScale()
        local y0 = select(2, GetCursorPosition()) / es
        local h0 = f:GetHeight()
        -- ust kenar sabit kalsin
        PinTopLeft(f, f:GetScale())
        self:SetScript("OnUpdate", function()
            local y = select(2, GetCursorPosition()) / es
            local mh = math.floor(math.max(300, math.min(1100, h0 + (y0 - y))))
            if mh ~= ns.db.maxHeight then ns.db.maxHeight = mh; TR.Relayout() end
        end)
    end)
    edge:SetScript("OnMouseUp", function(self)
        if not self:GetScript("OnUpdate") then return end
        self:SetScript("OnUpdate", nil); SavePos(f)
        if f.other then f.other:ClearAllPoints(); f.other:SetPoint(f:GetPoint(1)) end
    end)
end

local function Build()
    panel = F.Panel(UIParent, "PalaRota2Tracker", true)
    panel:SetWidth(WIDTH)
    Draggable(panel)
    Resizers(panel)

    -- baslik bandi
    local h = F.Header(panel, HEADER_H)
    panel.header = h
    panel.zone = T.Text(panel, "panelTitle", "textCream"); T.TitleShadow(panel.zone)
    panel.zone:SetPoint("TOPLEFT", 14, -28)
    panel.zoneSub = T.Text(panel, "meta", "subtle"); panel.zoneSub:SetPoint("TOPLEFT", panel.zone, "BOTTOMLEFT", 0, -2)
    panel.btnSet = W.IconButton(panel, "gear", 24, LOC["Ayarlar"], function() ns.Settings.Toggle() end)
    panel.btnSet:SetPoint("TOPRIGHT", -12, -28)
    panel.btnGuides = W.IconButton(panel, "guides", 24, LOC["Görev Defteri (Shift+tık: satırdaki görevi aç)"], function() ns.Journal.Toggle() end)
    panel.btnGuides:SetPoint("RIGHT", panel.btnSet, "LEFT", -4, 0)
    panel.btnLock = W.IconButton(panel, "lock", 24, LOC["Paneli kilitle"], function()
        ns.db.locked = not ns.db.locked
        ns.Print(ns.db.locked and LOC["Panel kilitlendi"] or LOC["Panel kilidi açıldı"])
    end)
    panel.btnLock:SetPoint("RIGHT", panel.btnGuides, "LEFT", -4, 0)
    panel.zone:SetPoint("RIGHT", panel.btnLock, "LEFT", -8, 0)

    -- XP satiri: seviye rozeti · cubuk (mor gradyan + dinlenmis) · yuzde
    panel.lvl = CreateFrame("Frame", nil, panel); panel.lvl:SetSize(30, 20); panel.lvl:SetPoint("TOPLEFT", 14, -72)
    panel.lvl.bg = W.Round(panel.lvl, 4, "ARTWORK", 1); panel.lvl.bg:SetAllPoints()
    W.Gradient(panel.lvl.bg, "VERTICAL", "#B07A2C", 1, "#FFE19A", 1)
    panel.lvl.t = T.Text(panel.lvl, "level"); panel.lvl.t:SetPoint("CENTER", 0, 0); panel.lvl.t:SetTextColor(T.hex("#1E150A"))
    panel.pct = T.Text(panel, "rowMeta", "goldLight"); panel.pct:SetPoint("TOPRIGHT", -14, -76)
    local xp = CreateFrame("Frame", nil, panel); panel.xp = xp
    xp:SetHeight(9); xp:SetPoint("LEFT", panel.lvl, "RIGHT", 8, 0); xp:SetPoint("RIGHT", panel.pct, "LEFT", -8, 0)
    xp:SetClipsChildren(true)
    xp.edge = W.Round(xp, 4, "BACKGROUND", 1); xp.edge:SetAllPoints(); W.Color(xp.edge, "#F5C461", 0.25)
    xp.bg = W.Round(xp, 4, "BACKGROUND", 2); xp.bg:SetPoint("TOPLEFT", 1, -1); xp.bg:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(xp.bg, "#0B0A08")
    xp.fill = W.Tex(xp, M.WHITE, "ARTWORK", 1); xp.fill:SetPoint("TOPLEFT", 1, -1); xp.fill:SetPoint("BOTTOMLEFT", 1, 1)
    W.Gradient(xp.fill, "HORIZONTAL", "#6E3FB8", 1, "#B48CF0", 1)
    xp.rest = W.Tex(xp, M.WHITE, "ARTWORK", 0); xp.rest:SetPoint("TOPLEFT", xp.fill, "TOPRIGHT"); xp.rest:SetPoint("BOTTOMLEFT", xp.fill, "BOTTOMRIGHT")
    W.Color(xp.rest, "#94C9FF", 0.4)
    xp.shim = W.Tex(xp, M.fx.sweep_band, "OVERLAY", 1, "ADD"); xp.shim:SetSize(60, 9); xp.shim:SetPoint("RIGHT", xp, "LEFT", 0, 0); xp.shim:SetVertexColor(1, 1, 1, 0.45)
    xp:SetScript("OnSizeChanged", function(self, w)
        if self.sw then self.sw:Stop() end
        self.sw = A.Sweep(self.shim, w + 60, 2.8, 0.7)
        if TR.lastView then TR.ApplyXP(TR.lastView) end
    end)
    panel.xpLeft = T.Text(panel, "small", "textMuteWarm"); panel.xpLeft:SetPoint("TOPLEFT", 14, -98)
    panel.xpRest = T.Text(panel, "small", "rested"); panel.xpRest:SetPoint("TOPRIGHT", -14, -98)

    -- SIMDI
    panel.ornNow = W.Ornament(panel, LOC["Şimdi"]); panel.ornNow:SetPoint("TOPLEFT", 12, -(HEADER_H + 12)); panel.ornNow:SetPoint("RIGHT", -12, 0)
    panel.now = ns.NowCard.Create(panel, WIDTH - 24); panel.now:SetPoint("TOPLEFT", panel.ornNow, "BOTTOMLEFT", 0, -10)
    panel.now.onLayout = function() TR.Relayout() end

    -- Gorev kaydim
    panel.ornLog = W.Ornament(panel, LOC["Görev kaydım"]); panel.ornLog:SetPoint("LEFT", 12, 0); panel.ornLog:SetPoint("RIGHT", -12, 0)
    -- liste kaydirma alani: panel en fazla ns.db.maxHeight uzar
    panel.scroll = CreateFrame("ScrollFrame", nil, panel)
    panel.scroll:SetWidth(WIDTH - 3)
    panel.list = ns.QuestRows.Create(panel.scroll, WIDTH - 3)
    panel.scroll:SetScrollChild(panel.list)
    panel.scroll:EnableMouseWheel(true)
    panel.scroll:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, panel.list:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(max, self:GetVerticalScroll() - d * 40)))
        TR.UpdateFade()
    end)
    panel.list.onToggle = function()
        if TR.lastView then TR.Render(TR.lastView, { onPick = TR.lastOpts and TR.lastOpts.onPick }) end
    end
    -- altta "devami var" kararmasi
    panel.fade = W.Tex(panel, M.WHITE, "OVERLAY", 2); panel.fade:SetHeight(28)
    panel.fade:SetGradient("VERTICAL", CreateColor(0.08, 0.07, 0.06, 0.95), CreateColor(0.08, 0.07, 0.06, 0))

    -- Burada alinabilir
    panel.ornSug = W.Ornament(panel, LOC["Burada alınabilir"]); panel.ornSug:SetPoint("LEFT", 12, 0); panel.ornSug:SetPoint("RIGHT", -12, 0)
    panel.sug = ns.QuestRows.Suggestions(panel, WIDTH - 24)

    -- madalyon: panelin ust ortasina 24 px tasar; tiklayinca mini mod
    panel.medal = F.Medallion(panel, 48)
    panel.medal:SetPoint("CENTER", panel, "TOP", 0, 0)
    panel.medal:SetFrameLevel(panel:GetFrameLevel() + 20)
    panel.medal:SetScript("OnClick", function() TR.SetMini(true) end)

    -- MINI MOD
    mini = F.Panel(UIParent, "PalaRota2Mini", false)
    mini:SetSize(280, 44)
    Draggable(mini)
    mini.ring = W.Ring(mini, 34, 3); mini.ring:SetPoint("LEFT", 6, 0)
    mini.icon = W.Icon(mini.ring, "icon-kill", 14, "#F2786B", "OVERLAY"); mini.icon:SetPoint("CENTER")
    mini.dist = T.Text(mini, "meta", "textMuteWarm"); mini.dist:SetPoint("RIGHT", -12, 0)
    mini.prog = T.Text(mini, "rowMeta", "goldLight"); mini.prog:SetPoint("RIGHT", mini.dist, "LEFT", -8, 0)
    mini.name = T.Text(mini, "button", "text"); mini.name:SetPoint("LEFT", mini.ring, "RIGHT", 10, 0); mini.name:SetPoint("RIGHT", mini.prog, "LEFT", -8, 0)
    mini:SetScript("OnMouseUp", function(self, btn) if btn == "LeftButton" and not self.isMoving then TR.SetMini(false) end end)
    panel.other, mini.other = mini, panel
    mini:Hide()

    TR.ApplyScale()
    local d = ns.db.tracker
    panel:ClearAllPoints(); panel:SetPoint(d.point or "RIGHT", UIParent, d.point or "RIGHT", d.x or -80, d.y or 60)
    mini:ClearAllPoints(); mini:SetPoint(d.point or "RIGHT", UIParent, d.point or "RIGHT", d.x or -80, d.y or 60)
end

function TR.ApplyXP(view)
    local w = panel.xp:GetWidth() - 2
    if not w or w <= 0 then return end
    panel.xp.fill:SetWidth(math.max(1, w * (view.xpPct or 0)))
    panel.xp.rest:SetWidth(math.max(0.01, w * math.min(view.restedPct or 0, 1 - (view.xpPct or 0))))
end

function TR.ApplyScale()
    if panel then panel:SetScale(ns.db.scale or 1); mini:SetScale(ns.db.scale or 1) end
end

function TR.Relayout()
    if not panel then return end
    local y = HEADER_H + 12 + 14 + 10 + panel.now:GetHeight() + 14
    panel.ornLog:ClearAllPoints(); panel.ornLog:SetPoint("TOPLEFT", 12, -y); panel.ornLog:SetPoint("RIGHT", -12, 0)
    y = y + 14
    local sugH = panel.sug:IsShown() and (14 + 8 + panel.sug:GetHeight() + 14) or 0
    local avail = math.max(120, (ns.db.maxHeight or 620) - y - sugH - 6)
    local listH = panel.list:GetHeight()
    local h = math.min(listH, avail)
    panel.scroll:ClearAllPoints(); panel.scroll:SetPoint("TOPLEFT", 1.5, -y); panel.scroll:SetHeight(math.max(1, h))
    panel.list:SetWidth(WIDTH - 3)
    local maxScroll = math.max(0, listH - h)
    if panel.scroll:GetVerticalScroll() > maxScroll then panel.scroll:SetVerticalScroll(maxScroll) end
    panel.fade:ClearAllPoints(); panel.fade:SetPoint("BOTTOMLEFT", panel.scroll, "BOTTOMLEFT", 0, 0); panel.fade:SetPoint("BOTTOMRIGHT", panel.scroll, "BOTTOMRIGHT", 0, 0)
    TR.UpdateFade()
    y = y + h + 6
    if panel.sug:IsShown() then
        panel.ornSug:ClearAllPoints(); panel.ornSug:SetPoint("TOPLEFT", 12, -y); panel.ornSug:SetPoint("RIGHT", -12, 0)
        y = y + 14 + 8
        panel.sug:ClearAllPoints(); panel.sug:SetPoint("TOPLEFT", 12, -y)
        y = y + panel.sug:GetHeight() + 14
    end
    panel:SetHeight(y)
end

function TR.UpdateFade()
    if not panel then return end
    local max = panel.list:GetHeight() - panel.scroll:GetHeight()
    panel.fade:SetShown(max > 2 and panel.scroll:GetVerticalScroll() < max - 2)
end

function TR.SetMini(on)
    ns.db.tracker.mini = on
    if on then
        panel:Hide(); mini:Show(); mini:PlayOpen()
    else
        mini:Hide(); panel:Show(); panel:PlayOpen()
    end
end

-- view = { zone, zoneRange, available, level, xpPct, xpLeft, restedPct, now = {...}, list = {...}, sug = {...}, logCount }
function TR.Render(view, opts)
    if not panel then Build() end
    opts = opts or {}
    panel.zone:SetText(view.zone or "")
    if view.zoneRange and view.zoneRange ~= "" then
        panel.zoneSub:SetText((LOC["Bölge %s · |cffffd673%d alınabilir|r"]):format(view.zoneRange, view.available or 0))
    else
        panel.zoneSub:SetText((LOC["Kayıtta %d görev · |cffffd673%d alınabilir yakında|r"]):format(view.logCount or 0, view.available or 0))
    end
    panel.lvl.t:SetText(view.level or "")
    TR.lastView = view
    TR.ApplyXP(view)
    panel.pct:SetText(("%%%d"):format(math.floor((view.xpPct or 0) * 100 + 0.5)))
    panel.xpLeft:SetText(view.xpLeft or "")
    panel.xpRest:SetText(view.restedPct and view.restedPct > 0 and (LOC["Dinlenmiş +%%%d"]):format(math.floor(view.restedPct * 100 + 0.5)) or "")
    TR.lastOpts = opts
    panel.ornLog:Set((LOC["Görev kaydım · %d"]):format(view.logCount or #view.list))
    if view.now then panel.now:SetTarget(view.now, opts.animateTarget) end
    panel.list:Set(view.list or {}, opts.onPick, opts.animateList)
    panel.sug:SetShown(view.sug and #view.sug > 0)
    if view.sug then panel.sug:Set(view.sug, opts.onSug) end
    TR.Relayout()
    -- mini
    local n = view.now
    if n then
        local ty = T.TYPE[n.type] or T.TYPE.unknown
        mini.name:SetText(n.short or n.name or "")
        mini.prog:SetText(n.count or ""); mini.dist:SetText(n.dist or "")
        mini.icon:SetTexture(M.icon[ty.icon]); W.Color(mini.icon, ty.color)
        mini.ring:SetColor(ty.color); mini.ring:SetValue(n.pct or 0)
    end
end

function TR.Show(open)
    if not panel then Build() end
    if ns.db.tracker.mini then mini:Show() else panel:Show(); if open then panel:PlayOpen() end end
end

function TR.Hide()
    if panel then panel:Hide(); mini:Hide() end
end

function TR.IsShown()
    return panel and (panel:IsShown() or mini:IsShown())
end

-- Savasa girince panel kapanir, savas bitince geri gelir (v1'deki gibi). Ayar: ns.db.combatShow = savasta da acik kalsin.
-- Gorev esyasi dugmeleri gizlenmez (guvenli dugme savasta degistirilemez; konumu panele bagli kalir).
local combatHid
ns.On("PLAYER_REGEN_DISABLED", function()
    if not ns.db or ns.db.combatShow or not ns.db.live then return end
    if TR.IsShown() then combatHid = true; panel:Hide(); mini:Hide() end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if not combatHid then return end
    combatHid = nil
    if ns.db and ns.db.live then TR.Show() end
end)
