-- Data: static tables. WoW: Forever data comes first: the game itself, then
-- Forever data addons (AtlasLoot Forever, Questie), then what players record
-- in game. Tables still marked "Classic" below are waiting to be replaced.
local _, ns = ...
local D = {}
-- Recipe items' subclass (GetItemInfo's 13th value) -> the profession.
D.RecipeProf = { [1] = "Leatherworking", [2] = "Tailoring", [3] = "Engineering", [4] = "Blacksmithing",
                 [5] = "Cooking", [6] = "Alchemy", [7] = "First Aid", [8] = "Enchanting", [9] = "Fishing", [10] = "Jewelcrafting" }
ns.Data = D

----------------------------------------------------------------------
-- Professions (enUS names, used when the client only offers skill lines)
----------------------------------------------------------------------
D.ProfessionNames = {
    ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true,
    ["Herbalism"] = true, ["Leatherworking"] = true, ["Mining"] = true, ["Skinning"] = true,
    ["Tailoring"] = true, ["Cooking"] = true, ["Fishing"] = true, ["First Aid"] = true,
}

-- Trainer tiers: max skill -> the next rank, the character level and the
-- skill it needs (WoW Forever's rank tables; DataTrainers.lua says who teaches it).
D.ProfessionTiers = {
    { max = 75,  rank = "Journeyman", next = "Journeyman (150)", level = 10, skill = 50 },
    { max = 150, rank = "Expert",     next = "Expert (225)",     level = 20, skill = 125 },
    { max = 225, rank = "Artisan",    next = "Artisan (300)",    level = 35, skill = 200 },
}
-- Where Forever differs from the table above, by rank: gathering has no level
-- limit; Cooking and First Aid need none until Artisan; the secondary
-- professions' Artisan quests need 225.
D.ProfessionTierRules = {
    Herbalism = { level = { Journeyman = 0, Expert = 0, Artisan = 0 } },
    Mining    = { level = { Journeyman = 0, Expert = 0, Artisan = 0 } },
    Skinning  = { level = { Journeyman = 0, Expert = 0, Artisan = 0 } },
    Cooking     = { level = { Journeyman = 0, Expert = 0 }, skill = { Artisan = 225 } },
    ["First Aid"] = { level = { Journeyman = 0, Expert = 0 }, skill = { Artisan = 225 } },
    Fishing     = { skill = { Artisan = 225 } },
}

----------------------------------------------------------------------
-- Disenchanting: Forever disenchants everything from Enchanting 1 (the
-- wow-professions Forever guide). Bands checked against Wowhead's Forever
-- disenchant counts (2026-12-04): armor follows this table by item level;
-- green WEAPONS of item level 16-30 give Greater Magic Essence, never Lesser
-- or Greater Astral (the 7th column). Odds by item type from the Forever
-- guide; your own disenchants only check the materials (Disposition.lua).
-- Probabilities for armor; weapons swap dust and essence odds.
----------------------------------------------------------------------
local STRANGE, SOUL, VISION, DREAM, ILLUSION = 10940, 11083, 11137, 11176, 16204
local LMAGIC, GMAGIC, LASTRAL, GASTRAL = 10938, 10939, 10998, 11082
local LMYSTIC, GMYSTIC, LNETHER, GNETHER, LETERNAL, GETERNAL = 11134, 11135, 11174, 11175, 16202, 16203
local SGLIM, LGLIM, SGLOW, LGLOW, SRAD, LRAD, SBRIL, LBRIL, NEXUS = 10978, 11084, 11138, 11139, 11177, 11178, 14343, 14344, 20725

D.Disenchant = {
    -- min, max ilvl, enchanting skill (Forever: 1 for everything), dust {id,min,max}, essence {id,min,max}, shard id,
    -- and (when Forever differs) the essence weapons give
    { 5,  15, 1,   { STRANGE, 1, 2 },  { LMAGIC, 1, 2 },   nil   },
    { 16, 20, 1,   { STRANGE, 2, 3 },  { GMAGIC, 1, 2 },   SGLIM },
    { 21, 25, 1,   { STRANGE, 4, 6 },  { LASTRAL, 1, 2 },  SGLIM, { GMAGIC, 1, 2 } },
    { 26, 30, 1,   { SOUL, 1, 2 },     { GASTRAL, 1, 2 },  LGLIM, { GMAGIC, 1, 2 } },
    { 31, 35, 1,   { SOUL, 2, 5 },     { LMYSTIC, 1, 2 },  SGLOW },
    { 36, 40, 1,   { VISION, 1, 2 },   { GMYSTIC, 1, 2 },  LGLOW },
    { 41, 45, 1,   { VISION, 2, 5 },   { LNETHER, 1, 2 },  SRAD  },
    { 46, 50, 1,   { DREAM, 1, 2 },    { GNETHER, 1, 2 },  LRAD  },
    { 51, 55, 1,   { DREAM, 2, 5 },    { LETERNAL, 1, 2 }, SBRIL },
    { 56, 60, 1,   { ILLUSION, 1, 2 }, { GETERNAL, 1, 2 }, LBRIL },
    { 61, 999, 1,  { ILLUSION, 2, 5 }, { GETERNAL, 1, 3 }, LBRIL },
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
        -- Retribution: weapon damage > hit > expertise > spell power > strength
        -- (in Forever, spell power scales almost everything Ret does outside
        -- auto-attacks).
        dps  = { dps = 4.0, hit = 14, expertise = 12, sp = 1.1, str = 1.0, ap = 0.45, crit = 10, int = 0.4, agi = 0.35, sta = 0.4 },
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
-- dungeons are below (enter = minimum level, lo-hi = recommended levels).
-- Boss loot for two of them comes from AtlasLoot Forever, in its own
-- GPL-licensed file: DataAtlasLoot.lua.
----------------------------------------------------------------------
D.ForeverDungeons = {
    { name = "Hall of Thanes", enter = 10, lo = 13, hi = 18 },
    { name = "Ruins of Lordaeron", enter = 10, lo = 13, hi = 18 },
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
-- WoW Forever talent builds: our own, made for Forever's talent trees
-- (patch 1.60.1) and checked point by point (51 points, row and
-- prerequisite rules). Fun first: talents you feel come early, simple
-- rotations, little downtime. One per play style (Settings): solo, group,
-- and both (often the same as solo: { same_as = "solo" }).
-- order: the order to spend points, one entry per pick ("Talent:points").
-- notes: a short "why" shown with that pick.
----------------------------------------------------------------------
D.ForeverBuilds = {
    DRUID = {
        Balance = {
            solo = {
                name = "Balance",
                summary = "Fast, cheap Wrath, Insect Swarm, stuns and roots for safety, then Moonkin Form and Naturalist for damage.",
                order = "Starlight Wrath:5,Moonglow:3,Nature's Majesty:2,Nature's Splendor:1,Improved Entangling Roots:3,"
                .. "Moon and Stars:1,Insect Swarm:1,Moon and Stars:1,Improved Starfire:2,Vengeance:1,"
                .. "Nature's Grace:1,Eclipse:3,Vengeance:4,Nature's Reach:2,Moonkin Form:1,Genesis:5,Overgrowth:2,"
                .. "Heart of the Wild:5,Naturalist:5,Reflection:3",
                notes = {
                    ["Starlight Wrath"] = "Wrath casts faster and costs half the mana",
                    ["Moonglow"] = "Damage spells cost less: less drinking",
                    ["Nature's Splendor"] = "Longer Moonfire and Rejuvenation",
                    ["Improved Entangling Roots"] = "Roots take more hits before breaking, and hurt more",
                    ["Insect Swarm"] = "New ability: damage over time that makes enemies miss",
                    ["Improved Starfire"] = "Starfire can stun the mob",
                    ["Nature's Grace"] = "Crits speed up your next casts",
                    ["Eclipse"] = "Wrath sets up faster Starfires",
                    ["Moonkin Form"] = "Moonkin: more damage, armor and a party crit aura",
                    ["Overgrowth"] = "Root extra mobs at once",
                    ["Naturalist"] = "10% more damage from everything",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Balance",
                summary = "Moonkin with big Nature and Arcane crits, more hit, and Innervate that refills you and a friend.",
                order = "Starlight Wrath:5,Moonglow:3,Nature's Reach:2,Nature's Majesty:2,Nature's Splendor:1,"
                .. "Moon and Stars:2,Insect Swarm:1,Vengeance:4,Nature's Grace:1,Eclipse:3,Vengeance:1,Dreamstate:5,"
                .. "Moonkin Form:1,Genesis:5,Heart of the Wild:5,Naturalist:5,Reflection:3,Improved Starfire:2",
                notes = {
                    ["Starlight Wrath"] = "Wrath casts faster and costs half the mana",
                    ["Nature's Reach"] = "Fewer misses and longer range",
                    ["Insect Swarm"] = "New ability: damage over time that makes enemies miss",
                    ["Vengeance"] = "Nature and Arcane crits hit much harder",
                    ["Nature's Grace"] = "Crits speed up your next casts",
                    ["Dreamstate"] = "Innervate the healer and refill yourself too",
                    ["Moonkin Form"] = "Moonkin: more damage and a party crit aura",
                    ["Naturalist"] = "10% more damage from everything",
                },
            },
        },
        ["Feral (Cat)"] = {
            solo = {
                name = "Feral (Cat)",
                summary = "Fast cat with cheap attacks, a leap to the mob's back, extra combo points and strong bleeds.",
                order = "Ferocity:5,Feral Swiftness:2,Furor:3,Feral Charge:1,Sharpened Claws:2,Savage Fury:2,"
                .. "Predatory Strikes:3,Blood Frenzy:2,Leader of the Pack:1,Predatory Discipline:1,"
                .. "Natural Instinct:2,Shredding Attacks:1,Rend and Tear:5,Shifting Power:1,Furor:2,"
                .. "Shredding Attacks:2,Thick Hide:3,Heart of the Wild:5,Naturalist:5,Feral Instinct:3",
                notes = {
                    ["Ferocity"] = "Claw and Rake cost less: more attacks",
                    ["Feral Swiftness"] = "Cat Form runs 30% faster",
                    ["Feral Charge"] = "In Cat Form, leap behind the mob",
                    ["Sharpened Claws"] = "More crits in forms",
                    ["Predatory Strikes"] = "Much more attack power in forms",
                    ["Blood Frenzy"] = "Crits give an extra combo point",
                    ["Leader of the Pack"] = "Crit aura for you and your party",
                    ["Natural Instinct"] = "Bigger crits and stronger self-heals",
                    ["Rend and Tear"] = "More damage on bleeding mobs",
                    ["Shifting Power"] = "New button: turn mana into Energy",
                    ["Heart of the Wild"] = "More Strength in Cat Form",
                    ["Naturalist"] = "10% more damage from everything",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Feral (Cat)",
                summary = "Shred from behind, extra combo points, Leader of the Pack for the party, bleeds that hit hard.",
                order = "Ferocity:5,Furor:5,Sharpened Claws:2,Savage Fury:2,Feral Charge:1,Predatory Strikes:3,"
                .. "Blood Frenzy:2,Leader of the Pack:1,Shredding Attacks:3,Predatory Discipline:1,Rend and Tear:5,"
                .. "Shifting Power:1,Natural Instinct:2,Feral Swiftness:2,Heart of the Wild:5,Naturalist:5,"
                .. "Natural Shapeshifter:3,Feral Instinct:3",
                notes = {
                    ["Ferocity"] = "Claw and Rake cost less: more attacks",
                    ["Furor"] = "Energy back when you shift into Cat Form",
                    ["Feral Charge"] = "In Cat Form, leap behind the mob",
                    ["Blood Frenzy"] = "Crits give an extra combo point",
                    ["Leader of the Pack"] = "Crit aura for the whole party",
                    ["Shredding Attacks"] = "Cheap Shred: you are behind the mob in groups",
                    ["Rend and Tear"] = "More damage on bleeding mobs",
                    ["Shifting Power"] = "New button: turn mana into Energy",
                    ["Naturalist"] = "10% more damage from everything",
                },
            },
        },
        ["Feral (Bear)"] = {
            solo = {
                name = "Feral (Bear)",
                summary = "Tough bear that dodges a lot, gains rage fast, Swipes extra mobs and heals well between fights.",
                order = "Ferocity:5,Feral Swiftness:2,Thick Hide:3,Feral Charge:1,Savage Fury:2,Sharpened Claws:2,"
                .. "Blood Frenzy:2,Predatory Strikes:3,Leader of the Pack:1,Natural Instinct:2,Feral Instinct:2,"
                .. "Natural Reaction:5,Primal Bite:1,Heart of the Wild:5,Feral Instinct:1,Furor:5,Naturalist:5,"
                .. "Lacerate:1,Brutal Impact:2,Rend and Tear:1",
                notes = {
                    ["Ferocity"] = "Maul and Swipe cost less rage",
                    ["Feral Swiftness"] = "More dodge, and a faster Cat Form to travel",
                    ["Thick Hide"] = "Much more armor in forms",
                    ["Feral Charge"] = "Charge in, root and interrupt",
                    ["Blood Frenzy"] = "Crits give extra rage",
                    ["Leader of the Pack"] = "Crit aura for you and your party",
                    ["Natural Instinct"] = "Bigger crits and stronger self-heals",
                    ["Feral Instinct"] = "Stronger Swipe when an extra mob joins",
                    ["Natural Reaction"] = "More dodge, and dodges give rage",
                    ["Primal Bite"] = "New ability: strong bite that keeps enemies on you",
                    ["Heart of the Wild"] = "20% more Stamina in Bear Form",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Feral (Bear)",
                summary = "Dungeon tank: lots of armor and dodge, holds enemies with Swipe, Lacerate and Primal Bite.",
                order = "Ferocity:5,Thick Hide:3,Feral Instinct:2,Feral Charge:1,Savage Fury:2,Sharpened Claws:2,"
                .. "Lacerate:1,Blood Frenzy:2,Predatory Strikes:2,Leader of the Pack:1,Feral Instinct:1,"
                .. "Predatory Strikes:1,Brutal Impact:2,Natural Reaction:5,Primal Bite:1,Heart of the Wild:5,"
                .. "Feral Swiftness:2,Furor:5,Naturalist:5,Natural Instinct:2,Rend and Tear:1",
                notes = {
                    ["Ferocity"] = "Maul and Swipe cost less rage",
                    ["Thick Hide"] = "Much more armor in forms",
                    ["Feral Instinct"] = "Stronger Swipe: hold aggro on packs",
                    ["Feral Charge"] = "Charge in, root and interrupt",
                    ["Lacerate"] = "New ability: stacking bleed that keeps enemies on you",
                    ["Blood Frenzy"] = "Crits give extra rage",
                    ["Leader of the Pack"] = "Crit aura for the whole party",
                    ["Brutal Impact"] = "Bash more often: stun or interrupt casters",
                    ["Natural Reaction"] = "More dodge, and dodges give rage",
                    ["Primal Bite"] = "New ability: strong bite that keeps enemies on you",
                    ["Heart of the Wild"] = "20% more Stamina in Bear Form",
                    ["Furor"] = "Rage when you shift into Bear Form",
                },
            },
        },
        Restoration = {
            solo = {
                name = "Restoration",
                summary = "Healer who quests well: more damage, free heals from Bloom and Swiftmend, then a cheap fast Wrath.",
                order = "Heart of the Wild:5,Naturalist:5,Reflection:3,Bloom:1,Gift of Nature:1,Swiftmend:1,"
                .. "Improved Rejuvenation:3,Gift of Nature:1,Nature's Swiftness:1,Living Spirit:3,Gift of Nature:1,"
                .. "Improved Regrowth:5,Wild Growth:1,Starlight Wrath:5,Moonglow:3,Nature's Majesty:2,"
                .. "Nature's Splendor:1,Moon and Stars:2,Genesis:2,Insect Swarm:1,Gift of Nature:2,Genesis:2",
                notes = {
                    ["Heart of the Wild"] = "More Int; also helps Bear and Cat Form",
                    ["Naturalist"] = "10% more damage and faster Healing Touch",
                    ["Reflection"] = "Mana keeps coming back while you cast",
                    ["Bloom"] = "Free heal when Rejuvenation or Regrowth ends",
                    ["Swiftmend"] = "Instant big heal button",
                    ["Nature's Swiftness"] = "Instant spell for emergencies",
                    ["Wild Growth"] = "New party heal over time",
                    ["Starlight Wrath"] = "Wrath casts faster and costs half the mana",
                    ["Moonglow"] = "Damage spells cost less: less drinking",
                    ["Insect Swarm"] = "New ability: damage over time that makes enemies miss",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Restoration",
                summary = "Dungeon healer: strong HoTs, Swiftmend and Wild Growth, Nature's Swiftness, and mana that lasts.",
                order = "Heart of the Wild:5,Reflection:3,Naturalist:2,Bloom:1,Gift of Nature:4,Swiftmend:1,"
                .. "Improved Rejuvenation:3,Gift of Nature:1,Living Spirit:3,Naturalist:3,Nature's Swiftness:1,"
                .. "Improved Regrowth:4,Wild Growth:1,Improved Regrowth:1,Genesis:5,Tranquil Spirit:5,"
                .. "Nature's Focus:5,Subtlety:3",
                notes = {
                    ["Heart of the Wild"] = "More Intellect: more mana",
                    ["Reflection"] = "Mana keeps coming back while you cast",
                    ["Bloom"] = "Free heal when Rejuvenation or Regrowth ends",
                    ["Gift of Nature"] = "All heals 10% stronger",
                    ["Swiftmend"] = "Instant big heal button",
                    ["Nature's Swiftness"] = "Instant spell for emergencies",
                    ["Wild Growth"] = "New party heal over time",
                    ["Genesis"] = "HoTs heal 10% more",
                    ["Tranquil Spirit"] = "Cheaper Healing Touch",
                    ["Nature's Focus"] = "Heals are not pushed back when you are hit",
                },
            },
        },
    },
    HUNTER = {
        ["Beast Mastery"] = {
            solo = {
                name = "Beast Mastery",
                summary = "Your pet does the heavy lifting: bursts of attack speed, hawks, a stun and Bestial Wrath, with little downtime.",
                order = "Deadly Aspects:5,Focused Fire:2,Endurance Training:3,Unleashed Fury:5,Summon Hawk:1,"
                .. "Bestial Swiftness:1,Ferocity:3,Intimidation:1,Pathfinding:2,Spirit Bond:2,Ferocity:2,Frenzy:5,"
                .. "Bestial Wrath:1,Bestial Discipline:2,Endurance Training:2,Lethal Attacks:5,Careful Aim:5,"
                .. "Rapid Killing:2,Improved Arcane Shot:2",
                notes = {
                    ["Deadly Aspects"] = "Your Aspect can speed up your attacks",
                    ["Focused Fire"] = "You and your pet both hit harder",
                    ["Summon Hawk"] = "New button: a hawk joins the fight",
                    ["Intimidation"] = "New ability: your pet stuns the target",
                    ["Pathfinding"] = "Faster Aspect of the Cheetah between quests",
                    ["Spirit Bond"] = "You and your pet heal over time: less eating",
                    ["Frenzy"] = "Pet crits make it attack faster",
                    ["Bestial Wrath"] = "New ability: pet goes berserk for 18 sec",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Beast Mastery",
                summary = "Pet damage plus Trueshot Aura for the group; cheaper shots and mana while casting keep you firing.",
                order = "Deadly Aspects:5,Focused Fire:2,Endurance Training:3,Unleashed Fury:5,Summon Hawk:1,"
                .. "Bestial Swiftness:1,Ferocity:5,Intimidation:1,Bestial Discipline:2,Frenzy:5,Bestial Wrath:1,"
                .. "Lethal Attacks:5,Careful Aim:5,Rapid Killing:2,Efficiency:3,Trueshot Aura:1,Mortal Shots:4",
                notes = {
                    ["Deadly Aspects"] = "Your Aspect can speed up your attacks",
                    ["Summon Hawk"] = "New button: a hawk joins the fight",
                    ["Intimidation"] = "New ability: your pet stuns the target",
                    ["Bestial Discipline"] = "Mana while casting: shoot longer",
                    ["Bestial Wrath"] = "New ability: pet goes berserk for 18 sec",
                    ["Trueshot Aura"] = "More ranged attack power for the group",
                },
            },
        },
        Marksmanship = {
            solo = {
                name = "Marksmanship",
                summary = "Sharpshooter: crits, cheap shots and mana back from stings; Sniper Shot opens from far away.",
                order = "Lethal Attacks:5,Efficiency:3,Improved Stings:2,Rapid Killing:2,Improved Arcane Shot:3,"
                .. "Trueshot Aura:1,Careful Aim:5,Rapid Recuperation:2,Efficiency:2,Ranged Weapon Specialization:5,"
                .. "Sniper Shot:1,Deadly Aspects:5,Mortal Shots:5,Focused Fire:2,Endurance Training:3,Pathfinding:2,"
                .. "Scatter Shot:1,Improved Arcane Shot:2",
                notes = {
                    ["Efficiency"] = "Shots and stings cost less mana: drink less",
                    ["Rapid Killing"] = "Kills power up your next shot",
                    ["Improved Arcane Shot"] = "Arcane Shot ready more often",
                    ["Trueshot Aura"] = "More ranged attack power, always on",
                    ["Rapid Recuperation"] = "Serpent Sting gives mana while casting",
                    ["Sniper Shot"] = "New ability: long-range opener that hits hard",
                    ["Deadly Aspects"] = "Your Aspect can speed up your attacks",
                    ["Scatter Shot"] = "New ability: disorient a mob that reaches you",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Marksmanship",
                summary = "Ranged damage dealer with Trueshot Aura for the group, big crits and stronger Multi-Shot.",
                order = "Lethal Attacks:5,Careful Aim:5,Rapid Killing:2,Efficiency:3,Trueshot Aura:1,Mortal Shots:5,"
                .. "Barrage:3,Rapid Recuperation:1,Ranged Weapon Specialization:5,Sniper Shot:1,"
                .. "Rapid Recuperation:1,Efficiency:2,Improved Stings:3,Hawk Eye:3,Improved Arcane Shot:1,"
                .. "Deadly Aspects:5,Focused Fire:2,Endurance Training:3",
                notes = {
                    ["Careful Aim"] = "Intellect adds attack power",
                    ["Rapid Killing"] = "Kills power up your next shot",
                    ["Trueshot Aura"] = "More ranged attack power for the group",
                    ["Mortal Shots"] = "Ranged crits hit much harder",
                    ["Barrage"] = "Multi-Shot and Aimed Shot hit harder",
                    ["Sniper Shot"] = "New ability: long-range shot that hits hard",
                    ["Hawk Eye"] = "Longer range: stay safe behind the group",
                },
            },
        },
        Survival = {
            solo = {
                name = "Survival",
                summary = "Tough hunter who fights up close with the pet: free Mongoose Bites, Counterattack, a dash kick and bleeds.",
                order = "Improved Tracking:5,Savage Strikes:2,Survivalist:3,Deterrence:1,Surefooted:3,Survivalist:2,"
                .. "Counterattack:1,Predator's Edge:3,Strider Kick:1,Expose Prey:2,Resourcefulness:2,"
                .. "Lightning Reflexes:5,Lacerating Strikes:1,Predator's Edge:2,Deflection:4,"
                .. "Survivalist's Discipline:2,Deadly Aspects:5,Focused Fire:2,Endurance Training:3,Pathfinding:2",
                notes = {
                    ["Improved Tracking"] = "Track the mob type you fight: +5% damage",
                    ["Survivalist"] = "More health: survive mistakes",
                    ["Deterrence"] = "New ability: dodge and parry a lot for 10 sec",
                    ["Counterattack"] = "Button after a parry: hit and root",
                    ["Strider Kick"] = "New ability: kick and run faster",
                    ["Expose Prey"] = "Hunter's Mark lets you use Mongoose Bite more",
                    ["Resourcefulness"] = "Cheaper melee; crits give mana back",
                    ["Lightning Reflexes"] = "+15% Agility: more damage, more dodge",
                    ["Lacerating Strikes"] = "Mongoose Bite adds a bleed",
                    ["Deadly Aspects"] = "Your Aspect can speed up your attacks",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Survival",
                summary = "Agile hunter with longer traps, steadier Feign Death and free Mongoose Bites; adds crits from Marksmanship.",
                order = "Improved Tracking:5,Savage Strikes:2,Survivalist:3,Surefooted:3,Clever Traps:2,Deterrence:1,"
                .. "Counterattack:1,Predator's Edge:3,Expose Prey:2,Survival Tactics:2,Resourcefulness:1,"
                .. "Lightning Reflexes:5,Lacerating Strikes:1,Predator's Edge:2,Resourcefulness:1,Survivalist:2,"
                .. "Survivalist's Discipline:2,Strider Kick:1,Deflection:2,Lethal Attacks:5,Careful Aim:5",
                notes = {
                    ["Improved Tracking"] = "Track the mob type you fight: +5% damage",
                    ["Surefooted"] = "More hit: fewer misses",
                    ["Clever Traps"] = "Freezing Trap holds mobs longer",
                    ["Expose Prey"] = "Hunter's Mark lets you use Mongoose Bite more",
                    ["Survival Tactics"] = "Feign Death fails less: drop aggro safely",
                    ["Lightning Reflexes"] = "+15% Agility: more damage, more dodge",
                    ["Lacerating Strikes"] = "Mongoose Bite adds a bleed",
                },
            },
        },
    },
    MAGE = {
        Arcane = {
            solo = {
                name = "Arcane",
                summary = "Free Arcane Missiles, Arcane Blast and Wrath, Clearcasting for free casts, then Arcane Power to burst things down.",
                order = "Improved Channeling:3,Wand Specialization:2,Missile Barrage:2,Arcane Concentration:3,"
                .. "Arcane Blast:1,Arcane Concentration:2,Arcane Impact:3,Arcane Wrath:1,Arcane Meditation:3,"
                .. "Presence of Mind:1,Arcane Mind:4,Arcane Instability:3,Arcane Mind:1,Arcane Resilience:1,"
                .. "Arcane Power:1,Accelerant:5,Incineration:5,Improved Channeling:2,Arcane Resilience:2,"
                .. "Improved Counterspell:2,Precision:3,Arcane Geometry:1",
                notes = {
                    ["Improved Channeling"] = "Missiles keep firing while mobs hit you",
                    ["Missile Barrage"] = "Chance of fast, free Arcane Missiles: it lights up",
                    ["Arcane Concentration"] = "Free spells now and then: less drinking",
                    ["Arcane Blast"] = "New button: stacks up big hits, watch the mana",
                    ["Arcane Wrath"] = "New nuke that grows with your max mana",
                    ["Arcane Meditation"] = "Mana keeps coming back while you cast",
                    ["Presence of Mind"] = "Instant cast on demand, great for emergencies",
                    ["Arcane Power"] = "30% more damage for 15 sec: your burst button",
                    ["Accelerant"] = "Faster Arcane Wrath (and Fireball)",
                    ["Incineration"] = "More Arcane Blast crits",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Arcane",
                summary = "Big burst with Arcane Blast, Wrath and Arcane Power, less aggro, plus a silencing Counterspell.",
                order = "Improved Channeling:3,Wand Specialization:2,Missile Barrage:2,Arcane Subtlety:2,"
                .. "Arcane Concentration:1,Arcane Blast:1,Arcane Concentration:4,Arcane Impact:3,Arcane Wrath:1,"
                .. "Arcane Meditation:3,Presence of Mind:1,Arcane Mind:5,Arcane Instability:3,Arcane Power:1,"
                .. "Precision:3,Accelerant:5,Incineration:5,Improved Counterspell:2,Improved Channeling:2,"
                .. "Arcane Geometry:2",
                notes = {
                    ["Arcane Subtlety"] = "Enemies resist your spells less; less aggro",
                    ["Missile Barrage"] = "Chance of fast, free Arcane Missiles",
                    ["Arcane Blast"] = "New button: stacks up big hits",
                    ["Arcane Power"] = "30% more damage for 15 sec on bosses",
                    ["Precision"] = "Fewer misses on dungeon bosses",
                    ["Improved Counterspell"] = "Counterspell also silences: stops caster mobs",
                },
            },
        },
        Fire = {
            solo = {
                name = "Fire",
                summary = "Fast Fireballs, chances to stun, Pyroblast and Blast Wave for extra mobs; big crits that burn and refund mana.",
                order = "Accelerant:5,Impact:3,Ignite:2,Pyroblast:1,Improved Fire Blast:2,Burning Soul:2,Heating Up:1,"
                .. "Master of Elements:3,Ignite:1,Blast Wave:1,Critical Mass:3,Ignite:2,Fire Power:3,Burning Soul:1,"
                .. "Combustion:1,Incineration:5,Arcane Resilience:3,Wand Specialization:2,Arcane Concentration:5,"
                .. "Precision:3,Flame Throwing:2",
                notes = {
                    ["Accelerant"] = "Fireball casts much faster: you feel it at once",
                    ["Impact"] = "Fire spells can stun: mobs stop hitting you",
                    ["Pyroblast"] = "New big opener button",
                    ["Improved Fire Blast"] = "Fire Blast more often, from further away",
                    ["Burning Soul"] = "Casts are not pushed back when you are hit",
                    ["Heating Up"] = "Crits make your next Pyroblast cast faster",
                    ["Master of Elements"] = "Crits give mana back: less drinking",
                    ["Blast Wave"] = "New ability: hurt and slow all nearby enemies",
                    ["Combustion"] = "Crit burst button for tough fights",
                    ["Arcane Concentration"] = "Free spells now and then: less drinking",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Fire",
                summary = "Steady fire damage with less aggro, big group pulls with Flamestrike and Blast Wave, and Combustion burst.",
                order = "Accelerant:5,Ignite:5,Pyroblast:1,Burning Soul:3,Improved Fire Blast:1,Heating Up:1,"
                .. "Master of Elements:3,Improved Fire Blast:1,Blast Wave:1,Critical Mass:3,Improved Flamestrike:3,"
                .. "Fire Power:3,Combustion:1,Incineration:5,Improved Scorch:3,Precision:3,Arcane Resilience:3,"
                .. "Wand Specialization:2,Arcane Concentration:4",
                notes = {
                    ["Accelerant"] = "Fireball casts much faster",
                    ["Ignite"] = "Crits keep burning: big, visible damage",
                    ["Burning Soul"] = "Keep casting Fire while mobs hit you; less aggro",
                    ["Heating Up"] = "Crits make your next Pyroblast cast faster",
                    ["Improved Flamestrike"] = "More crits when the group pulls a pack",
                    ["Combustion"] = "Crit burst button for bosses",
                    ["Improved Scorch"] = "Stacks fire damage taken on long fights",
                    ["Precision"] = "Fewer misses on dungeon bosses",
                },
            },
        },
        Frost = {
            solo = {
                name = "Frost",
                summary = "Freeze, Ice Lance and shatter: control mobs, kite safely, Ice Block and Ice Barrier keep you alive.",
                order = "Improved Frostbolt:5,Frostbite:3,Improved Frost Nova:2,Ice Lance:1,Frost Channeling:3,"
                .. "Ice Shards:1,Shatter:3,Ice Block:1,Ice Shards:1,Fingers of Frost:2,Cold Snap:1,Ice Shards:2,"
                .. "Winter's Chill:5,Ice Barrier:1,Ice Shards:1,Arctic Reach:2,Improved Cone of Cold:3,Permafrost:3,"
                .. "Precision:3,Frost Warding:2,Improved Blizzard:3,Arcane Resilience:3",
                notes = {
                    ["Improved Frostbolt"] = "Frostbolt casts much faster",
                    ["Frostbite"] = "Chills can freeze mobs in place",
                    ["Improved Frost Nova"] = "Frost Nova more often: easy kiting",
                    ["Ice Lance"] = "Instant hit, huge on frozen targets",
                    ["Frost Channeling"] = "Frost spells cost less: less drinking",
                    ["Shatter"] = "Big crits on frozen mobs",
                    ["Ice Block"] = "Panic button: 10 sec of safety",
                    ["Fingers of Frost"] = "Chances to make Ice Lance hit hard",
                    ["Cold Snap"] = "Resets Frost Nova and Ice Block",
                    ["Ice Barrier"] = "Shield plus more frost damage",
                    ["Permafrost"] = "Longer, stronger slows while kiting",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Frost",
                summary = "Fast Frostbolts with big crits, less aggro, strong Blizzard pulls and Ice Barrier for safety.",
                order = "Improved Frostbolt:5,Ice Shards:5,Ice Lance:1,Frost Channeling:3,Improved Blizzard:1,"
                .. "Arctic Reach:2,Ice Block:1,Shatter:3,Cold Snap:1,Fingers of Frost:2,Improved Blizzard:2,"
                .. "Winter's Chill:5,Ice Barrier:1,Precision:3,Improved Cone of Cold:3,Frost Warding:2,Frostbite:3,"
                .. "Wand Specialization:2,Arcane Resilience:3,Arcane Concentration:3",
                notes = {
                    ["Ice Shards"] = "Frost crits hit much harder",
                    ["Frost Channeling"] = "Frost spells cost less mana; less aggro",
                    ["Improved Blizzard"] = "Blizzard slows packs for the tank",
                    ["Ice Lance"] = "Instant hit, huge on frozen targets",
                    ["Fingers of Frost"] = "Chances to make Ice Lance hit hard",
                    ["Ice Barrier"] = "Shield plus more frost damage",
                    ["Precision"] = "Fewer misses on dungeon bosses",
                },
            },
        },
    },
    PALADIN = {
        Holy = {
            solo = {
                name = "Holy",
                summary = "Healer who quests: stronger Seals, cheap Consecration and Holy Shock to hurt or heal, then faster runs.",
                order = "Divine Strength:5,Improved Seals:5,Purifying Power:2,Holy Conduit:2,Divine Favor:1,"
                .. "Divine Precision:2,Healing Light:3,Holy Shock:1,Consecrated Ground:2,Reverence:2,Holy Power:5,"
                .. "Light's Vigil:1,Boundless Light:2,Infusion of Light:2,Benediction:5,Improved Judgement:2,"
                .. "Conviction:3,Seal of Command:1,Pursuit of Justice:2,Sanctified Judgement:3",
                notes = {
                    ["Improved Seals"] = "Seals and Judgements hit harder: you feel it",
                    ["Purifying Power"] = "Exorcism and Holy Wrath come back sooner",
                    ["Holy Conduit"] = "Consecration and Exorcism cost much less",
                    ["Divine Favor"] = "New ability: next heal is a sure crit",
                    ["Holy Shock"] = "New ability: instant damage or instant heal",
                    ["Consecrated Ground"] = "More Holy damage on enemies in Consecration",
                    ["Light's Vigil"] = "New ability: free Holy Shock that heals the party",
                    ["Pursuit of Justice"] = "Run 15% faster everywhere",
                    ["Seal of Command"] = "New Seal: extra Holy damage on your swings",
                },
            },
            both = {
                name = "Holy",
                summary = "Dungeon healer first, then Ret points for questing: cheaper instants, a damage Seal and faster runs.",
                order = "Spiritual Focus:5,Healing Light:3,Reverence:2,Illumination:5,Divine Favor:1,Oath of Light:1,"
                .. "Infusion of Light:2,Purifying Power:1,Holy Shock:1,Boundless Light:2,Purifying Power:1,"
                .. "Divine Precision:1,Holy Power:5,Light's Vigil:1,Benediction:5,Improved Judgement:2,Conviction:3,"
                .. "Seal of Command:1,Pursuit of Justice:2,Sanctified Judgement:3,Divine Intellect:4",
                notes = {
                    ["Illumination"] = "Crit heals refund mana: drink less",
                    ["Divine Favor"] = "New ability: next heal is a sure crit",
                    ["Oath of Light"] = "New ability: swear to your tank for bigger heals",
                    ["Holy Shock"] = "New ability: instant heal or instant damage",
                    ["Light's Vigil"] = "New ability: free Holy Shock that heals the party",
                    ["Seal of Command"] = "New Seal: extra Holy damage on your swings",
                    ["Pursuit of Justice"] = "Run 15% faster everywhere",
                },
            },
            group = {
                name = "Holy",
                summary = "Dungeon healer: bigger heals, mana back on crits, instant Holy Shock and a party heal.",
                order = "Spiritual Focus:5,Healing Light:3,Reverence:2,Illumination:5,Divine Favor:1,Oath of Light:1,"
                .. "Infusion of Light:2,Purifying Power:1,Holy Shock:1,Boundless Light:2,Purifying Power:1,"
                .. "Divine Precision:1,Holy Power:5,Light's Vigil:1,Divine Intellect:5,Guardian's Favor:2,"
                .. "Sacred Duty:2,Benediction:5,Conviction:3,Improved Judgement:2,Divine Precision:1",
                notes = {
                    ["Spiritual Focus"] = "Heals are not slowed when you get hit",
                    ["Illumination"] = "Crit heals refund mana: drink less",
                    ["Divine Favor"] = "New ability: next heal is a sure crit",
                    ["Oath of Light"] = "New ability: swear to your tank for bigger heals",
                    ["Holy Shock"] = "New ability: instant heal or instant damage",
                    ["Light's Vigil"] = "New ability: free Holy Shock that heals the party",
                    ["Guardian's Favor"] = "Blessing of Protection more often",
                    ["Conviction"] = "More crits, so more Illumination mana",
                },
            },
        },
        Protection = {
            solo = {
                name = "Protection",
                summary = "Tough shield paladin: blocks refund mana, extra attacks and Holy Shield let you pull several mobs.",
                order = "Redoubt:5,Precision:3,Sacred Duty:2,Shield Specialization:2,Templar's Bulwark:1,Toughness:2,"
                .. "Swift Judgement:1,Improved Righteous Fury:3,Toughness:1,Holy Shield:1,Reckoning:5,Iron Creed:3,"
                .. "Toughness:1,Shieldsworn:1,Benediction:5,Improved Judgement:2,Conviction:3,Seal of Command:1,"
                .. "Pursuit of Justice:2,Sanctified Judgement:3,Vindication:3,Toughness:1",
                notes = {
                    ["Shield Specialization"] = "Blocks give mana back: drink less",
                    ["Templar's Bulwark"] = "Emergency button: big shield for 8 sec",
                    ["Swift Judgement"] = "Extra Judgement button with its own cooldown",
                    ["Improved Righteous Fury"] = "Keep Righteous Fury on: take 9% less damage",
                    ["Holy Shield"] = "New ability: block more and hurt attackers",
                    ["Reckoning"] = "Blocks and critical hits on you give extra attacks",
                    ["Shieldsworn"] = "Holy Strike hits with your shield, more often",
                    ["Pursuit of Justice"] = "Run 15% faster everywhere",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Protection",
                summary = "Dungeon tank: Holy Shield and Holy Strike keep enemies on you, less damage taken and strong emergency buttons.",
                order = "Redoubt:5,Precision:3,Sacred Duty:2,Shield Specialization:2,Templar's Bulwark:1,Toughness:2,"
                .. "Improved Righteous Fury:3,Swift Judgement:1,Anticipation:1,Holy Shield:1,Reckoning:4,"
                .. "Iron Creed:3,Toughness:2,Shieldsworn:1,Anticipation:4,Toughness:1,Reckoning:1,"
                .. "Guardian's Favor:2,Divine Intellect:5,Benediction:5,Improved Judgement:2",
                notes = {
                    ["Precision"] = "Fewer misses: more damage",
                    ["Templar's Bulwark"] = "Emergency button: big shield for 8 sec",
                    ["Improved Righteous Fury"] = "Keep Righteous Fury on: take 9% less damage",
                    ["Swift Judgement"] = "New ability: a second, separate Judgement",
                    ["Holy Shield"] = "New ability: block more, hurt enemies that hit you",
                    ["Iron Creed"] = "Holy Strike keeps enemies on you, cuts damage taken",
                    ["Shieldsworn"] = "Holy Strike hits with your shield, more often",
                    ["Anticipation"] = "Defense: fewer crits on you in dungeons",
                },
            },
        },
        Retribution = {
            solo = {
                name = "Retribution",
                summary = "Two-hander crusader: Seal of Command hits, faster runs and a stun; Holy points add Seal damage.",
                order = "Benediction:5,Improved Judgement:2,Conviction:3,Seal of Command:1,Pursuit of Justice:2,"
                .. "Vindication:2,Two-Handed Weapon Specialization:3,Sacred Arbiter:1,Sanctified Judgement:1,"
                .. "Vengeance:3,Repentance:1,Vindication:1,Champion of the Light:5,Unsealed Wrath:1,"
                .. "Sanctified Judgement:2,Divine Strength:5,Improved Seals:5,Purifying Power:2,Holy Conduit:2,"
                .. "Healing Light:3,Divine Precision:1",
                notes = {
                    ["Benediction"] = "Instant spells cost less mana: drink less",
                    ["Improved Judgement"] = "Judge more often",
                    ["Seal of Command"] = "New ability: seal that adds extra Holy damage",
                    ["Pursuit of Justice"] = "Run 15% faster everywhere",
                    ["Sacred Arbiter"] = "Holy Strike hits harder, keeps Judgements up",
                    ["Vengeance"] = "Crits stack a damage buff",
                    ["Repentance"] = "New ability: briefly stop a Humanoid (a hit frees it)",
                    ["Unsealed Wrath"] = "Switching seals unleashes stored seal hits",
                    ["Improved Seals"] = "Seals and Judgements hit harder",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Retribution",
                summary = "Two-hander damage with less aggro, plus extra hit and Seal damage for dungeon fights.",
                order = "Benediction:5,Improved Judgement:2,Conviction:3,Seal of Command:1,Pursuit of Justice:2,"
                .. "Vindication:2,Two-Handed Weapon Specialization:3,Sacred Arbiter:1,Sanctified Judgement:1,"
                .. "Vengeance:3,Repentance:1,Vindication:1,Champion of the Light:5,Unsealed Wrath:1,"
                .. "Sanctified Judgement:2,Divine Strength:5,Improved Seals:5,Divine Intellect:5,Precision:3",
                notes = {
                    ["Seal of Command"] = "New ability: seal that adds extra Holy damage",
                    ["Two-Handed Weapon Specialization"] = "More damage with two-handers, less aggro",
                    ["Repentance"] = "New ability: briefly stop a Humanoid (a hit frees it)",
                    ["Vengeance"] = "Crits stack a damage buff",
                    ["Unsealed Wrath"] = "Switching seals unleashes stored seal hits",
                    ["Precision"] = "Fewer misses: more damage",
                },
            },
        },
    },
    PRIEST = {
        Discipline = {
            solo = {
                name = "Discipline",
                summary = "Shield-and-smite questing: shield every few seconds, Penance at 30, Spirit Tap for little drinking.",
                order = "Wand Specialization:2,Twin Disciplines:3,Power in Light:3,Mental Strength:2,"
                .. "Improved Power Word: Shield:3,Inner Focus:1,Meditation:1,Soul Warding:1,Mental Agility:3,"
                .. "Meditation:1,Penance:1,Spirit Tap:5,Meditation:1,Twin Disciplines:2,Power in Light:1,"
                .. "Divine Aegis:3,Power in Light:1,Mental Strength:1,Power Infusion:1,Improved Shadow Word: Pain:2,"
                .. "Improved Mind Blast:3,Mind Flay:1,Improved Mind Flay:2,Improved Inner Fire:3,Renewed Hope:4",
                notes = {
                    ["Wand Specialization"] = "Wand hits harder from level 10",
                    ["Power in Light"] = "Smite and Penance hit harder after Holy Fire or SW: Pain",
                    ["Improved Power Word: Shield"] = "Bigger shield: take less damage",
                    ["Inner Focus"] = "New button: next spell free with extra crit",
                    ["Soul Warding"] = "Shield far more often and for less mana",
                    ["Penance"] = "New button: instant damage or healing volley",
                    ["Spirit Tap"] = "Huge regen after each kill: less drinking",
                    ["Divine Aegis"] = "Critical heals add a bonus shield",
                    ["Power Infusion"] = "New button: +20% spell power for 15 sec",
                    ["Mind Flay"] = "Channel that slows a chasing mob",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Discipline",
                summary = "Shield-first healer: bigger shields, Penance, Divine Aegis and Power Infusion, plus Holy Nova later.",
                order = "Twin Disciplines:5,Mental Strength:5,Improved Power Word: Shield:3,Inner Focus:1,Meditation:1,"
                .. "Soul Warding:1,Meditation:2,Mental Agility:2,Penance:1,Renewed Hope:5,Divine Aegis:3,"
                .. "Mental Agility:1,Power Infusion:1,Improved Renew:3,Twilight Focus:2,Divine Fury:5,Holy Nova:1,"
                .. "Inspiration:3,Holy Specialization:1,Improved Healing:3,Silent Resolve:2",
                notes = {
                    ["Twin Disciplines"] = "Stronger instant spells, like Renew and SW: Pain",
                    ["Improved Power Word: Shield"] = "Bigger shield on the tank",
                    ["Inner Focus"] = "New button: next spell free with extra crit",
                    ["Soul Warding"] = "Shield far more often and for less mana",
                    ["Meditation"] = "Keep regenerating mana while healing",
                    ["Penance"] = "New button: instant healing volley",
                    ["Renewed Hope"] = "More crits on shielded targets",
                    ["Divine Aegis"] = "Critical heals add a bonus shield",
                    ["Power Infusion"] = "New button: +20% healing for you or an ally",
                    ["Holy Nova"] = "New button: heal everyone near you",
                    ["Silent Resolve"] = "Less aggro; stuns and fears end sooner",
                },
            },
        },
        Holy = {
            solo = {
                name = "Holy",
                summary = "Smite and Holy Nova caster that barely drinks: Spirit Tap first, faster Smite, Prayer of Mending.",
                order = "Spirit Tap:5,Twilight Focus:3,Holy Specialization:2,Divine Fury:5,Holy Nova:1,"
                .. "Blessed Recovery:3,Holy Specialization:1,Searing Light:2,Holy Specialization:2,Holy Reach:1,"
                .. "Spiritual Guidance:5,Spiritual Healing:3,Spirit of Redemption:1,Holy Reach:1,"
                .. "Prayer of Mending:1,Power in Light:5,Wand Specialization:2,Twin Disciplines:3,Mental Agility:3,"
                .. "Improved Healing:2",
                notes = {
                    ["Spirit Tap"] = "Huge regen after each kill: less drinking",
                    ["Twilight Focus"] = "Keep casting while mobs hit you",
                    ["Divine Fury"] = "Faster Smite and Heal",
                    ["Holy Nova"] = "New button: hit nearby mobs and heal yourself",
                    ["Blessed Recovery"] = "Heals you back after big hits",
                    ["Searing Light"] = "More Holy damage; Holy Fire can make Holy Nova free",
                    ["Spiritual Guidance"] = "Spirit adds healing and damage",
                    ["Prayer of Mending"] = "New button: a heal that waits for damage",
                    ["Power in Light"] = "Smite hits harder after Holy Fire or SW: Pain",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Holy",
                summary = "Big, efficient group healer: faster heals, Holy Nova, Inspiration and Prayer of Mending at 40.",
                order = "Improved Renew:3,Holy Specialization:2,Divine Fury:5,Holy Nova:1,Inspiration:3,"
                .. "Holy Specialization:1,Improved Healing:3,Holy Binding:1,Twilight Focus:1,Spirit of Redemption:1,"
                .. "Spiritual Guidance:5,Spiritual Healing:3,Litany of Light:1,Prayer of Mending:1,"
                .. "Litany of Light:1,Holy Specialization:2,Twin Disciplines:5,Mental Strength:5,Meditation:3,"
                .. "Inner Focus:1,Improved Power Word: Shield:3",
                notes = {
                    ["Improved Renew"] = "Stronger Renew from level 10",
                    ["Divine Fury"] = "Faster Heal and Greater Heal",
                    ["Holy Nova"] = "New button: heal everyone near you",
                    ["Inspiration"] = "Critical heals toughen the tank",
                    ["Improved Healing"] = "Cheaper big heals",
                    ["Holy Binding"] = "Flash Heal on others heals you too",
                    ["Litany of Light"] = "Mana back when you mix different heals",
                    ["Prayer of Mending"] = "New button: a heal that bounces round the group",
                    ["Meditation"] = "Keep regenerating mana while healing",
                },
            },
        },
        Shadow = {
            solo = {
                name = "Shadow",
                summary = "Damage over time and self-healing: Spirit Tap, Mind Flay, Vampiric Embrace, Shadowform at 40.",
                order = "Spirit Tap:5,Improved Shadow Word: Pain:2,Improved Mind Blast:3,Mind Flay:1,"
                .. "Improved Mind Flay:2,Improved Mind Blast:2,Vampiric Embrace:1,Shadow Weaving:3,Shadow Focus:1,"
                .. "Silence:1,Dark Inspiration:4,Darkness:5,Shadowform:1,Dark Inspiration:1,Shadow Focus:4,"
                .. "Wand Specialization:2,Twin Disciplines:3,Mental Strength:3,Martyrdom:2,"
                .. "Improved Power Word: Shield:3,Meditation:2",
                notes = {
                    ["Spirit Tap"] = "Huge regen after each kill: less drinking",
                    ["Improved Mind Blast"] = "Mind Blast ready much more often",
                    ["Mind Flay"] = "New button: damage that slows the mob",
                    ["Vampiric Embrace"] = "Your Shadow damage heals you",
                    ["Silence"] = "New button: stop a caster mob",
                    ["Dark Inspiration"] = "More Spirit after Mind Blast: faster mana",
                    ["Shadowform"] = "Big damage boost, cheaper spells, less melee damage",
                    ["Martyrdom"] = "No spell pushback after a crit hits you",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Shadow",
                summary = "Strong shadow damage that heals the party through Vampiric Embrace; Shadowform and Silence.",
                order = "Spirit Tap:5,Improved Shadow Word: Pain:2,Improved Mind Blast:3,Mind Flay:1,"
                .. "Improved Mind Flay:2,Improved Mind Blast:2,Vampiric Embrace:1,Shadow Weaving:3,Shadow Focus:1,"
                .. "Silence:1,Dark Inspiration:4,Darkness:5,Shadowform:1,Shadow Focus:4,Dark Inspiration:1,"
                .. "Twin Disciplines:5,Mental Strength:5,Meditation:3,Inner Focus:1,Mental Agility:1",
                notes = {
                    ["Mind Flay"] = "New button: channelled damage",
                    ["Vampiric Embrace"] = "Your damage heals the whole party",
                    ["Shadow Weaving"] = "Each Shadow spell makes the next hit harder",
                    ["Silence"] = "New button: stop a caster mob",
                    ["Dark Inspiration"] = "More Spirit for you and your party",
                    ["Shadowform"] = "Big damage boost and cheaper spells",
                    ["Shadow Focus"] = "Fewer resisted spells on bosses",
                    ["Meditation"] = "Keep regenerating mana while casting",
                },
            },
        },
    },
    ROGUE = {
        Assassination = {
            solo = {
                name = "Assassination",
                summary = "Crit-and-combo-point engine: finishers refund energy, Mutilate at 40, poisons hit hard.",
                order = "Malice:5,Ruthlessness:3,Improved Slice and Dice:2,Lethality:2,Vigor:2,Improved Slice and Dice:1,"
                .. "Cold Blood:1,Vile Poisons:4,Relentless Strikes:5,Venom:1,Seal Fate:3,Vile Poisons:1,Mutilate:1,"
                .. "Opportunity:5,Coup de Grace:3,Lightning Reflexes:2,Puncturing Wounds:3,Precision:3,Endurance:2,"
                .. "Lightning Reflexes:2",
                notes = {
                    ["Ruthlessness"] = "Finishers often give a combo point back",
                    ["Cold Blood"] = "New button: your next big hit is a sure crit",
                    ["Relentless Strikes"] = "Finishers refund energy: more attacks, less waiting",
                    ["Venom"] = "Shank (level 24) boosts your poisons for 6 sec",
                    ["Seal Fate"] = "Crits give an extra combo point: faster finishers",
                    ["Mutilate"] = "Big two-weapon hit, 2 combo points; needs daggers",
                    ["Opportunity"] = "+20% Mutilate and Ambush damage",
                    ["Puncturing Wounds"] = "More Mutilate crits, so more Seal Fate points",
                    ["Endurance"] = "Sprint and Evasion come back much sooner",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Assassination",
                summary = "Steady poison and Mutilate damage, more hits landing on bosses, Expose Armor for the group.",
                order = "Malice:5,Ruthlessness:3,Improved Slice and Dice:2,Lethality:2,Vigor:2,Improved Slice and Dice:1,"
                .. "Cold Blood:1,Vile Poisons:4,Relentless Strikes:5,Venom:1,Seal Fate:3,Vile Poisons:1,Mutilate:1,"
                .. "Opportunity:5,Coup de Grace:3,Lightning Reflexes:2,Precision:3,Puncturing Wounds:3,"
                .. "Improved Expose Armor:2,Lightning Reflexes:2",
                notes = {
                    ["Ruthlessness"] = "Finishers often give a combo point back",
                    ["Cold Blood"] = "New button: your next big hit is a sure crit",
                    ["Relentless Strikes"] = "Finishers refund energy: more attacks, less waiting",
                    ["Venom"] = "Shank (level 24) boosts your poisons for 6 sec",
                    ["Seal Fate"] = "Crits give an extra combo point: faster finishers",
                    ["Mutilate"] = "Big two-weapon hit, 2 combo points; needs daggers",
                    ["Opportunity"] = "+20% Mutilate and Ambush damage",
                    ["Precision"] = "Fewer misses against dungeon bosses",
                    ["Improved Expose Armor"] = "Cheaper Expose Armor; whole group hits harder",
                },
            },
        },
        Combat = {
            solo = {
                name = "Combat",
                summary = "Sturdy sword-and-board brawler: Riposte, Blade Flurry for two mobs, Adrenaline Rush at 40.",
                order = "Efficient Strikes:2,Coup de Grace:3,Precision:3,Deflection:3,Riposte:1,Endurance:2,"
                .. "Lightning Reflexes:1,Aggression:3,Weapon Expertise:2,Blade Flurry:1,Hack and Slash:5,"
                .. "Flash of Steel:4,Adrenaline Rush:1,Malice:5,Remorseless Attacks:2,Ruthlessness:3,"
                .. "Improved Slice and Dice:3,Vigor:2,Flawless Execution:1,Dual Wield Specialization:2,"
                .. "Flash of Steel:1,Lightning Reflexes:1",
                notes = {
                    ["Efficient Strikes"] = "Cheaper Sinister Strike from level 10",
                    ["Riposte"] = "New button after you parry: hits and disarms",
                    ["Endurance"] = "Sprint and Evasion come back much sooner",
                    ["Blade Flurry"] = "Hit two enemies at once and swing faster",
                    ["Hack and Slash"] = "Bonus for any weapon type you happen to loot",
                    ["Flash of Steel"] = "Shank gives more energy, more often",
                    ["Adrenaline Rush"] = "Double energy for 15 sec: a burst of attacks",
                    ["Remorseless Attacks"] = "Free crit chance on the next mob after a kill",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Combat",
                summary = "Reliable melee damage: high hit, Blade Flurry and Adrenaline Rush for packs, Kick that silences.",
                order = "Efficient Strikes:2,Coup de Grace:3,Precision:3,Lightning Reflexes:5,Endurance:2,"
                .. "Weapon Expertise:2,Aggression:3,Blade Flurry:1,Hack and Slash:5,Flash of Steel:4,"
                .. "Adrenaline Rush:1,Dual Wield Specialization:2,Malice:5,Ruthlessness:3,Improved Slice and Dice:3,"
                .. "Vigor:2,Improved Expose Armor:2,Improved Kick:2,Flash of Steel:1",
                notes = {
                    ["Efficient Strikes"] = "Cheaper Sinister Strike from level 10",
                    ["Precision"] = "Fewer misses against dungeon bosses",
                    ["Weapon Expertise"] = "Fewer dodged and parried attacks",
                    ["Blade Flurry"] = "Hit two enemies at once and swing faster",
                    ["Adrenaline Rush"] = "Double energy for 15 sec: a burst of attacks",
                    ["Improved Expose Armor"] = "Cheaper Expose Armor; whole group hits harder",
                    ["Improved Kick"] = "Kick also silences casters for 2 sec",
                },
            },
        },
        Subtlety = {
            solo = {
                name = "Subtlety",
                summary = "Sneaky opener rogue: big Ambushes, Ghostly Strike, Hemorrhage, Shank combos and Death Mark at 40.",
                order = "Opportunity:5,Camouflage:3,Dirty Deeds:2,Premeditation:1,Initiative:3,Serrated Blades:1,"
                .. "Ghostly Strike:1,Serrated Blades:2,Elusiveness:2,Hemorrhage:1,Preparation:1,Improved Ambush:3,"
                .. "Boot Knife:5,Death Mark:1,Malice:5,Remorseless Attacks:2,Ruthlessness:3,Lethality:2,"
                .. "Improved Slice and Dice:3,Vigor:2,Cold Blood:1,Vile Poisons:2",
                notes = {
                    ["Camouflage"] = "Move faster in Stealth and re-stealth sooner",
                    ["Dirty Deeds"] = "Cheaper openers; Garrote from the front",
                    ["Premeditation"] = "New button: 2 free combo points from Stealth",
                    ["Ghostly Strike"] = "Hit plus a big dodge boost when a mob fights back",
                    ["Elusiveness"] = "Vanish and Blind ready far more often",
                    ["Hemorrhage"] = "Strong hit with any weapon; no need to be behind",
                    ["Preparation"] = "Resets Vanish, Sprint and Evasion in an emergency",
                    ["Boot Knife"] = "Shank adds 2 combo points: quick finishers",
                    ["Death Mark"] = "Finisher that stores damage and bursts after 6 sec",
                    ["Remorseless Attacks"] = "Free crit chance on the next mob after a kill",
                    ["Cold Blood"] = "New button: your next big hit is a sure crit",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Subtlety",
                summary = "Hemorrhage and Death Mark burst with Combat's hit, cheaper Hemorrhage and stronger finishers.",
                order = "Opportunity:5,Camouflage:3,Dirty Deeds:2,Premeditation:1,Initiative:3,Serrated Blades:1,"
                .. "Ghostly Strike:1,Serrated Blades:2,Elusiveness:2,Hemorrhage:1,Preparation:1,Improved Ambush:3,"
                .. "Boot Knife:5,Death Mark:1,Efficient Strikes:2,Coup de Grace:3,Precision:3,Lightning Reflexes:2,"
                .. "Endurance:2,Lightning Reflexes:3,Weapon Expertise:2,Aggression:3",
                notes = {
                    ["Premeditation"] = "New button: 2 free combo points from Stealth",
                    ["Serrated Blades"] = "Ignore armor; needed for Hemorrhage",
                    ["Elusiveness"] = "Vanish and Blind are ready much sooner",
                    ["Hemorrhage"] = "Strong hit with any weapon; no need to be behind",
                    ["Boot Knife"] = "Shank adds 2 combo points: quick finishers",
                    ["Death Mark"] = "Finisher that stores damage and bursts after 6 sec",
                    ["Efficient Strikes"] = "Cheaper Hemorrhage",
                    ["Coup de Grace"] = "Stronger Eviscerate and Death Mark",
                    ["Precision"] = "Fewer misses against dungeon bosses",
                },
            },
        },
    },
    SHAMAN = {
        Elemental = {
            solo = {
                name = "Elemental",
                summary = "Lightning caster: faster bolts, free spells, roots to escape, Lightning Mastery at 40.",
                order = "Concussion:3,Convection:2,Elemental Alacrity:3,Reverberation:2,Elemental Focus:1,Convection:2,"
                .. "Concussion:2,Eye of the Storm:3,Earthbound:1,Convection:1,Call of Thunder:1,"
                .. "Lightning Overload:3,Reverberation:1,Elemental Fury:5,Lightning Mastery:1,Tidal Focus:5,"
                .. "Mindfulness:3,Totemic Focus:2,Water Shield:1,Call of Flame:3,Reverberation:2,Elemental Reach:2,"
                .. "Elemental Warding:2",
                notes = {
                    ["Elemental Alacrity"] = "Faster Lightning Bolt from level 15",
                    ["Elemental Focus"] = "Free spells now and then (Clearcasting)",
                    ["Eye of the Storm"] = "Keep casting while mobs hit you",
                    ["Earthbound"] = "Earthbind roots mobs so you can back off",
                    ["Call of Thunder"] = "More Lightning crits",
                    ["Lightning Overload"] = "Bolts sometimes cast a free second bolt",
                    ["Elemental Fury"] = "Crits hit twice as hard",
                    ["Lightning Mastery"] = "New button: fast bolts, no Chain Lightning cooldown",
                    ["Mindfulness"] = "Keep regenerating mana while casting",
                    ["Water Shield"] = "New shield that gives mana back",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Elemental",
                summary = "Big lightning crits for bosses, Fire Nova for packs, Water Shield and Mindfulness for long fights.",
                order = "Concussion:3,Convection:2,Elemental Alacrity:3,Reverberation:2,Elemental Focus:1,Convection:2,"
                .. "Concussion:2,Eye of the Storm:3,Trial by Fire:1,Convection:1,Call of Thunder:1,"
                .. "Lightning Overload:3,Reverberation:1,Elemental Fury:5,Lightning Mastery:1,Tidal Focus:5,"
                .. "Mindfulness:3,Totemic Focus:2,Water Shield:1,Call of Flame:3,Trial by Fire:1,Reverberation:2,"
                .. "Elemental Reach:2,Elemental Warding:1",
                notes = {
                    ["Elemental Alacrity"] = "Faster Lightning Bolt from level 15",
                    ["Elemental Focus"] = "Free spells now and then (Clearcasting)",
                    ["Eye of the Storm"] = "Keep casting while mobs hit you",
                    ["Trial by Fire"] = "Stronger, faster Fire Nova for packs",
                    ["Call of Thunder"] = "More Lightning crits",
                    ["Lightning Overload"] = "Bolts sometimes cast a free second bolt",
                    ["Elemental Fury"] = "Crits hit twice as hard",
                    ["Lightning Mastery"] = "New button: fast bolts, no Chain Lightning cooldown",
                    ["Tidal Focus"] = "Fewer resisted spells",
                    ["Water Shield"] = "New shield that gives mana back",
                },
            },
        },
        Enhancement = {
            solo = {
                name = "Enhancement",
                summary = "Melee and lightning hybrid: Stormstrike at 25, Flurry, instant bolts from Maelstrom Weapon.",
                order = "Thundering Strikes:5,Mental Dexterity:3,Ancestral Knowledge:2,Elemental Weapons:3,"
                .. "Shamanistic Focus:1,Ancestral Knowledge:1,Stormstrike:1,Flurry:5,Improved Stormstrike:2,"
                .. "Mental Quickness:2,Maelstrom Weapon:5,Rage of the Farseer:1,Improved Ghost Wolf:2,Concussion:5,"
                .. "Reverberation:3,Elemental Devastation:2,Ancestral Knowledge:2,Toughness:3,Anticipation:3",
                notes = {
                    ["Mental Dexterity"] = "Intellect also raises your attack power",
                    ["Elemental Weapons"] = "Stronger weapon enchants",
                    ["Shamanistic Focus"] = "Much cheaper shocks and Lightning Shield",
                    ["Stormstrike"] = "New button: strike that boosts your next spell",
                    ["Flurry"] = "Crits make you swing much faster",
                    ["Improved Stormstrike"] = "Mana regen while casting after Stormstrike",
                    ["Maelstrom Weapon"] = "Melee hits make Lightning Bolt faster, cheaper",
                    ["Rage of the Farseer"] = "New button: +30% attack speed for 25 sec",
                    ["Improved Ghost Wolf"] = "Instant Ghost Wolf, even indoors",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Enhancement",
                summary = "Steady melee damage with Stormstrike, Flurry and Maelstrom bolts, less aggro from Spirit Weapons.",
                order = "Thundering Strikes:5,Mental Dexterity:3,Ancestral Knowledge:2,Elemental Weapons:3,"
                .. "Shamanistic Focus:1,Ancestral Knowledge:1,Stormstrike:1,Flurry:5,Improved Stormstrike:2,"
                .. "Mental Quickness:2,Maelstrom Weapon:5,Rage of the Farseer:1,Spirit Weapons:1,Concussion:5,"
                .. "Elemental Devastation:3,Reverberation:2,Ancestral Knowledge:2,Guardian Totems:2,"
                .. "Improved Lightning Shield:3,Improved Ghost Wolf:2",
                notes = {
                    ["Mental Dexterity"] = "Intellect also raises your attack power",
                    ["Stormstrike"] = "New button: strike that boosts your next spell",
                    ["Flurry"] = "Crits make you swing much faster",
                    ["Maelstrom Weapon"] = "Melee hits make Lightning Bolt faster, cheaper",
                    ["Rage of the Farseer"] = "New button: +30% attack speed for 25 sec",
                    ["Spirit Weapons"] = "Parry attacks; less aggro unless Rockbiter is on",
                    ["Guardian Totems"] = "Stronger Stoneskin Totem for the group",
                },
            },
        },
        Restoration = {
            solo = {
                name = "Restoration",
                summary = "Self-sufficient healer who quests: Water Shield mana, totems, Nature's Swiftness, Riptide at 40.",
                order = "Tidal Focus:5,Mindfulness:3,Improved Reincarnation:2,Water Shield:1,Healing Focus:3,"
                .. "Totemic Focus:1,Mana Tide Totem:1,Restorative Totems:4,Nature's Swiftness:1,Healing Way:3,"
                .. "Restorative Totems:1,Purification:5,Riptide:1,Concussion:5,Elemental Alacrity:3,Reverberation:2,"
                .. "Elemental Focus:1,Improved Healing Wave:5,Totemic Focus:4",
                notes = {
                    ["Tidal Focus"] = "Fewer resisted spells; cheaper heals",
                    ["Mindfulness"] = "Keep regenerating mana while casting",
                    ["Improved Reincarnation"] = "More health, and Reincarnation far more often",
                    ["Water Shield"] = "New shield that gives mana back",
                    ["Healing Focus"] = "Keep healing while mobs hit you",
                    ["Mana Tide Totem"] = "New button: big mana refill",
                    ["Restorative Totems"] = "Healing Stream Totem heals you mid-fight",
                    ["Nature's Swiftness"] = "New button: instant heal or bolt",
                    ["Riptide"] = "New button: instant heal over time",
                    ["Elemental Alacrity"] = "Faster Lightning Bolt for questing",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Restoration",
                summary = "Group healer: faster Healing Wave, Mana Tide, Nature's Swiftness saves and Riptide at 40.",
                order = "Improved Healing Wave:5,Mindfulness:3,Totemic Focus:2,Water Shield:1,Healing Focus:3,"
                .. "Totemic Focus:1,Mana Tide Totem:1,Restorative Totems:4,Nature's Swiftness:1,Healing Way:3,"
                .. "Restorative Totems:1,Purification:5,Riptide:1,Tidal Focus:5,Tidal Mastery:5,Ancestral Healing:3,"
                .. "Totemic Focus:2,Ancestral Knowledge:5",
                notes = {
                    ["Improved Healing Wave"] = "Healing Wave casts much faster",
                    ["Mindfulness"] = "Keep regenerating mana while healing",
                    ["Water Shield"] = "New shield that gives mana back",
                    ["Mana Tide Totem"] = "New button: mana for the whole group",
                    ["Nature's Swiftness"] = "New button: instant emergency heal",
                    ["Healing Way"] = "Stronger Healing Wave",
                    ["Riptide"] = "New button: instant heal over time",
                    ["Tidal Mastery"] = "More critical heals",
                },
            },
        },
    },
    WARLOCK = {
        Affliction = {
            solo = {
                name = "Affliction",
                summary = "Instant Corruption, strong drains and Siphon Life: curse mobs, drain health back, almost no downtime.",
                order = "Improved Corruption:5,Improved Drains:3,Improved Life Tap:2,Fel Concentration:3,"
                .. "Improved Bane of Agony:2,Nightfall:2,Malevolence:3,Siphon Life:1,Soul Siphon:3,Malevolence:1,"
                .. "Shadow Mastery:5,Wrack:1,Malevolence:1,Demonic Embrace:5,Demonic Energies:2,Fel Vitality:3,"
                .. "Pandemic:3,Suppression:3,Soul Harvest:2,Amplify Curse:1",
                notes = {
                    ["Improved Corruption"] = "Corruption becomes instant: cast it and move on",
                    ["Improved Drains"] = "Drain Life heals you more",
                    ["Improved Life Tap"] = "More mana per Life Tap",
                    ["Fel Concentration"] = "Drains keep going while mobs hit you",
                    ["Nightfall"] = "Chance of an instant Shadow Bolt",
                    ["Siphon Life"] = "New ability: damage over time that heals you",
                    ["Soul Siphon"] = "Drains hit harder when your other spells are on it",
                    ["Wrack"] = "New ability: channel that speeds up your other damage",
                    ["Demonic Embrace"] = "More Stamina: survive longer",
                    ["Demonic Energies"] = "Your spells heal your pet",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Affliction",
                summary = "Instant Corruption and stacked damage over time with less aggro and more hit, ending in Wrack for burst.",
                order = "Improved Corruption:5,Suppression:3,Improved Drains:2,Improved Bane of Agony:2,Pandemic:3,"
                .. "Malevolence:5,Siphon Life:1,Soul Siphon:3,Nightfall:1,Shadow Mastery:5,Wrack:1,Nightfall:1,"
                .. "Suppression:2,Improved Drains:1,Improved Life Tap:2,Demonic Embrace:5,Fel Vitality:3,"
                .. "Demonic Energies:2,Grim Reach:2,Fel Concentration:2",
                notes = {
                    ["Improved Corruption"] = "Corruption becomes instant",
                    ["Suppression"] = "Fewer misses and less aggro",
                    ["Pandemic"] = "Critical hits from damage over time hit harder",
                    ["Siphon Life"] = "New ability: damage over time that heals you",
                    ["Nightfall"] = "Chance of an instant Shadow Bolt",
                    ["Wrack"] = "New ability: channel that speeds up your other damage",
                    ["Fel Vitality"] = "More mana for long boss fights",
                },
            },
        },
        Demonology = {
            solo = {
                name = "Demonology",
                summary = "A tough Voidwalker tanks while you heal it for free; Soul Link and Demonic Knowledge make you hard to kill.",
                order = "Improved Health Funnel:2,Demonic Embrace:3,Improved Voidwalker:3,Demonic Energies:2,"
                .. "Master Summoner:2,Demonic Sacrifice:1,Fel Vitality:2,Fel Domination:1,Demonic Brand:3,"
                .. "Demonic Embrace:1,Soul Link:1,Demonic Knowledge:3,Demonic Embrace:1,Master Demonologist:5,"
                .. "Demonic Pact:1,Unholy Power:5,Fel Vitality:1,Demonic Aegis:2,Improved Corruption:5,"
                .. "Improved Life Tap:2,Improved Drains:3,Fel Concentration:2",
                notes = {
                    ["Improved Health Funnel"] = "Heal your demon more for less of your health",
                    ["Improved Voidwalker"] = "Voidwalker holds mobs and lives longer",
                    ["Demonic Energies"] = "Your spells heal your pet",
                    ["Master Summoner"] = "Pets summon fast and cheap",
                    ["Demonic Sacrifice"] = "Trade your pet for a 2-hour buff",
                    ["Fel Domination"] = "Near-instant pet summon if one dies",
                    ["Demonic Brand"] = "Searing Pain makes your pet hit harder",
                    ["Soul Link"] = "Pet takes 30% of your damage",
                    ["Demonic Knowledge"] = "More spell damage while a pet is out",
                    ["Master Demonologist"] = "Each pet gives you a different bonus",
                    ["Demonic Pact"] = "Keep the Sacrifice buff and summon another pet",
                    ["Improved Corruption"] = "Corruption becomes instant",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Demonology",
                summary = "Strong pets and pet buffs, Sacrifice plus Demonic Pact for extra damage, then faster Shadow Bolts.",
                order = "Unholy Power:5,Fel Vitality:3,Demonic Energies:2,Demonic Sacrifice:1,Master Summoner:2,"
                .. "Improved Imp:2,Demonic Brand:3,Fel Domination:1,Improved Imp:1,Soul Link:1,Demonic Knowledge:3,"
                .. "Demonic Embrace:1,Master Demonologist:5,Demonic Pact:1,Bane:5,Cataclysm:3,"
                .. "Improved Shadow Bolt:2,Ruin:5,Improved Shadow Bolt:3,Destructive Reach:2",
                notes = {
                    ["Unholy Power"] = "Your pet hits much harder",
                    ["Fel Vitality"] = "Tougher pet and more mana for you",
                    ["Demonic Sacrifice"] = "Sacrifice the Imp for 15% Shadow damage",
                    ["Improved Imp"] = "Stronger Imp Firebolt and Fire Shield",
                    ["Soul Link"] = "Pet takes 30% of your damage; both deal more",
                    ["Demonic Pact"] = "Keep the Sacrifice buff and summon another pet",
                    ["Bane"] = "Shadow Bolt casts much faster",
                    ["Ruin"] = "Destruction crits hit much harder",
                },
            },
        },
        Destruction = {
            solo = {
                name = "Destruction",
                summary = "Fast Shadow Bolts, instant Shadowburn and Conflagrate finishers; kill quickly, then take less damage.",
                order = "Bane:5,Cataclysm:3,Aftermath:2,Shadowburn:1,Ruin:4,Conflagrate:1,Intensity:3,Agonizing Flames:1,"
                .. "Bane of Havoc:1,Fire and Brimstone:3,Ruin:1,Shadow and Flame:5,Incinerate:1,Molten Skin:5,"
                .. "Agonizing Flames:2,Aftermath:3,Improved Corruption:5,Improved Life Tap:2,Improved Drains:3",
                notes = {
                    ["Bane"] = "Shadow Bolt casts much faster",
                    ["Cataclysm"] = "Destruction spells cost less: less drinking",
                    ["Shadowburn"] = "Instant finisher that can refund a shard",
                    ["Ruin"] = "Destruction crits hit much harder",
                    ["Conflagrate"] = "Instant fire burst on Immolated mobs",
                    ["Intensity"] = "Casts are not pushed back when you are hit",
                    ["Shadow and Flame"] = "Conflag and Shadowburn buff each other",
                    ["Incinerate"] = "New hard-hitting fire nuke",
                    ["Molten Skin"] = "Take 10% less damage",
                    ["Improved Corruption"] = "Corruption becomes instant",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Destruction",
                summary = "Hard-hitting Shadow Bolts and Conflagrate, Bane of Havoc to cleave a second mob, less aggro from Suppression.",
                order = "Bane:5,Cataclysm:3,Improved Shadow Bolt:2,Shadowburn:1,Ruin:4,Conflagrate:1,Agonizing Flames:3,"
                .. "Ruin:1,Bane of Havoc:1,Fire and Brimstone:3,Aftermath:1,Shadow and Flame:5,Incinerate:1,"
                .. "Suppression:5,Improved Shadow Bolt:3,Aftermath:4,Intensity:3,Pyroclasm:2,Improved Corruption:3",
                notes = {
                    ["Bane"] = "Shadow Bolt casts much faster",
                    ["Improved Shadow Bolt"] = "Crits make the target take more Shadow damage",
                    ["Shadowburn"] = "Instant finisher that can refund a shard",
                    ["Ruin"] = "Destruction crits hit much harder",
                    ["Conflagrate"] = "Instant fire burst on Immolated mobs",
                    ["Bane of Havoc"] = "Your damage also hits a second target",
                    ["Incinerate"] = "New hard-hitting fire nuke",
                    ["Suppression"] = "Fewer misses and less aggro",
                    ["Pyroclasm"] = "Rain of Fire and Hellfire can stun packs",
                },
            },
        },
    },
    WARRIOR = {
        Arms = {
            solo = {
                name = "Arms",
                summary = "Big two-hander hits, free Rage and extra Overpowers; Fury crits and self-heal make solo quests smooth.",
                order = "Improved Heroic Strike:3,Improved Rend:3,Improved Charge:2,Improved Tactical Mastery:3,"
                .. "Anger Management:1,Deep Wounds:3,Spearing Strike:1,Two-Handed Weapon Specialization:3,Impale:2,"
                .. "Sweeping Strikes:1,Bloodthrill:2,Weaponmaster:5,Improved Overpower:1,Mortal Strike:1,"
                .. "Improved Overpower:1,Cruelty:5,Unbridled Wrath:5,Blood Craze:3,Improved Slam:2,Enrage:4",
                notes = {
                    ["Improved Charge"] = "More Rage from Charge: open every fight with a hit",
                    ["Anger Management"] = "Free Rage over time, so less waiting to attack",
                    ["Spearing Strike"] = "New instant attack button",
                    ["Bloodthrill"] = "Rend lets you use Overpower more often",
                    ["Sweeping Strikes"] = "New ability: hit two enemies at once",
                    ["Weaponmaster"] = "Bonus depends on weapon type: axe, mace or sword",
                    ["Mortal Strike"] = "Your big hitter: use it on cooldown",
                    ["Blood Craze"] = "Heal a bit after big hits: less eating",
                    ["Improved Slam"] = "Slam stops delaying your swings",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Arms",
                summary = "Two-hander damage with cleave for packs; bigger, cheaper shouts help the whole group.",
                order = "Improved Heroic Strike:3,Improved Rend:3,Improved Charge:2,Improved Tactical Mastery:3,"
                .. "Anger Management:1,Deep Wounds:3,Spearing Strike:1,Two-Handed Weapon Specialization:3,Impale:2,"
                .. "Sweeping Strikes:1,Bloodthrill:2,Weaponmaster:5,Improved Overpower:1,Mortal Strike:1,"
                .. "Improved Overpower:1,Cruelty:5,Unbridled Wrath:5,Improved Slam:2,Booming Voice:5,"
                .. "Lingering Rage:2",
                notes = {
                    ["Anger Management"] = "Free Rage over time, so less waiting to attack",
                    ["Sweeping Strikes"] = "New ability: hit two enemies; great on packs",
                    ["Bloodthrill"] = "Rend lets you use Overpower more often",
                    ["Mortal Strike"] = "Your big hitter: use it on cooldown",
                    ["Booming Voice"] = "Shouts reach the whole group and cost less",
                },
            },
        },
        Fury = {
            solo = {
                name = "Fury",
                summary = "Fast dual-wield swings, lots of Rage and buttons that heal you as you fight: very little downtime.",
                order = "Cruelty:5,Unbridled Wrath:5,Blood Craze:3,Enrage:2,Reckless Swings:1,"
                .. "Dual Wield Specialization:5,Death Wish:1,Gore Drinker:2,Improved Berserker Rage:1,Flurry:3,"
                .. "Improved Whirlwind:2,Bloodthirst:1,Furious Precision:3,Enrage:3,Improved Berserker Rage:1,"
                .. "Improved Heroic Strike:3,Deflection:2,Improved Charge:2,Improved Tactical Mastery:3,"
                .. "Anger Management:1,Improved Overpower:2",
                notes = {
                    ["Unbridled Wrath"] = "More Rage from every hit",
                    ["Blood Craze"] = "Heal a bit after big hits: less eating",
                    ["Reckless Swings"] = "New ability: next swings give extra Rage",
                    ["Death Wish"] = "New ability: big damage boost for tough fights",
                    ["Gore Drinker"] = "Your Rage buttons now heal you too",
                    ["Flurry"] = "Crits speed up your swings: you feel it",
                    ["Bloodthirst"] = "Your big hitter, plus a little run speed",
                    ["Anger Management"] = "Free Rage over time, so less waiting",
                },
            },
            both = { same_as = "solo" },
            group = {
                name = "Fury",
                summary = "Dual-wield damage with extra hit and Execute; bigger shouts for the group.",
                order = "Cruelty:5,Unbridled Wrath:5,Furious Precision:3,Enrage:2,Reckless Swings:1,"
                .. "Dual Wield Specialization:5,Death Wish:1,Improved Berserker Rage:2,Improved Execute:1,Flurry:3,"
                .. "Improved Whirlwind:2,Bloodthirst:1,Improved Execute:1,Enrage:3,Booming Voice:5,"
                .. "Improved Heroic Strike:3,Improved Rend:2,Improved Tactical Mastery:3,Improved Charge:2,"
                .. "Anger Management:1",
                notes = {
                    ["Furious Precision"] = "Off-hand misses less: steadier damage",
                    ["Reckless Swings"] = "New ability: next swings give extra Rage",
                    ["Death Wish"] = "New ability: big damage boost for boss fights",
                    ["Flurry"] = "Crits speed up your swings: you feel it",
                    ["Bloodthirst"] = "Your big hitter: use it on cooldown",
                    ["Booming Voice"] = "Shouts reach the whole group and cost less",
                },
            },
        },
        Protection = {
            solo = {
                name = "Protection",
                summary = "Shield tank who quests well: Rage from blocks, Charge in Defensive Stance, a stun and Shield Slam.",
                order = "Shield Specialization:5,Improved Revenge:3,Improved Bloodrage:2,Master of Defense:2,"
                .. "Last Stand:1,Improved Thunder Clap:3,Vanguard:1,Anticipation:4,Concussion Blow:1,Focused Rage:3,"
                .. "Bastion:5,Shield Slam:1,Anticipation:1,Improved Shield Bash:2,Cruelty:5,"
                .. "Improved Heroic Strike:3,Deflection:3,Improved Charge:2,Improved Tactical Mastery:3,"
                .. "Anger Management:1",
                notes = {
                    ["Shield Specialization"] = "Blocks give Rage: you keep hitting",
                    ["Master of Defense"] = "Dodges and parries give Rage too",
                    ["Last Stand"] = "Emergency button: extra health",
                    ["Vanguard"] = "Charge without leaving Defensive Stance",
                    ["Concussion Blow"] = "New ability: stun an enemy for 5 sec",
                    ["Bastion"] = "+10% damage with a shield: quests go faster",
                    ["Shield Slam"] = "Your big hitter; also strips a magic buff",
                    ["Improved Shield Bash"] = "Shield Bash also silences casters",
                    ["Anger Management"] = "Free Rage over time, so less waiting",
                },
            },
            both = { same_as = "group" },
            group = {
                name = "Protection",
                summary = "Dungeon tank: holds enemies well, Rage from blocks, a stun, Shield Slam and better emergency buttons.",
                order = "Shield Specialization:5,Improved Revenge:3,Improved Bloodrage:2,Defiance:3,Master of Defense:2,"
                .. "Last Stand:1,Vanguard:1,Improved Sunder Armor:3,Concussion Blow:1,Focused Rage:3,Anticipation:1,"
                .. "Bastion:5,Shield Slam:1,Anticipation:4,Improved Thunder Clap:3,Improved Shield Wall:2,"
                .. "Improved Shield Bash:2,Improved Heroic Strike:3,Deflection:5,Improved Charge:1",
                notes = {
                    ["Shield Specialization"] = "Blocks give Rage: you keep hitting",
                    ["Defiance"] = "Tanking: enemies stay on you better with a shield",
                    ["Last Stand"] = "Emergency button: extra health",
                    ["Vanguard"] = "Charge without leaving Defensive Stance",
                    ["Improved Sunder Armor"] = "Sunder Armor costs less Rage",
                    ["Concussion Blow"] = "New ability: stun an enemy for 5 sec",
                    ["Shield Slam"] = "New ability: big shield hit, keeps enemies on you",
                    ["Improved Shield Wall"] = "Shield Wall much more often",
                    ["Improved Shield Bash"] = "Shield Bash also silences casters",
                },
            },
        },
    },
}

-- Why each talent is worth taking, in plain words (from Forever's own
-- talent text). Shown when a build has no note of its own for that pick.
-- "Filler:" marks a pick that only opens the next row; it's skipped
-- when that row is already open.
D.TalentWhy = {
    DRUID = {
        ["Blood Frenzy"] = "Critical hits give extra Rage or combo points",
        ["Bloom"] = "Rejuvenation and Regrowth end with a bonus heal",
        ["Brutal Impact"] = "Longer stuns; Bash is ready sooner",
        ["Dreamstate"] = "Innervate on a friend refills your mana too",
        ["Eclipse"] = "Wrath lands more critical hits, speeds up Starfire",
        ["Feral Charge"] = "New ability: leap at an enemy and stop it",
        ["Feral Instinct"] = "Stronger Swipe; harder to spot while Prowling",
        ["Feral Swiftness"] = "Run faster in Cat Form and dodge more",
        ["Ferocity"] = "Your form attacks cost less Rage and Energy",
        ["Furor"] = "Start bear fights with Rage; keep Cat Energy",
        ["Genesis"] = "Damage and heals over time are stronger",
        ["Gift of Nature"] = "All your heals heal more",
        ["Heart of the Wild"] = "More Intellect, plus a bonus in Bear and Cat Form",
        ["Improved Entangling Roots"] = "Roots take more hits before breaking, and hurt more",
        ["Improved Regrowth"] = "Regrowth lands far more critical heals",
        ["Improved Rejuvenation"] = "Rejuvenation heals more",
        ["Improved Starfire"] = "Starfire can stun the enemy",
        ["Insect Swarm"] = "New ability: damage over time that makes enemies miss",
        ["Lacerate"] = "New ability: stacking bleed that keeps enemies on you",
        ["Leader of the Pack"] = "Your forms give the group more critical hits",
        ["Living Spirit"] = "More Spirit: faster mana and health refill",
        ["Moon and Stars"] = "Stronger Moonfire; Starfire keeps casting when hit",
        ["Moonglow"] = "Damage spells cost less: less drinking",
        ["Moonkin Form"] = "New ability: caster form with more damage and armor",
        ["Natural Instinct"] = "Harder critical hits; Intellect boosts your heals",
        ["Natural Reaction"] = "Dodge more, and dodges give Rage",
        ["Natural Shapeshifter"] = "Changing forms costs less mana",
        ["Naturalist"] = "Faster Healing Touch, plus 10% more damage",
        ["Nature's Focus"] = "Keep casting while mobs hit you",
        ["Nature's Grace"] = "Spell critical hits speed up your next casts",
        ["Nature's Majesty"] = "More critical hits with spells and attacks",
        ["Nature's Reach"] = "Balance spells reach farther and miss less",
        ["Nature's Splendor"] = "Longer Moonfire, Rejuvenation and Regrowth",
        ["Nature's Swiftness"] = "New ability: make your next Nature spell instant",
        ["Overgrowth"] = "Root up to 2 more enemies at once",
        ["Predatory Discipline"] = "Ferocious Bite no longer uses up extra Energy",
        ["Predatory Strikes"] = "More attack power in Cat and Bear Form",
        ["Primal Bite"] = "New ability: strong bite that keeps enemies on you",
        ["Reflection"] = "Mana keeps coming back while you cast",
        ["Rend and Tear"] = "Hit bleeding enemies harder",
        ["Savage Fury"] = "Claw, Rake, Shred, Maul and Swipe hit harder",
        ["Sharpened Claws"] = "More critical hits in Cat and Bear Form",
        ["Shifting Power"] = "New ability: turn mana into Energy",
        ["Shredding Attacks"] = "Shred and Lacerate cost less",
        ["Starlight Wrath"] = "Faster Wrath and Starfire; Wrath costs half",
        ["Subtlety"] = "Less aggro from your spells",
        ["Swiftmend"] = "New ability: instant heal using your heal over time",
        ["Thick Hide"] = "More armor in your forms: take less damage",
        ["Tranquil Spirit"] = "Healing Touch and Tranquility cost less",
        ["Vengeance"] = "Arcane and Nature critical hits hit harder",
        ["Wild Growth"] = "New ability: heal the whole group over time",
    },
    HUNTER = {
        ["Barrage"] = "Multi-Shot, Aimed Shot and Volley hit harder",
        ["Bestial Discipline"] = "Pet gets Focus faster; mana refills while casting",
        ["Bestial Swiftness"] = "Your pet runs faster",
        ["Bestial Wrath"] = "New ability: your pet goes wild for big damage",
        ["Careful Aim"] = "Intellect adds attack power",
        ["Clever Traps"] = "Traps hold longer or burn harder",
        ["Counterattack"] = "New ability: after a parry, hit and root the enemy",
        ["Deadly Aspects"] = "Your Aspect can speed up your attacks",
        ["Deflection"] = "Parry more attacks: take less damage",
        ["Deterrence"] = "New ability: dodge and parry much more for 10 sec",
        ["Efficiency"] = "Shots and stings cost less mana",
        ["Endurance Training"] = "Tougher pet: more health and armor",
        ["Expose Prey"] = "Hunter's Mark lets you use Mongoose Bite more",
        ["Ferocity"] = "Pet and hawks land more critical hits",
        ["Focused Fire"] = "You and your pet both hit harder",
        ["Frenzy"] = "Your pet's critical hits make it attack faster",
        ["Hawk Eye"] = "Shoot from farther away",
        ["Improved Arcane Shot"] = "Arcane Shot is ready sooner",
        ["Improved Stings"] = "Stronger Serpent Sting; better other stings",
        ["Improved Tracking"] = "More damage to the creature type you track",
        ["Intimidation"] = "New ability: your pet stuns the target",
        ["Lacerating Strikes"] = "Mongoose Bite also makes the enemy bleed",
        ["Lethal Attacks"] = "More critical hits: more damage",
        ["Lightning Reflexes"] = "More Agility: more damage and dodges",
        ["Mortal Shots"] = "Ranged critical hits hit even harder",
        ["Pathfinding"] = "Faster Aspect of the Cheetah between quests",
        ["Predator's Edge"] = "Melee critical hits and off-hand hit harder",
        ["Ranged Weapon Specialization"] = "Your bow or gun hits harder",
        ["Rapid Killing"] = "Rapid Fire more often; kills boost your next shot",
        ["Rapid Recuperation"] = "Serpent Sting lets mana refill while you shoot",
        ["Resourcefulness"] = "Traps and melee cost less; critical hits aid mana",
        ["Savage Strikes"] = "More critical hits with melee abilities",
        ["Scatter Shot"] = "New ability: briefly disorient an enemy",
        ["Sniper Shot"] = "New ability: long-range shot, next shots reach far",
        ["Spirit Bond"] = "You and your pet heal over time: less eating",
        ["Strider Kick"] = "New ability: hard kick plus a burst of speed",
        ["Summon Hawk"] = "New ability: a hawk joins the fight",
        ["Surefooted"] = "Fewer misses; slows wear off sooner",
        ["Survival Tactics"] = "Traps and Feign Death fail less often",
        ["Survivalist"] = "10% more health",
        ["Survivalist's Discipline"] = "Traps and Deterrence are ready sooner",
        ["Trueshot Aura"] = "More ranged attack power for the group",
        ["Unleashed Fury"] = "Your pet and hawks hit harder",
    },
    MAGE = {
        ["Accelerant"] = "Faster Fireball, Frostfire Bolt and Arcane Wrath",
        ["Arcane Blast"] = "New ability: stacks up big hits, watch the mana",
        ["Arcane Concentration"] = "Free spells now and then: less drinking",
        ["Arcane Geometry"] = "Cast Arcane spells from farther away",
        ["Arcane Impact"] = "Arcane spells land more critical hits",
        ["Arcane Instability"] = "More spell damage and critical hits",
        ["Arcane Meditation"] = "Mana keeps coming back while you cast",
        ["Arcane Mind"] = "More Intellect; Arcane critical hits hit harder",
        ["Arcane Power"] = "New ability: 30% more spell damage for 15 sec",
        ["Arcane Resilience"] = "Intellect gives you armor: take less damage",
        ["Arcane Subtlety"] = "Enemies resist your spells less; less aggro",
        ["Arcane Wrath"] = "New ability: nuke that grows with your max mana",
        ["Arctic Reach"] = "Frost spells reach farther",
        ["Blast Wave"] = "New ability: hurt and slow all nearby enemies",
        ["Burning Soul"] = "Keep casting Fire while mobs hit you; less aggro",
        ["Cold Snap"] = "New ability: reset your Frost cooldowns",
        ["Combustion"] = "New ability: more Fire critical hits for a while",
        ["Critical Mass"] = "Fire spells land more critical hits",
        ["Fingers of Frost"] = "Your slows can set up frozen-target bonuses",
        ["Fire Power"] = "Fire spells hit harder with more burns on the mob",
        ["Flame Throwing"] = "Cast Fire spells from farther away",
        ["Frost Channeling"] = "Frost spells cost less mana; less aggro",
        ["Frost Warding"] = "Frost armor and wards protect you better",
        ["Frostbite"] = "Your slows can freeze enemies in place",
        ["Heating Up"] = "Critical hits make your next Pyroblast faster",
        ["Ice Barrier"] = "New ability: shield that also boosts Frost damage",
        ["Ice Block"] = "New ability: become immune for 10 sec",
        ["Ice Lance"] = "New ability: Frost hit, huge on frozen enemies",
        ["Ice Shards"] = "Frost critical hits hit much harder",
        ["Ignite"] = "Fire critical hits also burn the target",
        ["Impact"] = "Fire spells can stun the target",
        ["Improved Blizzard"] = "Blizzard slows enemies",
        ["Improved Channeling"] = "Missiles keep firing while mobs hit you",
        ["Improved Cone of Cold"] = "Cone of Cold hits much harder",
        ["Improved Counterspell"] = "Counterspell also silences for 4 sec",
        ["Improved Fire Blast"] = "Fire Blast is ready sooner and reaches farther",
        ["Improved Flamestrike"] = "Flamestrike lands more critical hits",
        ["Improved Frost Nova"] = "Frost Nova is ready sooner",
        ["Improved Frostbolt"] = "Faster Frostbolt",
        ["Improved Scorch"] = "Scorch makes all your Fire hit harder",
        ["Incineration"] = "Fast spells land more critical hits",
        ["Master of Elements"] = "Fire and Frost critical hits refund mana",
        ["Missile Barrage"] = "Chance of fast, free Arcane Missiles",
        ["Permafrost"] = "Your slows last longer and slow more",
        ["Precision"] = "Your spells miss less",
        ["Presence of Mind"] = "New ability: make your next spell instant",
        ["Pyroblast"] = "New ability: huge fire hit to open a fight",
        ["Shatter"] = "Far more critical hits on frozen enemies",
        ["Wand Specialization"] = "Wand hits harder",
        ["Winter's Chill"] = "Frostbolt builds up a bigger Cone of Cold",
    },
    PALADIN = {
        ["Anticipation"] = "Harder to hit: mobs miss you more often",
        ["Benediction"] = "Instant spells and abilities cost less mana",
        ["Boundless Light"] = "Holy Shock heals land critical hits more often",
        ["Champion of the Light"] = "Intellect boosts your spells; faster Hammer of Wrath",
        ["Consecrated Ground"] = "More Holy damage on enemies in Consecration",
        ["Conviction"] = "More critical hits with spells and attacks",
        ["Divine Favor"] = "New ability: your next heal is a sure critical",
        ["Divine Intellect"] = "More Intellect: bigger mana pool",
        ["Divine Precision"] = "Holy spells miss less; silences end sooner",
        ["Divine Strength"] = "More Strength: harder melee hits",
        ["Guardian's Favor"] = "Protect and free your allies more often",
        ["Healing Light"] = "Your main heals heal more",
        ["Holy Conduit"] = "Your Holy damage spells cost much less mana",
        ["Holy Power"] = "Critical heals heal even more",
        ["Holy Shield"] = "New ability: block more, hurt enemies that hit you",
        ["Holy Shock"] = "New ability: instant damage or instant heal",
        ["Illumination"] = "Critical heals refund mana: less drinking",
        ["Improved Judgement"] = "Judgement is ready more often",
        ["Improved Righteous Fury"] = "Take less damage while Righteous Fury is on",
        ["Improved Seals"] = "Seals and Judgements hit harder",
        ["Infusion of Light"] = "Critical heals make your next Holy Light faster",
        ["Iron Creed"] = "Holy Strike keeps enemies on you, cuts damage taken",
        ["Light's Vigil"] = "New ability: free Holy Shock that heals the group",
        ["Oath of Light"] = "New ability: stronger heals on one chosen ally",
        ["Precision"] = "Fewer misses: more damage",
        ["Purifying Power"] = "Exorcism and Holy Wrath come back sooner",
        ["Pursuit of Justice"] = "Run and ride 15% faster",
        ["Reckoning"] = "Blocks and critical hits on you give extra attacks",
        ["Redoubt"] = "Getting hit can make you block much more",
        ["Repentance"] = "New ability: briefly stop a Humanoid (a hit frees it)",
        ["Reverence"] = "Mana keeps coming back while you cast",
        ["Sacred Arbiter"] = "Holy Strike hits harder and renews Judgements",
        ["Sacred Duty"] = "Your big defensive spells are ready more often",
        ["Sanctified Judgement"] = "Judgement refunds mana: less drinking",
        ["Seal of Command"] = "New ability: seal that adds extra Holy damage",
        ["Shield Specialization"] = "Blocks restore mana; your shield absorbs more",
        ["Shieldsworn"] = "Holy Strike is faster and uses your shield talents",
        ["Spiritual Focus"] = "Keep casting heals while mobs hit you",
        ["Swift Judgement"] = "New ability: a second, separate Judgement",
        ["Templar's Bulwark"] = "New ability: big shield that soaks damage",
        ["Toughness"] = "More armor: take less damage",
        ["Two-Handed Weapon Specialization"] = "More damage with two-handers, less aggro",
        ["Unsealed Wrath"] = "Switching seals unleashes stored seal hits",
        ["Vengeance"] = "Critical hits boost your damage for a while",
        ["Vindication"] = "Filler: weakens the mob's attacks",
    },
    PRIEST = {
        ["Blessed Recovery"] = "Heal some back after a big hit",
        ["Dark Inspiration"] = "Mind Blast and Mind Flay boost group Spirit",
        ["Darkness"] = "Shadow spells hit harder",
        ["Divine Aegis"] = "Critical heals also add a small shield",
        ["Divine Fury"] = "Faster Smite, Holy Fire and big heals",
        ["Holy Binding"] = "Flash Heal on others heals you too",
        ["Holy Nova"] = "New ability: hurt nearby enemies, heal nearby allies",
        ["Holy Reach"] = "Smite reaches farther; group heals cover more",
        ["Holy Specialization"] = "Holy spells land more critical hits",
        ["Improved Healing"] = "Your heals cost less mana: less drinking",
        ["Improved Inner Fire"] = "Inner Fire gives more armor and lasts longer",
        ["Improved Mind Blast"] = "Mind Blast is ready more often",
        ["Improved Mind Flay"] = "Mind Flay hits harder the longer it runs",
        ["Improved Power Word: Shield"] = "Bigger shield: take less damage",
        ["Improved Renew"] = "Renew heals more",
        ["Improved Shadow Word: Pain"] = "Shadow Word: Pain lasts longer: more damage",
        ["Inner Focus"] = "New ability: next spell free, likely critical",
        ["Inspiration"] = "Critical heals give your target extra armor",
        ["Litany of Light"] = "Mixing different heals gives mana back",
        ["Martyrdom"] = "Keep casting after a big hit lands on you",
        ["Meditation"] = "Mana keeps coming back while you cast",
        ["Mental Agility"] = "Smite and instant spells cost less mana",
        ["Mental Strength"] = "More Intellect: bigger mana pool",
        ["Mind Flay"] = "New ability: Shadow damage that slows the enemy",
        ["Penance"] = "New ability: instant damage or healing volley",
        ["Power Infusion"] = "New ability: boost an ally's spells for 15 sec",
        ["Power in Light"] = "Smite and Penance hit harder after Holy Fire or SW: Pain",
        ["Prayer of Mending"] = "New ability: a heal that jumps between allies",
        ["Renewed Hope"] = "Better heals after a shield; shield again sooner",
        ["Searing Light"] = "More Holy damage; Holy Fire can make Holy Nova free",
        ["Shadow Focus"] = "Shadow spells miss less",
        ["Shadow Weaving"] = "Each Shadow spell makes the next hit harder",
        ["Shadowform"] = "New ability: Shadow form, big damage, no heals",
        ["Silence"] = "New ability: stop an enemy from casting",
        ["Silent Resolve"] = "Less aggro; stuns and fears end sooner",
        ["Soul Warding"] = "Shield far more often and for less mana",
        ["Spirit Tap"] = "Kills refill your mana faster: less drinking",
        ["Spirit of Redemption"] = "When you die, keep healing for 15 more seconds",
        ["Spiritual Guidance"] = "Spirit boosts your healing and damage",
        ["Spiritual Healing"] = "All your heals heal more",
        ["Twilight Focus"] = "Keep casting while mobs hit you",
        ["Twin Disciplines"] = "Instant spells hit and heal harder",
        ["Vampiric Embrace"] = "New ability: your Shadow damage heals your group",
        ["Wand Specialization"] = "Wand hits harder",
    },
    ROGUE = {
        ["Adrenaline Rush"] = "New ability: double Energy for a burst of attacks",
        ["Aggression"] = "Sinister Strike and Eviscerate hit harder",
        ["Blade Flurry"] = "New ability: faster swings that hit two enemies",
        ["Boot Knife"] = "Shank gives 2 combo points: faster finishers",
        ["Camouflage"] = "Move faster in Stealth; Stealth is ready sooner",
        ["Cold Blood"] = "New ability: your next big hit is a sure critical",
        ["Coup de Grace"] = "Eviscerate and Death Mark hit harder",
        ["Death Mark"] = "New ability: finisher that stores damage, then bursts",
        ["Deflection"] = "Parry more attacks: take less damage",
        ["Dirty Deeds"] = "Cheaper openers; Garrote works from any side",
        ["Dual Wield Specialization"] = "Off-hand weapon hits much harder",
        ["Efficient Strikes"] = "Sinister Strike costs less: attack more often",
        ["Elusiveness"] = "Vanish and Blind are ready much sooner",
        ["Endurance"] = "Sprint and Evasion are ready much sooner",
        ["Flash of Steel"] = "Shank gives more Energy and comes back sooner",
        ["Flawless Execution"] = "Eviscerate costs less Energy",
        ["Ghostly Strike"] = "New ability: strong hit that helps you dodge",
        ["Hack and Slash"] = "Bonus for your weapon type: sword, dagger or mace",
        ["Hemorrhage"] = "New ability: instant hit that boosts your bleeds",
        ["Improved Ambush"] = "Ambush lands critical hits far more often",
        ["Improved Expose Armor"] = "Expose Armor is cheaper and refunds combo points",
        ["Improved Kick"] = "Kick also silences casters for 2 sec",
        ["Improved Slice and Dice"] = "Slice and Dice lasts much longer",
        ["Initiative"] = "Openers give an extra combo point",
        ["Lethality"] = "Critical hits from your attacks hit even harder",
        ["Lightning Reflexes"] = "Dodge more attacks: take less damage",
        ["Malice"] = "More critical hits: more damage",
        ["Mutilate"] = "New ability: big two-weapon hit, 2 combo points",
        ["Opportunity"] = "Backstab, Ambush and Garrote hit harder",
        ["Precision"] = "Fewer misses: more damage",
        ["Premeditation"] = "New ability: 2 free combo points before you attack",
        ["Preparation"] = "New ability: reset your other cooldowns",
        ["Puncturing Wounds"] = "Better Backstab: more critical hits and combo points",
        ["Relentless Strikes"] = "Finishers refund Energy: more attacks, less waiting",
        ["Remorseless Attacks"] = "After a kill, your next big hit is likely critical",
        ["Riposte"] = "New ability: after a parry, hit and disarm the enemy",
        ["Ruthlessness"] = "Finishers often give a combo point back",
        ["Seal Fate"] = "Critical hits give extra combo points: faster finishers",
        ["Serrated Blades"] = "Attacks get past armor; Rupture hits harder",
        ["Venom"] = "Shank boosts your poisons for a few seconds",
        ["Vigor"] = "More max Energy: more attacks in a row",
        ["Vile Poisons"] = "Poisons do more damage and are harder to remove",
        ["Weapon Expertise"] = "Fewer of your attacks get dodged or parried",
    },
    SHAMAN = {
        ["Ancestral Healing"] = "Critical heals give your target extra armor",
        ["Ancestral Knowledge"] = "More Intellect: bigger mana pool",
        ["Anticipation"] = "Dodge more attacks: take less damage",
        ["Call of Flame"] = "Fire totems and Flame Shock hit harder",
        ["Call of Thunder"] = "More Lightning critical hits",
        ["Concussion"] = "Lightning and Earth Shock hit harder",
        ["Convection"] = "Lightning and Shocks cost less mana",
        ["Earthbound"] = "Earthbind roots mobs so you can back off",
        ["Elemental Alacrity"] = "Faster Lightning Bolt and Chain Lightning",
        ["Elemental Devastation"] = "Spell critical hits boost melee critical hits",
        ["Elemental Focus"] = "Free spells now and then: less drinking",
        ["Elemental Fury"] = "Spell critical hits hit much harder",
        ["Elemental Reach"] = "Cast Lightning from farther away",
        ["Elemental Warding"] = "Take less Fire, Frost and Nature damage",
        ["Elemental Weapons"] = "Your weapon enchants are stronger",
        ["Eye of the Storm"] = "Keep casting Lightning while mobs hit you",
        ["Flurry"] = "Critical hits speed up your next swings",
        ["Guardian Totems"] = "Protective totems block more damage",
        ["Healing Focus"] = "Keep casting heals while mobs hit you",
        ["Healing Way"] = "Healing Wave heals more",
        ["Improved Ghost Wolf"] = "Ghost Wolf is quicker and works indoors",
        ["Improved Healing Wave"] = "Faster Healing Wave",
        ["Improved Lightning Shield"] = "Lightning Shield hits harder",
        ["Improved Reincarnation"] = "Self-revive more often, plus a bit more health",
        ["Improved Stormstrike"] = "Stormstrike restores mana and resets on dodges",
        ["Lightning Mastery"] = "New ability: fast Lightning Bolts for 15 sec",
        ["Lightning Overload"] = "Bolts sometimes cast a free second bolt",
        ["Maelstrom Weapon"] = "Melee hits make your next Lightning Bolt faster",
        ["Mana Tide Totem"] = "New ability: totem that refills group mana",
        ["Mental Dexterity"] = "Intellect boosts your melee damage",
        ["Mental Quickness"] = "Intellect boosts your spells and heals",
        ["Mindfulness"] = "Mana keeps coming back while you cast",
        ["Nature's Swiftness"] = "New ability: make your next spell instant",
        ["Purification"] = "All your heals heal more",
        ["Rage of the Farseer"] = "New ability: swing much faster for 25 sec",
        ["Restorative Totems"] = "Mana and healing totems work better",
        ["Reverberation"] = "Shock spells come back sooner",
        ["Riptide"] = "New ability: heal over time that boosts Chain Heal",
        ["Shamanistic Focus"] = "Shocks and Lightning Shield cost much less",
        ["Spirit Weapons"] = "Parry attacks; less aggro unless Rockbiter is on",
        ["Stormstrike"] = "New ability: strong hit that boosts your next spell",
        ["Thundering Strikes"] = "More critical hits with spells and attacks",
        ["Tidal Focus"] = "Heals cost less; fewer misses",
        ["Tidal Mastery"] = "Heals land more critical hits",
        ["Totemic Focus"] = "Totems cost much less mana",
        ["Toughness"] = "More Stamina: more health",
        ["Trial by Fire"] = "Stronger, faster Fire Nova; longer Magma Totem",
        ["Water Shield"] = "New ability: get mana back when you're hit",
    },
    WARLOCK = {
        ["Aftermath"] = "Immolate hits harder; Conflagrate slows the enemy",
        ["Agonizing Flames"] = "Destruction spells hit harder",
        ["Amplify Curse"] = "New ability: make your next curse stronger",
        ["Bane"] = "Faster Shadow Bolt, Immolate and Soul Fire",
        ["Bane of Havoc"] = "New ability: marked enemy takes a share of your damage",
        ["Cataclysm"] = "Destruction spells cost less mana",
        ["Conflagrate"] = "New ability: burst your Immolate for instant damage",
        ["Demonic Aegis"] = "Demon Skin and Demon Armor protect you more",
        ["Demonic Brand"] = "Searing Pain: less aggro, and your pet hits harder",
        ["Demonic Embrace"] = "More Stamina: more health",
        ["Demonic Energies"] = "Your spells heal your pet; Life Tap fills its mana",
        ["Demonic Knowledge"] = "You and your demon cast stronger spells",
        ["Demonic Pact"] = "Keep your sacrifice bonus with a new demon out",
        ["Demonic Sacrifice"] = "New ability: trade your demon for a long buff",
        ["Destructive Reach"] = "Destruction spells reach farther",
        ["Fel Concentration"] = "Drains keep going while mobs hit you",
        ["Fel Domination"] = "New ability: summon your next demon fast",
        ["Fel Vitality"] = "Tougher demon, and more mana for you",
        ["Fire and Brimstone"] = "Conflagrate lands more critical hits",
        ["Grim Reach"] = "Affliction spells reach farther",
        ["Improved Bane of Agony"] = "Bane of Agony does more damage",
        ["Improved Corruption"] = "Corruption becomes instant: cast it and move on",
        ["Improved Drains"] = "Drains heal you and hurt enemies more",
        ["Improved Health Funnel"] = "Heal your demon more for less of your health",
        ["Improved Imp"] = "Your Imp hits harder and shields better",
        ["Improved Life Tap"] = "More mana per Life Tap",
        ["Improved Shadow Bolt"] = "Shadow Bolt critical hits boost Shadow damage",
        ["Improved Voidwalker"] = "Your Voidwalker's abilities are stronger",
        ["Incinerate"] = "New ability: fire bolt, extra damage with Immolate",
        ["Intensity"] = "Keep casting Destruction while mobs hit you",
        ["Malevolence"] = "Shadow spells land more critical hits",
        ["Master Demonologist"] = "Your demon gives you a bonus while it's out",
        ["Master Summoner"] = "Summon demons faster and cheaper",
        ["Molten Skin"] = "Take 10% less damage from everything",
        ["Nightfall"] = "Chance of an instant Shadow Bolt",
        ["Pandemic"] = "Critical hits from damage over time hit harder",
        ["Pyroclasm"] = "Soul Fire, Rain of Fire and Hellfire can stun",
        ["Ruin"] = "Destruction critical hits hit much harder",
        ["Shadow Mastery"] = "Shadow spells hit and drain harder",
        ["Shadow and Flame"] = "Conflagrate and Shadowburn boost your damage",
        ["Shadowburn"] = "New ability: instant hit that can give a Soul Shard",
        ["Siphon Life"] = "New ability: damage over time that heals you",
        ["Soul Harvest"] = "Drain Soul kills refill your mana fast",
        ["Soul Link"] = "New ability: your demon takes part of your damage",
        ["Soul Siphon"] = "Drains hit harder when your other spells are on it",
        ["Suppression"] = "Fewer misses and less aggro",
        ["Unholy Power"] = "Your demon hits harder",
        ["Wrack"] = "New ability: channel that speeds up your other damage",
    },
    WARRIOR = {
        ["Anger Management"] = "Free Rage over time, so less waiting to attack",
        ["Anticipation"] = "Harder to hit: mobs miss you more often",
        ["Bastion"] = "+10% damage while you use a shield",
        ["Blood Craze"] = "Heal a bit after big hits: less eating",
        ["Bloodthirst"] = "New ability: strong instant hit, plus run speed",
        ["Bloodthrill"] = "Rend lets you use Overpower more often",
        ["Booming Voice"] = "Shouts reach farther and cost less Rage",
        ["Concussion Blow"] = "New ability: stun an enemy for 5 sec",
        ["Cruelty"] = "More critical hits: more damage",
        ["Death Wish"] = "New ability: big damage boost for tough fights",
        ["Deep Wounds"] = "Your critical hits make enemies bleed",
        ["Defiance"] = "Tanking: enemies stay on you better with a shield",
        ["Deflection"] = "Parry more attacks: take less damage",
        ["Dual Wield Specialization"] = "Off-hand weapon hits harder and gives more Rage",
        ["Enrage"] = "Getting hit can boost your damage for a while",
        ["Flurry"] = "Critical hits speed up your next swings",
        ["Focused Rage"] = "Your attacks cost less Rage: hit more often",
        ["Furious Precision"] = "Off-hand misses less: steadier damage",
        ["Gore Drinker"] = "Your Rage-boost abilities heal you a little",
        ["Impale"] = "Critical hits from abilities hit even harder",
        ["Improved Berserker Rage"] = "Berserker Rage gives Rage and frees you from slows",
        ["Improved Bloodrage"] = "Bloodrage gives more Rage",
        ["Improved Charge"] = "More Rage from Charge: open every fight with a hit",
        ["Improved Execute"] = "Execute costs less: finish enemies more often",
        ["Improved Heroic Strike"] = "Heroic Strike costs less Rage",
        ["Improved Overpower"] = "Overpower lands critical hits far more often",
        ["Improved Rend"] = "Rend bleeds for more damage",
        ["Improved Revenge"] = "Revenge hits much harder",
        ["Improved Shield Bash"] = "Shield Bash also silences casters for 3 sec",
        ["Improved Shield Wall"] = "Shield Wall is ready much more often",
        ["Improved Slam"] = "Slam is faster and no longer delays your swings",
        ["Improved Sunder Armor"] = "Sunder Armor costs less Rage",
        ["Improved Tactical Mastery"] = "Keep more Rage when you change stances",
        ["Improved Thunder Clap"] = "Thunder Clap costs much less Rage",
        ["Improved Whirlwind"] = "Whirlwind comes back sooner and hits harder",
        ["Last Stand"] = "New ability: extra health in an emergency",
        ["Lingering Rage"] = "Keep your Rage longer after a fight",
        ["Master of Defense"] = "Dodges and parries give Rage with a shield",
        ["Mortal Strike"] = "New ability: big hit that also cuts enemy healing",
        ["Reckless Swings"] = "New ability: next swings give extra Rage",
        ["Shield Slam"] = "New ability: big shield hit, keeps enemies on you",
        ["Shield Specialization"] = "Block more often, and blocks give Rage",
        ["Spearing Strike"] = "New ability: instant hit, extra vs giants, dragons",
        ["Sweeping Strikes"] = "New ability: next hits strike a second enemy too",
        ["Two-Handed Weapon Specialization"] = "Two-handed weapons hit harder",
        ["Unbridled Wrath"] = "More Rage from every hit",
        ["Vanguard"] = "Charge without leaving Defensive Stance",
        ["Weaponmaster"] = "Bonus for your weapon type: axe, mace or sword",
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
    ap = "Attack Power", rap = "Ranged Attack Power", sp = "Spell Power", heal = "Spell Healing",
    crit = "Crit", hit = "Hit", haste = "Haste", mastery = "Mastery", vers = "Versatility",
    armor = "Armor", def = "Defense", dodge = "Dodge", parry = "Parry", block = "Block",
    mp5 = "Mana per 5", dps = "Weapon DPS", wand = "Wand DPS", procdps = "damage per second from its effect", expertise = "Expertise",
}
D.PercentStats = { crit = true, hit = true, dodge = true, parry = true, block = true, expertise = true }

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
        -- Stones come with the ore (Rough with Copper, Coarse with Tin...).
        -- (4th field: a by-product, not a node to look for.)
        { 2835, "Rough Stone", 1, true }, { 2836, "Coarse Stone", 65, true }, { 2838, "Heavy Stone", 125, true },
        { 7912, "Solid Stone", 175, true }, { 12365, "Dense Stone", 245, true },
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
-- visits and your guildmates' (CapybarasAlmanacDB.trainingDB), then copied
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
-- Expanded the first time a Priest needs it (a trainer visit), and only for
-- a Priest: other classes let the list go at login (D.KeepForeverTraining).
D.ForeverTraining = setmetatable({}, { __index = function(t, class)
    if class == "PRIEST" and PRIEST then
        local e = expand(PRIEST)
        rawset(t, class, e)
        PRIEST = nil
        return e
    end
end })
function D.KeepForeverTraining(class)
    if class ~= "PRIEST" then PRIEST = nil end
end

----------------------------------------------------------------------
-- Weapon masters in WoW: Forever: who teaches which weapon skill, where and
-- for how much. From Wowhead's Forever NPC pages (Teaches lists and map pins)
-- and its Forever weapon-trainer guide, looked up 2026-11-30. Every skill is
-- 10s; Polearms are 1g from level 20. Reputation discounts lower the price.
-- What you see at a weapon master in game is recorded too and wins over this.
----------------------------------------------------------------------
D.WeaponSkillSub = {
    ["One-Handed Axes"] = 0, ["Two-Handed Axes"] = 1, ["Bows"] = 2, ["Guns"] = 3,
    ["One-Handed Maces"] = 4, ["Two-Handed Maces"] = 5, ["Polearms"] = 6, ["One-Handed Swords"] = 7,
    ["Two-Handed Swords"] = 8, ["Staves"] = 10, ["Fist Weapons"] = 13, ["Daggers"] = 15,
    ["Thrown"] = 16, ["Crossbows"] = 18,
}
D.WeaponSkillCost = { default = { cost = 1000 }, ["Polearms"] = { cost = 10000, level = 20 } }
D.WeaponMasterData = {
    ["Woo Ping"] = { faction = "Alliance", city = "Stormwind City", x = 63.8, y = 69.0, npcID = 11867,
        teaches = { "Crossbows", "Daggers", "One-Handed Swords", "Polearms", "Staves", "Two-Handed Swords" } },
    ["Buliwyf Stonehand"] = { faction = "Alliance", city = "Ironforge", x = 61.5, y = 89.4, npcID = 11865,
        teaches = { "One-Handed Axes", "Two-Handed Axes", "One-Handed Maces", "Two-Handed Maces", "Guns", "Fist Weapons" } },
    ["Bixi Wobblebonk"] = { faction = "Alliance", city = "Ironforge", x = 62.0, y = 89.6, npcID = 13084,
        teaches = { "Crossbows", "Daggers", "Thrown" } },
    ["Ilyenia Moonfire"] = { faction = "Alliance", city = "Darnassus", x = 57.6, y = 46.4, npcID = 11866,
        teaches = { "Bows", "Daggers", "Fist Weapons", "Staves", "Thrown" } },
    ["Sayoc"] = { faction = "Horde", city = "Orgrimmar", x = 81.7, y = 19.6, npcID = 11868,
        teaches = { "One-Handed Axes", "Two-Handed Axes", "Bows", "Daggers", "Thrown", "Fist Weapons" } },
    ["Hanashi"] = { faction = "Horde", city = "Orgrimmar", x = 81.5, y = 19.6, npcID = 2704,
        teaches = { "Bows", "One-Handed Axes", "Two-Handed Axes", "Staves", "Thrown" } },
    ["Ansekhwa"] = { faction = "Horde", city = "Thunder Bluff", x = 40.9, y = 62.7, npcID = 11869,
        teaches = { "One-Handed Maces", "Two-Handed Maces", "Staves", "Guns" } },
    ["Archibald"] = { faction = "Horde", city = "Undercity", x = 57.3, y = 32.8, npcID = 11870,
        teaches = { "Crossbows", "Daggers", "One-Handed Swords", "Polearms", "Two-Handed Swords" } },
}
