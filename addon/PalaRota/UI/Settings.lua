local _, ns = ...
local LOC = ns.L
-- Ayarlar (HANDOFF 5.11) ve ilk acilis (5.12). Solda bolum listesi, sagda ayarlar; degisiklik aninda uygulanir.

local S = {}
ns.Settings = S
local T, M, A, W, F = ns.Theme, ns.Media, ns.Anim, ns.W, ns.Frame

local win, sec = nil, 1

local function C(hex, s) return "|cff" .. hex:sub(2) .. tostring(s) .. "|r" end
local function RerenderTracker()
    if ns.Tracker and ns.Tracker.lastView then ns.Tracker.Render(ns.Tracker.lastView, ns.Tracker.lastOpts) end
end

---------------------------------------------------------------------------
-- Kontroller
---------------------------------------------------------------------------
local function Label(row, title, desc)
    row.t = T.Text(row, "rowName", "textCream"); row.t:SetPoint("TOPLEFT", 0, -4)
    row.d = T.Text(row, "small", "textMute"); row.d:SetPoint("TOPLEFT", row.t, "BOTTOMLEFT", 0, -3)
    row.d:SetPoint("RIGHT", row, "RIGHT", -170, 0); row.d:SetJustifyH("LEFT"); row.d:SetWordWrap(true)
    row.t:SetText(title); row.d:SetText(desc or "")
end

-- Ac/kapa anahtari
local function Toggle(parent, title, desc, get, set)
    local row = CreateFrame("Frame", nil, parent); row:SetHeight(44)
    Label(row, title, desc)
    local sw = CreateFrame("Button", nil, row); sw:SetSize(40, 20); sw:SetPoint("RIGHT", -4, 0)
    sw.bg = W.Round(sw, 10, "BACKGROUND", 1); sw.bg:SetAllPoints()
    sw.knob = W.Disc(sw, 14, "#FFF3D6", 1)
    function row:Refresh()
        local on = get() and true or false
        W.Color(sw.bg, on and "#73DB8F" or "#4A4033", on and 0.85 or 1)
        sw.knob:ClearAllPoints(); sw.knob:SetPoint("CENTER", sw, on and "RIGHT" or "LEFT", on and -10 or 10, 0)
    end
    sw:SetScript("OnClick", function() set(not get()); row:Refresh(); A.Ripple(sw) end)
    row:Refresh()
    return row
end

-- Secenek dugmeleri (ornek: S M L / Ret Holy)
local function Segment(parent, title, desc, opts, get, set)
    local row = CreateFrame("Frame", nil, parent); row:SetHeight(44)
    Label(row, title, desc)
    row.chips = {}
    local x = -4
    for i = #opts, 1, -1 do
        local o = opts[i]
        local c = W.Chip(row, o[2], "mute"); c:EnableMouse(true)
        c:SetPoint("RIGHT", x, 0)
        x = x - c:GetWidth() - 6
        c:SetScript("OnMouseUp", function() set(o[1]); row:Refresh() end)
        c.val, c.label = o[1], o[2]
        row.chips[#row.chips + 1] = c
    end
    function row:Refresh()
        local v = get()
        for _, c in ipairs(self.chips) do c:Set(c.label, c.val == v and "gold" or "mute") end
    end
    row:Refresh()
    return row
end

-- Sayi: - deger +
local function Stepper(parent, title, desc, get, set, lo, hi, step, fmt)
    local row = CreateFrame("Frame", nil, parent); row:SetHeight(44)
    Label(row, title, desc)
    local plus = W.IconButton(row, "chevron-right", 22, nil); plus:SetPoint("RIGHT", -4, 0)
    row.v = T.Text(row, "rowMeta", "goldLight"); row.v:SetPoint("RIGHT", plus, "LEFT", -8, 0); row.v:SetWidth(46); row.v:SetJustifyH("CENTER")
    local minus = W.IconButton(row, "chevron-left", 22, nil); minus:SetPoint("RIGHT", row.v, "LEFT", -8, 0)
    local function Bump(d)
        local v = math.floor((get() + d) / step + 0.5) * step
        set(math.max(lo, math.min(hi, v))); row:Refresh()
    end
    plus:SetScript("OnClick", function() Bump(step) end)
    minus:SetScript("OnClick", function() Bump(-step) end)
    function row:Refresh() row.v:SetText(fmt(get())) end
    row:Refresh()
    return row
end

local function Button(parent, title, desc, text, onClick)
    local row = CreateFrame("Frame", nil, parent); row:SetHeight(44)
    Label(row, title, desc)
    local b = W.SoftButton(row, text); b:SetSize(140, 26); b:SetPoint("RIGHT", -4, 0)
    b:SetScript("OnClick", function() onClick(b) end)
    row.btn = b
    function row:Refresh() end
    return row
end

---------------------------------------------------------------------------
-- Bolumler
---------------------------------------------------------------------------
local SECTIONS = ns.LT{
    { LOC["Görünüm"], function(p)
        return {
            Segment(p, LOC["Dil"], LOC["Değişince /reload gerekir"],
                { { "auto", LOC["Otomatik"] }, { "enUS", "EN" }, { "deDE", "DE" }, { "esES", "ES" }, { "frFR", "FR" }, { "itIT", "IT" }, { "trTR", "TR" } },
                function() return ns.db.lang or "auto" end,
                function(v)
                    if ns.SetLang(v) then ns.Print(LOC["Dil: "] .. (ns.LANG_NAMES[ns.LANG] or ns.LANG) .. LOC[" · tüm metinler için /reload yaz"]) end
                end),
            Stepper(p, LOC["Arayüz ölçeği"], LOC["Tüm TinuQuest pencereleri"], function() return ns.db.scale or 1 end,
                function(v) ns.db.scale = v; if ns.Tracker then ns.Tracker.ApplyScale() end; S.ApplyScale() end, 0.6, 1.6, 0.05,
                function(v) return ("%.2f"):format(v) end),
            Stepper(p, LOC["Panel en fazla boyu"], LOC["Görev listesi bundan uzunsa kaydırılır"], function() return ns.db.maxHeight or 620 end,
                function(v) ns.db.maxHeight = v; RerenderTracker() end, 300, 1200, 20, function(v) return tostring(v) end),
            Toggle(p, LOC["Panelleri kilitle"], LOC["Sürüklemeyi kapatır"], function() return ns.db.locked end, function(v) ns.db.locked = v end),
            Toggle(p, LOC["Mini mod"], LOC["Paneli tek satıra indir"], function() return ns.db.tracker.mini end,
                function(v) if ns.Tracker and ns.Tracker.SetMini and ns.db.live then ns.Tracker.SetMini(v) else ns.db.tracker.mini = v end end),
            Toggle(p, LOC["Hareketi azalt"], LOC["Döngüler durur, geçişler kısa solma olur"], function() return ns.db.reducedMotion end,
                function(v) ns.db.reducedMotion = v; A.ApplyReduced() end),
        }
    end },
    { LOC["Takip"], function(p)
        return {
            Toggle(p, LOC["Yön oku"], LOC["Ekranın ortasındaki hedef oku"], function() return not ns.db.arrowOff end, function(v) ns.db.arrowOff = not v end),
            Segment(p, LOC["Ok boyutu"], nil, { { 0.55, "S" }, { 0.7, "M" }, { 0.9, "L" } },
                function() return (ns.db.arrow and ns.db.arrow.scale) or 0.7 end, function(v) ns.Arrow.SetScale(v) end),
            Toggle(p, LOC["Minimap yolu"], LOC["Minimapte hedefe noktalı yol"], function() return not ns.db.minimapOff end, function(v) ns.db.minimapOff = not v end),
            Toggle(p, LOC["Haritada kayıttaki görevler"], LOC["Büyük haritada tüm görevlerin hedef ve teslim yerleri (küçük)"], function() return not ns.db.mapLogOff end, function(v) ns.db.mapLogOff = not v end),
            Toggle(p, LOC["Haritada alınabilir görevler"], LOC["Seviyene uygun görevlerin verenleri (!)"], function() return not ns.db.mapAvailOff end, function(v) ns.db.mapAvailOff = not v end),
            Toggle(p, LOC["Başka bölgedeki görevler kapalı"], LOC["Listede ayrı grup, başta kapalı"], function() return ns.db.collapsed.other end,
                function(v) ns.db.collapsed.other = v; RerenderTracker() end),
        }
    end },
    { LOC["Kartlar"], function(p)
        return {
            Toggle(p, LOC["Görev teklif kartı"], LOC["NPC görev verirken Al / Atla önerisi"], function() return not ns.db.offerOff end, function(v) ns.db.offerOff = not v end),
            Toggle(p, LOC["Savaşta paneli gizle"], LOC["Savaşa girince panel kapanır, bitince geri gelir"], function() return not ns.db.combatShow end, function(v) ns.db.combatShow = not v end),
            Toggle(p, LOC["Ödül önerisi"], LOC["Teslimde ödüllerin sana kazancı"], function() return not ns.db.rewardOff end, function(v) ns.db.rewardOff = not v end),
            Toggle(p, LOC["İmza anları"], LOC["Hedef bitti, teslim, seviye, bölge bildirimleri"], function() return not ns.db.momentsOff end, function(v) ns.db.momentsOff = not v end),
        }
    end },
    { LOC["Spec"], function(p)
        return {
            Segment(p, LOC["Ekipman ana spec"], LOC["Rehber ve ödül önerisi buna göre sıralar"], (function()
                    local o = { { "auto", LOC["Otomatik"] } }
                    for _, s in ipairs(ns.Gear.Specs()) do o[#o + 1] = { s.key, s.label } end
                    return o
                end)(),
                function() return ns.Gear.SpecSetting() end, function(v) ns.Gear.SetSpec(v) end),
        }
    end },
    { LOC["Hakkında"], function(p)
        return {
            Button(p, LOC["Karşılama ekranı"], LOC["İlk açılış tanıtımını yeniden göster"], LOC["Göster"], function() win:Hide(); S.Welcome(true) end),
            Button(p, LOC["Ayarları sıfırla"], LOC["Görünüm ve takip ayarları varsayılana döner (görev kaydın etkilenmez)"], LOC["Sıfırla…"], function(b)
                if not b.armed then b.armed = true; b.text:SetText(LOC["Emin misin?"]); C_Timer.After(3, function() b.armed = false; b.text:SetText(LOC["Sıfırla…"]) end) return end
                local live = ns.db.live
                for k in pairs(ns.db) do if k ~= "xpLvl" and k ~= "xpSeen" and k ~= "welcomed" then ns.db[k] = nil end end
                ns.ResetDefaults(); ns.db.live = live
                if ns.Tracker then ns.Tracker.ApplyScale() end
                ns.Print(LOC["Ayarlar sıfırlandı."])
                S.Render()
            end),
        }
    end },
}

---------------------------------------------------------------------------
-- Pencere
---------------------------------------------------------------------------
local function Build()
    win = F.Panel(UIParent, "PalaRota2Settings", true)
    win:SetSize(640, 480); win:SetPoint("CENTER", 0, 40)
    win:SetFrameStrata("HIGH"); win:SetToplevel(true)
    win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton"); win:SetClampedToScreen(true)
    win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
    tinsert(UISpecialFrames, "PalaRota2Settings")
    F.Header(win, 64)
    win.title = T.Text(win, "panelTitle", "textCream"); win.title:SetPoint("TOPLEFT", 20, -26); win.title:SetText(LOC["TinuQuest · Ayarlar"])
    T.TitleShadow(win.title)
    win.ver = T.Text(win, "small", "textMute"); win.ver:SetPoint("LEFT", win.title, "RIGHT", 10, -1); win.ver:SetText("v" .. ns.VERSION)
    win.close = W.IconButton(win, "close", 26, LOC["Kapat"], function() win:Hide() end); win.close:SetPoint("TOPRIGHT", -14, -20)
    win.note = T.Text(win, "small", "textMute"); win.note:SetPoint("BOTTOMLEFT", 20, 14); win.note:SetText(LOC["Değişiklik anında uygulanır."])
    -- sol: bolumler
    win.secs = {}
    for i, s in ipairs(SECTIONS) do
        local b = CreateFrame("Button", nil, win); b:SetSize(140, 30); b:SetPoint("TOPLEFT", 14, -78 - (i - 1) * 34)
        b.bg = W.Round(b, 5, "BACKGROUND", 1); b.bg:SetAllPoints()
        b.t = T.Text(b, "rowName"); b.t:SetPoint("LEFT", 12, 0); b.t:SetText(s[1])
        b:SetScript("OnClick", function() sec = i; S.Render() end)
        win.secs[i] = b
    end
    win.body = CreateFrame("Frame", nil, win)
    win.body:SetPoint("TOPLEFT", 172, -80); win.body:SetPoint("BOTTOMRIGHT", -20, 40)
    win.pages = {}
    win:Hide()
end

function S.Render()
    if not win then return end
    for i, b in ipairs(win.secs) do
        local on = i == sec
        -- Forever: dilimli dokuda vertex alpha yok sayiliyor, saydamligi doku alpha ile ver
        W.Color(b.bg, on and "#F5C461" or "#FFFFFF", 1); b.bg:SetAlpha(on and 0.16 or 0.04)
        b.t:SetTextColor(T.hex(on and "#FFE6A3" or "#CCC3B0"))
    end
    for _, pg in pairs(win.pages) do pg:Hide() end
    local pg = win.pages[sec]
    if not pg then
        pg = CreateFrame("Frame", nil, win.body); pg:SetAllPoints()
        pg.head = W.Ornament(pg, SECTIONS[sec][1]); pg.head:SetPoint("TOPLEFT", 0, 0); pg.head:SetPoint("RIGHT", 0, 0)
        pg.rows = SECTIONS[sec][2](pg)
        local y = 24
        for _, r in ipairs(pg.rows) do
            r:SetPoint("TOPLEFT", 0, -y); r:SetPoint("RIGHT", pg, "RIGHT", 0, 0)
            y = y + r:GetHeight() + 8
        end
        win.pages[sec] = pg
    end
    for _, r in ipairs(pg.rows) do r:Refresh() end
    pg:Show()
    if not A.Reduced() then A.SlideIn(pg, 12, 0, 0.2, 0) end
end

function S.ApplyScale() if win then win:SetScale(ns.db.scale or 1) end end

function S.Toggle()
    if not win then Build() end
    if win:IsShown() then win:Hide() return end
    S.ApplyScale()
    win:Show(); win:PlayOpen()
    S.Render()
end

---------------------------------------------------------------------------
-- Ilk acilis: tek ekran, uc madde (sirayla yukselir, 100 ms aralik)
---------------------------------------------------------------------------
local wel
function S.Welcome(force)
    if not force and ns.db.welcomed then return end
    if not wel then
        wel = F.Panel(UIParent, "PalaRota2Welcome", true)
        wel:SetSize(460, 380); wel:SetPoint("CENTER", 0, 60); wel:SetFrameStrata("DIALOG")
        F.Header(wel, 96)
        wel.medal = F.Medallion(wel, 56); wel.medal:SetPoint("TOP", 0, -14)
        wel.title = T.Text(wel, "panelTitle", "textCream"); wel.title:SetPoint("TOP", 0, -78); wel.title:SetText(LOC["TinuQuest'e hoş geldin"])
        T.TitleShadow(wel.title)
        wel.sub = T.Text(wel, "meta", "subtle"); wel.sub:SetPoint("TOP", wel.title, "BOTTOM", 0, -4)
        wel.items = {}
        local ITEMS = {
            { LOC["Ok seni en mantıklı hedefe götürür"], LOC["En yakın görev, teslime hazır NPC ya da senin seçtiğin."] },
            { LOC["Görev kaydın her şeyi belirler"], LOC["Sıra yok, kilit yok. Bir göreve tıkla, ok oraya döner."] },
            { LOC["Rota yalnızca öneridir"], LOC["Serbest gez. Bölge değişince rehber kendini uyarlar."] },
        }
        for i, it in ipairs(ITEMS) do
            local f = CreateFrame("Frame", nil, wel); f:SetSize(400, 52); f:SetPoint("TOP", 0, -126 - (i - 1) * 60)
            f.n = W.Disc(f, 26, "#F5C461", 0.18); f.n:SetPoint("TOPLEFT", 0, -2)
            f.nt = T.Text(f, "rowMeta", "goldLight"); f.nt:SetPoint("CENTER", f.n, "CENTER"); f.nt:SetText(i)
            f.t = T.Text(f, "rowName", "textCream"); f.t:SetPoint("TOPLEFT", 38, -2); f.t:SetText(it[1])
            f.d = T.Text(f, "small", "textMute"); f.d:SetPoint("TOPLEFT", f.t, "BOTTOMLEFT", 0, -4); f.d:SetPoint("RIGHT", 0, 0)
            f.d:SetWordWrap(true); f.d:SetJustifyH("LEFT"); f.d:SetText(it[2])
            wel.items[i] = f
        end
        wel.hint = T.Text(wel, "small", "textMute"); wel.hint:SetPoint("BOTTOM", 0, 58)
        wel.hint:SetText(LOC["Komutlar: /rota · /rota defter · /rota ayarlar"])
        wel.btnPlace = W.SoftButton(wel, LOC["Paneli yerleştir"]); wel.btnPlace:SetSize(190, 30); wel.btnPlace:SetPoint("BOTTOMLEFT", 24, 18)
        wel.btnGo = W.GoldButton(wel, LOC["Başla"]); wel.btnGo:SetSize(190, 30); wel.btnGo:SetPoint("BOTTOMRIGHT", -24, 18)
        local function Done()
            ns.db.welcomed = true
            wel:Hide()
            if not ns.db.live and ns.Live then ns.Live.Start() end
        end
        wel.btnGo:SetScript("OnClick", Done)
        wel.btnPlace:SetScript("OnClick", function()
            ns.db.locked = false
            Done()
            ns.Print(LOC["Paneli başlığından tutup sürükle. Bitince kilit düğmesiyle sabitle."])
        end)
    end
    wel.sub:SetText(("%s · " .. ns.Class.name .. LOC[" · Seviye %d → 60"]):format(UnitName("player") or "", UnitLevel("player") or 1))
    wel:SetScale(ns.db.scale or 1)
    wel:Show(); wel:PlayOpen()
    for i, f in ipairs(wel.items) do
        if A.Reduced() then f:SetAlpha(1) else f:SetAlpha(0); A.SlideIn(f, 0, -10, 0.3, 0.25 + (i - 1) * 0.1) end
    end
end

-- ilk giriste karsilama (dunya yuklendikten biraz sonra)
ns.On("PLAYER_ENTERING_WORLD", function(_, login)
    if login and ns.db and not ns.db.welcomed then C_Timer.After(3, function() S.Welcome() end) end
end)
