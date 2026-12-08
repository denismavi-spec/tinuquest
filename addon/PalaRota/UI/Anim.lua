local _, ns = ...
-- Hareket yardimcilari. Tum animasyonlar buradan gecer; "Hareketi azalt" tek noktadan uygulanir.
-- Degerler spec/animasyon-tablosu.csv'den gelir; cagiran yer satir numarasini yorumda belirtir.

local A = {}
ns.Anim = A

function A.Reduced()
    return ns.db and ns.db.reducedMotion
end

-- Surekli donguler kaydi: "Hareketi azalt" degisince /reload gerekmeden durur ya da baslar
local loops = setmetatable({}, { __mode = "k" })
local function Loop(ag, region, kind) loops[ag] = { region = region, kind = kind }; return ag end
function A.ApplyReduced()
    local red = A.Reduced()
    for ag, l in pairs(loops) do
        if red then
            ag:Stop()
            if l.kind == "sweep" then l.region:Hide() elseif l.kind == "drift" then l.region:SetAlpha(0) end
        else
            if l.kind == "sweep" then l.region:Show() end
            ag:Play()
        end
    end
end

local function Smooth(anim, s)
    if s and anim.SetSmoothing then anim:SetSmoothing(s) end
end

-- Surekli donme (rün halkasi, madalyon isik kesiti). clockwise: saat yonu.
function A.Spin(region, seconds, clockwise)
    local ag = region:CreateAnimationGroup()
    local r = ag:CreateAnimation("Rotation")
    r:SetDegrees(clockwise and -360 or 360)
    r:SetDuration(seconds)
    r:SetOrigin("CENTER", 0, 0)
    ag:SetLooping("REPEAT")
    if not A.Reduced() then ag:Play() end
    return Loop(ag, region, "spin")
end

-- Gidip gelen opaklik (+ istege bagli olcek): nefes, nabiz.
function A.Breathe(region, minA, maxA, period, minS, maxS)
    local ag = region:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(minA); a:SetToAlpha(maxA); a:SetDuration(period / 2); Smooth(a, "IN_OUT")
    if minS then
        local s = ag:CreateAnimation("Scale")
        s:SetScaleFrom(minS, minS); s:SetScaleTo(maxS, maxS); s:SetDuration(period / 2); Smooth(s, "IN_OUT")
        s:SetOrigin("CENTER", 0, 0)
    end
    region:SetAlpha(A.Reduced() and maxA or minA)
    if not A.Reduced() then ag:Play() end
    return Loop(ag, region, "breathe")
end

-- Tek seferlik solma. onDone istege bagli.
function A.Fade(region, from, to, dur, delay, onDone)
    region.__fade = region.__fade or region:CreateAnimationGroup()
    local ag = region.__fade
    ag:Stop()
    if not ag.a then ag.a = ag:CreateAnimation("Alpha") end
    if A.Reduced() then dur = math.min(dur, 0.15) end
    ag.a:SetFromAlpha(from); ag.a:SetToAlpha(to); ag.a:SetDuration(dur); ag.a:SetStartDelay(delay or 0); Smooth(ag.a, "OUT")
    ag:SetScript("OnFinished", function() region:SetAlpha(to); if onDone then onDone() end end)
    region:SetAlpha(from)
    ag:Play()
    return ag
end

-- Kayarak + solarak giris (satirlar: tablo #13, y 6->0, 250 ms; hedef degisimi: #14 x 24->0)
function A.SlideIn(region, dx, dy, dur, delay)
    if A.Reduced() then return A.Fade(region, 0, 1, 0.15, delay) end
    -- Bolgeyi once (dx,dy) kadar oteye koy, sonra Translation ile asil yerine getir; bitince noktayi sabitle.
    -- Onceki kayma surerken tekrar cagrilirsa kaymis konumu "ev" sanmasin: ev noktalari yalnizca bostayken alinir
    local pts = region.__home
    if not (region.__slide and region.__slide:IsPlaying() and pts) then
        pts = {}
        for i = 1, region:GetNumPoints() do pts[i] = { region:GetPoint(i) } end
        region.__home = pts
    end
    if #pts == 0 then return A.Fade(region, 0, 1, dur, delay) end
    local function place(ox, oy)
        region:ClearAllPoints()
        for _, p in ipairs(pts) do region:SetPoint(p[1], p[2], p[3], (p[4] or 0) + ox, (p[5] or 0) + oy) end
    end
    region.__slide = region.__slide or region:CreateAnimationGroup()
    local ag = region.__slide
    ag:Stop()
    if not ag.t then
        ag.t = ag:CreateAnimation("Translation"); Smooth(ag.t, "OUT")
        ag.a = ag:CreateAnimation("Alpha"); Smooth(ag.a, "OUT")
    end
    ag.t:SetOffset(-dx, -dy); ag.t:SetDuration(dur); ag.t:SetStartDelay(delay or 0)
    ag.a:SetFromAlpha(0); ag.a:SetToAlpha(1); ag.a:SetDuration(dur); ag.a:SetStartDelay(delay or 0)
    place(dx, dy)
    ag:SetScript("OnFinished", function() place(0, 0); region:SetAlpha(1) end)
    region:SetAlpha(0)
    if ag.SetToFinalAlpha then ag:SetToFinalAlpha(true) end
    ag:Play()
    return ag
end

-- Yaylanarak beliris (tablo #26: 1.6 -> 0.94 -> 1, 350 ms)
function A.PopIn(region, delay, from)
    if A.Reduced() then return A.Fade(region, 0, 1, 0.15, delay) end
    local ag = region:CreateAnimationGroup()
    from = from or 1.6
    local s1 = ag:CreateAnimation("Scale")
    s1:SetScaleFrom(from, from); s1:SetScaleTo(0.94, 0.94); s1:SetDuration(0.22); s1:SetStartDelay(delay or 0); s1:SetOrder(1); Smooth(s1, "OUT")
    local s2 = ag:CreateAnimation("Scale")
    s2:SetScaleFrom(0.94, 0.94); s2:SetScaleTo(1, 1); s2:SetDuration(0.13); s2:SetOrder(2); Smooth(s2, "IN_OUT")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.18); a:SetStartDelay(delay or 0); a:SetOrder(1)
    region:SetAlpha(1)
    ag:Play()
    return ag
end

-- Doku yatay kayan isik bandi (tablo #7-#9). travel: piksel. activeFrac: surenin hangi kismi hareket (gerisi bekleme).
function A.Sweep(tex, travel, period, activeFrac, delay)
    local ag = tex:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local t = ag:CreateAnimation("Translation")
    t:SetOffset(travel, 0); t:SetDuration(period * (activeFrac or 1)); t:SetStartDelay(delay or 0); Smooth(t, "IN_OUT")
    if activeFrac and activeFrac < 1 then
        local hold = ag:CreateAnimation("Alpha")
        hold:SetFromAlpha(1); hold:SetToAlpha(1); hold:SetDuration(period); hold:SetStartDelay(delay or 0)
    end
    if not A.Reduced() then ag:Play() else tex:Hide() end
    return Loop(ag, tex, "sweep")
end

-- Yukari suzulen zerre (tablo #6)
function A.Drift(tex, dy, period, delay)
    local ag = tex:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local t = ag:CreateAnimation("Translation")
    t:SetOffset(math.random(-12, 12), dy); t:SetDuration(period); t:SetStartDelay(delay or 0)
    local a1 = ag:CreateAnimation("Alpha")
    a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(period * 0.15); a1:SetStartDelay(delay or 0); a1:SetOrder(1)
    local a2 = ag:CreateAnimation("Alpha")
    a2:SetFromAlpha(1); a2:SetToAlpha(0); a2:SetDuration(period * 0.3); a2:SetStartDelay((delay or 0) + period * 0.7); a2:SetOrder(1)
    tex:SetAlpha(0)
    if not A.Reduced() then ag:Play() end
    return Loop(ag, tex, "drift")
end

-- Flipbook: tek ortak OnUpdate surucusu (gorunmeyen dokular atlanir)
local books = {}
local driver = CreateFrame("Frame")
driver:Hide()
local function SetCell(fb, i)
    local c, r = i % fb.cols, math.floor(i / fb.cols)
    fb.tex:SetTexCoord(c / fb.cols, (c + 1) / fb.cols, r / fb.rows, (r + 1) / fb.rows)
end
driver:SetScript("OnUpdate", function(self, dt)
    local any = false
    for fb in pairs(books) do
        if fb.playing then
            any = true
            if fb.delay > 0 then
                fb.delay = fb.delay - dt
                if fb.delay <= 0 then fb.tex:SetAlpha(1); SetCell(fb, 0) end
            else
                fb.t = fb.t + dt
                local step = 1 / fb.fps
                while fb.t >= step do
                    fb.t = fb.t - step
                    fb.i = fb.i + 1
                    if fb.i >= fb.frames then
                        if fb.loop then fb.i = 0
                        else
                            fb.playing = false
                            fb.i = fb.frames - 1
                            if not fb.holdLast then fb.tex:SetAlpha(0) end
                            if fb.onDone then fb.onDone() end
                            break
                        end
                    end
                    SetCell(fb, fb.i)
                end
            end
        end
    end
    if not any then self:Hide() end
end)

function A.Flipbook(tex, cols, rows, frames, fps, opts)
    opts = opts or {}
    local fb = { tex = tex, cols = cols, rows = rows, frames = frames, fps = fps, loop = opts.loop, holdLast = opts.holdLast, onDone = opts.onDone }
    books[fb] = true
    function fb:Play(delay)
        if A.Reduced() and not self.loop then
            SetCell(self, self.frames - 1); self.tex:SetAlpha(self.holdLast and 1 or 0); return
        end
        self.i, self.t, self.delay, self.playing = 0, 0, delay or 0, true
        if self.delay > 0 then self.tex:SetAlpha(0) else self.tex:SetAlpha(1); SetCell(self, 0) end
        driver:Show()
    end
    function fb:Stop() self.playing = false end
    SetCell(fb, 0)
    tex:SetAlpha(0)
    return fb
end

-- Tiklama dalgasi (tablo #17): glow_soft 0.5 -> 1.9, 0.95 -> 0, 500 ms
function A.Ripple(parent, size)
    if A.Reduced() then return end
    local t = parent.__ripple
    if not t then
        t = parent:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(ns.Media.fx.glow_soft); t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.88, 0.6)
        t:SetPoint("CENTER")
        local ag = t:CreateAnimationGroup()
        local s = ag:CreateAnimation("Scale"); s:SetScaleFrom(0.5, 0.5); s:SetScaleTo(1.9, 1.9); s:SetDuration(0.5); Smooth(s, "OUT")
        local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.95); a:SetToAlpha(0); a:SetDuration(0.5); Smooth(a, "OUT")
        ag:SetScript("OnFinished", function() t:SetAlpha(0) end)
        t.ag = ag
        parent.__ripple = t
    end
    local sz = size or math.max(parent:GetWidth(), parent:GetHeight())
    t:SetSize(sz, sz)
    t:SetAlpha(1)
    t.ag:Stop(); t.ag:Play()
end
