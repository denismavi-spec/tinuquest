local _, ns = ...
local LOC = ns.L
-- Ekipman: esya okuma (statlar + "Equip:" etkileri + silah hizi), sinif/spec puani (Data/Weights.lua), giyilene gore kazanc,
-- seviyeye gore yuva basina en iyi 3 aday (gorev odulu / zindan-elit dususu).
-- ForeverLevelingBiS kuruluysa (resmi API v2) onun puani kullanilir; degilse kendi agirliklarimiz.

local G = {}
ns.Gear = G
local L = ns.Log

-- Hedef esyalar: odulu icin ozellikle yapilacak zincirler. Zincirin gorevleri panelde yildizla isaretlenir,
-- teklif kartinda "AL" der, seviye gelince sohbete hatirlatma yazar.
local ALL_GOALS = ns.LT{
    { item = 20504, name = "Lightforged Blade", what = LOC["paladin kılıcı"], level = 50, quests = { 8415, 8414, 8416, 8418 }, cls = { PALADIN = true },
      start = LOC["Paladin hocandan 'Chillwind Point' görevini al (Stormwind: Lord Grayson Shadowbreaker · Ironforge: Brandur Ironhammer). Son adımda Sunken Temple'dan 3 Voodoo Feather gerekir."] },
    -- zindan dususu: elde 'have' var, eksik 'need' bossdan duser, ikisi birlesince 'item' olur
    { item = 9372, name = "Sul'thraze the Lasher", what = LOC["epik iki el kılıç"], level = 50,
      have = 9379, haveName = "Sang'thraze the Deflector", need = 11086, needName = "Jang'thraze the Protector",
      npc = 7267, npcName = "Chief Ukorz Sandscalp", area = 1176, instance = 209, zone = "Zul'Farrak",
      cls = { WARRIOR = true, PALADIN = true, HUNTER = true } },
}
-- G.GOALS: bu karakterin hedefleri (yerinde guncellenir; TinuMap koprusu da bunu okur).
-- Sinifi tutmayan hedef hic gorunmez; dusus hedefi ancak parcalardan biri elindeyse (ya da birlestiysen) gorunur.
G.GOALS = {}
local goalByQuest = {}
local Count
function G.RefreshGoals()
    local cls = ns.Class and ns.Class.token
    wipe(G.GOALS); wipe(goalByQuest)
    for _, g in ipairs(ALL_GOALS) do
        local ok = not g.cls or (cls and g.cls[cls])
        if ok and g.npc then ok = Count(g.item) > 0 or Count(g.have) > 0 or Count(g.need) > 0 end
        if ok then
            G.GOALS[#G.GOALS + 1] = g
            for _, q in ipairs(g.quests or {}) do goalByQuest[q] = g end
        end
    end
end
function G.GoalFor(qid) return qid and goalByQuest[qid] or nil end
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:0|t "
function G.Star(qid, name)
    if name and goalByQuest[qid] then return STAR .. name end
    return name
end

function Count(id)
    if not id then return 0 end
    local n = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, true)) or (GetItemCount and GetItemCount(id, true)) or 0
    if n == 0 and IsEquippedItem and IsEquippedItem(id) then n = 1 end
    return n
end

local function GoalState(g)
    if g.npc then
        if Count(g.item) > 0 then return "done" end
        local h, nd = Count(g.have) > 0, Count(g.need) > 0
        if h and nd then return "both" end
        if h or nd then return "half" end
        return "none"
    end
    if L.IsDone(g.quests[#g.quests]) then return "done" end
    for _, q in ipairs(g.quests) do if L.quests[q] then return "active" end end
    return "open"
end

function G.GoalReminder(lvl)
    lvl = lvl or UnitLevel("player")
    for _, g in ipairs(G.GOALS) do
        local st = GoalState(g)
        if g.npc then
            if st == "both" then
                ns.Print(STAR .. LOC["İki kılıç da çantanda! Birine sağ tıkla → |cffa335ee"] .. g.name .. "|r (" .. g.what .. ").")
            elseif st == "half" and lvl >= g.level - 3 then
                local miss = Count(g.have) > 0 and g.needName or g.haveName
                ns.Print(STAR .. "|cffa335ee" .. g.name .. "|r (" .. g.what .. LOC[") için eksik parça: "] .. miss .. " · " .. g.zone .. LOC[", son boss "] .. g.npcName .. ".")
            end
        elseif st == "open" and lvl >= g.level then
            ns.Print(STAR .. "|cffffd100" .. g.name .. "|r (" .. g.what .. LOC[") zinciri açık. "] .. g.start)
        elseif st == "open" and lvl >= g.level - 3 then
            ns.Print(STAR .. "|cffffd100" .. g.name .. "|r (" .. g.what .. LOC[") zinciri "] .. g.level .. LOC[". seviyede açılır."])
        end
    end
end

local goalAnnounced = {}
local function InstanceCheck()
    if not GetInstanceInfo then return end
    local _, _, _, _, _, _, _, iid = GetInstanceInfo()
    for _, g in ipairs(G.GOALS) do
        if g.instance and iid == g.instance and GoalState(g) == "half" and not goalAnnounced["in" .. g.item] then
            goalAnnounced["in" .. g.item] = true
            local miss = Count(g.have) > 0 and g.needName or g.haveName
            ns.Print(STAR .. LOC["|cffffd100HEDEF BU ZİNDANDA:|r "] .. g.npcName .. " → " .. miss .. " · " .. g.haveName .. LOC[" ile birleşince |cffa335ee"] .. g.name .. LOC["|r. Zar atmayı unutma!"])
            if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
                pcall(RaidNotice_AddMessage, RaidWarningFrame, LOC["HEDEF: "] .. g.npcName .. " → " .. miss, ChatTypeInfo["RAID_WARNING"])
            end
        end
    end
end
ns.On("ZONE_CHANGED_NEW_AREA", function() if C_Timer then C_Timer.After(2, InstanceCheck) else InstanceCheck() end end)
ns.On("BAG_UPDATE_DELAYED", function()
    G.RefreshGoals()
    for _, g in ipairs(G.GOALS) do
        if g.npc and GoalState(g) == "both" and not goalAnnounced["both" .. g.item] then
            goalAnnounced["both" .. g.item] = true
            ns.Print(STAR .. LOC["İki kılıç da çantanda! Birine sağ tıkla → |cffa335ee"] .. g.name .. "|r (" .. g.what .. ").")
        end
    end
end)
G.GoalState = GoalState
G.GoalCount = Count
G.RefreshGoals()

-- Zindan rehberi icin: bu alanda dusen hedef parcasi
function G.GoalDungeonNote(area)
    local out = {}
    for _, g in ipairs(G.GOALS) do
        if g.area == area and GoalState(g) ~= "done" then
            local st = GoalState(g)
            local miss = (Count(g.have) > 0 and g.needName) or (Count(g.need) > 0 and g.haveName) or (g.needName .. " + " .. g.haveName)
            out[#out + 1] = STAR .. LOC["|cffffd100HEDEF|r  "] .. (st == "both" and LOC["İki parça da sende, birine sağ tıkla"] or (g.npcName .. " → " .. miss))
                .. LOC["  |cff9e9584(birleşince|r |cffa335ee"] .. g.name .. "|r|cff9e9584)|r"
        end
    end
    return out
end

local goalLogin
ns.On("PLAYER_ENTERING_WORLD", function()
    G.RefreshGoals()
    if C_Timer then C_Timer.After(3, InstanceCheck) end
    if goalLogin then return end
    goalLogin = true
    if C_Timer then C_Timer.After(8, function() G.GoalReminder() end) else G.GoalReminder() end
end)
ns.On("PLAYER_LEVEL_UP", function(_, lvl)
    if C_Timer then C_Timer.After(3, function() G.GoalReminder(lvl) end) else G.GoalReminder(lvl) end
end)

G.SLOTS = ns.LT{
    { key = "weapon", label = LOC["Silah"], inv = { 16 }, loc = { INVTYPE_2HWEAPON = 1, INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1 } },
    { key = "offhand", label = LOC["Kalkan"], inv = { 17 }, loc = { INVTYPE_SHIELD = 1, INVTYPE_HOLDABLE = 1 } },
    { key = "head", label = LOC["Kafa"], inv = { 1 }, loc = { INVTYPE_HEAD = 1 } },
    { key = "neck", label = LOC["Boyun"], inv = { 2 }, loc = { INVTYPE_NECK = 1 } },
    { key = "shoulder", label = LOC["Omuz"], inv = { 3 }, loc = { INVTYPE_SHOULDER = 1 } },
    { key = "back", label = LOC["Pelerin"], inv = { 15 }, loc = { INVTYPE_CLOAK = 1 } },
    { key = "chest", label = LOC["Göğüs"], inv = { 5 }, loc = { INVTYPE_CHEST = 1, INVTYPE_ROBE = 1 } },
    { key = "wrist", label = LOC["Bilek"], inv = { 9 }, loc = { INVTYPE_WRIST = 1 } },
    { key = "hands", label = LOC["Eller"], inv = { 10 }, loc = { INVTYPE_HAND = 1 } },
    { key = "waist", label = LOC["Bel"], inv = { 6 }, loc = { INVTYPE_WAIST = 1 } },
    { key = "legs", label = LOC["Bacak"], inv = { 7 }, loc = { INVTYPE_LEGS = 1 } },
    { key = "feet", label = LOC["Ayak"], inv = { 8 }, loc = { INVTYPE_FEET = 1 } },
    { key = "finger", label = LOC["Yüzük"], inv = { 11, 12 }, loc = { INVTYPE_FINGER = 1 } },
    { key = "trinket", label = LOC["Takı"], inv = { 13, 14 }, loc = { INVTYPE_TRINKET = 1 } },
}
do
    local cls = ns.Class and ns.Class.token or "PALADIN"
    local shield = cls == "PALADIN" or cls == "WARRIOR" or cls == "SHAMAN"
    G.SLOTS[2].label = shield and LOC["Kalkan"] or LOC["Sol el"]
    -- uzak yuva: yay/tufek/arbalet/atilan (avci, haydut, savasci) ya da degnek (buyucu, rahip, kara buyucu)
    if cls == "HUNTER" or cls == "ROGUE" or cls == "WARRIOR" or cls == "MAGE" or cls == "PRIEST" or cls == "WARLOCK" then
        table.insert(G.SLOTS, 2, { key = "ranged", label = (cls == "MAGE" or cls == "PRIEST" or cls == "WARLOCK") and LOC["Değnek"] or LOC["Uzak"],
            inv = { 18 }, loc = { INVTYPE_RANGED = 1, INVTYPE_RANGEDRIGHT = 1, INVTYPE_THROWN = 1 } })
    end
end
local SLOT_BY_LOC = {}
for _, s in ipairs(G.SLOTS) do for loc in pairs(s.loc) do SLOT_BY_LOC[loc] = s end end
G.SlotForLoc = function(loc) return SLOT_BY_LOC[loc] end

-- Stat agirliklari Data/Weights.lua'da (ns.WEIGHTS; kullanici PalaRota2DB.weights ile degistirebilir).
-- tabs: yetenek agaci sirasi (oyunun sirasi); otomatik spec en cok puan verilen agaca gore secilir.
-- melee: silah dps'i puana girer; ranged: uzak silah dps'i
local WT = ns.WEIGHTS
local SPECS = ns.LT{
    PALADIN = { { key = "ret", label = "Ret", w = WT.RET, melee = true, flb = "retribution", tabs = { 3 } },
        { key = "holy", label = "Holy", w = WT.HOLY_PALA, flb = "holy", tabs = { 1 } },
        { key = "tank", label = "Tank", w = WT.PALA_TANK, melee = true, tabs = { 2 } } },
    WARRIOR = { { key = "dps", label = LOC["Hasar"], w = WT.MELEE_STR, melee = true, tabs = { 1, 2 } }, { key = "tank", label = "Tank", w = WT.TANK, melee = true, tabs = { 3 } } },
    ROGUE = { { key = "dps", label = LOC["Hasar"], w = WT.MELEE_AGI, melee = true } },
    HUNTER = { { key = "dps", label = LOC["Hasar"], w = WT.HUNTER, ranged = true } },
    MAGE = { { key = "dps", label = LOC["Hasar"], w = WT.CASTER } },
    WARLOCK = { { key = "dps", label = LOC["Hasar"], w = WT.CASTER } },
    PRIEST = { { key = "dps", label = "Shadow", w = WT.CASTER, tabs = { 3 } }, { key = "heal", label = LOC["Şifa"], w = WT.HEALER, tabs = { 1, 2 } } },
    SHAMAN = { { key = "dps", label = "Enhancement", w = WT.ENH, melee = true, tabs = { 2 } }, { key = "heal", label = LOC["Şifa"], w = WT.HEALER, tabs = { 3 } },
        { key = "ele", label = "Elemental", w = WT.CASTER, tabs = { 1 } } },
    DRUID = { { key = "dps", label = "Feral", w = WT.FERAL, tabs = { 2 } }, { key = "heal", label = LOC["Şifa"], w = WT.HEALER, tabs = { 3 } },
        { key = "bal", label = "Balance", w = WT.CASTER, tabs = { 1 } }, { key = "tank", label = "Tank", w = WT.TANK } },
}
local function ClassSpecs() return SPECS[ns.Class and ns.Class.token or "PALADIN"] or SPECS.PALADIN end
function G.Specs() return ClassSpecs() end
local function SpecInfo(key)
    for _, sp in ipairs(ClassSpecs()) do if sp.key == key then return sp end end
    return ClassSpecs()[1]
end
G.SpecInfo = SpecInfo
function G.SpecLabel(key) return SpecInfo(key).label end

local STATKEY = {
    ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
    ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi", ITEM_MOD_ATTACK_POWER_SHORT = "ap",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps", RESISTANCE0_NAME = "armor",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal", ITEM_MOD_SPELL_POWER_SHORT = "power", ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sdmg", ITEM_MOD_HIT_RATING_SHORT = "hitr", ITEM_MOD_CRIT_RATING_SHORT = "critr",
    ITEM_MOD_HASTE_RATING_SHORT = "haster", ITEM_MOD_EXPERTISE_RATING_SHORT = "expr",
}
local PATTERNS = {
    { "critical strike with spells by (%d+)%%", "scrit" },
    { "critical strike by (%d+)%%", "crit" },
    { "chance to hit by (%d+)%%", "hit" },
    { "healing done by spells and effects by up to (%d+)", "heal" },
    { "damage and healing done by magical spells and effects by up to (%d+)", "power" },
    { "damage done by magical spells and effects by up to (%d+)", "sdmg" },
    { "Increases spell power by (%d+)", "power" },
    { "expertise by (%d+)%%", "exp" },
    { "dodged or parried by (%d+)%%", "exp" },
    { "Restores (%d+) mana per 5 sec", "mp5" },
    { "%+(%d+) Attack Power", "ap" },
}

local cache = {}
local waiting = {}
local listeners = {}
function G.OnLoaded(fn) listeners[#listeners + 1] = fn end

local function Parse(id, link)
    local key = link or id
    local r = cache[key]
    if r then return r end
    local _, _, _, loc, icon, cls, sub = C_Item.GetItemInfoInstant(link or id)
    if not loc then return nil end
    if not C_Item.IsItemDataCachedByID(id) then
        if not waiting[id] then waiting[id] = true; C_Item.RequestLoadItemDataByID(id) end
        return nil, true
    end
    local name, _, quality, ilvl, reqLvl = C_Item.GetItemInfo(link or id)
    r = { id = id, link = link, loc = loc, icon = icon, cls = cls, sub = sub, name = name, q = quality or 1, ilvl = ilvl, req = reqLvl, st = {} }
    local stats = C_Item.GetItemStats(link or ("item:" .. id)) or {}
    -- GetItemStats'in verdigi stat tooltip'teki "Equip:" satirindan ikinci kez sayilmaz
    local fromStats = {}
    for k, v in pairs(stats) do local s = STATKEY[k]; if s then r.st[s] = (r.st[s] or 0) + v; fromStats[s] = true end end
    if C_TooltipInfo then
        local tip = link and C_TooltipInfo.GetHyperlink(link) or C_TooltipInfo.GetItemByID(id)
        for _, line in ipairs(tip and tip.lines or {}) do
            local lt, rt = line.leftText or "", line.rightText or ""
            for _, p in ipairs(PATTERNS) do
                local v = lt:match(p[1])
                if v and not fromStats[p[2]] then r.st[p[2]] = (r.st[p[2]] or 0) + tonumber(v) end
            end
            local sp = rt:match("Speed ([%d%.]+)") or lt:match("Speed ([%d%.]+)")
            if sp then r.speed = tonumber(sp) end
            if lt:match("^Classes:") and not lt:find((ns.Class and ns.Class.en) or "Paladin", 1, true) then r.noclass = true end
            -- kullanma / tetiklenme etkisi (puana dahil degil; listede "+etki" notu)
            if lt:match("^Use:") or lt:match("^Chance on hit:") or lt:match("^Equip: Chance") then r.proc = lt end
        end
    end
    cache[key] = r
    return r
end
G.Read = Parse

ns.On("GET_ITEM_INFO_RECEIVED", function(_, id, ok)
    if waiting[id] then
        waiting[id] = nil
        if not next(waiting) then for _, fn in ipairs(listeners) do pcall(fn) end end
    end
end)

-- Otomatik spec: en cok yetenek puani verilen agac (Forever: gizli degerlere dokunma)
local function TalentTab()
    if not GetNumTalentTabs or not GetTalentTabInfo then return nil end
    local okN, num = pcall(GetNumTalentTabs)
    if not okN or type(num) ~= "number" then return nil end
    local best, bestN = nil, 0
    for i = 1, num do
        local ok, a, _, c, _, e = pcall(GetTalentTabInfo, i)
        local n
        if ok then if type(a) == "number" then n = e else n = c end end   -- eski: ad, ikon, puan / yeni: id, ad, aciklama, ikon, puan
        if type(n) == "number" and not (issecretvalue and issecretvalue(n)) and n > bestN then best, bestN = i, n end
    end
    return best
end
function G.AutoSpec()
    local tab = TalentTab()
    if tab then
        for _, sp in ipairs(ClassSpecs()) do
            for _, t in ipairs(sp.tabs or {}) do if t == tab then return sp.key end end
        end
    end
    return ClassSpecs()[1].key
end

-- Ana spec: sinif basina ayar (paladin: eski gearSpec ayari). Ayar yoksa ya da "auto" ise yeteneklerden.
function G.SpecSetting()
    local cls = ns.Class and ns.Class.token or "PALADIN"
    local v = ns.db and ns.db.gearSpecBy and ns.db.gearSpecBy[cls]
    if v == nil and cls == "PALADIN" then v = ns.db and ns.db.gearSpec end
    return v or "auto"
end
function G.Spec()
    local v = G.SpecSetting()
    if v == "auto" then return G.AutoSpec() end
    return SpecInfo(v).key
end
function G.SetSpec(v)
    if not ns.db then return end
    local cls = ns.Class and ns.Class.token or "PALADIN"
    ns.db.gearSpecBy = ns.db.gearSpecBy or {}
    ns.db.gearSpecBy[cls] = v == "auto" and "auto" or SpecInfo(v).key
    if cls == "PALADIN" then ns.db.gearSpec = ns.db.gearSpecBy[cls] end
end

-- Kullanici agirliklari (PalaRota2DB.weights["SINIF:spec"]) varsayilanin ustune
local function Weights(sp)
    local cls = ns.Class and ns.Class.token or "PALADIN"
    local o = ns.db and type(ns.db.weights) == "table" and ns.db.weights[cls .. ":" .. sp.key]
    if type(o) ~= "table" then return sp.w end
    local w = {}
    for k, x in pairs(sp.w) do w[k] = x end
    for k, x in pairs(o) do if type(x) == "number" then w[k] = x end end
    return w
end
G.Weights = Weights

-- Iki yan yana gosterilen yol (odul karti, esya rehberi): sinifin ilk iki yolu; ana spec bunlarda degilse ikincinin yerine o
function G.SpecPair()
    local specs = ClassSpecs()
    local s1, s2 = specs[1], specs[2]
    local main = G.Spec()
    if s2 and main ~= s1.key and main ~= s2.key then s2 = SpecInfo(main) end
    return s1, s2
end

local function FLB() local a = _G.ForeverLevelingBiS_API; return a and (a.version or 1) >= 2 and a or nil end

function G.Score(r, spec)
    if not r or r.noclass then return nil end
    local sp = SpecInfo(spec or G.Spec())
    local api = FLB()
    if api and sp.flb then
        local main = api.GetSpec and api.GetSpec()
        if main == sp.flb then
            local s = api.ScoreItem(r.link or r.id)
            if s then return s end
        end
    end
    local w = Weights(sp)
    local v = 0
    for k, x in pairs(w) do if r.st[k] then v = v + r.st[k] * x end end
    if sp.ranged and (r.loc == "INVTYPE_RANGED" or r.loc == "INVTYPE_RANGEDRIGHT") then
        v = v + (r.st.dps or 0) * 6
    end
    if sp.melee then
        if r.loc == "INVTYPE_2HWEAPON" then
            v = v + (r.st.dps or 0) * 7
            local sp = r.speed or 0
            if sp >= 3.4 then v = v + 4 elseif sp >= 3.0 then v = v + 2 end
        elseif r.loc == "INVTYPE_WEAPON" or r.loc == "INVTYPE_WEAPONMAINHAND" then
            v = v + (r.st.dps or 0) * 5
        end
    end
    return math.floor(v * 10 + 0.5) / 10
end

-- Yuvada giyilenin puani (iki yuvali: dusuk olan degisir)
function G.Equipped(slot, spec)
    local best, low, lowLink = nil, nil, nil
    for _, inv in ipairs(slot.inv) do
        local link = GetInventoryItemLink("player", inv)
        local s = 0
        if link then
            local id = GetInventoryItemID("player", inv)
            local r = Parse(id, link)
            s = r and G.Score(r, spec) or 0
        end
        if not low or s < low then low, lowLink = s, link end
        best = math.max(best or 0, s)
    end
    return low or 0, lowLink
end

-- Kazanc: (aday - giyilen) / giyilen. Bos yuva: buyuk kazanc.
function G.Gain(r, spec)
    local slot = SLOT_BY_LOC[r.loc]
    if not slot then return nil end
    local s = G.Score(r, spec)
    if not s then return nil end
    local eq = G.Equipped(slot, spec)
    if eq <= 0 then return s > 0 and 1 or 0 end
    return (s - eq) / eq
end

-- Kullanilabilir mi: sinifin zirh turu (plaka/zincir 40'ta), silah turleri, siniflar satiri
-- zirh alt turu: 0 taki/yuzuk, 1 kumas, 2 deri, 3 zincir, 4 plaka, 6 kalkan
local ARMOR_MAX = { MAGE = 1, PRIEST = 1, WARLOCK = 1, ROGUE = 2, DRUID = 2, HUNTER = 3, SHAMAN = 3, WARRIOR = 4, PALADIN = 4 }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
-- silah alt turu: 0/1 balta, 2 yay, 3 tufek, 4/5 topuz, 6 polearm, 7/8 kilic, 10 asa, 13 yumruk, 15 hancer, 16 atilan, 18 arbalet, 19 degnek
local function Set(t) local o = {} for _, x in ipairs(t) do o[x] = true end return o end
local WEAPONS = {
    WARRIOR = Set { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18 },
    PALADIN = Set { 0, 1, 4, 5, 6, 7, 8 },
    HUNTER = Set { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
    ROGUE = Set { 2, 3, 4, 7, 13, 15, 16, 18 },
    PRIEST = Set { 4, 10, 15, 19 },
    SHAMAN = Set { 0, 1, 4, 5, 10, 13, 15 },
    MAGE = Set { 7, 10, 15, 19 },
    WARLOCK = Set { 7, 10, 15, 19 },
    DRUID = Set { 4, 5, 10, 13, 15 },
}
local function Usable(r, level)
    if r.noclass then return false end
    local cls = ns.Class and ns.Class.token or "PALADIN"
    if r.cls == 4 then
        local max = ARMOR_MAX[cls] or 4
        if r.sub == 6 then return SHIELD[cls] or false end
        if r.sub and r.sub >= 1 and r.sub <= 4 then
            -- plaka (savasci/paladin) ve zincir (avci/saman) 40'ta acilir; oncesinde bir alt tur
            if r.sub == max and (max == 4 or max == 3) and level < 40 then return false end
            if r.sub > max then return false end
        end
    elseif r.cls == 2 then
        local w = WEAPONS[cls]
        if w and not w[r.sub] then return false end
    end
    return true
end
G.Usable = Usable

-- Yuva icin seviyeye gore en iyi n aday. Donus: { {r, score, gain, kind, src, req, soon}, ... }, eksikVar
function G.Best(slot, spec, level, n)
    local db = ns.DB
    if not db or not db.G then return {} end
    level = level or UnitLevel("player")
    local out, loading = {}, false
    for id, g in pairs(db.G) do
        local req = g[1]
        if req <= level + 2 and req >= level - 14 then
            local _, _, _, loc = C_Item.GetItemInfoInstant(id)
            if loc and slot.loc[loc] then
                -- gorev odulu: gorev yapildiysa artik alinamaz
                local avail = true
                if g[5] == "q" then
                    avail = false
                    for _, q in ipairs(g[6]) do if not L.IsDone(q) then avail = true break end end
                end
                if avail then
                    local r, pending = Parse(id)
                    if pending then loading = true end
                    if r and Usable(r, math.max(level, req)) then
                        local sc = G.Score(r, spec)
                        if sc and sc > 0 then
                            out[#out + 1] = { r = r, score = sc, kind = g[5], src = g[6], req = req, soon = req > level }
                        end
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.score > b.score end)
    while #out > (n or 3) do table.remove(out) end
    -- hedef esya (Lightforged Blade gibi): ilk n'e girmese de yuvanin listesinde hep gorunsun
    if (n or 3) >= 3 then
        for _, gl in ipairs(G.GOALS) do
            local have = false
            for _, e in ipairs(out) do if e.r.id == gl.item then e.goal = true; have = true end end
            local st = GoalState(gl)
            local show = st ~= "done" and not (gl.npc and st == "none")
            if not have and show then
                local _, _, _, loc = C_Item.GetItemInfoInstant(gl.item)
                if loc and slot.loc[loc] then
                    local r, pending = Parse(gl.item)
                    if pending then loading = true end
                    local g = db.G[gl.item]
                    local req = g and g[1] or gl.level
                    if r then
                        out[#out + 1] = { r = r, score = G.Score(r, spec) or 0, kind = g and g[5] or (gl.npc and "d" or "q"),
                            src = g and g[6] or (gl.npc and { gl.npc }) or { gl.quests[#gl.quests] },
                            req = req, soon = req > level, goal = true }
                    end
                end
            end
        end
    end
    local eq = G.Equipped(slot, spec)
    for _, e in ipairs(out) do e.gain = eq > 0 and (e.score - eq) / eq or 1 end
    return out, loading
end

-- Bir adayin kaynagi: gorev (ad, veren NPC, bolge) ya da dusus (NPC, bolge/zindan)
function G.Source(e)
    local db = ns.DB
    if e.kind == "q" then
        local qid = e.src[1]
        local d = db.Q[qid]
        local giver = d and ns.OwnNpc(d[5]) and db.N[ns.OwnNpc(d[5])]
        local zone = d and ns.Zones.AreaName(d[16])
        return { kind = "q", quest = qid, name = d and d[1] or ("#" .. qid), npc = giver and giver[1], zone = zone, level = d and d[2] }
    end
    local nid = e.src[1]
    local n = db.N[nid]
    local spawns = n and ns.Zones.Spawns(n[4])
    local area = (spawns and spawns[1] and spawns[1].area) or (n and n[5])
    local zone = area and ns.Zones.AreaName(area)
    local map = (spawns and spawns[1] and spawns[1].map) or (area and ns.Zones.MapForArea(area))
    local info = map and C_Map.GetMapInfo(map)
    -- zindan: harita turu Dungeon, ya da NPC'nin hic acik dunya koordinati yok (instance ici)
    local dungeon = (info and Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Dungeon) or (n and not n[4] and n[5] ~= nil)
    return { kind = dungeon and "d" or "e", npc = n and n[1], zone = zone, npcId = nid, area = area }
end

-- Bir zindanin paladine uygun ganimeti: kaynak NPC'si o alanda olan dusus esyalari, kazanca gore.
-- Donus: { {r, score, gain, npc, req}, ... }, yukleniyor
function G.Loot(area, spec, n)
    local db = ns.DB
    if not db or not db.G then return {} end
    local level = UnitLevel("player")
    local out, loading = {}, false
    for id, g in pairs(db.G) do
        if g[5] == "d" then
            local nid
            for _, x in ipairs(g[6]) do local nd = db.N[x]; if nd and nd[5] == area then nid = x break end end
            if nid then
                local r, pending = Parse(id)
                if pending then loading = true end
                if r and Usable(r, math.max(level, g[1])) and SLOT_BY_LOC[r.loc] then
                    local sc = G.Score(r, spec)
                    if sc and sc > 0 then
                        local eq = G.Equipped(SLOT_BY_LOC[r.loc], spec)
                        out[#out + 1] = { r = r, score = sc, gain = eq > 0 and (sc - eq) / eq or 1, npc = db.N[nid][1], req = g[1] }
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.gain > b.gain end)
    while #out > (n or 6) do table.remove(out) end
    return out, loading
end
