local _, ns = ...
-- Sinif ve irk: veritabani tum siniflarin sinif gorevlerini ve irka ozel gorevleri tasir (tools/gen_v2.py).
-- Acilista oyuncuya ait olmayanlar D.Q'dan atilir; boylece motor, harita ve rehberler hic gormez.
-- Q[21] = sinif maskesi (1 << (sinifID-1)), Q[22] = irk maskesi (1 << (irkID-1)); yalniz kisitli gorevlerde.

local C = {}
ns.Class = C

local NAMES = {
    WARRIOR = "Savaşçı", PALADIN = "Paladin", HUNTER = "Avcı", ROGUE = "Haydut", PRIEST = "Rahip",
    SHAMAN = "Şaman", MAGE = "Büyücü", WARLOCK = "Kara Büyücü", DRUID = "Druid",
}

-- buyuk harf (string.upper Turkce harfleri cevirmez)
local UPPER = {
    WARRIOR = "SAVAŞÇI", PALADIN = "PALADİN", HUNTER = "AVCI", ROGUE = "HAYDUT", PRIEST = "RAHİP",
    SHAMAN = "ŞAMAN", MAGE = "BÜYÜCÜ", WARLOCK = "KARA BÜYÜCÜ", DRUID = "DRUİD",
}

-- Horde irklari (irk numarasi): Orc 2, Undead 5, Tauren 6, Troll 8 (+ ileride eklenenler)
local HORDE_RACE = { [2] = true, [5] = true, [6] = true, [8] = true, [9] = true, [10] = true }

-- Tarafa gore yer/kisi adlari (elle yazilmis notlar Alliance adlarini tasir)
local HORDE_NAMES = { { "Ironforge", "Orgrimmar" }, { "Deliana", "Mokvar" }, { "Stormwind", "Orgrimmar" } }
function ns.FX(s)
    if type(s) ~= "string" or C.faction ~= "H" then return s end
    for _, p in ipairs(HORDE_NAMES) do s = s:gsub(p[1], p[2]) end
    return s
end
-- NPC karsi tarafa mi dost (N[6] = "A"/"H")
function ns.IsFoeNpc(nid)
    local n = ns.DB and ns.DB.N[nid]
    return n and n[6] ~= nil and C.faction ~= nil and n[6] ~= C.faction or false
end

-- listedeki ilk (karsi tarafa ait olmayan) NPC numarasi
function ns.OwnNpc(list)
    if not list then return nil end
    for _, nid in ipairs(list) do if not ns.IsFoeNpc(nid) then return nid end end
    return nil
end

-- maske icinde bit var mi (bit kutuphanesi 32 biti asan maskelerde guvenilmez: aritmetik)
local function Has(mask, b) return math.floor(mask / b) % 2 == 1 end
C.Has = Has

-- Turkce disindaki dillerde oyunun kendi sinif adi (istemci dilinde)
function C.Rename()
    if not C.token then return end
    if ns.LANG == "trTR" then
        C.name = NAMES[C.token] or C.en or C.token
        C.upper = UPPER[C.token] or C.name:upper()
    else
        local loc = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[C.token]
        C.name = loc or C.en or C.token
        C.upper = C.name:upper()
    end
end

local pruned = false
local function Prune()
    local enName, token, classID = UnitClass("player")
    if not token then return false end
    local _, _, raceID = UnitRace("player")
    C.token, C.id, C.en = token, classID, enName
    C.name = NAMES[token] or enName or token
    C.upper = UPPER[token] or C.name:upper()
    -- taraf: "A" / "H"; karsi tarafin gorevleri (Q[4]) atilir. Okunamazsa (cok erken) irktan tahmin.
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    if fac == "Horde" then C.faction = "H" elseif fac == "Alliance" then C.faction = "A"
    elseif raceID then C.faction = HORDE_RACE[raceID] and "H" or "A" end
    ns.Faction = C.faction
    local foe = C.faction == "H" and "A" or (C.faction == "A" and "H" or nil)
    local cb = classID and 2 ^ (classID - 1)
    local rb = raceID and 2 ^ (raceID - 1)
    local D = ns.DB
    if not D or not D.Q then return true end
    local drop = {}
    for id, q in pairs(D.Q) do
        if (foe and q[4] == foe) or (cb and q[21] and not Has(q[21], cb)) or (rb and q[22] and not Has(q[22], rb)) then drop[#drop + 1] = id end
    end
    for _, id in ipairs(drop) do D.Q[id] = nil end
    -- sinif gorevleri listesi
    if D.C then
        local keep = {}
        for _, e in ipairs(D.C) do if D.Q[e[1]] then keep[#keep + 1] = e end end
        D.C = keep
    end
    -- zindan gorevleri
    for area, list in pairs(D.DQ or {}) do
        local keep = {}
        for _, id in ipairs(list) do if D.Q[id] then keep[#keep + 1] = id end end
        D.DQ[area] = keep
    end
    -- ekipman: baska sinifin gorev odulu ise at
    local gone = {}
    for item, g in pairs(D.G or {}) do
        if g[5] == "q" then
            local src = {}
            for _, id in ipairs(g[6] or {}) do if D.Q[id] then src[#src + 1] = id end end
            if #src == 0 then gone[#gone + 1] = item else g[6] = src end
        end
    end
    for _, item in ipairs(gone) do D.G[item] = nil end
    C.dropped = #drop
    C.Rename()
    return true
end

C.token, C.name, C.upper, C.en = "PALADIN", "Paladin", "PALADİN", "Paladin"   -- sinif okunamazsa (cok erken) gecici
pruned = Prune()
if not pruned then
    ns.On("PLAYER_LOGIN", function() if not pruned then pruned = Prune() end end)
end

function C.Is(token) return C.token == token end
