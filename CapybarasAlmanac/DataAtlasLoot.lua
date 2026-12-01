-- Boss loot for two of WoW: Forever's own dungeons, copied from
-- AtlasLoot Classic Forever's forever.lua (its TOC doesn't load that file).
--
-- This file only is licensed under the GNU General Public License v2.0,
-- like AtlasLoot (https://github.com/Hoizame/AtlasLootClassic). The rest of
-- Capybaras' Almanac is MIT. See NOTICE.md.
--
-- { boss name, { itemIDs } } per dungeon, attached to D.ForeverDungeons.
local _, ns = ...
local D = ns.Data

local LOOT = {
    ["Hall of Thanes"] = { { "Faldrim Anvilmar", { 270227, 271096, 271097 } }, { "Magmatus", { 270230, 270231, 271095 } }, { "Plunder", { 270228, 270229, 271098 } }, { "Durgen Dirgehammer", { 270256, 270260, 270261 } } },
    ["Ruins of Lordaeron"] = { { "The Baron", { 271204, 271205, 271206 } }, { "Witherfang", { 271201, 271202, 271203 } }, { "The Abandoned", { 271207, 271208, 271216 } }, { "Bjork", { 271209, 271210, 271217 } }, { "Rath'mael", { 271213, 271214, 271215 } }, { "Lordaeron Captain", { 6642, 6641 } }, { "Viktor the Vile", { 271211, 271212, 271218 } } },
}

for _, d in ipairs(D.ForeverDungeons or {}) do
    if LOOT[d.name] then d.loot = LOOT[d.name] end
end
