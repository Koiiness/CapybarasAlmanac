local _, ns = ...
local D = ns.Data
-- Quest rewards worth doing a quest (or a chain) for that aren't armor or
-- weapons: bags and profession recipes, from WoW: Forever's own quest data
-- (QuestieDB_Forever: items whose class is container or recipe and that a
-- quest rewards). Generated, 27 bags and 76 recipes; which quest, whether you
-- can take it and how good it is for you are worked out in game.
D.QuestExtras = {
    bags = {
        918, 1537, 1729, 2082, 3343, 3352, 9587, 10959, 11324, 11845, 19291, 22243, 22244, 22679, 221498,
        226697, 256935, 270017, 276891, 276892, 277200, 277332, 277977, 279936, 279939, 280088, 282286,
    },
    recipes = {
        728, 2697, 2699, 2701, 2889, 3609, 3678, 3679, 3680, 3681, 3682, 3683, 3734, 3735, 3736, 3737, 4597,
        4609, 4624, 5083, 5482, 5486, 5487, 6476, 6672, 6710, 6735, 7978, 7979, 7980, 7981, 7982, 7983, 7984,
        7985, 8403, 8404, 8405, 8406, 8407, 8408, 9367, 10463, 12687, 12688, 12690, 12696, 12699, 12700,
        12701, 12705, 12715, 12725, 12726, 12727, 12821, 12824, 12825, 18160, 18592, 21025, 21722, 21723,
        21737, 21738, 249489, 254124, 255729, 263511, 263513, 264233, 269903, 274972, 277470, 277673, 277716,
    },
    -- Handy items, picked by hand (what each does comes from its tooltip).
    handy = {
        211527,   -- Cozy Sleeping Bag ("This Must Be The Place")
    },
}

-- Library books whose spot Questie's map coordinates don't make clear:
-- where exactly it is (a cave, a tower, outside a dungeon), shown on its row.
-- Book quest ID -> note. From warcraft.wiki.gg's Library book page (which
-- covers WoW: Forever) unless marked "in game". (Books you pick up are also
-- recorded in game, ns.db.bookSpots, and that spot wins.)
D.BookHints = {
    [78143] = "in the cave at the entrance to Wailing Caverns, below the hill",   -- Secrets of the Dreamers (in game, 2026-12-03)
    [79092] = "in the Tower of Azora",                       -- Archmage Theocritus' Research Journal
    [79091] = "in the Hall of Explorers",                    -- Archmage Antonidas: The Unabridged Autobiography
    [78147] = "in the Dawning Wood Catacombs",               -- Crimes Against Anatomy
    [79947] = "up on Darkcloud Pinnacle",                    -- Geomancy: The Stone-Cold Truth
    [81947] = "outside the Temple of Atal'Hakkar",           -- Sanguine Sorcery
    [81953] = "in Forgewright's Tomb, Blackrock Mountain",   -- Stonewrought Design
    [84396] = "in the Grinding Quarry, Blackrock Mountain",  -- Magma or Lava?
    [84401] = "outside Stratholme",                          -- Scourge: Undead Menace or Misunderstood?
    [84398] = "at Light's Hope Chapel",                      -- A Study of the Light
    [84400] = "by Blackwood Lake",                           -- The Knight and the Lady
}
-- Quest givers whose map spot doesn't show how to reach them (a map pin has
-- no height): where they really stand. NPC ID -> note, added to their pin's
-- directions. From WoW: Forever guides (Icy Veins, outof.games, r/wowforever)
-- unless marked "in game".
local DISCIPLES = "In a small cave high above the Wailing Caverns entrance: climb the mountain behind it, walk out over the cave mouth and drop into the opening on the right (the skull's left eye, seen from below)."
D.NpcHints = {
    [5767] = DISCIPLES,   -- Nalpak (Deviate Hides) (in game, 2026-12-03)
    [5768] = DISCIPLES,   -- Ebru (Deviate Eradication) (in game, 2026-12-03: same cave)
}
-- Where Questie's spot for a book is wrong on WoW: Forever: the real map
-- spot (zone coordinates, 0-100). Book quest ID -> { x, y }.
D.BookSpots = {
    [78143] = { 46.0, 36.5 },   -- Secrets of the Dreamers: Questie says 49.3, 33.0 (the hill above); found in game at the Wailing Caverns entrance, as the wiki says
}
