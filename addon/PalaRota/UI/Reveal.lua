local _, ns = ...
-- Haritanin tamami acik: kesfedilmemis bolge parcalari oyunun kendi harita dokulariyla cizilir.
-- Veri Data/Reveal.lua (MapUtils kaynakli). Oyunun "kesif" iğnelerine (MapExplorationPinTemplate)
-- baglanir; oyun kesfedilmis parcalari cizdikten sonra eksikleri tamamlar.
-- MapUtils ya da Leatrix Maps zaten aciyorsa PalaRota cizmez (ust uste binmesin).

local RV = {}
ns.RevealMap = RV

local PIN_TEMPLATE = "MapExplorationPinTemplate"
local parsed, pins = {}, {}

local function Loaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) == true end
    return IsAddOnLoaded and IsAddOnLoaded(name) == true
end

-- Baska eklenti haritayi zaten aciyor mu
function RV.OtherAddon()
    if Loaded("MapUtils") and not (type(MAUTTAB) == "table" and MAUTTAB.REVEALMAP == false) then return "MapUtils" end
    if Loaded("Leatrix_Maps") and not (type(LeaMapsDB) == "table" and LeaMapsDB.RevealMap == "Off") then return "Leatrix Maps" end
    return nil
end

local function Enabled()
    return ns.Reveal and not (ns.db and ns.db.revealOff) and not RV.OtherAddon()
end

local function Overlays(art)
    local c = parsed[art]
    if c ~= nil then return c end
    local s = ns.Reveal and ns.Reveal[art]
    c = false
    if s then
        c = {}
        for e in s:gmatch("[^;]+") do
            local w, h, x, y, files = e:match("^(%d+):(%d+):(%d+):(%d+)=(.+)$")
            if w then
                local f = {}
                for id in files:gmatch("%d+") do f[#f + 1] = tonumber(id) end
                c[#c + 1] = { w = tonumber(w), h = tonumber(h), x = tonumber(x), y = tonumber(y), files = f }
            end
        end
    end
    parsed[art] = c
    return c
end

local function FileSize(px)
    local s = 16
    while s < px do s = s * 2 end
    return s
end

local function Clear(st)
    for i = 1, st.n do st.tex[i]:Hide() end
    st.n = 0
end

local function Refresh(pin)
    local st = pins[pin]
    if not st then return end
    Clear(st)
    if not Enabled() then return end
    local map = pin.GetMap and pin:GetMap()
    local mapID = map and map:GetMapID()
    if not mapID then return end
    local art = C_Map.GetMapArtID(mapID)
    local ov = art and Overlays(art)
    if not ov then return end
    local cont = map.GetCanvasContainer and map:GetCanvasContainer()
    if not cont or type(cont.zoomLevels) ~= "table" or not cont.zoomLevels[1] then return end
    local layers = C_Map.GetMapArtLayers(mapID)
    local layer = layers and layers[cont:GetCurrentLayerIndex()]
    if not layer then return end
    local done = {}
    for _, t in ipairs(C_MapExplorationInfo.GetExploredMapTextures(mapID) or {}) do
        done[t.offsetX .. ":" .. t.offsetY] = true
    end
    local dl, sub = "ARTWORK", 0
    if pin.dataProvider and pin.dataProvider.GetDrawLayer then dl, sub = pin.dataProvider:GetDrawLayer() end
    sub = math.max(-8, (sub or 0) - 1)
    local tw, th = layer.tileWidth, layer.tileHeight
    for _, o in ipairs(ov) do
        if not done[o.x .. ":" .. o.y] then
            local wide, tall = math.ceil(o.w / tw), math.ceil(o.h / th)
            for row = 1, tall do
                local ph = (row < tall) and th or ((o.h % th == 0) and th or o.h % th)
                local fh = (row < tall) and th or FileSize(ph)
                for col = 1, wide do
                    local fid = o.files[(row - 1) * wide + col]
                    if fid then
                        local pw = (col < wide) and tw or ((o.w % tw == 0) and tw or o.w % tw)
                        local fw = (col < wide) and tw or FileSize(pw)
                        st.n = st.n + 1
                        local t = st.tex[st.n]
                        if not t then t = pin:CreateTexture(nil, "ARTWORK"); st.tex[st.n] = t end
                        t:SetDrawLayer(dl, sub)
                        t:SetSize(pw, ph)
                        t:SetTexCoord(0, pw / fw, 0, ph / fh)
                        t:ClearAllPoints()
                        t:SetPoint("TOPLEFT", pin, "TOPLEFT", o.x + tw * (col - 1), -(o.y + th * (row - 1)))
                        t:SetTexture(fid, nil, nil, "TRILINEAR")
                        t:SetVertexColor(1, 1, 1, 1)
                        t:Show()
                    end
                end
            end
        end
    end
end

local function Hook(map)
    if not map or not map.EnumeratePinsByTemplate then return false end
    local ok, it, st0, c0 = pcall(map.EnumeratePinsByTemplate, map, PIN_TEMPLATE)
    if not ok or type(it) ~= "function" then return false end
    for pin in it, st0, c0 do
        if not pins[pin] then
            pins[pin] = { tex = {}, n = 0 }
            hooksecurefunc(pin, "RefreshOverlays", Refresh)
            hooksecurefunc(pin, "RemoveAllData", function(p) if pins[p] then Clear(pins[p]) end end)
            Refresh(pin)
        end
    end
    return true
end

function RV.Refresh()
    for pin in pairs(pins) do Refresh(pin) end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self)
    if not ns.Reveal then self:UnregisterAllEvents() return end
    Hook(WorldMapFrame)
    if Hook(BattlefieldMapFrame) then self:UnregisterAllEvents() end
end)
