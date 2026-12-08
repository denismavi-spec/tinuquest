local _, ns = ...
local LOC = ns.L
-- Gorsel onay icin demo: prototipteki ornek verilerle panel (gercek oyun verisi degil).
-- /rota demo · bir gorev satirina tikla = hedef olur · sag tik = sabitle

local D = {}
ns.Demo = D

local Q = ns.LT{
    { id = "raptor", group = "ready", name = "Raptor Mastery", obj = LOC["Teslim et · Hemet Nesingwary"], prog = "10/10", pct = 1, dist = "420 yd", meta = LOC["420 yd · ~2 dk"], diff = "yellow", type = "turnin", short = LOC["Teslim · Hemet"] },
    { id = "panther", group = "here", name = "Panther Mastery", obj = LOC["Öldür · Shadowmaw Panther"], prog = "6/10", pct = 0.6, dist = "180 yd", meta = LOC["180 yd · ~1 dk"], diff = "yellow", type = "kill", short = "Shadowmaw Panther" },
    { id = "shards", group = "here", name = "Singing Blue Shards", obj = LOC["Topla · Singing Crystal Shard"], prog = "7/10", pct = 0.7, dist = "340 yd", meta = LOC["340 yd · ~2 dk"], diff = "green", type = "collect" },
    { id = "kurzen", group = "here", name = "Colonel Kurzen", obj = LOC["Öldür · Colonel Kurzen"], prog = "0/1", pct = 0, dist = "610 yd", meta = LOC["610 yd · ~4 dk"], diff = "orange", type = "kill" },
    { id = "plague", group = "other", name = "Hints of a New Plague?", obj = LOC["Bul · Forsaken Courier"], prog = "0/1", pct = 0, dist = "Arathi", meta = "Arathi Highlands", diff = "green", type = "goto", zoneOther = "Arathi Highlands", route = LOC["Booty Bay → Menethil Harbor uçuşu, sonra kuzeye"] },
    { id = "badges", group = "other", name = "Stromgarde Badges", obj = LOC["Topla · Syndicate Emblem"], prog = "4/10", pct = 0.4, dist = "Arathi", meta = "Arathi Highlands", diff = "yellow", type = "collect", zoneOther = "Arathi Highlands", route = LOC["Refuge Pointe uçuş noktası en yakın"] },
    { id = "ring", group = "other", name = "Grime-Encrusted Ring", obj = LOC["Zindan · Gnomeregan"], prog = "0/1", pct = 0, dist = "Gnomeregan", meta = "Dun Morogh", diff = "gray", type = "dungeon", zoneOther = "Gnomeregan", route = LOC["Ironforge uçuşu → batı tüneli"] },
    { id = "slime", group = "unknown", name = "Sword in the Slime", obj = LOC["Bul · kayıp kılıç"], prog = "0/1", pct = 0, dist = "—", meta = LOC["konum yok"], diff = "green", type = "unknown", unknown = true, hint = LOC["Görev metninden ipucu: balçık yaratıkları olan bölgelere bak."] },
}

local sel, pinned, first = "panther", false, true

local function View(animateTarget)
    local cur
    for _, q in ipairs(Q) do q.selected = (q.id == sel); if q.id == sel then cur = q end end
    local chain = { { type = cur.type, label = LOC["şimdi"] } }
    for _, q in ipairs(Q) do
        if #chain < 3 and q.id ~= sel and (q.group == "here" or q.group == "ready") then chain[#chain + 1] = { type = q.type, label = q.dist } end
    end
    return {
        zone = "Stranglethorn Vale", zoneRange = "30–45", available = 6,
        level = "40", xpPct = 0.62, restedPct = 0.14, xpLeft = LOC["Sv 41'e 31.240 XP"],
        logCount = 8,
        now = {
            name = cur.name, obj = cur.obj, count = cur.prog, pct = cur.pct, meta = cur.meta, type = cur.type, short = cur.short or cur.name, dist = cur.dist,
            reason = pinned and "pinned" or (cur.group == "ready" and "ready" or "nearest"),
            zoneOther = cur.zoneOther, route = cur.route, unknown = cur.unknown, hint = cur.hint, chain = chain,
        },
        list = Q,
        sug = {
            { name = "Tiger Mastery", sub = "Ajeck Rouack · 300 yd", xp = "2.250 XP", diff = "yellow" },
            { name = "Bloodscalp Ears", sub = "Kebok · Booty Bay", xp = "2.700 XP", diff = "orange" },
        },
    }
end

local function Render(animateTarget, animateList)
    ns.Tracker.Render(View(animateTarget), {
        animateTarget = animateTarget, animateList = animateList,
        onPick = function(q, btn)
            if btn == "RightButton" then pinned = not pinned else sel = q.id; pinned = false end
            Render(true, false)
        end,
    })
end

function D.Toggle()
    if ns.Tracker.IsShown() then ns.Tracker.Hide() return end
    ns.Tracker.Show(true)
    Render(not first, true)
    first = false
    local p = _G.PalaRota2Tracker
    if p and p.now then
        p.now.btnPin:SetScript("OnClick", function() pinned = not pinned; p.now.btnPin.text:SetText(pinned and LOC["Bırak"] or LOC["Sabitle"]); Render(false, false) end)
        p.now.btnNext:SetScript("OnClick", function()
            for i, q in ipairs(Q) do if q.id == sel then sel = Q[i % #Q + 1].id break end end
            pinned = false; Render(true, false)
        end)
    end
end

ns.OnReady = function()
    ns.Print(LOC["2.0 geliştirme sürümü yüklendi. Canlı panel: /rota · örnek veriyle demo: /rota demo"])
    if ns.db.live then
        -- giriste paneli ac (gorev kaydi hazir olunca dolar)
        C_Timer.After(2, function() local ok, err = pcall(ns.Live.Start); if not ok then ns.Print(LOC["|cfff2786bHATA:|r "] .. tostring(err)) end end)
    end
end
