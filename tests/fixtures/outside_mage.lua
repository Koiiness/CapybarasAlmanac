-- A real player who isn't one of ours, for tests/outside_player.py: a
-- level 34 Undead Frost Mage (Horde), gear read from the public WoW: Forever
-- armory on 2026-12-02 (Blizzard's own item data for Forever: stats, armor,
-- required level). Item levels: Forever's QuestieDB. Shirt and tabard left
-- out; enchants left out (the addon scores the item, not its enchant).
--
-- Candidates: cloth and ring drops near level 34 that AtlasLoot Classic Forever lists
-- for these dungeons (its DungeonsAndRaids data.lua, read 2026-12-02; level
-- ranges as it reads on the classic-era client). Their stats are CLASSIC
-- stats from Wowhead's Classic tooltips; items Season of Discovery changed
-- (Wowhead shows those, not the Classic Era ones: all the weapons here) are
-- left out. Forever may have changed some (Doan's are item level 39 in
-- Forever, 38 in Classic). Item levels and required levels are Forever's
-- (QuestieDB). Library Walkers (274294) and Ephemeral Grips (273034) are
-- Forever-only, with no public stats: they stay in the AtlasLoot list, but
-- the item stubs don't know them (like an item the game hasn't loaded).
--
-- Regenerate by hand if needed; nothing here comes from a save file.
OUTSIDE = {
    level = 34, class = "MAGE", classID = 8, race = "Scourge", raceName = "Undead", faction = "Horde",
    name = "Outside", spec = "Frost",
    professions = { { name = "Alchemy", rank = 225, max = 225 }, { name = "Herbalism", rank = 152, max = 225 } },
    gear = {
        [1] = 7048,   -- Azure Silk Hood
        [2] = 12020,   -- Thallium Choker of the Prophet
        [3] = 4197,   -- Berylline Pads
        [5] = 7065,   -- Green Silk Armor
        [6] = 273039,   -- Blightleaf Rope
        [7] = 286988,   -- Violet Sorcerer's Leggings
        [8] = 279843,   -- Enchanted Sandals
        [9] = 9846,   -- Conjurer's Bracers of the Elder
        [10] = 4319,   -- Azure Silk Gloves
        [11] = 11971,   -- Amethyst Band of the Sorcerer
        [12] = 6750,   -- Snake Hoop
        [13] = 273840,   -- Cursed Murloc Eye
        [14] = 276895,   -- Transformative Cocoon
        [15] = 7356,   -- Elder's Cloak of Frozen Wrath
        [16] = 7713,   -- Illusionary Rod
        [18] = 273043,   -- Wand of Mana Concentration
    },
}

-- itemID = { name, quality, item level, required level, equip slot, classID, subclassID,
--           stats (as C_Item.GetItemStats), tooltip lines after the name, source }
OUTSIDE_ITEMS = {
    [4197] = { name = "Berylline Pads", quality = 3, ilvl = 36, req = 0, loc = "INVTYPE_SHOULDER", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_SPELL_POWER_SHORT = 7, ITEM_MOD_STAMINA_SHORT = 5, RESISTANCE0_NAME = 39 },
        lines = { "+10 Intellect", "+5 Stamina", "Equip: Increases damage and healing done by magical spells and effects by up to 7." }, source = "armory" },
    [4319] = { name = "Azure Silk Gloves", quality = 2, ilvl = 29, req = 24, loc = "INVTYPE_HAND", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_SPIRIT_SHORT = 3, RESISTANCE0_NAME = 26 },
        lines = { "+3 Spirit", "Equip: Increases damage done by Frost spells and effects by up to 10." }, source = "armory" },
    [6682] = { name = "Death Speaker Robes", quality = 2, ilvl = 31, req = 26, loc = "INVTYPE_CHEST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 6, ITEM_MOD_STAMINA_SHORT = 3, RESISTANCE0_NAME = 44 },
        lines = { "+3 Stamina", "+8 Intellect", "+6 Spirit" }, source = "wowhead-classic" },
    [6685] = { name = "Death Speaker Mantle", quality = 2, ilvl = 32, req = 27, loc = "INVTYPE_SHOULDER", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 7, ITEM_MOD_SPIRIT_SHORT = 3, RESISTANCE0_NAME = 32 },
        lines = { "+7 Intellect", "+3 Spirit" }, source = "wowhead-classic" },
    [6697] = { name = "Batwing Mantle", quality = 3, ilvl = 34, req = 29, loc = "INVTYPE_SHOULDER", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_AGILITY_SHORT = 3, ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_SPIRIT_SHORT = 5, RESISTANCE0_NAME = 37 },
        lines = { "+3 Agility", "+10 Intellect", "+5 Spirit" }, source = "wowhead-classic" },
    [6750] = { name = "Snake Hoop", quality = 2, ilvl = 32, req = 0, loc = "INVTYPE_FINGER", classID = 4, subclassID = 0,
        stats = { ITEM_MOD_INTELLECT_SHORT = 5, ITEM_MOD_SPELL_POWER_SHORT = 6 },
        lines = { "+5 Intellect", "Equip: Increases damage and healing done by magical spells and effects by up to 6." }, source = "armory" },
    [7048] = { name = "Azure Silk Hood", quality = 2, ilvl = 29, req = 24, loc = "INVTYPE_HEAD", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_STAMINA_SHORT = 8, RESISTANCE0_NAME = 34 },
        lines = { "+8 Stamina", "Equip: Increases damage done by Frost spells and effects by up to 10." }, source = "armory" },
    [7065] = { name = "Green Silk Armor", quality = 2, ilvl = 33, req = 28, loc = "INVTYPE_CHEST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 13, ITEM_MOD_SPELL_POWER_SHORT = 9, RESISTANCE0_NAME = 45 },
        lines = { "+13 Intellect", "Equip: Increases damage and healing done by magical spells and effects by up to 9." }, source = "armory" },
    [7356] = { name = "Elder's Cloak of Frozen Wrath", quality = 2, ilvl = 30, req = 25, loc = "INVTYPE_CLOAK", classID = 4, subclassID = 1,
        stats = { RESISTANCE0_NAME = 21 },
        lines = { "Equip: Increases damage done by Frost spells and effects by up to 9." }, source = "armory" },
    [7684] = { name = "Bloodmage Mantle", quality = 2, ilvl = 35, req = 30, loc = "INVTYPE_SHOULDER", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 4, RESISTANCE0_NAME = 35 },
        lines = { "+8 Intellect", "+4 Spirit" }, source = "wowhead-classic" },
    [7691] = { name = "Embalmed Shroud", quality = 3, ilvl = 35, req = 30, loc = "INVTYPE_HEAD", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 11, ITEM_MOD_SPIRIT_SHORT = 12, ITEM_MOD_STAMINA_SHORT = 7, RESISTANCE0_NAME = 42 },
        lines = { "+7 Stamina", "+11 Intellect", "+12 Spirit" }, source = "wowhead-classic" },
    [7709] = { name = "Blighted Leggings", quality = 3, ilvl = 35, req = 30, loc = "INVTYPE_LEGS", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_SPIRIT_SHORT = 17, RESISTANCE0_NAME = 45 },
        lines = { "+17 Spirit", "Equip: Increases damage done by Shadow spells and effects by up to 10." }, source = "wowhead-classic" },
    [7711] = { name = "Robe of Doan", quality = 2, ilvl = 39, req = 34, loc = "INVTYPE_CHEST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_SPIRIT_SHORT = 13, ITEM_MOD_STAMINA_SHORT = 4, RESISTANCE0_NAME = 50 },
        lines = { "+4 Stamina", "+13 Spirit" }, source = "wowhead-classic" },
    [7712] = { name = "Mantle of Doan", quality = 2, ilvl = 39, req = 34, loc = "INVTYPE_SHOULDER", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 7, RESISTANCE0_NAME = 38 },
        lines = { "+8 Intellect", "+7 Spirit" }, source = "wowhead-classic" },
    [7713] = { name = "Illusionary Rod", quality = 3, ilvl = 39, req = 34, loc = "INVTYPE_2HWEAPON", classID = 2, subclassID = 10,
        stats = { ITEM_MOD_CRIT_RATING_SHORT = 14, ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 25.74, ITEM_MOD_INTELLECT_SHORT = 6, ITEM_MOD_SPIRIT_SHORT = 7, ITEM_MOD_STAMINA_SHORT = 10 },
        lines = { "+6 Intellect", "+10 Stamina", "+7 Spirit", "Equip: Improves critical strike rating by 14." }, source = "armory" },
    [7728] = { name = "Beguiler Robes", quality = 3, ilvl = 34, req = 29, loc = "INVTYPE_CHEST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 12, ITEM_MOD_SPIRIT_SHORT = 8, ITEM_MOD_STAMINA_SHORT = 7, RESISTANCE0_NAME = 50 },
        lines = { "+7 Stamina", "+12 Intellect", "+8 Spirit" }, source = "wowhead-classic" },
    [9448] = { name = "Spidertank Oilrag", quality = 2, ilvl = 34, req = 29, loc = "INVTYPE_WRIST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_MANA_REGENERATION_SHORT = 3, RESISTANCE0_NAME = 20 },
        lines = { "Equip: Restores 3 mana per 5 sec." }, source = "wowhead-classic" },
    [9454] = { name = "Acidic Walkers", quality = 3, ilvl = 32, req = 27, loc = "INVTYPE_FEET", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPELL_POWER_SHORT = 5, ITEM_MOD_SPIRIT_SHORT = 4, RESISTANCE0_NAME = 34 },
        lines = { "+8 Intellect", "+4 Spirit", "+5 Nature Resistance", "Equip: Increases damage and healing done by magical spells and effects by up to 5." }, source = "wowhead-classic" },
    [9461] = { name = "Charged Gear", quality = 3, ilvl = 36, req = 31, loc = "INVTYPE_FINGER", classID = 4, subclassID = 0,
        stats = {  },
        lines = { "+5 Arcane Resistance", "+5 Nature Resistance" }, source = "wowhead-classic" },
    [9491] = { name = "Hotshot Pilot's Gloves", quality = 3, ilvl = 32, req = 27, loc = "INVTYPE_HAND", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_AGILITY_SHORT = 3, ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 5, RESISTANCE0_NAME = 31 },
        lines = { "+3 Agility", "+5 Stamina", "+8 Intellect", "+5 Spirit" }, source = "wowhead-classic" },
    [9492] = { name = "Electromagnetic Gigaflux Reactivator", quality = 3, ilvl = 36, req = 31, loc = "INVTYPE_HEAD", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 15, ITEM_MOD_SPIRIT_SHORT = 12, RESISTANCE0_NAME = 44 },
        lines = { "+15 Intellect", "+12 Spirit", "Use: Channels a bolt of lightning and hurls it towards all enemies in front of the caster causing 152 to 172 Nature damage. The caster is then surrounded by a barrier of electricity for 10 min. (30 Min Cooldown)" }, source = "wowhead-classic" },
    [9508] = { name = "Mechbuilder's Overalls", quality = 3, ilvl = 31, req = 26, loc = "INVTYPE_CHEST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 15, ITEM_MOD_STAMINA_SHORT = 5, RESISTANCE0_NAME = 48 },
        lines = { "+5 Stamina", "+15 Intellect", "+5 Arcane Resistance" }, source = "wowhead-classic" },
    [9846] = { name = "Conjurer's Bracers of the Elder", quality = 2, ilvl = 35, req = 30, loc = "INVTYPE_WRIST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 6, ITEM_MOD_SPELL_POWER_SHORT = 3, ITEM_MOD_SPIRIT_SHORT = 3, RESISTANCE0_NAME = 20 },
        lines = { "+6 Intellect", "+3 Spirit", "Equip: Increases damage and healing done by magical spells and effects by up to 3." }, source = "armory" },
    [10574] = { name = "Corpseshroud", quality = 3, ilvl = 40, req = 35, loc = "INVTYPE_HEAD", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_AGILITY_SHORT = 5, ITEM_MOD_INTELLECT_SHORT = 19, ITEM_MOD_SPIRIT_SHORT = 6, RESISTANCE0_NAME = 47 },
        lines = { "+5 Agility", "+19 Intellect", "+6 Spirit" }, source = "wowhead-classic" },
    [10578] = { name = "Thoughtcast Boots", quality = 3, ilvl = 38, req = 33, loc = "INVTYPE_FEET", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 6, ITEM_MOD_SPIRIT_SHORT = 13, ITEM_MOD_STAMINA_SHORT = 3, RESISTANCE0_NAME = 38 },
        lines = { "+3 Stamina", "+6 Intellect", "+13 Spirit" }, source = "wowhead-classic" },
    [10581] = { name = "Death's Head Vestment", quality = 3, ilvl = 40, req = 35, loc = "INVTYPE_CHEST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 8, ITEM_MOD_SPIRIT_SHORT = 13, ITEM_MOD_STAMINA_SHORT = 12, RESISTANCE0_NAME = 58 },
        lines = { "+12 Stamina", "+8 Intellect", "+13 Spirit" }, source = "wowhead-classic" },
    [10771] = { name = "Deathmage Sash", quality = 3, ilvl = 41, req = 36, loc = "INVTYPE_WAIST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 15, ITEM_MOD_STAMINA_SHORT = 6, RESISTANCE0_NAME = 33 },
        lines = { "+6 Stamina", "+15 Intellect" }, source = "wowhead-classic" },
    [10776] = { name = "Silky Spider Cape", quality = 3, ilvl = 42, req = 37, loc = "INVTYPE_CLOAK", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_SPIRIT_SHORT = 5, ITEM_MOD_STAMINA_SHORT = 11, RESISTANCE0_NAME = 30 },
        lines = { "+11 Stamina", "+5 Spirit" }, source = "wowhead-classic" },
    [11971] = { name = "Amethyst Band of the Sorcerer", quality = 2, ilvl = 37, req = 32, loc = "INVTYPE_FINGER", classID = 4, subclassID = 0,
        stats = { ITEM_MOD_INTELLECT_SHORT = 6, ITEM_MOD_SPELL_POWER_SHORT = 3, ITEM_MOD_STAMINA_SHORT = 3 },
        lines = { "+6 Intellect", "+3 Stamina", "Equip: Increases damage and healing done by magical spells and effects by up to 3." }, source = "armory" },
    [12020] = { name = "Thallium Choker of the Prophet", quality = 2, ilvl = 36, req = 31, loc = "INVTYPE_NECK", classID = 4, subclassID = 0,
        stats = { ITEM_MOD_INTELLECT_SHORT = 6, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 2, ITEM_MOD_SPELL_HEALING_DONE_SHORT = 6, ITEM_MOD_SPIRIT_SHORT = 3 },
        lines = { "+6 Intellect", "+3 Spirit", "Equip: Increases healing done by up to 6 and damage done by up to 2 for all magical spells and effects." }, source = "armory" },
    [23178] = { name = "Mantle of Lady Falther'ess", quality = 3, ilvl = 41, req = 36, loc = "INVTYPE_CLOAK", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 9, ITEM_MOD_SPELL_POWER_SHORT = 9, RESISTANCE0_NAME = 30 },
        lines = { "+9 Intellect", "Equip: Increases damage and healing done by magical spells and effects by up to 9." }, source = "wowhead-classic" },
    [273039] = { name = "Blightleaf Rope", quality = 3, ilvl = 34, req = 29, loc = "INVTYPE_WAIST", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_SPELL_POWER_SHORT = 7, RESISTANCE0_NAME = 28 },
        lines = { "+10 Intellect", "Equip: Increases damage and healing done by magical spells and effects by up to 7.", "Equip: Restores 5 health per 5 sec." }, source = "armory" },
    [273043] = { name = "Wand of Mana Concentration", quality = 3, ilvl = 32, req = 27, loc = "INVTYPE_RANGEDRIGHT", classID = 2, subclassID = 19,
        stats = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 31.18, ITEM_MOD_INTELLECT_SHORT = 4, ITEM_MOD_MANA_REGENERATION_SHORT = 2 },
        lines = { "+4 Intellect", "Equip: Restores 2 mana per 5 sec." }, source = "armory" },
    [273840] = { name = "Cursed Murloc Eye", quality = 3, ilvl = 29, req = 24, loc = "INVTYPE_TRINKET", classID = 4, subclassID = 0,
        stats = {  },
        lines = { "Equip: Spells and attacks deal 2 Shadow damage. Deals 4 times as much damage to Murlocs." }, source = "armory" },
    [276895] = { name = "Transformative Cocoon", quality = 2, ilvl = 30, req = 0, loc = "INVTYPE_TRINKET", classID = 4, subclassID = 0,
        stats = {  },
        lines = { "Use: Absorb up to 260 to 300 damage and Stun yourself for 5 sec. When the Stun expires, gain 60% increased movement speed for 8 sec. (5 Min Cooldown)" }, source = "armory" },
    [279843] = { name = "Enchanted Sandals", quality = 3, ilvl = 36, req = 0, loc = "INVTYPE_FEET", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_SPELL_POWER_SHORT = 9, ITEM_MOD_STAMINA_SHORT = 10, RESISTANCE0_NAME = 86 },
        lines = { "+10 Stamina", "Equip: Increases damage and healing done by magical spells and effects by up to 9." }, source = "armory" },
    [286988] = { name = "Violet Sorcerer's Leggings", quality = 3, ilvl = 34, req = 29, loc = "INVTYPE_LEGS", classID = 4, subclassID = 1,
        stats = { ITEM_MOD_INTELLECT_SHORT = 13, ITEM_MOD_SPELL_POWER_SHORT = 12, ITEM_MOD_SPIRIT_SHORT = 5, RESISTANCE0_NAME = 44 },
        lines = { "+13 Intellect", "+5 Spirit", "Equip: Increases damage and healing done by magical spells and effects by up to 12." }, source = "armory" },
}

-- AtlasLoot Classic Forever's DungeonsAndRaids module (data.lua), cut down to
-- these drops. LevelRange = { enter, low, high } as it reads on the classic-era client.
OUTSIDE_ATLASLOOT = {
    Gnomeregan = { name = "Gnomeregan", LevelRange = { 19, 29, 38 }, items = {
        { name = "Electrocutioner 6000", [1] = { { 1, 9448 } } },
        { name = "Mekgineer Thermaplugg", [1] = { { 1, 9461 }, { 2, 9492 } } },
        { name = "Trash", [1] = { { 1, 9491 }, { 2, 9508 } } },
        { name = "Viscous Fallout", [1] = { { 1, 9454 } } },
    } },
    RazorfenDowns = { name = "Razorfen Downs", LevelRange = { 35, 37, 46 }, items = {
        { name = "Lady Falther'ess", [1] = { { 1, 23178 } } },
        { name = "Mordresh Fire Eye", [1] = { { 1, 10771 } } },
        { name = "Trash", [1] = { { 1, 10574 }, { 2, 10578 }, { 3, 10581 } } },
        { name = "Tuten'kash", [1] = { { 1, 10776 } } },
    } },
    RazorfenKraul = { name = "Razorfen Kraul", LevelRange = { 25, 29, 38 }, items = {
        { name = "Blind Hunter", [1] = { { 1, 6697 } } },
        { name = "Death Speaker Jargba", [1] = { { 1, 6682 }, { 2, 6685 } } },
    } },
    ScarletMonasteryGraveyard = { name = "Scarlet Monastery - Graveyard", LevelRange = { 20, 26, 36 }, items = {
        { name = "Azshir the Sleepless", [1] = { { 1, 7709 } } },
        { name = "Bloodmage Thalnos", [1] = { { 1, 7684 } } },
        { name = "Fallen Champion", [1] = { { 1, 7691 } } },
        { name = "Trash", [1] = { { 1, 7728 } } },
    } },
    ScarletMonasteryLibrary = { name = "Scarlet Monastery - Library", LevelRange = { 20, 29, 39 }, items = {
        { name = "Arcanist Doan", [1] = { { 1, 7711 }, { 2, 7712 }, { 3, 274294 } } },
    } },
    TheCityOfDalaran = { name = "City of Dalaran", LevelRange = { 24, 28, 33 }, items = {
        { name = "Arcane Anomaly", [1] = { { 1, 273034 } } },
    } },
}
