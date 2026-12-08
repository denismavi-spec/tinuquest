local _, ns = ...
local LOC = ns.L
-- Gorev teklif karti (HANDOFF 5.5 / Cards 4.5): NPC gorev teklif edince oyunun gorev penceresinin sagina yapisir.
-- Karar en ustte (AL / SONRA AL / ATLA), gerekce tek satir; seviye, XP, zincir, hedefler ve uzaklik.

local O = {}
ns.Offer = O
local T, M, A, W, F = ns.Theme, ns.Media, ns.Anim, ns.W, ns.Frame
local Z, L, E = ns.Zones, ns.Log, ns.Engine

local card
local pendingPin

local VERDICT = ns.LT{
    take = { LOC["AL"], "#8BE7A4" },
    later = { LOC["SONRA AL"], "#FFC876" },
    skip = { LOC["ATLA"], "#A8987A" },
}
local DIFF_NAME = ns.LT{ gray = LOC["Gri"], green = LOC["Yeşil"], yellow = LOC["Sarı"], orange = LOC["Turuncu"], red = LOC["Kırmızı"] }

local function C(hex, s) return "|cff" .. hex:sub(2) .. tostring(s) .. "|r" end

local function Build()
    card = F.Panel(UIParent, "PalaRota2Offer", false)
    card:SetSize(320, 300); card:SetFrameStrata("HIGH")
    card.head = T.Text(card, "label", "goldLabel"); card.head:SetPoint("TOPLEFT", 16, -14); card.head:SetText(LOC["REHBER DİYOR Kİ"])
    card.xp = W.Chip(card, "", "xp"); card.xp:SetPoint("TOPRIGHT", -14, -11)
    card.verdict = T.Text(card, "panelTitle"); card.verdict:SetPoint("TOPLEFT", 16, -34)
    card.verdict:SetFont(card.verdict:GetFont(), 24, "")
    card.reason = T.Text(card, "small", "textDim"); card.reason:SetPoint("TOPLEFT", card.verdict, "BOTTOMLEFT", 0, -6)
    card.reason:SetPoint("RIGHT", card, "RIGHT", -16, 0); card.reason:SetWordWrap(true); card.reason:SetJustifyH("LEFT")
    card.chipLvl = W.Chip(card, "", "mute")
    card.chipChain = W.Chip(card, "", "gold")
    card.next = T.Text(card, "small", "textMute"); card.next:SetWordWrap(true); card.next:SetJustifyH("LEFT")
    card.objHead = W.Ornament(card, LOC["Hedefler"])
    card.obj = T.Text(card, "body", "textDim"); card.obj:SetWordWrap(true); card.obj:SetJustifyH("LEFT"); card.obj:SetSpacing(3)
    card.btnTake = W.GoldButton(card, LOC["Al ve takip et"])
    card.btnSkip = W.SoftButton(card, LOC["Atla"])
    card.btnTake:SetPoint("BOTTOMLEFT", 14, 14); card.btnTake:SetWidth(170)
    card.btnSkip:SetPoint("BOTTOMRIGHT", -14, 14); card.btnSkip:SetPoint("LEFT", card.btnTake, "RIGHT", 8, 0)
    card.btnTake:SetScript("OnClick", function()
        pendingPin = card.qid
        if AcceptQuest then AcceptQuest() end
    end)
    card.btnSkip:SetScript("OnClick", function()
        if DeclineQuest then DeclineQuest() end
        card:Hide()
    end)
    card:Hide()
end

-- Zincir: geriye (onkosul) ve ileriye (sonraki) yuru. Donus: sira, toplam, sonraki gorev
local function Chain(qid)
    local Q = ns.DB.Q
    local back, cur, guard = 0, qid, 0
    while guard < 20 do
        guard = guard + 1
        local d = Q[cur]
        local prev
        for _, list in ipairs({ d and d[14] or {}, d and d[13] or {} }) do
            for _, p in ipairs(list) do
                if Q[p] and Q[p][17] == cur then prev = p break end
            end
            if prev then break end
        end
        if not prev then break end
        back = back + 1; cur = prev
    end
    local fwd, nx = 0, Q[qid] and Q[qid][17]
    local first = nx
    guard = 0
    while nx and Q[nx] and guard < 20 do
        guard = guard + 1
        fwd = fwd + 1
        nx = Q[nx][17]
    end
    return back + 1, back + 1 + fwd, first
end

local function Objectives(d)
    local db = ns.DB
    local lines = {}
    local function Where(points)
        if not points or #points == 0 then return "" end
        local p = E.Nearest({ { points = points } })
        if not p then return "" end
        local zone = p.area and Z.AreaName(p.area) or (p.map and Z.MapName(p.map)) or ""
        local dist = p.dist and (LOC[" · %d yd"]):format(p.dist) or ""
        return C("#9E9584", "  " .. zone .. dist)
    end
    for _, nid in ipairs(d[10] or {}) do
        local n = db.N[nid]
        if n and #lines < 4 then lines[#lines + 1] = C("#F2786B", LOC["Öldür: "]) .. n[1] .. Where(Z.Spawns(n[4])) end
    end
    for _, iid in ipairs(d[12] or {}) do
        local it = db.I[iid]
        if it and #lines < 4 then
            local pts = {}
            for _, nid in ipairs(it[2] or {}) do
                local n = db.N[nid]
                for _, p in ipairs(n and Z.Spawns(n[4]) or {}) do pts[#pts + 1] = p end
                if #pts > 40 then break end
            end
            for _, oid in ipairs(it[3] or {}) do
                local o = db.O[oid]
                for _, p in ipairs(o and Z.Spawns(o[2]) or {}) do pts[#pts + 1] = p end
            end
            lines[#lines + 1] = C("#C7ADFF", LOC["Topla: "]) .. (it[1] or "?") .. Where(pts)
        end
    end
    for _, oid in ipairs(d[11] or {}) do
        local o = db.O[oid]
        if o and #lines < 4 then lines[#lines + 1] = C("#C7ADFF", LOC["Kullan: "]) .. o[1] .. Where(Z.Spawns(o[2])) end
    end
    if #lines == 0 and d[19] then lines[1] = d[19] end
    return table.concat(lines, "\n")
end

O.Objectives = Objectives -- takip paneli: secilen alinabilir gorevin icerigi

local function InDungeon(qid)
    for _, list in pairs(ns.DB.DQ or {}) do
        for _, q in ipairs(list) do if q == qid then return true end end
    end
    return false
end

local function ShowInner()
    if ns.db.offerOff then return end
    local qid = GetQuestID and GetQuestID()
    if not qid or qid == 0 then return end
    if not card then Build() end
    card.qid = qid
    local d = ns.DB.Q[qid]
    local plvl = UnitLevel("player")
    local xp = GetRewardXP and GetRewardXP() or 0
    local qlvl = d and d[2] or plvl
    local diff = E.Difficulty(qlvl)
    local idx, total, nextId = 1, 1, nil
    if d then idx, total, nextId = Chain(qid) end
    local hereN = 0
    if d and d[16] then
        for id in pairs(L.quests) do local x = ns.DB.Q[id]; if x and x[16] == d[16] then hereN = hereN + 1 end end
    end

    local v, reason
    if diff == "red" then
        v, reason = "later", (LOC["Seviye %d · şu an çok zor. %d. seviyede kolaylaşır."]):format(qlvl, math.max(plvl + 1, qlvl - 2))
    elseif diff == "gray" and not nextId then
        v, reason = "skip", (LOC["Seviyene göre gri, XP düşük (%d) · zincir yok."]):format(xp)
    else
        v = "take"
        local parts = {}
        if total > 1 then parts[#parts + 1] = (LOC["Zincirin %d/%d halkası"]):format(idx, total) end
        if hereN > 0 then parts[#parts + 1] = (LOC["bu bölgede %d görevle birlikte yapılır"]):format(hereN) end
        if diff == "gray" then parts[#parts + 1] = LOC["gri ama zincir devam ediyor"] end
        if InDungeon(qid) then parts[#parts + 1] = LOC["zindan görevi, grupla yapılır"] end
        if #parts == 0 then parts[1] = (LOC["Seviyene uygun · %d XP"]):format(xp) end
        reason = table.concat(parts, " · ")
        reason = reason:sub(1, 1):upper() .. reason:sub(2)
    end
    local goal = ns.Gear and ns.Gear.GoalFor(qid)
    if goal and v ~= "later" then
        v = "take"
        reason = goal.name .. LOC[" zinciri ("] .. goal.what .. ") · " .. reason
    end
    local vv = VERDICT[v]
    card.verdict:SetText(vv[1]); card.verdict:SetTextColor(T.hex(vv[2]))
    card.reason:SetText(reason)
    card.xp:Set(xp > 0 and (BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp) .. " XP" or LOC["XP yok"], "xp"); card.xp:SetShown(true)

    -- cipler
    card.chipLvl:Set((LOC["Seviye %d · %s"]):format(qlvl, DIFF_NAME[diff] or ""), diff == "red" and "bad" or (diff == "gray" and "mute" or "gold"))
    card.chipLvl:ClearAllPoints(); card.chipLvl:SetPoint("TOPLEFT", card.reason, "BOTTOMLEFT", 0, -10)
    card.chipChain:SetShown(total > 1)
    card.chipChain:Set((LOC["Zincir %d/%d"]):format(idx, total), "gold")
    card.chipChain:ClearAllPoints(); card.chipChain:SetPoint("LEFT", card.chipLvl, "RIGHT", 6, 0)
    card.next:ClearAllPoints(); card.next:SetPoint("TOPLEFT", card.chipLvl, "BOTTOMLEFT", 0, -8); card.next:SetPoint("RIGHT", card, "RIGHT", -16, 0)
    if nextId and ns.DB.Q[nextId] then
        local nd = ns.DB.Q[nextId]
        local same = d and ns.OwnNpc(d[8]) and ns.OwnNpc(d[8]) == ns.OwnNpc(nd[5])
        card.next:SetText(C("#9E9584", LOC["Sonraki: "]) .. C("#FFE08A", nd[1]) .. C("#9E9584", (LOC[" (Sv %s)"]):format(nd[2] or "?") .. (same and LOC[" · aynı NPC"] or "")))
    else
        card.next:SetText("")
    end
    card.objHead:ClearAllPoints(); card.objHead:SetPoint("TOPLEFT", card.next, "BOTTOMLEFT", 0, -10); card.objHead:SetPoint("RIGHT", card, "RIGHT", -16, 0)
    card.obj:ClearAllPoints(); card.obj:SetPoint("TOPLEFT", card.objHead, "BOTTOMLEFT", 0, -8); card.obj:SetPoint("RIGHT", card, "RIGHT", -16, 0)
    -- Turkce disinda: oyunun kendi (istemci dilindeki) hedef metni, yoksa yapisal hedefler
    local live = not ns.IsTR() and GetObjectiveText and GetObjectiveText() or nil
    if live == "" then live = nil end
    card.obj:SetText(live or (d and Objectives(d)) or C("#9E9584", LOC["Bu görev rehber verisinde yok."]))
    card.btnTake.text:SetText(v == "skip" and LOC["Yine de al"] or LOC["Al ve takip et"])
    card.btnSkip.text:SetText(v == "later" and LOC["Sonra"] or LOC["Atla"])

    -- yukseklik: icerige gore
    local h = 34 + card.verdict:GetStringHeight() + 6 + card.reason:GetStringHeight() + 10 + 19 + 8
        + card.next:GetStringHeight() + 10 + 14 + 8 + card.obj:GetStringHeight() + 60
    card:SetHeight(math.max(220, h))
    card:ClearAllPoints()
    local qf = QuestFrame and QuestFrame:IsShown() and QuestFrame
    if qf then card:SetPoint("TOPLEFT", qf, "TOPRIGHT", 12, -20) else card:SetPoint("CENTER", 300, 0) end
    card:Show(); card:PlayOpen()
    if not A.Reduced() then A.SlideIn(card.verdict, -14, 0, 0.3, 0.1) end
end

function O.Show()
    local ok, err = xpcall(ShowInner, debugstack)
    if not ok then ns.Print(LOC["|cfff2786bHATA (teklif):|r "] .. tostring(err):sub(1, 300)) end
end
function O.Hide() if card then card:Hide() end end

ns.On("QUEST_DETAIL", function() C_Timer.After(0.05, O.Show) end)
ns.On("QUEST_FINISHED", O.Hide)
ns.On("QUEST_ACCEPTED", function(_, id)
    if card then card:Hide() end
    if pendingPin and id == pendingPin then
        pendingPin = nil
        C_Timer.After(0.6, function() if ns.Live and ns.Live.SetPin then ns.Live.SetPin(id) end end)
    end
end)
