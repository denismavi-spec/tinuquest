"""PalaRota duman testi: sahte bir WoW ortaminda (LuaJIT) eklentiyi yukler, girisi tetikler ve
panel/ok/harita/kart/kitap/ayarlar fonksiyonlarini calistirip calisma anindaki hatalari yakalar.
Oyunun yerini tutmaz; nil erisimi, yanlis degisken adi gibi hatalari erken gosterir.

Kullanim:  python smoketest.py
"""
import os, re, sys
from lupa import luajit21

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(HERE, '..', 'addon', 'PalaRota')

MOCK = r'''
printed, timers, tickers, registry = {}, {}, {}, {}
clock = 1000
local MockMT
local Methods
local function newobj(kind)
    return setmetatable({ _kind = kind, _scripts = {}, _shown = true }, MockMT)
end
Methods = {
    SetScript = function(self, n, fn) self._scripts[n] = fn end,
    GetScript = function(self, n) return self._scripts[n] end,
    HookScript = function(self, n, fn)
        local old = self._scripts[n]
        self._scripts[n] = function(...) if old then old(...) end fn(...) end
    end,
    RegisterEvent = function(self, e) registry[e] = registry[e] or {}; table.insert(registry[e], self) end,
    Show = function(self) self._shown = true; if self._scripts.OnShow then self._scripts.OnShow(self) end end,
    Hide = function(self) self._shown = false; if self._scripts.OnHide then self._scripts.OnHide(self) end end,
    IsShown = function(self) return self._shown end,
    IsVisible = function(self) return self._shown end,
    SetShown = function(self, v) if v then self:Show() else self:Hide() end end,
    GetStringHeight = function() return 14 end, GetStringWidth = function() return 60 end,
    GetHeight = function() return 20 end, GetWidth = function() return 100 end,
    GetFrameLevel = function() return 5 end, GetScale = function() return 1 end,
    GetEffectiveScale = function() return 1 end, GetCenter = function() return 100, 100 end,
    GetPoint = function() return "CENTER", nil, "CENTER", 0, 0 end, GetNumPoints = function() return 1 end,
    GetParent = function(self) return self._parent or UIParent end,
    SetParent = function(self, p) self._parent = p end,
    SetTexture = function() return true end,
    GetText = function(self) return self._text end,
    SetText = function(self, t) self._text = t end,
    SetFormattedText = function(self, f, ...) self._text = f:format(...) end,
    GetName = function(self) return self._name end,
    NumLines = function() return 2 end, GetMinMaxValues = function() return 0, 1 end,
    GetValue = function() return 0 end, GetChecked = function() return false end,
    GetFont = function() return "Fonts\\ARIALN.TTF", 12, "" end,
    IsMouseOver = function() return false end,
    Click = function(self) if self._scripts.OnClick then self._scripts.OnClick(self, "LeftButton") end end,
}
MockMT = { __index = function(t, k)
    local m = Methods[k]
    if m then return m end
    if type(k) ~= "string" or not k:match("^%u") then return nil end -- ozel alanlar (nav, goal...) nil
    if k:match("^Create") then return function() return newobj(k) end end
    if k:match("^Get") or k:match("^Is") then return function() return nil end end
    return function() end
end }
function CreateFrame(kind, name, parent)
    local o = newobj(kind)
    o._name, o._parent = name, parent
    if name then _G[name] = o end
    return o
end
UIParent = newobj("Frame"); Minimap = newobj("Minimap"); GameTooltip = newobj("GameTooltip")
WorldMapFrame = newobj("Frame"); WorldMapFrame.ScrollContainer = newobj("Frame")
_G.print = function(...)
    local t = {}
    for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end
    table.insert(printed, table.concat(t, " "))
end
C_Timer = {
    After = function(_, fn) table.insert(timers, fn) end,
    NewTicker = function(_, fn) table.insert(tickers, fn); return { Cancel = function() end } end,
    NewTimer = function(_, fn) table.insert(timers, fn); return { Cancel = function() end } end,
}
GetTime = function() return clock end
time = os.time
date = os.date
issecretvalue = function() return false end
Enum = { UIMapType = { Zone = 3, Continent = 2 } }
local MAPS = { [1429] = "Elwynn Forest", [1433] = "Redridge Mountains", [1436] = "Westfall", [1431] = "Duskwood",
    [1437] = "Wetlands", [1432] = "Loch Modan", [1453] = "Stormwind City", [1455] = "Ironforge",
    [1426] = "Dun Morogh", [1438] = "Teldrassil", [1439] = "Darkshore", [1457] = "Darnassus",
    [1413] = "The Barrens", [1434] = "Stranglethorn Vale", [1417] = "Arathi Highlands", [1424] = "Hillsbrad Foothills" }
PLAYER_MAP, PX, PY = 1433, 0.30, 0.50
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
C_Map = {
    GetMapInfo = function(id) local n = MAPS[id]; return n and { name = n, mapType = 3 } end,
    GetBestMapForUnit = function() return PLAYER_MAP end,
    GetPlayerMapPosition = function() return CreateVector2D(PX, PY) end,
    GetWorldPosFromMapPos = function(map, v) local x, y = v:GetXY(); return 0, CreateVector2D(-y * 3000, -x * 3000 - map) end,
    -- oyundaki gibi: konum duz tablo {x, y}
    SetUserWaypoint = function(pt) USERWP = pt and { uiMapID = pt.uiMapID or 1433, position = { x = pt.x or 0.5, y = pt.y or 0.5 } } end,
    ClearUserWaypoint = function() USERWP = nil end,
    GetUserWaypoint = function() return USERWP end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, x = x, y = y } end }
C_SuperTrack = { SetSuperTrackedUserWaypoint = function() end, SetSuperTrackedQuestID = function() end }
QUESTS, LOG, COMPLETED = {}, {}, {}
C_QuestLog = {
    GetNumQuestLogEntries = function() return #LOG end,
    GetInfo = function(i) local id = LOG[i]; return id and { title = QUESTS[id].title, questID = id, isHeader = false, level = 20 } end,
    GetLogIndexForQuestID = function(id) for i, q in ipairs(LOG) do if q == id then return i end end end,
    IsQuestFlaggedCompleted = function(id) return COMPLETED[id] or false end,
    GetQuestObjectives = function(id) return QUESTS[id] and QUESTS[id].objectives or {} end,
    IsComplete = function(id) return QUESTS[id] and QUESTS[id].complete or false end,
    GetTitleForQuestID = function(id) return QUESTS[id] and QUESTS[id].title or ("Quest " .. id) end,
    GetSelectedQuest = function() return 0 end, SetSelectedQuest = function() end,
    RequestLoadQuestByID = function() end, GetQuestDifficultyLevel = function() return 20 end,
}
GetQuestLogQuestText = function() return "Hikaye metni", "Hedef metni" end
C_GossipInfo = { GetActiveQuests = function() return {} end, GetAvailableQuests = function() return {} end }
UnitLevel = function() return 20 end
UnitRace = function() return "Human", "Human" end
UnitClass = function() return "Paladin", "PALADIN" end
UnitName = function() return "Tinu" end
UnitFullName = function() return "Tinu", "Realm" end
GetRealmName = function() return "Realm" end
UnitXP = function() return 100 end
UnitXPMax = function() return 1000 end
UnitExists = function() return false end
UnitGUID = function() return nil end
UnitOnTaxi = function() return false end
IsInInstance = function() return false end
GetPlayerFacing = function() return 0.5 end
GetZoneText = function() return "Redridge Mountains" end
GetBindLocation = function() return "Lakeshire" end
InCombatLockdown = function() return false end
IsShiftKeyDown = function() return false end
IsModifiedClick = function() return false end
GetCVar = function() return "0" end
PlaySound = function() end
SOUNDKIT = { MAP_PING = 1, IG_MAINMENU_OPTION_CHECKBOX_ON = 2 }
-- esya taklidi: ID'ye gore slot, stat ve seviye (Gear.lua yolu calissin diye belirleyici)
local MOCK_LOCS = { "INVTYPE_CHEST", "INVTYPE_2HWEAPON", "INVTYPE_LEGS", "INVTYPE_FINGER", "INVTYPE_HEAD" }
local function mockId(v) return tonumber(v) or tonumber(tostring(v):match("item:(%d+)")) or 0 end
C_Item = {
    GetItemIconByID = function() return 134400 end,
    GetItemInfo = function(v) local id = mockId(v); return "Item" .. id, "item:" .. id, 2, 20, id % 40 + 1 end,
    GetItemInfoInstant = function(v)
        local id = mockId(v)
        local loc = MOCK_LOCS[id % 5 + 1]
        return id, "Armor", "Mail", loc, 1, loc == "INVTYPE_2HWEAPON" and 2 or 4, loc == "INVTYPE_2HWEAPON" and 8 or 3
    end,
    GetItemStats = function(link)
        local id = mockId(link)
        return { ITEM_MOD_STRENGTH_SHORT = id % 13, ITEM_MOD_STAMINA_SHORT = id % 7, RESISTANCE0_NAME = 100 }
    end,
    GetDetailedItemLevelInfo = function() return 20 end, RequestLoadItemDataByID = function() end,
}
C_TooltipInfo = { GetItemByID = function() return { lines = { { leftText = "(12.5 damage per second)", rightText = "Speed 3.60" } } } end }
GetInventoryItemID = function() return nil end
GetInventoryItemLink = function() return nil end
IsPlayerSpell = function() return false end
GetNumQuestChoices = function() return 0 end
ITEM_QUALITY_COLORS = {}
tinsert, tremove = table.insert, table.remove
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
function strsplit(sep, s)
    local out = {}
    for part in (s .. sep):gmatch("(.-)" .. sep:gsub("%p", "%%%0")) do out[#out + 1] = part end
    return unpack(out)
end
strtrim = function(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
SlashCmdList = {}
hooksecurefunc = function() end
UISpecialFrames = {}
HBD = { calls = 0 }
local function hb() HBD.calls = HBD.calls + 1 end
HBDmock = { AddWorldMapIconMap = hb, AddMinimapIconMap = hb, RemoveAllWorldMapIcons = hb,
    RemoveAllMinimapIcons = hb, IsMinimapIconOnEdge = function() return true end }
LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-Pins-2.0" then return HBDmock end end })
HBD_PINS_WORLDMAP_SHOW_PARENT = 1
C_PetBattles = { IsInBattle = function() return false end }
GetQuestID = function() return 97894 end
GetTitleText = function() return "Business in Auberdine" end
GetQuestText = function() return "Pleasure to make yer acquaintance!" end
GetObjectiveText = function() return "Check on Gorbold Steelhand." end
GetAddOnMetadata = function() return "0" end
C_AddOns = { GetAddOnMetadata = function() return "0" end, IsAddOnLoaded = function() return false end }
PalaRotaDB, PalaRotaIDs, PalaRotaLog, PalaRotaChar = nil, nil, nil, nil

function fire(event, ...)
    for _, f in ipairs(registry[event] or {}) do
        local fn = f._scripts.OnEvent
        if fn then
            local ok, err = pcall(fn, f, event, ...)
            if not ok then table.insert(printed, "OLAY HATASI " .. event .. ": " .. tostring(err)) end
        end
    end
end
function runTimers()
    for _ = 1, 5 do
        local t = timers
        timers = {}
        for _, fn in ipairs(t) do
            local ok, err = pcall(fn)
            if not ok then table.insert(printed, "ZAMANLAYICI HATASI: " .. tostring(err)) end
        end
        if #timers == 0 then break end
    end
end
function runTickers()
    clock = clock + 1
    for _, fn in ipairs(tickers) do
        local ok, err = pcall(fn)
        if not ok then table.insert(printed, "TICKER HATASI: " .. tostring(err)) end
    end
end
function try(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then table.insert(printed, "HATA [" .. label .. "]: " .. tostring(err)) end
end
'''


def toc_files():
    out = []
    for line in open(os.path.join(ADDON, 'PalaRota.toc'), encoding='utf-8'):
        line = line.strip()
        if line and not line.startswith('#'):
            out.append(line.replace('\\', os.sep))
    return out


def main():
    lua = luajit21.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(MOCK)
    ns = lua.table()
    load = lua.eval('function(src, name) return loadstring(src, name) end')
    errors = []
    for fn in toc_files():
        src = open(os.path.join(ADDON, fn), encoding='utf-8').read()
        chunk = load(src, '@' + fn)
        if isinstance(chunk, tuple) or chunk is None:
            errors.append(f'derleme: {fn}: {chunk}')
            continue
        try:
            chunk('PalaRota', ns)
        except Exception as ex:
            errors.append(f'yukleme: {fn}: {ex}')
    g = lua.globals()
    # Senaryo: 20. seviye, Redridge; logda Redridge questleri
    lua.execute(r'''
        QUESTS[125] = { title = "The Lost Tools", objectives = { { text = "Oslow's Toolbox: 0/1", numRequired = 1, numFulfilled = 0, finished = false, type = "item" } } }
        QUESTS[246] = { title = "Assessing the Threat", objectives = {
            { text = "Redridge Mongrel slain: 3/10", numRequired = 10, numFulfilled = 3, finished = false, type = "monster" },
            { text = "Redridge Poacher slain: 0/6", numRequired = 6, numFulfilled = 0, finished = false, type = "monster" } } }
        QUESTS[97894] = { title = "Business in Auberdine", objectives = {} }
        LOG = { 125, 246, 97894 }
    ''')
    lua.execute('fire("ADDON_LOADED", "PalaRota"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); runTimers()')
    steps = r'''
        local ns = ...
        try("Evaluate", ns.Evaluate)
        runTimers()
        try("RefreshUI", ns.RefreshUI)
        try("UpdatePins", ns.UpdatePins)
        try("UpdateArrow", ns.UpdateArrow)
        for _ = 1, 3 do runTickers() end
        try("PalaRotaArrow OnUpdate", function() if PalaRotaArrow and PalaRotaArrow._scripts.OnEnter then PalaRotaArrow._scripts.OnEnter(PalaRotaArrow) end end)
        try("Kart 125", ns.ShowQuestCard, 125)
        try("Kart 246", ns.ShowQuestCard, 246)
        try("Kart Forever", ns.ShowQuestCard, 97894)
        try("Kart bilinmeyen", ns.ShowQuestCard, 99999)
        try("Kitap", ns.ToggleJournal)
        try("Kitap 2", ns.ToggleJournal, 2)
        try("Kitap 3", ns.ToggleJournal, 3)
        try("Ayarlar", ns.ToggleOptions)
        try("slash quest", SlashCmdList.PALAROTA, "quest 7")
        try("slash tara", SlashCmdList.PALAROTA, "tara")
        runTickers()
        try("slash tara dur", SlashCmdList.PALAROTA, "tara dur")
        try("slash bolum", SlashCmdList.PALAROTA, "bolum")
        try("adim ileri", ns.StepForward)
        try("adim geri", ns.StepBack)
        fire("QUEST_LOG_UPDATE"); fire("QUEST_ACCEPTED", 246); fire("QUEST_TURNED_IN", 125, 100, 0)
        fire("QUEST_DETAIL"); runTimers()
        -- bolumlerin hepsini gez: her birinin ilk adimlarini degerlendir
        for _, c in ipairs(ns.chapters) do
            try("bolum " .. c.name, function() ns.GoToStep(1, c.name); ns.RefreshUI(); ns.UpdatePins(); ns.UpdateArrow() end)
        end
        runTimers()
    '''
    lua.eval('function(src, ns) local f = loadstring(src) f(ns) end')(steps, ns)
    printed = list(g.printed.values())
    for p in printed:
        if re.search(r'HATA|hata|error|attempt', p): errors.append(p)
    print('\n'.join(p for p in printed if not re.search(r'HATA|hata', p))[:1500])
    print('----')
    print('bolum sayisi', len(ns.chapters), ' harita cagrisi', g.HBD.calls)
    for e in errors: print('!!', e)
    print('HATA YOK' if not errors else f'{len(errors)} hata')


if __name__ == '__main__':
    main()
