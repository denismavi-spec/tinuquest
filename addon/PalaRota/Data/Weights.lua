local _, ns = ...
-- Stat agirliklari (Gear.lua puani). Seviye atlarken kaba ama savunulabilir degerler: ana stat = 1,
-- ikincil statlar ana stata gore; crit/hit yuzde basina (1% ~ 10-14 ana stat). Silah dps'i Gear.lua'da ayrica eklenir.
-- Kullanici kendi degerlerini yazabilir (kayit dosyasi PalaRota2DB.weights), ornek:
--   /run PalaRota2DB.weights = { ["WARRIOR:tank"] = { sta = 1.2, armor = 0.08 } }
-- Yazilan anahtarlar bu tablonun ustune gecer; /reload gerekmez.
--
-- Anahtarlar: str agi sta int spi ap (saldiri gucu) crit hit (%) scrit (buyu crit %) sdmg (buyu hasari)
-- heal (iyilestirme) power (hasar+iyilestirme) mp5 armor dps (silah, Gear.lua ekler) exp

local W = {}
ns.WEIGHTS = W

W.MELEE_STR = { str = 1, agi = 0.5, sta = 0.6, ap = 0.5, crit = 12, hit = 10, armor = 0.01 }     -- Arms/Fury, Ret, Enh
W.RET = { str = 1, agi = 0.5, sta = 0.6, int = 0.4, spi = 0.15, ap = 0.5, crit = 12, hit = 10, armor = 0.02, mp5 = 1 }
W.ENH = { str = 1, agi = 0.6, ap = 0.5, int = 0.3, sta = 0.6, crit = 12, hit = 10, mp5 = 0.5 }
W.MELEE_AGI = { agi = 1, str = 0.5, sta = 0.5, ap = 0.5, crit = 12, hit = 10 }                    -- Rogue
W.HUNTER = { agi = 1, ap = 0.5, int = 0.3, sta = 0.5, crit = 12, hit = 10, mp5 = 0.5 }
W.FERAL = { agi = 1, str = 1, sta = 0.7, ap = 0.5, crit = 12, hit = 10, armor = 0.02 }
W.TANK = { sta = 1, armor = 0.06, agi = 0.6, str = 0.5, hit = 4, crit = 3 }                       -- Prot, Bear
W.PALA_TANK = { sta = 1, armor = 0.06, str = 0.5, agi = 0.4, sdmg = 0.4, int = 0.3, hit = 4 }
W.CASTER = { sdmg = 1, power = 1, int = 0.7, spi = 0.4, sta = 0.6, scrit = 10, hit = 6, mp5 = 1 }  -- Mage, Warlock, Shadow, Ele, Balance
W.HEALER = { heal = 1, power = 1, mp5 = 2, int = 0.9, spi = 0.5, sta = 0.3, scrit = 10 }
W.HOLY_PALA = { heal = 1, power = 1, mp5 = 2.2, scrit = 13, int = 0.9, spi = 0.15, sta = 0.2, armor = 0.002 }
