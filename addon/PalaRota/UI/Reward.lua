local _, ns = ...
local LOC = ns.L
-- Odul onerisi (Imza 6, tablo #60-#67): gorev teslim penceresinin yaninda kart.
-- Her secenek: ikon · ad (kalite rengi) · Ret % · Holy %. En iyi (ana spec) isikla cevrelenir, rozet yaylanir, digerleri soner.
-- Hicbiri yukseltme degilse: satis degeri en yuksek.

local R = {}
ns.Reward = R
local T, M, A, W, F, G = ns.Theme, ns.Media, ns.Anim, ns.W, ns.Frame, ns.Gear

local card
local function Badge(parent)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(56, 21)
    b.bg = W.Round(b, 4, "ARTWORK", 1); b.bg:SetAllPoints()
    b.t = T.Text(b, "rowMeta"); b.t:SetPoint("CENTER")
    function b:Set(g, label)
        if not g then self.t:SetText(label .. " —"); self.t:SetTextColor(T.hex("#A8987A")); W.Color(self.bg, "#FFFFFF", 0.04) return end
        local pct = math.floor(g * 100 + (g >= 0 and 0.5 or -0.5))
        if pct > 0 then self.t:SetText(("%s +%%%d"):format(label, pct)); self.t:SetTextColor(T.hex("#8BE7A4")); W.Color(self.bg, "#73DB8F", 0.14)
        elseif pct < 0 then self.t:SetText(("%s −%%%d"):format(label, -pct)); self.t:SetTextColor(T.hex("#F7988D")); W.Color(self.bg, "#F2786B", 0.14)
        else self.t:SetText(label .. " ="); self.t:SetTextColor(T.hex("#A8987A")); W.Color(self.bg, "#FFFFFF", 0.04) end
        self:SetWidth(math.ceil(self.t:GetStringWidth()) + 14)
    end
    return b
end

local function Build()
    card = F.Panel(UIParent, "PalaRota2Reward", false)
    card:SetSize(330, 120); card:SetFrameStrata("HIGH")
    card.title = T.Text(card, "label", "goldLabel"); card.title:SetPoint("TOPLEFT", 14, -12); card.title:SetText(LOC["ÖDÜL ÖNERİSİ"])
    card.spec = T.Text(card, "small", "textMute"); card.spec:SetPoint("TOPRIGHT", -14, -13)
    card.rows = {}
    card.note = T.Text(card, "small", "textMute"); card.note:SetWordWrap(true); card.note:SetPoint("BOTTOMLEFT", 14, 10); card.note:SetPoint("RIGHT", -14, 0)
    card:Hide()
end

local function Row(i)
    local r = card.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, card); r:SetHeight(46)
    r.edge = W.Round(r, 6, "BACKGROUND", 1); r.edge:SetAllPoints()
    r.fill = W.Round(r, 6, "BACKGROUND", 2); r.fill:SetPoint("TOPLEFT", 1, -1); r.fill:SetPoint("BOTTOMRIGHT", -1, 1); W.Color(r.fill, "#1A1611", 1)
    r.icon = W.Tex(r, nil, "ARTWORK", 1); r.icon:SetSize(32, 32); r.icon:SetPoint("LEFT", 8, 0)
    r.name = T.Text(r, "rowName"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1); r.name:SetPoint("RIGHT", -8, 0)
    r.ret = Badge(r); r.ret:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -1)
    r.holy = Badge(r); r.holy:SetPoint("LEFT", r.ret, "RIGHT", 6, 0)
    r.glow = W.Tex(r, M.fx.glow_gold, "OVERLAY", 1, "ADD"); r.glow:SetSize(120, 70); r.glow:SetPoint("CENTER", r.ret, "CENTER"); r.glow:SetAlpha(0)
    r.spark = W.Tex(r, M.fx.sparkle_sheet, "OVERLAY", 2, "ADD"); r.spark:SetSize(70, 70); r.spark:SetPoint("CENTER", r.ret, "CENTER"); r.spark:SetAlpha(0)
    r.fb = A.Flipbook(r.spark, 8, 1, 8, 13)
    r.run = CreateFrame("Frame", nil, r); r.run:SetAllPoints(); r.run:SetClipsChildren(true)
    r.rt = W.Tex(r.run, M.fx.frame_runner, "OVERLAY", 1, "ADD"); r.rt:SetSize(90, 8); r.rt:SetAlpha(0)
    r.rb = W.Tex(r.run, M.fx.frame_runner, "OVERLAY", 1, "ADD"); r.rb:SetSize(90, 8); r.rb:SetTexCoord(1, 0, 1, 0); r.rb:SetAlpha(0)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self) if self.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.link); GameTooltip:Show() end end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    card.rows[i] = r
    return r
end

local function Celebrate(r)
    -- tablo #62-#67: kenar turu, altin kenar kalir, rozet yaylanir + parlama + piriltilar
    W.Color(r.edge, "#F5C461", 0.95)
    if A.Reduced() then return end
    local w = r:GetWidth()
    r.rt:SetAlpha(1); r.rb:SetAlpha(1)
    r.rt:ClearAllPoints(); r.rt:SetPoint("CENTER", r.run, "TOPLEFT", -45, 0)
    r.rb:ClearAllPoints(); r.rb:SetPoint("CENTER", r.run, "BOTTOMRIGHT", 45, 0)
    local function Lap(tex, dx)
        local ag = tex:CreateAnimationGroup()
        local t = ag:CreateAnimation("Translation"); t:SetOffset(dx, 0); t:SetDuration(0.9); t:SetStartDelay(0.4)
        ag:SetScript("OnFinished", function() tex:SetAlpha(0) end)
        ag:Play()
    end
    Lap(r.rt, w + 90); Lap(r.rb, -(w + 90))
    A.PopIn(r.ret, 1.0, 1.6)
    local ag = r.glow:CreateAnimationGroup()
    local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.3); a1:SetStartDelay(1.0); a1:SetOrder(1)
    local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(0); a2:SetDuration(0.5); a2:SetOrder(2)
    ag:Play()
    r.fb:Play(1.15)
end

function R.Show()
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0
    if n < 1 or ns.db.rewardOff then if card then card:Hide() end return end
    if not card then Build() end
    local main = G.Spec()
    card.spec:SetText(LOC["Ana spec: "] .. G.SpecLabel(main))
    local s1, s2 = G.SpecPair()
    local best, bestGain, bestSell, bestSellI = nil, 0, -1, nil
    local y = 34
    for i = 1, n do
        local link = GetQuestItemLink("choice", i)
        local r = Row(i)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12, -y); r:SetPoint("RIGHT", -12, 0)
        W.Color(r.edge, "#F5C461", 0.12); r:SetAlpha(1)
        r.link = link
        local name, tex, _, quality = GetQuestItemInfo("choice", i)
        r.icon:SetTexture(tex)
        local qr, qg, qb = C_Item.GetItemQualityColor(quality or 1)
        r.name:SetText(name or "?"); r.name:SetTextColor(qr, qg, qb)
        local id = link and C_Item.GetItemInfoInstant(link)
        local item = id and G.Read(id, link)
        local gr, gh = item and G.Gain(item, s1.key), s2 and item and G.Gain(item, s2.key)
        r.ret:Set(gr, s1.label)
        if s2 then r.holy:Set(gh, s2.label) end
        r.holy:SetShown(s2 ~= nil)
        local g = (s2 and main == s2.key) and gh or gr
        if g and g > bestGain then best, bestGain = i, g end
        local sell = link and select(11, C_Item.GetItemInfo(link)) or 0
        if sell > bestSell then bestSell, bestSellI = sell, i end
        r:Show()
        if not A.Reduced() then A.SlideIn(r, 0, -14, 0.25, 0.05 + (i - 1) * 0.07) end
        y = y + 52
    end
    for i = n + 1, #card.rows do card.rows[i]:Hide() end
    if best then
        card.note:SetText((LOC["Öneri: |cffffe08a%s|r"]):format(GetQuestItemInfo("choice", best) or ""))
        C_Timer.After(0.05, function() Celebrate(card.rows[best]) end)
        for i = 1, n do if i ~= best then A.Fade(card.rows[i], 1, 0.6, 0.3, 1.2) end end
    else
        local nm = bestSellI and GetQuestItemInfo("choice", bestSellI)
        card.note:SetText((LOC["Hiçbiri yükseltme değil. Satış değeri en yüksek: |cffffe08a%s|r %s"]):format(nm or "?", bestSell > 0 and ns.Money(bestSell) or ""))
    end
    card:SetHeight(y + 30)
    card:ClearAllPoints()
    local qf = QuestFrame and QuestFrame:IsShown() and QuestFrame
    if qf then card:SetPoint("TOPLEFT", qf, "TOPRIGHT", 12, -20) else card:SetPoint("CENTER", 300, 0) end
    card:Show(); card:PlayOpen()
end

function R.Hide() if card then card:Hide() end end

ns.On("QUEST_COMPLETE", function() C_Timer.After(0.1, R.Show) end)
ns.On("QUEST_FINISHED", R.Hide)
G.OnLoaded(function() if card and card:IsShown() then R.Show() end end)
