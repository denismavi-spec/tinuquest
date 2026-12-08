"""TinuQuest (PalaRota 2.0) duman testi: smoketest.MOCK uzerinde 2.0 toc'unu yukler, her dil ve
birkac sinif icin girisi tetikler, paneli / defteri / rehberleri / ayarlari / komutlari calistirir.
Ayrica her yerel dil dosyasinda enUS'e gore eksik anahtar olmadigini denetler.

  python tools/smoke_v2.py           (tum siniflar x tum diller)
"""
import os, re, sys
from lupa import luajit21
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import smoketest

ADDON = smoketest.ADDON
LOCALES = ['enUS', 'deDE', 'esES', 'frFR', 'itIT', 'trTR']
CLASSES = [('Warrior', 'WARRIOR', 1), ('Paladin', 'PALADIN', 2), ('Hunter', 'HUNTER', 3),
           ('Priest', 'PRIEST', 5), ('Mage', 'MAGE', 8), ('Druid', 'DRUID', 11)]

WAR, HUN, ROG, PRI = ('Warrior', 'WARRIOR', 1), ('Hunter', 'HUNTER', 3), ('Rogue', 'ROGUE', 4), ('Priest', 'PRIEST', 5)
SHA, MAG, LOCK, DRU, PAL = ('Shaman', 'SHAMAN', 7), ('Mage', 'MAGE', 8), ('Warlock', 'WARLOCK', 9), ('Druid', 'DRUID', 11), ('Paladin', 'PALADIN', 2)
HORDE = [(('Orc', 'Orc', 2), [WAR, HUN, ROG, SHA, LOCK]),
         (('Undead', 'Scourge', 5), [WAR, ROG, PRI, MAG, LOCK]),
         (('Tauren', 'Tauren', 6), [WAR, HUN, SHA, DRU]),
         (('Troll', 'Troll', 8), [WAR, HUN, ROG, PRI, SHA, MAG])]
ALLIANCE = [(('Human', 'Human', 1), [WAR, PAL, ROG, PRI, MAG, LOCK]),
            (('Dwarf', 'Dwarf', 3), [WAR, PAL, HUN, ROG, PRI]),
            (('NightElf', 'NightElf', 4), [WAR, HUN, ROG, PRI, DRU]),
            (('Gnome', 'Gnome', 7), [WAR, ROG, MAG, LOCK])]

EXTRA = r'''
local _G = _G
setmetatable(_G, { __index = function(t, k)
    if type(k) == "string" and (k:match("^C_") ) then local v = setmetatable({}, { __index = function() return function() return nil end end }); rawset(t, k, v); return v end
    if type(k) == "string" and k:match("^[A-Z][a-z]") and not k:match("Frame$") and not k:match("^PalaRota") and not k:match("^ForeverLeveling") and not k:match("^TinuQuest") then return function() return nil end end
    return nil
end })
MOCK_LOCALE = MOCK_LOCALE or "enUS"
GetLocale = function() return MOCK_LOCALE end
UnitClass = function() return MOCK_CLASS[1], MOCK_CLASS[2], MOCK_CLASS[3] end
MOCK_RACE = MOCK_RACE or { "Human", "Human", 1 }
MOCK_FACTION = MOCK_FACTION or "Alliance"
UnitRace = function() return MOCK_RACE[1], MOCK_RACE[2], MOCK_RACE[3] end
UnitFactionGroup = function() return MOCK_FACTION, MOCK_FACTION end
UnitName = UnitName or function() return "Tester" end
MOCK_LEVEL = MOCK_LEVEL or 20
UnitLevel = function() return MOCK_LEVEL end
GetTalentTabInfo = function(i) return "Tab" .. i, "icon", (i == 3 and 5 or 0), "file" end
GetNumTalentTabs = function() return 3 end
debugstack = function(e) return tostring(e) .. ' ' .. debug.traceback() end
for k, f in pairs({ GetItemInfoInstant = function() return nil end, IsItemDataCachedByID = function() return true end, RequestLoadItemDataByID = function() end, GetItemQualityColor = function() return 1, 1, 1 end }) do if not C_Item[k] then C_Item[k] = f end end
do
    local mt = getmetatable(CreateFrame("Frame"))
    local old = mt.__index
    local NUM = { GetVerticalScroll = 0, GetHorizontalScroll = 0, GetVerticalScrollRange = 0, GetLeft = 0, GetRight = 100, GetTop = 100, GetBottom = 0, GetAlpha = 1, GetValue = 0, GetLineHeight = 12 }
    mt.__index = function(t, k) if NUM[k] then local v = NUM[k]; return function() return v end end return old(t, k) end
end
if WorldMapFrame then
    WorldMapFrame.ScrollContainer = WorldMapFrame.ScrollContainer or CreateFrame("Frame")
    rawset(WorldMapFrame.ScrollContainer, "Child", CreateFrame("Frame"))
end
UnitXP = function() return 1000 end
UnitXPMax = function() return 5000 end
GetXPExhaustion = function() return 0 end
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGBA = function(c) return c.r, c.g, c.b, c.a end, GetRGB = function(c) return c.r, c.g, c.b end } end
geterrorhandler = function() return function(e) table.insert(printed, 'HATA: ' .. tostring(e)) end end
'''

STEPS = r'''
local ns = ...
local function T(label, fn, ...) try(label, fn, ...) end
local S = SlashCmdList.PALAROTAV
T("slash bos", S, "")
runTimers(); for _ = 1, 3 do runTickers() end
for _, c in ipairs({ "defter", "ayarlar", "harita", "harita bilgi", "minimap", "ok", "teklif", "odul", "an", "an seviye", "an bolge", "an teslim", "spec", "esya", "boy 700", "olcek 1", "hareket", "hareket", "savas", "savas", "hosgeldin", "lang", "dil", "yardim", "xyz" }) do
    T("slash " .. c, S, c)
end
T("defter", ns.Journal.Toggle)
for _, tab in ipairs({ 1, 2, 3, 4 }) do T("defter sekme " .. tab, ns.Journal.Tab, tab) end
T("defter sekme 2b", ns.Journal.Tab, 2)
for i = 1, 6 do T("rehber " .. i, ns.Guides.Sub, i) end
if ns.Settings then T("ayarlar", ns.Settings.Toggle); T("karsilama", ns.Settings.Welcome, true) end
if ns.Demo and ns.Demo.Toggle then T("demo", ns.Demo.Toggle); T("demo kapat", ns.Demo.Toggle) end
runTimers()
'''


def check_locales():
    lua = luajit21.LuaRuntime(unpack_returned_tuples=True)
    errs, counts = [], {}
    tables = {}
    for loc in LOCALES:
        p = os.path.join(ADDON, 'Locales', loc + '.lua')
        if not os.path.exists(p):
            errs.append('dil dosyasi yok: ' + loc); continue
        src = open(p, encoding='utf-8').read()
        ns = lua.eval('function() local L = {}; return { LOCALE = { } } end')()
        f = lua.eval('function(src, name) return loadstring(src, name) end')(src, '@' + loc)
        if isinstance(f, tuple) or f is None:
            errs.append('derleme ' + loc + ': ' + str(f)); continue
        f('PalaRota', ns)
        t = ns.LOCALE[loc]
        tables[loc] = dict(t.items()) if t is not None else {}
        counts[loc] = len(tables[loc])
    en = tables.get('enUS', {})
    for loc, t in tables.items():
        if loc in ('enUS', 'trTR'): continue
        miss = [k for k in en if k not in t]
        extra = [k for k in t if k not in en]
        if miss: errs.append('%s: %d eksik anahtar, ornek: %r' % (loc, len(miss), miss[:3]))
        if extra: errs.append('%s: %d fazla anahtar, ornek: %r' % (loc, len(extra), extra[:3]))
        for k, v in t.items():
            if k in en and k.count('%') != v.count('%'):
                errs.append('%s: bicim (%%) sayisi farkli: %r -> %r' % (loc, k, v))
    # kaynakta L[...] ile istenen her anahtar enUS'te olmali
    used = set()
    for dp, dn, fn in os.walk(ADDON):
        for f in fn:
            if f.endswith('.lua') and 'Locales' not in dp:
                s = open(os.path.join(dp, f), encoding='utf-8').read()
                for m in re.finditer(r'\bLOC\["((?:[^"\\]|\\.)*)"\]', s):
                    used.add(lua.eval('"' + m.group(1) + '"'))
    miss = [k for k in used if k not in en]
    if miss: errs.append('enUS: kaynakta kullanilan %d anahtar yok, ornek: %r' % (len(miss), miss[:3]))
    return errs, counts, len(used)


def run(locale, cls, lang=None, race=('Human', 'Human', 1), faction='Alliance', level=20):
    lua = luajit21.LuaRuntime(unpack_returned_tuples=True)
    g = lua.globals()
    g.MOCK_LOCALE = locale
    g.MOCK_CLASS = lua.table(*cls)
    g.MOCK_RACE = lua.table(*race)
    g.MOCK_FACTION = faction
    g.MOCK_LEVEL = level
    lua.execute(smoketest.MOCK)
    lua.execute(EXTRA)
    ns = lua.table()
    load = lua.eval('function(src, name) return loadstring(src, name) end')
    errors = []
    for fn in smoketest.toc_files():
        src = open(os.path.join(ADDON, fn), encoding='utf-8').read()
        chunk = load(src, '@' + fn)
        if isinstance(chunk, tuple) or chunk is None:
            errors.append(f'derleme: {fn}: {chunk}'); continue
        try:
            chunk('PalaRota', ns)
        except Exception as ex:
            errors.append(f'yukleme: {fn}: {ex}')
    if lang:
        lua.execute('PalaRota2DB = { lang = "%s" }' % lang)
    lua.execute('fire("ADDON_LOADED", "PalaRota"); fire("PLAYER_LOGIN"); fire("PLAYER_ENTERING_WORLD"); runTimers()')
    lua.eval('function(src, ns) local f = loadstring(src) f(ns) end')(STEPS, ns)
    # taraf denetimi: karsi tarafin gorevi kalmamali, vereni/teslimcisi karsi tarafin NPC'si olan hedef gosterilmemeli
    foe = 'A' if faction == 'Horde' else 'H'
    chk = lua.eval('''function(ns, foe)
        local bad, n, tgt = 0, 0, 0
        for id, q in pairs(ns.DB.Q) do
            n = n + 1
            if q[4] == foe then bad = bad + 1 end
            for _, f in ipairs({ ns.Engine.GiverTargets, ns.Engine.TurnInTargets }) do
                local ok, t = pcall(f, id)
                for _, x in ipairs(ok and t or {}) do
                    local nd = x.npc and ns.DB.N[x.npc]
                    if nd and nd[6] == foe then tgt = tgt + 1 end
                end
            end
        end
        return bad, n, tgt, ns.Faction
    end''')
    bad, nq, tgt, fac = chk(ns, foe)
    if bad: errors.append('karsi taraf gorevi kaldi: %d' % bad)
    if tgt: errors.append('karsi taraf NPC hedefi: %d' % tgt)
    if fac != faction[0]: errors.append('ns.Faction yanlis: %s' % fac)
    printed = [str(p) for p in g.printed.values()]
    for p in printed:
        if re.search(r'HATA|error|attempt to', p): errors.append(p)
    info = {
        'lang': ns.LANG,
        'class': ns.Class and ns.Class.token,
        'specs': [str(s.key) for s in ns.Gear.Specs().values()] if ns.Gear else [],
        'spec': ns.Gear.Spec() if ns.Gear else None,
        'classQuests': len(list(ns.DB.C.values())) if ns.DB and ns.DB.C else 0,
        'printed': printed,
        'quests': nq,
    }
    return errors, info


def main():
    total = 0
    errs, counts, used = check_locales()
    print('anahtar (kaynakta kullanilan):', used)
    for k, v in counts.items(): print('  %s: %d' % (k, v))
    for e in errs: print('!!', e)
    total += len(errs)
    for loc in LOCALES:
        for cls in CLASSES:
            e, info = run(loc, cls)
            tag = '%s/%s' % (loc, cls[1])
            if loc == 'enUS' or e:
                print('%-14s dil=%s sinif=%s spec=%s yollar=%s sinif gorevi=%d %s' % (tag, info['lang'], info['class'], info['spec'], ','.join(info['specs']), info['classQuests'], 'OK' if not e else ''))
            if info['class'] != cls[1]: e.append('sinif yanlis: %s' % info['class'])
            for x in e[:8]: print('  !!', x)
            total += len(e)
    # Horde: her irk/sinif birlesimi, birkac seviyede (enUS + bir Turkce tur)
    for race, classes in HORDE:
        for cls in classes:
            for lvl in (5, 30, 60):
                e, info = run('enUS', cls, race=race, faction='Horde', level=lvl)
                if info['class'] != cls[1]: e.append('sinif yanlis: %s' % info['class'])
                print('Horde %-7s %-8s sv%-2d gorev=%d sinif gorevi=%d spec=%s %s' % (race[0], cls[1], lvl, info['quests'], info['classQuests'], info['spec'], 'OK' if not e else ''))
                for x in e[:8]: print('  !!', x)
                total += len(e)
    for race, classes in ALLIANCE:
        for cls in classes:
            e, info = run('enUS', cls, race=race, faction='Alliance', level=30)
            print('Alliance %-9s %-8s gorev=%d sinif gorevi=%d %s' % (race[0], cls[1], info['quests'], info['classQuests'], 'OK' if not e else ''))
            for x in e[:8]: print('  !!', x)
            total += len(e)
    e, info = run('trTR', ('Shaman', 'SHAMAN', 7), race=('Tauren', 'Tauren', 6), faction='Horde', level=40)
    print('trTR Tauren Shaman: %s' % ('OK' if not e else ''))
    for x in e[:8]: print('  !!', x)
    total += len(e)
    # dil ayari: enUS istemcide kayitli tr secimi Turkce kalir
    e, info = run('enUS', CLASSES[1], 'trTR')
    if info['lang'] != 'trTR': e.append('kayitli dil secimi uygulanmadi: %s' % info['lang'])
    print('enUS istemci + lang=trTR -> dil=%s' % info['lang'])
    for x in e[:8]: print('  !!', x)
    total += len(e)
    print('HATA YOK' if not total else '%d sorun' % total)
    return total


if __name__ == '__main__':
    sys.exit(1 if main() else 0)
