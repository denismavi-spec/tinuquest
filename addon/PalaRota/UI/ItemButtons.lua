local _, ns = ...
local LOC = ns.L
-- Gorev esyasi dugmeleri (v1'den tasindi): panelin solunda, secili gorevin kullanilacak esyasi
-- ve kayittaki diger gorevlerin esyalari (en fazla 3). Guvenli dugmeler: savasta degismez,
-- savas bitince guncellenir. Forever: SecureActionButton tikllari tus inisinde islenir (AnyDown sart).

local IB = {}
ns.ItemButtons = IB

local MAX = 3
local FONT = "Fonts\\ARIALN.TTF"
local btns, pending, keyPending, lastQuest = {}, false, false, nil

local function secret(v) return issecretvalue and issecretvalue(v) end

local function Usable(id)
    if not (id and C_Item and C_Item.GetItemSpell) then return false end
    local ok, spell = pcall(C_Item.GetItemSpell, id)
    return ok and spell ~= nil and not secret(spell)
end

local function Count(id)
    local n = C_Item.GetItemCount and C_Item.GetItemCount(id) or 0
    return (not secret(n) and tonumber(n)) or 0
end

-- Kayittaki bir gorevin "ozel gorev esyasi" (oyunun gorev kaydindaki esya dugmesi)
local function QuestItem(qid)
    local idx = qid and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(qid)
    if not idx or not GetQuestLogSpecialItemInfo then return nil end
    local ok, link, icon = pcall(GetQuestLogSpecialItemInfo, idx)
    local iid = ok and link and not secret(link) and tonumber(link:match("item:(%d+)"))
    if iid then return { id = iid, link = link, icon = icon } end
end
IB.QuestItem = QuestItem

-- Cantadaki kullanilabilir "Gorev" esyalari (Forever'in yeni esyalari oyunun listesinde olmayabilir)
local bag, bagDirty = {}, true
local function BagItems()
    if not bagDirty then return bag end
    bagDirty = false
    wipe(bag)
    if not (C_Container and C_Container.GetContainerNumSlots) then return bag end
    local seen = {}
    for b = 0, 4 do
        for s = 1, C_Container.GetContainerNumSlots(b) or 0 do
            local info = C_Container.GetContainerItemInfo(b, s)
            local id = info and info.itemID
            if id and not secret(id) and not seen[id] then
                seen[id] = true
                local classID = select(6, C_Item.GetItemInfoInstant(id))
                if classID == 12 and Usable(id) then
                    bag[#bag + 1] = { id = id, link = info.hyperlink, icon = info.iconFileID }
                end
            end
        end
    end
    return bag
end

-- Gosterilecekler: once secili gorevin esyasi, sonra kayittaki digerleri, sonra cantadakiler
function IB.Items(qid)
    local out, seen = {}, {}
    local function title(id) return id and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) end
    local function add(it, q)
        if it and it.id and not seen[it.id] and #out < MAX then
            seen[it.id] = true
            out[#out + 1] = { id = it.id, link = it.link, icon = it.icon, q = q }
        end
    end
    if qid then add(QuestItem(qid), title(qid)) end
    for i = 1, (C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or 0 do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and id ~= qid and not C_QuestLog.IsComplete(id) then add(QuestItem(id), title(id)) end
    end
    for _, it in ipairs(BagItems()) do add(it) end
    return out
end

local function Make(i)
    local size = i == 1 and 40 or 34
    local b = CreateFrame("Button", i == 1 and "PalaRotaItemButton" or ("PalaRotaItemButton" .. i), UIParent, "SecureActionButtonTemplate")
    b:SetSize(size, size)
    b:SetClampedToScreen(true)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.edge = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0.96, 0.77, 0.38, 1)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints(); b.bg:SetColorTexture(0.06, 0.045, 0.03, 0.92)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.icon:SetTexture(134400)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.15)
    b.count = b:CreateFontString(nil, "OVERLAY")
    b.count:SetFont(FONT, 12, "OUTLINE"); b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then cd:SetAllPoints(b.icon); b.cd = cd end
    if i == 1 then
        b.label = b:CreateFontString(nil, "OVERLAY")
        b.label:SetFont(FONT, 11, "OUTLINE"); b.label:SetTextColor(1, 0.84, 0.45)
        b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
        b.label:SetText(LOC["KULLAN"])
    end
    b:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if self.link and self.link:find("|H", 1, true) then GameTooltip:SetHyperlink(self.link) else GameTooltip:SetItemByID(self.itemID) end
        if self.forQuest then GameTooltip:AddLine(LOC["Görev: "] .. self.forQuest, 1, 0.82, 0) end
        GameTooltip:AddLine(ns.db.useKey and (LOC["Klavye: "] .. ns.db.useKey) or LOC["Klavyeye atamak: /rota esya F"], 0.4, 0.8, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    return b
end

local function Host()
    local p, m = _G.PalaRota2Tracker, _G.PalaRota2Mini
    if p and p:IsShown() then return p end
    if m and m:IsShown() then return m end
end

function IB.Cooldowns()
    if not (C_Container and C_Container.GetItemCooldown) then return end
    for _, b in ipairs(btns) do
        if b.cd and b.itemID and b:IsShown() then
            local ok, start, dur = pcall(C_Container.GetItemCooldown, b.itemID)
            if ok and start and dur and not secret(start) then b.cd:SetCooldown(start, dur) end
        end
    end
end

function IB.Update(qid)
    if qid ~= nil then lastQuest = qid end
    if #btns == 0 then return end
    if InCombatLockdown() then pending = true return end
    pending = false
    local host = ns.db.itemButtonsOff ~= true and Host()
    local items = host and IB.Items(lastQuest) or {}
    local prev
    for i, b in ipairs(btns) do
        local it = items[i]
        if it then
            b:SetAttribute("type", "item")
            b:SetAttribute("item", "item:" .. it.id)
            b.icon:SetTexture(it.icon or (C_Item.GetItemIconByID and C_Item.GetItemIconByID(it.id)) or 134400)
            b.itemID, b.link, b.forQuest = it.id, it.link, it.q
            local n = Count(it.id)
            b.count:SetText(n > 1 and n or "")
            b:SetScale(host:GetEffectiveScale() / UIParent:GetEffectiveScale())
            b:ClearAllPoints()
            if prev then
                b:SetPoint("TOP", prev, "BOTTOM", 0, prev == btns[1] and -17 or -5)
            else
                b:SetPoint("TOPRIGHT", host, "TOPLEFT", -8, -2)
            end
            b:Show()
            prev = b
        else
            b.itemID, b.link, b.forQuest = nil, nil, nil
            b:Hide()
        end
    end
    if btns[1].label then btns[1].label:SetShown(btns[1]:IsShown()) end
    IB.Cooldowns()
end

-- /rota esya F : F'ye basinca ilk dugme kullanilir (savas disinda atanir)
function IB.ApplyKey()
    local b = btns[1]
    if not b or not (ClearOverrideBindings and SetOverrideBindingClick) then return end
    if InCombatLockdown() then keyPending = true return end
    keyPending = false
    ClearOverrideBindings(b)
    if ns.db.useKey then SetOverrideBindingClick(b, true, ns.db.useKey, b:GetName(), "LeftButton") end
end

function IB.Init()
    if #btns > 0 then return end
    for i = 1, MAX do btns[i] = Make(i) end
    -- panel/mini acilip kapaninca ya da tasininca yeniden yerlestir
    for _, n in ipairs({ "PalaRota2Tracker", "PalaRota2Mini" }) do
        local f = _G[n]
        if f then
            f:HookScript("OnShow", function() IB.Update() end)
            f:HookScript("OnHide", function() IB.Update() end)
        end
    end
    IB.ApplyKey()
    IB.Update()
end

ns.On("BAG_UPDATE_DELAYED", function() bagDirty = true; IB.Update() end)
ns.On("BAG_UPDATE_COOLDOWN", function() IB.Cooldowns() end)
ns.On("QUEST_LOG_UPDATE", function() if not InCombatLockdown() then IB.Update() else pending = true end end)
ns.On("PLAYER_REGEN_ENABLED", function()
    if pending then IB.Update() end
    if keyPending then IB.ApplyKey() end
end)
