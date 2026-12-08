local _, ns = ...
-- Bolge ve konum: QuestieDB alan numarasi -> ad -> harita (uiMapID); oyuncu konumu; dunya mesafesi.
-- Alan adi oyundan (C_Map.GetAreaInfo) gelir; boylece Forever'in yeni bolgeleri de elle liste gerektirmez.

local Z = {}
ns.Zones = Z

local mapByName
local function BuildMapIndex()
    mapByName = {}
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone
    for id = 1, 3000 do
        local info = C_Map.GetMapInfo(id)
        if info and info.name and info.name ~= "" then
            local k = info.name:lower()
            local prev = mapByName[k]
            if not prev or (info.mapType == zoneType and prev.type ~= zoneType) then
                mapByName[k] = { id = id, type = info.mapType }
            end
        end
    end
end

local areaName, areaMap = {}, {}
-- Bazi alan adlari harita adindan farkli (or. "Stormwind" -> "Stormwind City")
local ALIAS = { ["stormwind"] = "stormwind city", ["ironforge"] = "ironforge", ["the stockade"] = "stormwind city" }

function Z.AreaName(area)
    if not area then return nil end
    local n = areaName[area]
    if n == nil then
        n = C_Map.GetAreaInfo and C_Map.GetAreaInfo(area) or false
        areaName[area] = n
    end
    return n or nil
end

function Z.MapForArea(area)
    if not area then return nil end
    local m = areaMap[area]
    if m == nil then
        local n = Z.AreaName(area)
        if not mapByName then BuildMapIndex() end
        local e = n and (mapByName[n:lower()] or mapByName[ALIAS[n:lower()] or ""])
        m = e and e.id or false
        areaMap[area] = m
    end
    return m or nil
end

function Z.MapName(mapID)
    local info = mapID and C_Map.GetMapInfo(mapID)
    return info and info.name
end

-- Oyuncunun konumu: harita, x, y (0-1)
function Z.Player()
    local map = C_Map.GetBestMapForUnit("player")
    if not map or (issecretvalue and issecretvalue(map)) then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not pos then return nil end
    local x, y = pos:GetXY()
    if not x or (issecretvalue and issecretvalue(x)) then return nil end
    return map, x, y
end

-- Haritadaki nokta -> dunya koordinati (kita, x, y)
function Z.World(mapID, x, y)
    local ok, cont, w = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not ok or not cont or not w then return nil end
    local wx, wy = w:GetXY()
    return cont, wx, wy
end

-- Oyuncudan noktaya mesafe (yarda) ve yon acisi (radyan, dunya kuzeyinden). Ayni kitada degilse nil.
function Z.DistanceTo(mapID, x, y)
    local pm, px, py = Z.Player()
    if not pm then return nil end
    local c1, x1, y1 = Z.World(pm, px, py)
    local c2, x2, y2 = Z.World(mapID, x, y)
    if not c1 or not c2 or c1 ~= c2 then return nil end
    local dx, dy = x2 - x1, y2 - y1
    return math.sqrt(dx * dx + dy * dy), math.atan2(dy, dx)
end

-- Spawn dizesi "zone:x,y,r,n;x,y,r,n|zone:..." -> { {area, map, x, y, r, n}, ... } (x,y 0-1)
local parsed = {}
function Z.Spawns(s)
    if not s then return nil end
    local c = parsed[s]
    if c then return c end
    c = {}
    for zone, rest in s:gmatch("(%d+):([^|]+)") do
        local area = tonumber(zone)
        local map = Z.MapForArea(area)
        for x, y, r, n in rest:gmatch("([%d%.]+),([%d%.]+),([%d%.]+),(%d+)") do
            c[#c + 1] = { area = area, map = map, x = tonumber(x) / 100, y = tonumber(y) / 100, r = tonumber(r) / 100, n = tonumber(n) }
        end
    end
    parsed[s] = c
    return c
end

-- Bolge haritasindaki nokta -> gosterilen (ust) haritadaki konum (kita / dunya gorunumu icin).
-- Ayni haritaysa aynen doner; alt bolge degilse nil.
local rectCache = {}
function Z.Project(map, x, y, shown, loose)
    if not map or not shown then return nil end
    if map == shown then return x, y end
    local k = map * 100000 + shown
    local r = rectCache[k]
    if r == nil then
        r = false
        if C_Map.GetMapRectOnMap then
            local ok, l, rr, t, b = pcall(C_Map.GetMapRectOnMap, map, shown)
            if ok and l and rr and t and b and rr > l and b > t then r = { l, rr, t, b } end
        end
        rectCache[k] = r
    end
    if r then return r[1] + x * (r[2] - r[1]), r[3] + y * (r[4] - r[3]) end
    -- yedek yol: dunya koordinati uzerinden (GetMapRectOnMap yoksa ya da bos donerse)
    if C_Map.GetWorldPosFromMapPos and C_Map.GetMapPosFromWorldPos then
        local ok, cont, wp = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
        if ok and cont and wp then
            local ok2, _, mp = pcall(C_Map.GetMapPosFromWorldPos, cont, wp, shown)
            if ok2 and mp then
                local px, py = mp:GetXY()
                -- MapUtils uzaklastirinca komsu bolgeler de ayni tuvalde gorunur: harita disina
                -- tasan noktalari da kabul et (cok uzaktakiler haric)
                if px and loose then return px, py end
                if px and px >= -0.75 and px <= 1.75 and py >= -0.75 and py <= 1.75 then return px, py end
            end
        end
    end
    return nil
end

-- Bolge seviyesine cik: zindan/mikro/yetim harita -> ust bolge (ayni bolge mi karsilastirmasi icin)
local rootCache = {}
function Z.ZoneRoot(map)
    if not map then return nil end
    local r = rootCache[map]
    if r then return r end
    r = map
    local zoneType = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    for _ = 1, 6 do
        local info = C_Map.GetMapInfo(r)
        if not info or not info.mapType or info.mapType <= zoneType or not info.parentMapID or info.parentMapID == 0 then break end
        r = info.parentMapID
    end
    rootCache[map] = r
    return r
end

-- Zindanlar: alan, ad (yedek), seviye araligi, giris bolgesi (alan), giris x/y (yuzde, yedek; oyun girisi verirse o kullanilir)
Z.DUNGEONS = {
    { 1581, "The Deadmines", 17, 26, 40, 42.5, 71.7 },
    { 718, "Wailing Caverns", 17, 24, 17, 46.0, 36.4 },
    { 209, "Shadowfang Keep", 22, 30, 130, 44.8, 67.8 },
    { 719, "Blackfathom Deeps", 24, 32, 331, 14.2, 14.0 },
    { 717, "The Stockade", 24, 32, 1519, 50.5, 66.3 },
    { 721, "Gnomeregan", 29, 38, 1, 24.3, 39.8 },
    { 491, "Razorfen Kraul", 29, 38, 17, 42.3, 89.9 },
    { 796, "Scarlet Monastery", 34, 45, 85, 84.9, 30.6 },
    { 722, "Razorfen Downs", 37, 46, 17, 49.0, 93.9 },
    { 1337, "Uldaman", 41, 51, 3, 44.4, 12.2 },
    { 1176, "Zul'Farrak", 44, 54, 440, 39.2, 21.3 },
    { 2100, "Maraudon", 46, 55, 405, 29.1, 62.6 },
    { 1477, "Sunken Temple", 50, 60, 8, 69.9, 53.6 },
    { 1585, "Blackrock Depths", 52, 60, 51, 34.8, 85.3 },
    { 1583, "Blackrock Spire", 55, 60, 51, 34.8, 85.3 },
    { 2557, "Dire Maul", 55, 60, 357, 59.2, 45.1 },
    { 2057, "Scholomance", 58, 60, 28, 69.4, 72.8 },
    { 2017, "Stratholme", 58, 60, 139, 31.3, 15.7 },
}
local dungeonBy = {}
for _, d in ipairs(Z.DUNGEONS) do dungeonBy[d[1]] = d end
-- QuestieDB'de ayni zindanin ikinci alan numaralari
dungeonBy[1584] = dungeonBy[1585]; dungeonBy[25] = dungeonBy[1583]
function Z.Dungeon(area) return area and dungeonBy[area] end

-- Zindan girisi: oyunun giris noktasi (C_EncounterJournal) varsa o, yoksa yedek koordinat
local entCache = {}
function Z.DungeonEntrance(D)
    local e = entCache[D[1]]
    if e then return e end
    local map = Z.MapForArea(D[5])
    local name = (Z.AreaName(D[1]) or D[2]):lower()
    e = { map = map, x = D[6] / 100, y = D[7] / 100, approx = true }
    if map and C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap then
        local ok, list = pcall(C_EncounterJournal.GetDungeonEntrancesForMap, map)
        for _, en in ipairs(ok and list or {}) do
            local n = (en.name or ""):lower()
            if n ~= "" and en.position and (n == name or n:find(name, 1, true) or name:find(n, 1, true) or n:find(D[2]:lower(), 1, true)) then
                e.x, e.y = en.position:GetXY(); e.approx = false
                break
            end
        end
    end
    entCache[D[1]] = e
    return e
end

-- Cografi olmayan sahte bolgeler (QuestieDB siralama kategorileri: Crafting, sinif adlari, meslekler, etkinlikler)
local PSEUDO = {}
for _, s in ipairs({ "crafting", "professions", "alchemy", "blacksmithing", "enchanting", "engineering", "herbalism", "leatherworking",
    "mining", "skinning", "tailoring", "jewelcrafting", "inscription", "cooking", "fishing", "first aid", "archaeology", "lockpicking",
    "seasonal", "special", "epic", "legendary", "reputation", "invasion", "battlegrounds", "pvp", "events", "darkmoon faire",
    "lunar festival", "love is in the air", "children's week", "midsummer", "midsummer fire festival", "harvest festival",
    "hallow's end", "brewfest", "pilgrim's bounty", "winter veil", "feast of winter veil", "noblegarden", "day of the dead",
    "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid", "death knight", "monk", "demon hunter" }) do
    PSEUDO[s] = true
end
function Z.IsClassName(name)
    if not name or name == "" then return false end
    local k = name:lower()
    for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
        for tok, n in pairs(t) do
            if type(n) == "string" and n:lower() == k then return true end
            if type(tok) == "string" and tok:lower() == k then return true end
        end
    end
    return k == "warrior" or k == "paladin" or k == "hunter" or k == "rogue" or k == "priest" or k == "shaman"
        or k == "mage" or k == "warlock" or k == "druid"
end
function Z.IsPseudoZone(area, name)
    if area and area < 0 then return true end
    name = name or Z.AreaName(area)
    if not name or name == "" then return true end
    if PSEUDO[name:lower()] or Z.IsClassName(name) then return true end
    if area and dungeonBy[area] then return false end
    return area ~= nil and Z.MapForArea(area) == nil
end

function Z.ResetCache()
    mapByName = nil; areaMap = {}
end
