-- Theme: Horde and Alliance looks for the window. The faction color comes
-- from the game itself (PLAYER_FACTION_COLORS), with the same values as a
-- fallback. Color roles follow common UI rules:
--   faction color   identity only: the top stripe and the crest
--   class color     what you interact with: active page and tab, Next up edge
--   primary button  light neutral fill (one per view)
--   secondary       outlined
--   danger          red, only for actions that remove something
--   success         green, for gains (XP, upgrades, profit)
--   gold            money only
local _, ns = ...
local TH = {}
ns.Theme = TH

local function toHex(r, g, b) return string.format("%02x%02x%02x", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5) end
local function mix(c, w, t) return c + (w - c) * t end

-- The game's own faction color: index 0 is Horde, 1 is Alliance.
local function factionColor(faction)
    local c = PLAYER_FACTION_COLORS and PLAYER_FACTION_COLORS[faction == "Horde" and 0 or 1]
    if c and c.r then return c.r, c.g, c.b end
    if faction == "Horde" then return 0.90, 0.05, 0.07 end
    return 0.29, 0.33, 0.91
end

-- Cool charcoal for Horde; charcoal with a slight blue tint for Alliance.
local BASE = {
    Horde = {
        window = { 0.094, 0.098, 0.106 }, side = { 0.071, 0.075, 0.082 }, panel = { 0.125, 0.133, 0.149 },
        border = { 0.20, 0.21, 0.23 }, line = { 1, 1, 1, 0.07 },
        text = "ececee", muted = "9a9ca3", heading = "f3f1ee",
        primary = { 0.913, 0.906, 0.890 }, primaryText = { 0.094, 0.098, 0.106 },
    },
    Alliance = {
        window = { 0.086, 0.102, 0.129 }, side = { 0.067, 0.082, 0.106 }, panel = { 0.110, 0.133, 0.173 },
        border = { 0.18, 0.21, 0.27 }, line = { 1, 1, 1, 0.07 },
        text = "eaedf3", muted = "949cab", heading = "f2f4f8",
        primary = { 0.910, 0.922, 0.945 }, primaryText = { 0.086, 0.102, 0.129 },
    },
}

-- Which theme is in use: the setting, or your character's faction.
function TH.Name()
    local s = ns.db and ns.db.settings.theme or "auto"
    if s == "Horde" or s == "Alliance" then return s end
    return UnitFactionGroup("player") == "Alliance" and "Alliance" or "Horde"
end

local cache, cacheName
function TH.Get()
    local name = TH.Name()
    if cache and cacheName == name then return cache end
    local b = BASE[name]
    local r, g, bl = factionColor(name)
    local t = {}
    for k, v in pairs(b) do t[k] = v end
    t.name = name
    -- The faction color is identity only (the top stripe and the crest): a
    -- saturated red next to content reads like an error.
    -- Horde: the game's red, darkened to a deep blood red.
    if name == "Horde" then r, g, bl = r * 0.5, g * 0.5, bl * 0.5 end
    t.faction = { r, g, bl }
    -- Everything you interact with (active page and tab, the Next up edge)
    -- uses your class color, from the game.
    local _, class = UnitClass("player")
    local cc = class and ((C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class))
        or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]))
    local cr, cg, cb = 0.8, 0.8, 0.85
    if cc and cc.r then cr, cg, cb = cc.r, cc.g, cc.b end
    t.class = { cr, cg, cb }
    t.classHex = toHex(cr, cg, cb)
    t.accent = { cr, cg, cb }
    t.accentLight = { cr, cg, cb }
    t.accentHex = toHex(cr, cg, cb)
    t.success = "7fd35a"
    t.danger = { 0.85, 0.30, 0.25 }
    t.dangerHex = "ff8a7a"
    t.gold = "e9c46a"
    t.silver = "c9ccd2"
    cache, cacheName = t, name
    return t
end

function TH.Reset() cache = nil end

-- Fonts: the classic WoW serif for titles, a plain font for reading.
-- Each falls back to the game's own font object if the file isn't there.
local fonts = {}
local function font(name, file, size, fallback)
    if fonts[name] then return fonts[name] end
    local f = CreateFont("CapybarasAlmanacFont" .. name)
    if not (file and pcall(f.SetFont, f, file, size, "") and f:GetFont()) then
        f:CopyFontObject(fallback)
    end
    fonts[name] = f
    return f
end
-- WoW's own font objects: gold headings, white text, grey details.
function TH.Font(kind)
    if kind == "title" then return GameFontNormalLarge end
    if kind == "heading" then return GameFontNormal end
    if kind == "small" then return GameFontHighlightSmall end
    return GameFontHighlight
end

-- WoW's own panel looks, for frames that use backdrops.
TH.DIALOG = { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
              tile = true, tileSize = 32, edgeSize = 32, insets = { left = 11, right = 12, top = 12, bottom = 11 } }
TH.TOOLTIP = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
               tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
-- Tooltip-style panel colors (WoW's default tooltip background and border).
function TH.SkinTooltip(f, alpha)
    f:SetBackdrop(TH.TOOLTIP)
    f:SetBackdropColor(0.03, 0.03, 0.08, alpha or 0.9)
    f:SetBackdropBorderColor(0.75, 0.75, 0.78, 1)
end
