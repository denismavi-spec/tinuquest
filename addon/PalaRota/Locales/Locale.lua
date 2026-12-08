local _, ns = ...
-- Dil sistemi. Kaynak metin Turkce yazilir ve anahtar olarak kullanilir: LOC["Görev Defteri"].
-- Sira: secilen dil -> enUS -> anahtarin kendisi (Turkce). trTR'de anahtar aynen doner (davranis birebir ayni).
-- Dil secimi: PalaRota2DB.lang (Ayarlar > Dil, /tq dil <kod>). Yoksa istemci dili (GetLocale).
-- Not: dosya yuklenirken kayitli ayar henuz okunmaz; yukleme aninda kurulan tablolar metni anahtar olarak tutar,
-- gosterirken LOC[...] uygulanir.

ns.LOCALE = ns.LOCALE or {}
ns.LANGS = { "enUS", "deDE", "esES", "frFR", "itIT", "trTR" }
ns.LANG_NAMES = { enUS = "English", deDE = "Deutsch", esES = "Español", frFR = "Français", itIT = "Italiano", trTR = "Türkçe" }
local MAP = { enUS = "enUS", enGB = "enUS", deDE = "deDE", esES = "esES", esMX = "esES", frFR = "frFR", itIT = "itIT", trTR = "trTR" }
local ALIAS = { en = "enUS", de = "deDE", es = "esES", fr = "frFR", it = "itIT", tr = "trTR" }

function ns.ClientLang()
    local l = GetLocale and GetLocale() or "enUS"
    return MAP[l] or "enUS"
end
-- "de", "DE", "deDE", "esMX" -> desteklenen kod; taninmazsa nil
function ns.NormLang(code)
    if type(code) ~= "string" or code == "" then return nil end
    local c = code:gsub("%s", "")
    if MAP[c] then return MAP[c] end
    local low = c:lower()
    if ALIAS[low] then return ALIAS[low] end
    for k, v in pairs(MAP) do if k:lower() == low then return v end end
    return nil
end

-- Yukleme sirasinda anahtar (Turkce) doner; ADDON_LOADED'da gercek dil secilir ve ns.LT tablolari cevrilir.
ns.LANG = "trTR"
local loadTables = {}
-- Yukleme aninda kurulan metin tablolari: ns.LT{ ... } ile isaretlenir, dil belli olunca yerinde cevrilir.
function ns.LT(t) loadTables[#loadTables + 1] = t; return t end

ns.L = setmetatable({}, { __index = function(_, k)
    if k == nil then return "" end
    if ns.LANG == "trTR" then return k end
    local t = ns.LOCALE[ns.LANG]
    local v = t and t[k]
    if v == nil then
        local e = ns.LOCALE.enUS
        v = e and e[k]
    end
    return v or k
end })

-- Turkce mi gosteriliyor (gorev ozetleri vb. Turkce veri yalniz bu durumda)
function ns.IsTR() return ns.LANG == "trTR" end

-- ADDON_LOADED'da cagrilir. existed: kayit dosyasi bu surumden once vardi (eski Turkce kullanici).
function ns.InitLang(db, existed)
    if db.lang == nil and existed then db.lang = "trTR" end   -- yukseltmede Turkce kalir
    ns.LANG = ns.NormLang(db.lang) or ns.ClientLang()
    if ns.LANG ~= "trTR" then
        local seen = {}
        local function Walk(t)
            if seen[t] then return end
            seen[t] = true
            for k, v in pairs(t) do
                if type(v) == "string" then t[k] = ns.L[v]
                elseif type(v) == "table" then Walk(v) end
            end
        end
        for _, t in ipairs(loadTables) do Walk(t) end
    end
    if ns.Class and ns.Class.Rename then ns.Class.Rename() end
end

function ns.SetLang(code)
    local v = code == "auto" and "auto" or ns.NormLang(code)
    if not v or not ns.db then return false end
    ns.db.lang = v ~= "auto" and v or false
    ns.LANG = (v ~= "auto" and v) or ns.ClientLang()
    return true
end
