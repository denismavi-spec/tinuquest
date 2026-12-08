local _, ns = ...
-- spec/tokens.json'un Lua karsiligi. Renkler hex olarak tutulur, kullanirken 0-1'e cevrilir.

local T = {}
ns.Theme = T

local function hex(h)
    h = h:gsub("#", "")
    return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255
end
T.hex = hex

T.C = {
    bg = "#161412", panel = "#1C1A17", panelAlt = "#26231F", header = "#1F1B16", nowCard = "#1E1A15",
    line = "#3B352C", lineSoft = "#2B2721",
    text = "#F6F1E6", textCream = "#FFF3D6", textDim = "#CCC3B0", textMute = "#9E9584", textMuteWarm = "#A8987A",
    gold = "#F5C461", goldLight = "#FFE6A3", goldPale = "#FFEDBE", goldDeep = "#B07A2C", goldDark = "#6E4E1C", goldLabel = "#E9C984",
    success = "#73DB8F", successLight = "#8BE7A4", warning = "#FAB852", danger = "#F2786B",
    npc = "#94C9FF", quest = "#FFD673", questTitle = "#FFE08A", item = "#C7ADFF", place = "#F5AD85", xp = "#9E6BE6", xpLight = "#B48CF0", rested = "#94C9FF",
    paladin = "#F58CBA", subtle = "#CCB98F",
}
T.DIFF = { gray = "#ABA59A", green = "#62D36B", yellow = "#FFD94A", orange = "#FF9A4D", red = "#FF6B5B" }
-- Hedef turu: renk + ikon
T.TYPE = {
    kill = { color = "#F2786B", icon = "icon-kill" },
    collect = { color = "#C7ADFF", icon = "icon-collect" },
    talk = { color = "#94C9FF", icon = "icon-talk" },
    turnin = { color = "#73DB8F", icon = "icon-turnin", arrow = "#F5C461" },
    ["goto"] = { color = "#F5AD85", icon = "icon-goto" },
    dungeon = { color = "#94C9FF", icon = "icon-dungeon" },
    use = { color = "#F5C461", icon = "icon-use" },
    accept = { color = "#FFD673", icon = "icon-accept" },
    unknown = { color = "#9E9584", icon = "icon-goto" },
}

function T.Color(name)
    local h = T.C[name] or T.DIFF[name] or name
    return hex(h)
end

-- Fontlar: baslik Cinzel, govde Inter. Yuklenemezse oyunun fontu.
local FONT_DIR = "Interface\\AddOns\\PalaRota\\media\\fonts\\"
T.FONT = {
    display = FONT_DIR .. "Cinzel-Bold.ttf",
    displaySemi = FONT_DIR .. "Cinzel-SemiBold.ttf",
    regular = FONT_DIR .. "Inter-Regular.ttf",
    medium = FONT_DIR .. "Inter-Medium.ttf",
    semibold = FONT_DIR .. "Inter-SemiBold.ttf",
}
local FALLBACK = "Fonts\\ARIALN.TTF"

-- Tipografi rolleri (tokens.json -> type)
T.TYPE_STYLE = {
    panelTitle = { "display", 16 },
    nowTitle = { "semibold", 15 },
    nowCount = { "semibold", 20 },
    body = { "medium", 12 },
    meta = { "regular", 11 },
    small = { "regular", 10 },
    label = { "semibold", 10 },
    chip = { "semibold", 10 },
    rowName = { "medium", 12 },
    rowMeta = { "semibold", 11 },
    button = { "semibold", 11 },
    level = { "semibold", 11 },
}

function T.Font(fs, role, color, flags)
    local st = T.TYPE_STYLE[role] or T.TYPE_STYLE.body
    local file = T.FONT[st[1]]
    if not fs:SetFont(file, st[2], flags or "") then fs:SetFont(FALLBACK, st[2], flags or "") end
    if color then fs:SetTextColor(T.Color(color)) end
    return fs
end

function T.Text(parent, role, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    T.Font(fs, role, color)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    return fs
end

-- Baslik golgesi: tokens 4.1 "SetShadowOffset(0,-1) + koyu kahve"
function T.TitleShadow(fs)
    fs:SetShadowOffset(0, -1)
    fs:SetShadowColor(0.14, 0.09, 0.02, 1)
end

T.SIZE = {
    panelWidth = 344, panelMaxHeight = 680, mini = { 280, 44 },
    questRow = 30, questRowBar = 33, suggestion = 44, button = 30, iconButton = 24, chip = 19,
    nowRing = 64, miniRing = 34, medallion = 48, cornerLarge = 36, cornerSmall = 20, xpBar = 9,
}
