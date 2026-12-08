local ADDON, ns = ...
local LOC = ns.L
-- PalaRota 2: ortak isim alani, ayarlar ve komutlar.
-- 2.0: v1'in yerini aldi (klasor PalaRota). Kayitli degiskenler PalaRota2DB / PalaRota2Char adini korur.

ns.ADDON = ADDON
ns.VERSION = "2.2.2"

local DEFAULTS = {
    reducedMotion = false,
    scale = 1,
    locked = false,
    tracker = { point = "RIGHT", x = -80, y = 60, mini = false },
    maxHeight = 620,                                   -- panel en fazla bu kadar uzar, liste kaydirilir
    collapsed = { other = true, unknown = true },      -- kapali gorev gruplari
}

local function Merge(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            Merge(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

-- Para metni (Forever'da GetCoinTextureString yok)
function ns.Money(c)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then return C_CurrencyInfo.GetCoinTextureString(c) end
    c = c or 0
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local out = {}
    if g > 0 then out[#out + 1] = ("|cffffd700%dg|r"):format(g) end
    if s > 0 then out[#out + 1] = ("|cffc7c7cf%ds|r"):format(s) end
    if k > 0 or #out == 0 then out[#out + 1] = ("|cffeda55f%dc|r"):format(k) end
    return table.concat(out, " ")
end

function ns.Print(msg)
    print("|cfff5c461TinuQuest|r " .. tostring(msg))
end

-- Olaylar: modul basina tek bir dinleyici listesi. Bilinmeyen olay kaydi Forever'da hata firlattigi icin pcall.
local bus = CreateFrame("Frame")
local handlers = {}
function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        local ok = pcall(bus.RegisterEvent, bus, event)
        if not ok then handlers[event] = nil return false end
    end
    table.insert(handlers[event], fn)
    return true
end
bus:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], event, ...)
        if not ok then geterrorhandler()(err) end
    end
end)

function ns.ResetDefaults() Merge(ns.db, DEFAULTS) end

ns.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    local existed = PalaRota2DB ~= nil and next(PalaRota2DB) ~= nil and PalaRota2DB.langSeen == nil
    PalaRota2DB = PalaRota2DB or {}
    if ns.InitLang then ns.InitLang(PalaRota2DB, existed) end
    PalaRota2DB.langSeen = true
    PalaRota2Char = PalaRota2Char or {}
    Merge(PalaRota2DB, DEFAULTS)
    ns.db = PalaRota2DB
    ns.char = PalaRota2Char
    if ns.OnReady then ns.OnReady() end
end)

-- /rota: komutlar
-- Not: anahtar sonu rakam olmamali (SLASH_<ANAHTAR><n> kalibi): PALAROTAV -> SLASH_PALAROTAV1
SLASH_PALAROTAV1 = "/rota"
SLASH_PALAROTAV2 = "/palarota"
SLASH_PALAROTAV3 = "/pr2"
SLASH_PALAROTAV4 = "/tq"
SLASH_PALAROTAV5 = "/tinuquest"
SlashCmdList.PALAROTAV = function(msg)
    local cmd = ((msg or ""):match("^(%S*)") or ""):lower()
    -- gelistirme surumu: hata olursa sohbete yaz (oyunun hata penceresi kapali olabilir)
    local function Safe(fn)
        local ok, err = xpcall(fn, debugstack)
        if not ok then ns.Print(LOC["|cfff2786bHATA:|r "] .. tostring(err):sub(1, 400)) end
    end
    if cmd == "" then
        Safe(function()
            if ns.db.live and ns.Tracker.IsShown() then ns.Live.Stop() else ns.Live.Start() end
        end)
    elseif cmd == "demo" then
        if not ns.Demo then ns.Print(LOC["Demo modülü yüklenmedi (dosya hatası?)"]) return end
        Safe(function() ns.db.live = false; ns.Demo.Toggle() end)
    elseif cmd == "hareket" then
        ns.db.reducedMotion = not ns.db.reducedMotion
        ns.Anim.ApplyReduced()
        ns.Print(LOC["Hareketi azalt: "] .. (ns.db.reducedMotion and LOC["açık"] or LOC["kapalı"]))
    elseif cmd == "ayarlar" or cmd == "ayar" then
        Safe(function() ns.Settings.Toggle() end)
    elseif cmd == "hosgeldin" or cmd == "hoşgeldin" then
        Safe(function() ns.Settings.Welcome(true) end)
    elseif cmd == "savas" or cmd == "savaş" then
        ns.db.combatShow = not ns.db.combatShow
        ns.Print(LOC["Savaşta panel: "] .. (ns.db.combatShow and LOC["açık kalır"] or LOC["gizlenir"]))
    elseif cmd == "teklif" then
        ns.db.offerOff = not ns.db.offerOff
        ns.Print(LOC["Görev teklif kartı: "] .. (ns.db.offerOff and LOC["kapalı"] or LOC["açık"]))
    elseif cmd == "an" then
        -- imza anlarini onizle: /rota an seviye | bolge | hedef | teslim | var | bildirim
        local which = ((msg or ""):match("^%S+%s+(%S+)") or ""):lower()
        Safe(function()
            local Mo = ns.Moments
            if which == "seviye" then Mo.LevelUp(UnitLevel("player") + 1)
            elseif which == "bolge" or which == "bölge" then Mo.Zone(GetZoneText() or "Stranglethorn Vale", LOC["6 görev seni bekliyor"], LOC["Kayıtta bu bölgede 9 görev"])
            elseif which == "hedef" then Mo.Objective("Skullsplitter Fetish: 4/4")
            elseif which == "teslim" then Mo.TurnIn("Raptor Mastery", "Hemet Nesingwary", "420 yd")
            elseif which == "var" then Mo.Arrive()
            else Mo.Toast(LOC["Örnek bildirim · imza anları: seviye, bolge, hedef, teslim"], "emblem") end
        end)
    elseif cmd == "anlar" then
        ns.db.momentsOff = not ns.db.momentsOff
        ns.Print(LOC["İmza anları: "] .. (ns.db.momentsOff and LOC["kapalı"] or LOC["açık"]))
    elseif cmd == "spec" then
        local v = ((msg or ""):match("^%S+%s+(%S+)") or ""):lower()
        local keys = {}
        for _, s in ipairs(ns.Gear.Specs()) do keys[#keys + 1] = s.key; if s.key == v then ns.Gear.SetSpec(v) end end
        ns.Print(LOC["Ekipman ana spec: "] .. ns.Gear.SpecLabel(ns.Gear.Spec()) .. LOC[" (değiştir: /tq spec "] .. table.concat(keys, " | ") .. ")")
    elseif cmd == "bis" then
        -- BiS rehberi ayri eklentide (PalaBiS)
        local v = ((msg or ""):match("^%S+%s+(%S+)") or ""):lower()
        if SlashCmdList.PALABIS then SlashCmdList.PALABIS(v) else ns.Print(LOC["BiS rehberi PalaBiS eklentisinde: eklentiyi aç, sonra /bis"]) end
    elseif cmd == "esya" or cmd == "eşya" then
        -- gorev esyasi dugmesi: /rota esya F (tusa ata) · /rota esya sil · /rota esya (ac/kapa)
        local v = (msg or ""):match("^%S+%s+(%S+)")
        if v and (v:lower() == "sil" or v:lower() == "yok") then
            ns.db.useKey = nil; ns.ItemButtons.ApplyKey(); ns.Print(LOC["Eşya düğmesi tuşu kaldırıldı"])
        elseif v then
            ns.db.useKey = v:upper(); ns.ItemButtons.ApplyKey(); ns.Print(LOC["Eşya düğmesi tuşu: "] .. ns.db.useKey)
        else
            ns.db.itemButtonsOff = not ns.db.itemButtonsOff; ns.ItemButtons.Update()
            ns.Print(LOC["Görev eşyası düğmeleri: "] .. (ns.db.itemButtonsOff and LOC["kapalı"] or LOC["açık"]) .. LOC[" (tuşa atamak: /rota esya F)"])
        end
    elseif cmd == "odul" or cmd == "ödül" then
        ns.db.rewardOff = not ns.db.rewardOff
        ns.Print(LOC["Ödül önerisi: "] .. (ns.db.rewardOff and LOC["kapalı"] or LOC["açık"]))
    elseif cmd == "defter" then
        Safe(function() ns.Journal.Toggle() end)
    elseif cmd == "ok" then
        local v = tonumber((msg or ""):match("^%S+%s+([%d%.]+)"))
        if v and v >= 0.3 and v <= 1.5 then
            ns.Arrow.SetScale(v); ns.Print(LOC["Yön oku boyutu: "] .. v)
        else
            ns.db.arrowOff = not ns.db.arrowOff
            ns.Print(LOC["Yön oku: "] .. (ns.db.arrowOff and LOC["kapalı"] or LOC["açık"]) .. LOC[" (boyut için: /rota ok 0.6)"])
        end
    elseif cmd == "harita" and (msg or ""):match("bilgi") then
        local map = (WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID()) or C_Map.GetBestMapForUnit("player")
        local r = ns.Engine.MapDiag(map)
        if not r then ns.Print(LOC["Harita bilgisi alınamadı"]) return end
        local function span(t) if #t == 0 then return "" end table.sort(t) return (LOC[" (Sv %d–%d)"]):format(t[1], t[#t]) end
        ns.Print((LOC["%s · seviyen %d · vereni bu haritada %d görev"]):format(ns.Zones.MapName(map) or map, r.lvl, r.total))
        ns.Print((LOC["  (!) gösterilen %d · yapılmış %d · kayıtta %d · düşük%s %d · yüksek%s %d · ön görev eksik %d"])
            :format(r.shown, r.done, r.inLog, span(r.lows), r.low, span(r.highs), r.high, r.pre))
        local n = 0
        for id, wk in pairs(ns.Live.works or {}) do
            for _, t in ipairs(wk.targets or {}) do
                for _, p in ipairs(t.points or {}) do if p.map == map then n = n + 1 break end end
            end
        end
        ns.Print((LOC["  kayıttaki görevlerden bu haritada hedefi olan nokta: %d"]):format(n))
        local okd, d = pcall(function() return ns.MapOverlay.DebugDraw() end)
        if not okd then ns.Print(LOC["  çizim bilgisi hatası: "] .. tostring(d)); d = nil end
        if d then
            ns.Print((LOC["  çizim: iğne %d (görünen %d) · nokta %d · alan %d · tuval %s"]):format(d.pins, d.visible, d.dots, d.areas, d.canvas))
            if d.pin1 then ns.Print(LOC["  ilk iğne: "] .. d.pin1) end
            ns.Print("  " .. d.last)
        end
    elseif cmd == "harita" then
        -- haritadaki PalaRota katmanlari: alinabilir (!) + gorev hedefleri birlikte ac/kapa
        local off = not (ns.db.mapAvailOff and ns.db.mapLogOff)
        ns.db.mapAvailOff, ns.db.mapLogOff = off, off
        ns.Print(LOC["Haritada alınabilir görevler ve hedefler: "] .. (off and LOC["kapalı"] or LOC["açık"]) .. LOC[" (ayrıntı: haritanın sol üstündeki TinuQuest düğmesi)"])
    elseif cmd == "minimap" then
        ns.db.minimapOff = not ns.db.minimapOff
        ns.Print(LOC["Minimap yolu: "] .. (ns.db.minimapOff and LOC["kapalı"] or LOC["açık"]))
    elseif cmd == "boy" then
        local v = tonumber((msg or ""):match("^%S+%s+(%d+)"))
        if v and v >= 300 and v <= 1200 then ns.db.maxHeight = v; if ns.Tracker.lastView then ns.Tracker.Render(ns.Tracker.lastView, ns.Tracker.lastOpts) end end
        ns.Print(LOC["Panel en fazla boyu: "] .. tostring(ns.db.maxHeight))
    elseif cmd == "olcek" then
        local v = tonumber((msg or ""):match("^%S+%s+([%d%.]+)"))
        if v and v >= 0.6 and v <= 1.6 then ns.db.scale = v; if ns.Tracker then ns.Tracker.ApplyScale() end end
        ns.Print(LOC["Olcek: "] .. tostring(ns.db.scale))
    elseif cmd == "dil" or cmd == "lang" or cmd == "language" then
        local v = (msg or ""):match("^%S+%s+(%S+)")
        if v and ns.SetLang(v) then
            ns.Print(LOC["Dil: "] .. (ns.LANG_NAMES[ns.LANG] or ns.LANG) .. LOC[" · tüm metinler için /reload yaz"])
        else
            local list = {}
            for _, c in ipairs(ns.LANGS) do list[#list + 1] = c:sub(1, 2) .. " (" .. ns.LANG_NAMES[c] .. ")" end
            ns.Print(LOC["Dil: "] .. (ns.LANG_NAMES[ns.LANG] or ns.LANG) .. " · /tq lang <" .. table.concat(list, ", ") .. ", auto>")
        end
    else
        ns.Print(LOC["/rota (panel aç/kapa) · /rota defter · /rota harita · /rota ayarlar · /rota demo"])
    end
end
