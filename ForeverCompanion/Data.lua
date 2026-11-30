-- Data: static tables. WoW: Forever data comes first: the game itself, then
-- Forever data addons (AtlasLoot Forever, Questie), then what players record
-- in game. Tables still marked "Classic" below are waiting to be replaced.
local _, ns = ...
local D = {}
ns.Data = D

----------------------------------------------------------------------
-- Professions (enUS names, used when the client only offers skill lines)
----------------------------------------------------------------------
D.ProfessionNames = {
    ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true,
    ["Herbalism"] = true, ["Leatherworking"] = true, ["Mining"] = true, ["Skinning"] = true,
    ["Tailoring"] = true, ["Cooking"] = true, ["Fishing"] = true, ["First Aid"] = true,
}

-- Trainer tiers: max skill -> character level needed for the next tier.
D.ProfessionTiers = {
    { max = 75,  next = "Journeyman (150)", level = 10 },
    { max = 150, next = "Expert (225)",     level = 20 },
    { max = 225, next = "Artisan (300)",    level = 35 },
}

----------------------------------------------------------------------
-- Disenchanting (Classic table). Probabilities for armor; weapons swap
-- dust and essence odds.
----------------------------------------------------------------------
local STRANGE, SOUL, VISION, DREAM, ILLUSION = 10940, 11083, 11137, 11176, 16204
local LMAGIC, GMAGIC, LASTRAL, GASTRAL = 10938, 10939, 10998, 11082
local LMYSTIC, GMYSTIC, LNETHER, GNETHER, LETERNAL, GETERNAL = 11134, 11135, 11174, 11175, 16202, 16203
local SGLIM, LGLIM, SGLOW, LGLOW, SRAD, LRAD, SBRIL, LBRIL, NEXUS = 10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725

D.Disenchant = {
    -- min, max ilvl, enchanting skill, dust {id,min,max}, essence {id,min,max}, shard id
    { 5,  15, 1,   { STRANGE, 1, 2 },  { LMAGIC, 1, 2 },   nil   },
    { 16, 20, 1,   { STRANGE, 2, 3 },  { GMAGIC, 1, 2 },   SGLIM },
    { 21, 25, 25,  { STRANGE, 4, 6 },  { LASTRAL, 1, 2 },  SGLIM },
    { 26, 30, 50,  { SOUL, 1, 2 },     { GASTRAL, 1, 2 },  LGLIM },
    { 31, 35, 75,  { SOUL, 2, 5 },     { LMYSTIC, 1, 2 },  SGLOW },
    { 36, 40, 100, { VISION, 1, 2 },   { GMYSTIC, 1, 2 },  LGLOW },
    { 41, 45, 125, { VISION, 2, 5 },   { LNETHER, 1, 2 },  SRAD  },
    { 46, 50, 150, { DREAM, 1, 2 },    { GNETHER, 1, 2 },  LRAD  },
    { 51, 55, 175, { DREAM, 2, 5 },    { LETERNAL, 1, 2 }, SBRIL },
    { 56, 60, 200, { ILLUSION, 1, 2 }, { GETERNAL, 1, 2 }, LBRIL },
    { 61, 999, 225, { ILLUSION, 2, 5 }, { GETERNAL, 2, 3 }, LBRIL },
}
D.NexusCrystal = NEXUS
D.DEOdds = { armor = { dust = 0.75, essence = 0.20, shard = 0.05 },
             weapon = { dust = 0.20, essence = 0.75, shard = 0.05 } }

----------------------------------------------------------------------
-- Gear: equip location -> inventory slot(s)
----------------------------------------------------------------------
D.EquipSlots = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
D.SlotNames = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs",
    [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2",
    [13] = "Trinket 1", [14] = "Trinket 2", [15] = "Back", [16] = "Main hand", [17] = "Off hand",
    [18] = "Ranged",
}
D.SlotOrder = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

-- Armor and weapon skills a class can still learn. The game is asked first
-- (Gear.lua checks the proficiency spells you know); these lists only cover
-- skills not learned yet. { [armorSubclassID] = level }: 1 cloth, 2 leather,
-- 3 mail, 4 plate.
D.ArmorBest = {
    WARRIOR = { [3] = 1, [4] = 40 }, PALADIN = { [3] = 1, [4] = 40 },
    HUNTER = { [2] = 1, [3] = 40 },  SHAMAN = { [2] = 1, [3] = 40 },
    ROGUE = { [2] = 1 }, DRUID = { [2] = 1 },
    PRIEST = { [1] = 1 }, MAGE = { [1] = 1 }, WARLOCK = { [1] = 1 },
}

-- Weapon subclass IDs each class can learn (from weapon masters). 0 1h axe, 1 2h axe, 2 bow, 3 gun,
-- 4 1h mace, 5 2h mace, 6 polearm, 7 1h sword, 8 2h sword, 10 staff,
-- 13 fist, 15 dagger, 16 thrown, 18 crossbow, 19 wand, 20 fishing pole.
local function set(...) local t = {} for _, v in ipairs({ ... }) do t[v] = true end t[20] = true return t end
D.WeaponSkills = {
    WARRIOR = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18),
    PALADIN = set(0, 1, 4, 5, 6, 7, 8),
    HUNTER  = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
    ROGUE   = set(2, 3, 4, 7, 13, 15, 16, 18),
    PRIEST  = set(4, 10, 15, 19),
    SHAMAN  = set(0, 1, 4, 5, 10, 13, 15),
    MAGE    = set(7, 10, 15, 19),
    WARLOCK = set(7, 10, 15, 19),
    DRUID   = set(4, 5, 10, 13, 15),
}
D.DualWield = { WARRIOR = 20, ROGUE = 1, HUNTER = 20 }  -- class -> level learned

----------------------------------------------------------------------
-- Stat weights. Keys: str agi sta int spi ap rap sp (spell damage) heal (spell healing) crit hit
-- (crit/hit per 1%), haste mastery vers (ratings), armor, def, dodge,
-- parry, block, mp5, dps (weapon DPS). Rough leveling values.
----------------------------------------------------------------------
D.Weights = {
    GENERIC = {
        tank   = { sta = 1.0, str = 0.6, agi = 0.6, armor = 0.03, def = 1.0, dodge = 12, parry = 10, block = 4, dps = 1.5 },
        dps    = { str = 1.0, agi = 1.0, sta = 0.4, ap = 0.5, crit = 12, hit = 12, haste = 0.6, mastery = 0.5, vers = 0.5, dps = 3.0 },
        ranged = { agi = 1.0, sta = 0.4, int = 0.3, rap = 0.45, ap = 0.45, crit = 12, hit = 12, haste = 0.5, dps = 3.0 },
        caster = { int = 0.9, spi = 0.4, sta = 0.4, sp = 1.0, crit = 10, hit = 12, haste = 0.6, mp5 = 1.0 },
        heal   = { int = 1.0, spi = 0.6, sta = 0.3, heal = 0.9, sp = 0.2, mp5 = 1.5, crit = 6, haste = 0.5 },
    },
    WARRIOR = {
        dps  = { str = 1.0, agi = 0.6, sta = 0.5, ap = 0.5, crit = 14, hit = 14, armor = 0.005, dps = 4.0 },
        tank = { sta = 1.0, str = 0.5, agi = 0.6, armor = 0.04, def = 1.2, dodge = 12, parry = 10, block = 4, dps = 1.5 },
    },
    PALADIN = {
        dps  = { str = 1.0, int = 0.3, sta = 0.5, agi = 0.4, ap = 0.5, crit = 12, hit = 12, sp = 0.3, dps = 4.0 },
        tank = { sta = 1.0, str = 0.4, def = 1.2, armor = 0.04, block = 4, dodge = 10, parry = 10, sp = 0.5 },
        heal = { int = 1.0, spi = 0.3, sta = 0.3, heal = 0.9, sp = 0.2, mp5 = 1.5, crit = 8 },
    },
    HUNTER = {
        ranged = { agi = 1.0, int = 0.35, sta = 0.4, rap = 0.45, ap = 0.45, crit = 12, hit = 14, dps = 3.0 },
    },
    ROGUE = {
        dps = { agi = 1.0, str = 0.55, sta = 0.4, ap = 0.5, crit = 14, hit = 14, haste = 0.6, dps = 4.0 },
    },
    PRIEST = {
        caster = { int = 0.8, spi = 0.8, sta = 0.5, sp = 1.0, crit = 8, hit = 12, mp5 = 1.0 },
        heal   = { int = 1.0, spi = 0.8, sta = 0.3, heal = 0.9, sp = 0.2, mp5 = 1.5, crit = 6 },
    },
    SHAMAN = {
        dps    = { str = 1.0, agi = 0.7, int = 0.4, sta = 0.5, ap = 0.5, crit = 12, hit = 12, dps = 4.0 },
        caster = { int = 0.9, spi = 0.3, sta = 0.4, sp = 1.0, crit = 10, hit = 12, mp5 = 1.2 },
        heal   = { int = 1.0, spi = 0.4, sta = 0.3, heal = 0.9, sp = 0.2, mp5 = 1.6, crit = 6 },
    },
    MAGE = {
        caster = { int = 0.8, spi = 0.5, sta = 0.5, sp = 1.0, crit = 10, hit = 14, mp5 = 0.8 },
    },
    WARLOCK = {
        caster = { int = 0.6, spi = 0.5, sta = 0.8, sp = 1.0, crit = 6, hit = 14, mp5 = 0.6 },
    },
    DRUID = {
        dps    = { agi = 1.0, str = 1.0, sta = 0.5, ap = 0.5, crit = 12, hit = 12, armor = 0.01 },
        tank   = { sta = 1.0, agi = 0.8, armor = 0.05, str = 0.5, dodge = 12, def = 1.0 },
        caster = { int = 0.9, spi = 0.4, sta = 0.4, sp = 1.0, crit = 10, hit = 12, mp5 = 1.0 },
        heal   = { int = 1.0, spi = 0.8, sta = 0.3, heal = 0.9, sp = 0.2, mp5 = 1.5 },
    },
}

-- Specs per class. role is what you see (Tank / Healer / DPS); w picks the
-- stat weights above (melee "dps", "caster", "ranged", "tank", "heal");
-- tree is the talent tab it lives in.
local function spec(name, role, w, tree) return { name = name, role = role, w = w, tree = tree } end
D.Specs = {
    WARRIOR = { spec("Arms", "DPS", "dps", 1), spec("Fury", "DPS", "dps", 2), spec("Protection", "Tank", "tank", 3) },
    PALADIN = { spec("Holy", "Healer", "heal", 1), spec("Protection", "Tank", "tank", 2), spec("Retribution", "DPS", "dps", 3) },
    HUNTER  = { spec("Beast Mastery", "DPS", "ranged", 1), spec("Marksmanship", "DPS", "ranged", 2), spec("Survival", "DPS", "ranged", 3) },
    ROGUE   = { spec("Assassination", "DPS", "dps", 1), spec("Combat", "DPS", "dps", 2), spec("Subtlety", "DPS", "dps", 3) },
    PRIEST  = { spec("Discipline", "Healer", "heal", 1), spec("Holy", "Healer", "heal", 2), spec("Shadow", "DPS", "caster", 3) },
    SHAMAN  = { spec("Elemental", "DPS", "caster", 1), spec("Enhancement", "DPS", "dps", 2), spec("Restoration", "Healer", "heal", 3) },
    MAGE    = { spec("Arcane", "DPS", "caster", 1), spec("Fire", "DPS", "caster", 2), spec("Frost", "DPS", "caster", 3) },
    WARLOCK = { spec("Affliction", "DPS", "caster", 1), spec("Demonology", "DPS", "caster", 2), spec("Destruction", "DPS", "caster", 3) },
    DRUID   = { spec("Balance", "DPS", "caster", 1), spec("Feral (Cat)", "DPS", "dps", 2), spec("Feral (Bear)", "Tank", "tank", 2),
                spec("Restoration", "Healer", "heal", 3) },
}

----------------------------------------------------------------------
-- Recommended leveling builds (Classic). Trees may change in Forever:
-- missing talent names are shown as "not found" rather than as errors.
----------------------------------------------------------------------
D.LevelingBuilds = {
    WARRIOR = { tree = 1, name = "Arms (two-hander)",
        key = { "Improved Heroic Strike", "Deflection", "Tactical Mastery", "Deep Wounds",
                "Two-Handed Weapon Specialization", "Impale", "Sweeping Strikes", "Mortal Strike" },
        notes = "Use the best two-hander you can find. Fury dual-wield is fine at 60 with gear." },
    PALADIN = { tree = 3, name = "Retribution",
        key = { "Benediction", "Improved Judgement", "Improved Seal of the Crusader", "Deflection",
                "Vindication", "Conviction", "Seal of Command", "Two-Handed Weapon Specialization",
                "Sanctity Aura", "Vengeance", "Repentance" },
        notes = "Seal of Command + slow two-hander. Pick up Consecration in Holy late if you like." },
    HUNTER = { tree = 1, name = "Beast Mastery",
        key = { "Improved Aspect of the Hawk", "Endurance Training", "Thick Hide", "Unleashed Fury",
                "Ferocity", "Intimidation", "Bestial Discipline", "Frenzy", "Bestial Wrath" },
        notes = "Your pet tanks; keep it fed and its abilities trained." },
    ROGUE = { tree = 2, name = "Combat",
        key = { "Improved Sinister Strike", "Lightning Reflexes", "Precision", "Dual Wield Specialization",
                "Blade Flurry", "Sword Specialization", "Weapon Expertise", "Aggression", "Adrenaline Rush" },
        notes = "Slow main hand for Sinister Strike, fast off-hand." },
    PRIEST = { tree = 3, name = "Shadow (with Wand Specialization)",
        key = { "Wand Specialization", "Spirit Tap", "Improved Shadow Word: Pain", "Shadow Focus",
                "Mind Flay", "Shadow Reach", "Vampiric Embrace", "Shadowform" },
        notes = "Spirit Tap + wand finishes keep downtime low." },
    SHAMAN = { tree = 2, name = "Enhancement",
        key = { "Ancestral Knowledge", "Shield Specialization", "Thundering Strikes", "Two-Handed Axes and Maces",
                "Flurry", "Parry", "Weapon Mastery", "Stormstrike" },
        notes = "Two-handed weapon with Windfury/Rockbiter." },
    MAGE = { tree = 3, name = "Frost",
        key = { "Improved Frostbolt", "Elemental Precision", "Ice Shards", "Permafrost",
                "Piercing Ice", "Shatter", "Ice Block", "Ice Barrier" },
        notes = "AoE-pull with Blizzard once you have Improved Blizzard and Frost Nova." },
    WARLOCK = { tree = 1, name = "Affliction",
        key = { "Improved Corruption", "Fel Concentration", "Nightfall", "Grim Reach",
                "Siphon Life", "Shadow Mastery", "Dark Pact" },
        notes = "Voidwalker early; Drain Life + DoTs means almost no downtime." },
    DRUID = { tree = 2, name = "Feral",
        key = { "Ferocity", "Feral Instinct", "Thick Hide", "Sharpened Claws", "Feral Charge",
                "Blood Frenzy", "Primal Fury", "Savage Fury", "Heart of the Wild", "Leader of the Pack" },
        notes = "Cat form for solo, Bear for dungeons. Furor in Restoration is a strong first pick." },
}

----------------------------------------------------------------------
-- Dungeons. Level ranges come from the game (dungeon finder) when it has
-- them, then from AtlasLoot Forever (Research.lua). Forever's own new
-- dungeons are below: AtlasLoot Forever has them in forever.lua but its TOC
-- doesn't load that file, so they're copied here (enter = minimum level,
-- lo-hi = recommended levels; loot = { boss, { itemIDs } }).
----------------------------------------------------------------------
D.ForeverDungeons = {
    { name = "Hall of Thanes", enter = 10, lo = 13, hi = 18, loot = { { "Faldrim Anvilmar", { 270227, 271096, 271097 } }, { "Magmatus", { 270230, 270231, 271095 } }, { "Plunder", { 270228, 270229, 271098 } }, { "Durgen Dirgehammer", { 270256, 270260, 270261 } } } },
    { name = "Ruins of Lordaeron", enter = 10, lo = 13, hi = 18, loot = { { "The Baron", { 271204, 271205, 271206 } }, { "Witherfang", { 271201, 271202, 271203 } }, { "The Abandoned", { 271207, 271208, 271216 } }, { "Bjork", { 271209, 271210, 271217 } }, { "Rath'mael", { 271213, 271214, 271215 } }, { "Lordaeron Captain", { 6642, 6641 } }, { "Viktor the Vile", { 271211, 271212, 271218 } } } },
    { name = "Excavation Site: Wetlands", enter = 20, lo = 24, hi = 29 },
    { name = "City of Dalaran", enter = 24, lo = 28, hi = 33 },
    { name = "The Drowned City", enter = 30, lo = 35, hi = 40 },
    { name = "Krol'dok Stronghold", enter = 35, lo = 40, hi = 45 },
    { name = "Alcaz Prison", enter = 45, lo = 48, hi = 53 },
    { name = "Blackmaw Hold", enter = 50, lo = 55, hi = 60 },
    { name = "Shaper's Terrace", enter = 55, lo = 58, hi = 60 },
    { name = "Mount Hyjal", enter = 60, lo = 60, hi = 60, raid = true },
    { name = "Barrow Deeps Raid", enter = 60, lo = 60, hi = 60, raid = true },
    { name = "Onyxia's Lair", enter = 60, lo = 60, hi = 60, raid = true },
}
-- Dungeons inside one faction's territory (geography, not levels).
D.DungeonFaction = { ["Ragefire Chasm"] = "Horde", ["The Stockade"] = "Alliance", ["The Deadmines"] = "Alliance" }


----------------------------------------------------------------------
-- WoW Forever talent builds: the order to spend points, one entry per
-- pick ("Talent:points"). Used to say which talent is best to take next.
-- Add more specs in the same format.
----------------------------------------------------------------------
D.ForeverBuilds = {
    PRIEST = {
        Discipline = {
            name = "Discipline leveling (10-60)",
            source = "kami-labs.fr, based on Icy Veins' Forever leveling guide",
            order = "Wand Specialization:2,Spirit Tap:5,Twilight Focus:3,Power in Light:5,Mental Strength:3,Meditation:3,"
                .. "Mental Strength:2,Improved Power Word: Shield:3,Soul Warding:1,Mental Agility:1,Penance:1,Renewed Hope:4,"
                .. "Divine Aegis:1,Renewed Hope:1,Divine Aegis:2,Mental Agility:1,Power Infusion:1,Holy Specialization:5,"
                .. "Divine Fury:5,Mental Agility:1,Inner Focus:1",
            notes = {
                ["Spirit Tap"] = "Shadow talent the guide takes early: big mana and health regen after kills while leveling.",
                ["Twilight Focus"] = "Worth more when leveling solo than in groups.",
                ["Penance"] = "Key Discipline ability.",
                ["Renewed Hope"] = "Only procs from direct (non-periodic) heals.",
                ["Divine Aegis"] = "Only procs from direct (non-periodic) heals; strong for keeping one target alive.",
                ["Power Infusion"] = "Guides rate it a weak capstone; take it after the core talents.",
            },
        },
    },
}

-- Forever talents and the tree they sit in (1, 2, 3). Only a fallback: the
-- addon reads Forever's talent trees from the game (ns:TalentTreeMap), and
-- uses this when the game reports no talents (e.g. for spellbook matching).
D.ForeverTalentTree = {
    PRIEST = {
        ["power in light"] = 1, ["twin disciplines"] = 1, ["soul warding"] = 1, ["penance"] = 1,
        ["renewed hope"] = 1, ["divine aegis"] = 1, ["holy precision"] = 1, ["litany of light"] = 1,
        ["twilight focus"] = 2, ["holy binding"] = 2, ["prayer of mending"] = 2,
        ["dark inspiration"] = 3, ["devouring contagion"] = 3, ["early demise"] = 3, ["improved mind flay"] = 3,
    },
}

-- Display names for the stat keys used in scoring.
D.StatNames = {
    str = "Strength", agi = "Agility", sta = "Stamina", int = "Intellect", spi = "Spirit",
    ap = "Attack Power", rap = "Ranged Attack Power", sp = "Spell Damage", heal = "Spell Healing",
    crit = "Crit", hit = "Hit", haste = "Haste", mastery = "Mastery", vers = "Versatility",
    armor = "Armor", def = "Defense", dodge = "Dodge", parry = "Parry", block = "Block",
    mp5 = "Mana per 5", dps = "Weapon DPS", wand = "Wand DPS",
}
D.PercentStats = { crit = true, hit = true, dodge = true, parry = true, block = true }

----------------------------------------------------------------------
-- Gathering: what each gathering profession can collect, with the skill
-- needed (Classic values). { itemID, name, skill }
----------------------------------------------------------------------
D.Gathering = {
    Herbalism = {
        { 2447, "Peacebloom", 1 }, { 765, "Silverleaf", 1 }, { 2449, "Earthroot", 15 }, { 785, "Mageroyal", 50 },
        { 2450, "Briarthorn", 70 }, { 3820, "Stranglekelp", 85 }, { 2453, "Bruiseweed", 100 },
        { 3355, "Wild Steelbloom", 115 }, { 3369, "Grave Moss", 120 }, { 3356, "Kingsblood", 125 },
        { 3357, "Liferoot", 150 }, { 3818, "Fadeleaf", 160 }, { 3821, "Goldthorn", 170 },
        { 3358, "Khadgar's Whisker", 185 }, { 3819, "Wintersbite", 195 }, { 4625, "Firebloom", 205 },
        { 8831, "Purple Lotus", 210 }, { 8836, "Arthas' Tears", 220 }, { 8838, "Sungrass", 230 },
        { 8839, "Blindweed", 235 }, { 8845, "Ghost Mushroom", 245 }, { 8846, "Gromsblood", 250 },
        { 13464, "Golden Sansam", 260 }, { 13463, "Dreamfoil", 270 }, { 13465, "Mountain Silversage", 280 },
        { 13466, "Plaguebloom", 285 }, { 13467, "Icecap", 290 }, { 13468, "Black Lotus", 300 },
    },
    Mining = {
        { 2770, "Copper Ore", 1 }, { 2771, "Tin Ore", 65 }, { 2775, "Silver Ore", 75 }, { 2772, "Iron Ore", 125 },
        { 2776, "Gold Ore", 155 }, { 3858, "Mithril Ore", 175 }, { 7911, "Truesilver Ore", 230 },
        { 11370, "Dark Iron Ore", 230 }, { 10620, "Thorium Ore", 245 },
    },
    Skinning = {
        { 2318, "Light Leather", 1 }, { 2319, "Medium Leather", 100 }, { 4234, "Heavy Leather", 150 },
        { 4304, "Thick Leather", 200 }, { 8170, "Rugged Leather", 250 },
    },
}

----------------------------------------------------------------------
-- WoW: Forever class training prices, built from in-game trainer scans
-- (Forever changed training costs: about 206-207g in total from 1 to 60).
-- Prices never change, so these are gathered once: from your own trainer
-- visits and your guildmates' (ForeverCompanionDB.trainingDB), then copied
-- here so everyone gets real costs before they ever visit a trainer.
--   ForeverTraining[CLASS] = { ["Name~Rank"] = { name =, rank =, level =, cost = (copper) }, ... }
----------------------------------------------------------------------
-- Recorded at a WoW: Forever Priest trainer by an Undead priest (2026-11-29, 163 ranks).
-- racial = the races whose trainers list it (Undead-only spells are marked);
-- other races' trainer visits confirm or correct this automatically.
-- { name, { { rank, level, cost (copper) }, ... }, talent? }. Level 0 means
-- the recording character had already learned it; the addon fills the level
-- in from Forever's standard per-level prices or a later visit.
local PRIEST = {
        { "Abolish Disease", { { 1, 0, 7200 } } },
        { "Cure Disease", { { 1, 0, 810 } } },
        { "Dark Sacrifice", { { 1, 0, 5400 }, { 2, 40, 11700 }, { 3, 50, 18000 }, { 4, 60, 26100 } } },
        { "Devouring Plague", racial = { Scourge = true }, { { 1, 0, 1890 }, { 2, 0, 4770 }, { 3, 36, 9000 }, { 4, 44, 14400 }, { 5, 52, 21600 }, { 6, 60, 25200 } } },
        { "Dispel Magic", { { 1, 0, 1350 }, { 2, 36, 9000 } } },
        { "Divine Spirit", { { 1, 0, 5040 }, { 2, 40, 11700 }, { 3, 50, 18000 }, { 4, 60, 25200 } } },
        { "Fade", { { 1, 0, 180 }, { 2, 0, 1890 }, { 3, 0, 5040 }, { 4, 40, 11700 }, { 5, 50, 18000 }, { 6, 60, 25200 } } },
        { "Fear Ward", { { 1, 0, 1890 } } },
        { "Flash Heal", { { 1, 0, 1890 }, { 2, 0, 4680 }, { 3, 0, 7200 }, { 4, 38, 10800 }, { 5, 44, 14400 }, { 6, 50, 18000 }, { 7, 56, 23400 } } },
        { "Greater Heal", { { 1, 40, 11700 }, { 2, 46, 15300 }, { 3, 52, 21600 }, { 4, 58, 24300 } } },
        { "Heal", { { 1, 0, 1260 }, { 2, 0, 2970 }, { 3, 0, 4770 }, { 4, 34, 8100 } } },
        { "Holy Fire", { { 1, 0, 1890 }, { 2, 0, 4500 }, { 3, 0, 5040 }, { 4, 36, 9000 }, { 5, 42, 12600 }, { 6, 48, 16200 }, { 7, 54, 22500 }, { 8, 60, 25200 } } },
        { "Holy Nova", { { 1, 28, 4770 }, { 2, 36, 9000 }, { 3, 44, 14400 }, { 4, 52, 21600 }, { 5, 60, 25200 } }, true },
        { "Inner Fire", { { 1, 0, 720 }, { 2, 0, 1890 }, { 3, 0, 5040 }, { 4, 40, 11700 }, { 5, 50, 18000 }, { 6, 60, 25200 } } },
        { "Lesser Heal", { { 1, 0, 90 }, { 2, 0, 270 } } },
        { "Levitate", { { 1, 34, 8100 } } },
        { "Mana Burn", { { 1, 0, 4500 }, { 2, 0, 7200 }, { 3, 40, 11700 }, { 4, 48, 16200 }, { 5, 56, 23400 } } },
        { "Mind Blast", { { 1, 0, 270 }, { 2, 0, 1260 }, { 3, 0, 2970 }, { 4, 0, 4770 }, { 5, 34, 8100 }, { 6, 40, 11700 }, { 7, 46, 15300 }, { 8, 52, 21600 }, { 9, 58, 24300 } } },
        { "Mind Control", { { 1, 0, 5040 }, { 2, 44, 14400 }, { 3, 58, 24300 } } },
        { "Mind Flay", { { 1, 28, 4770 }, { 2, 36, 9000 }, { 3, 44, 14400 }, { 4, 52, 21600 }, { 5, 60, 25200 } }, true },
        { "Mind Soothe", { { 1, 0, 1890 }, { 2, 36, 9000 }, { 3, 52, 21600 } } },
        { "Mind Vision", { { 1, 0, 2970 }, { 2, 44, 14400 } } },
        { "Penance", { { 1, 40, 11700 }, { 2, 50, 18000 }, { 3, 60, 25200 } }, true },
        { "Power Word: Fortitude", { { 1, 0, 9 }, { 2, 0, 720 }, { 3, 0, 4500 }, { 4, 36, 9000 }, { 5, 48, 16200 }, { 6, 60, 25200 } } },
        { "Power Word: Shield", { { 1, 0, 90 }, { 2, 0, 720 }, { 3, 0, 1350 }, { 4, 0, 4500 }, { 5, 0, 5040 }, { 6, 36, 9000 }, { 7, 42, 12600 }, { 8, 48, 16200 }, { 9, 54, 22500 }, { 10, 60, 25200 } } },
        { "Prayer of Healing", { { 1, 0, 5040 }, { 2, 40, 11700 }, { 3, 50, 18000 }, { 4, 60, 25200 } } },
        { "Prayer of Mending", { { 1, 50, 18000 }, { 2, 60, 25200 } } },
        { "Prayer of Spirit", { { 1, 60, 25200 } } },
        { "Psychic Scream", { { 1, 0, 810 }, { 2, 0, 4770 }, { 3, 42, 12600 }, { 4, 56, 23400 } } },
        { "Renew", { { 1, 0, 180 }, { 2, 0, 810 }, { 3, 0, 1890 }, { 4, 0, 4680 }, { 5, 0, 7200 }, { 6, 38, 10800 }, { 7, 44, 14400 }, { 8, 50, 18000 }, { 9, 56, 23400 } } },
        { "Resurrection", { { 1, 0, 270 }, { 2, 0, 2970 }, { 3, 34, 8100 }, { 4, 46, 15300 }, { 5, 58, 24300 } } },
        { "Shackle Undead", { { 1, 0, 1890 }, { 2, 40, 11700 }, { 3, 60, 25200 } } },
        { "Shadow Protection", { { 1, 0, 5040 }, { 2, 42, 12600 }, { 3, 56, 23400 } } },
        { "Shadow Word: Death", { { 1, 0, 7200 }, { 2, 40, 11700 }, { 3, 48, 16200 }, { 4, 56, 23400 } } },
        { "Shadow Word: Pain", { { 1, 0, 90 }, { 2, 0, 270 }, { 3, 0, 1350 }, { 4, 0, 4680 }, { 5, 34, 8100 }, { 6, 42, 12600 }, { 7, 50, 18000 }, { 8, 58, 24300 } } },
        { "Smite", { { 1, 0, 90 }, { 2, 0, 810 }, { 3, 0, 2970 }, { 4, 0, 5040 }, { 5, 38, 10800 }, { 6, 46, 15300 }, { 7, 54, 22500 } } },
        { "Touch of Weakness", racial = { Scourge = true }, { { 1, 0, 1800 }, { 2, 0, 5400 }, { 3, 40, 11700 }, { 4, 50, 18000 }, { 5, 60, 26100 } } },
}
local function expand(list)
    local out = {}
    for _, sp in ipairs(list) do
        for _, r in ipairs(sp[2]) do
            out[sp[1] .. "~Rank " .. r[1]] = { name = sp[1], rank = "Rank " .. r[1], level = r[2], cost = r[3], talent = sp[3] or nil,
                                                racial = sp.racial and true or nil, races = sp.racial }
        end
    end
    return out
end
D.ForeverTraining = {
    PRIEST = expand(PRIEST),
}
