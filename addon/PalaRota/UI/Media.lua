local _, ns = ...
-- Doku yollari tek yerde. Uzanti (.png) SART: uzantisiz yolda istemci PNG aramiyor (kare/bos doku cikar).

local ROOT = "Interface\\AddOns\\PalaRota\\media\\"
local M = { fx = {}, icon = {}, gen = {} }
ns.Media = M

for _, n in ipairs({
    "arrive_seal", "arrow_halo", "bar_fill_gold", "burst_rays", "burst_sheet", "check_draw_sheet",
    "corner_bl", "corner_br", "corner_rune", "corner_tl", "corner_tr", "dust", "frame_gold_9slice",
    "frame_runner", "glass_panel", "glow_gold", "glow_soft", "godray", "light_pillar", "panel_parchment_tile",
    "pulse_ring", "rune_ring", "rune_ring_inner", "seal", "seal_open_sheet", "sparkle_sheet", "sweep_band",
    "title_underlight",
}) do M.fx[n] = ROOT .. "fx\\" .. n .. ".png" end

for _, n in ipairs({
    "Arrow", "band-stars", "band", "check", "chevron-down", "chevron-left", "chevron-right", "chevron-up",
    "circle", "close", "emblem", "gear", "glow", "guides", "icon-accept", "icon-collect", "icon-complete",
    "icon-dungeon", "icon-fly", "icon-goto", "icon-hearth", "icon-interact", "icon-kill", "icon-level",
    "icon-note", "icon-talk", "icon-train", "icon-turnin", "icon-use", "info", "lock", "menu", "plus",
    "resize", "search", "shadow", "skip", "star", "white",
}) do M.icon[n] = ROOT .. "icons\\" .. n .. ".png" end

for _, n in ipairs({
    "disc_128", "medal_ring_192", "ring_128_8", "ring_64_6", "ring_dashed_128", "round_line_r18",
    "round_r10", "round_r16", "round_r20",
}) do M.gen[n] = ROOT .. "gen\\" .. n .. ".png" end

M.WHITE = "Interface\\Buttons\\WHITE8X8"
