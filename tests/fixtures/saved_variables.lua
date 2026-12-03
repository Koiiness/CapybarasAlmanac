-- A made-up CapybarasAlmanacDB for the tests: an account that has played a
-- while (two characters, packed recipes, prices, notes, two old errors).
-- Every name, GUID and number here is invented. Never put a real save file
-- in this folder: saves hold character names, GUIDs and account data.
--
-- The character the tests log in as is Player-9999-00000001 (see the
-- UnitGUID stub in profstubs2.lua): a level 20 Human Mage called Tester.
CapybarasAlmanacDB = {
    dbVersion = 2,
    pricesVersion = 2,
    welcomed = true,
    reserveDefault2 = true,
    lastFullScan = 1699990000,
    settings = {
        tooltip = true, autoScan = true, autoShots = true, debug = false,
        noGrind = true, touch = false, reserveLevels = 2, ahCutPct = 5,
        playStyle = "both", celebrateStyle = "toast", guildShare = false, autoSellJunk = true,
    },
    -- An old save from when guildmates shared training prices: one of yours
    -- and one a guildmate sent (removed at login now that sharing is gone).
    trainingDB = { MAGE = { t = 1699990000, by = "Somebody", spells = {
        ["Mine Recorded~Rank 1"] = { name = "Mine Recorded", rank = "Rank 1", level = 30, cost = 9000 },
        ["Guild Sent~Rank 1"] = { name = "Guild Sent", rank = "Rank 1", level = 30, cost = 9000, src = "guild" },
    } } },
    minimap = { hide = false, minimapPos = 200 },
    tipsSeen = { plan = true, talents = true },
    chars = {
        ["Player-9999-00000001"] = {
            guid = "Player-9999-00000001", name = "Tester", fullName = "Tester Sample",
            realm = "Forever", class = "MAGE", faction = "Alliance", level = 19,
            playStyle = "solo", playStyleChosen = true, reserveLevels = 2, reserveNeed = 1500,
            money = 23456, avgIlvl = 17, lastRepair = 1699980000,
            gear = {
                [1] = { link = "|cff1eff00|Hitem:3007::::::::|h[Item]|h|r", score = 12, ilvl = 18, dura = 1 },
                [5] = { link = "|cff1eff00|Hitem:3035::::::::|h[Item]|h|r", score = 20, ilvl = 19, dura = 1 },
                [16] = { link = "|cff1eff00|Hitem:3112::::::::|h[Item]|h|r", score = 25, ilvl = 20, dura = 0.8 },
            },
            bags = {
                { bag = 0, slot = 1, id = 2589, link = "|cffffffff|Hitem:2589::::::::|h[Linen Cloth]|h|r", count = 12, bound = false },
                { bag = 0, slot = 2, id = 2996, link = "|cffffffff|Hitem:2996::::::::|h[Bolt of Linen Cloth]|h|r", count = 3, bound = false },
            },
            bank = {},
            professions = {
                { name = "Tailoring", rank = 48, max = 75, icon = 136249 },
                { name = "Enchanting", rank = 30, max = 75, icon = 136244 },
            },
            -- Packed as the addon saves them: known recipes only, facts in recipeBook.
            recipes = {
                Tailoring = { t = 1699980000, rank = 48, k = { ["Bolt of Linen Cloth"] = "trivial:0", ["Linen Cloak"] = "easy:0" } },
            },
            recipesAnnounced = { Tailoring = 48 },
            reagents = { [2589] = true },
            learned = { ["Frostbolt~Rank 2"] = true, ["Arcane Intellect~Rank 1"] = true },
        },
        ["Player-9999-00000002"] = {
            guid = "Player-9999-00000002", name = "Sample", fullName = "Sample Alttest",
            realm = "Forever", class = "PRIEST", faction = "Alliance", level = 12,
            playStyle = "both", reserveLevels = 2, money = 812, avgIlvl = 9,
            gear = { [5] = { link = "|cffffffff|Hitem:6096::::::::|h[Item]|h|r", score = 6, ilvl = 5 } },
            bags = {}, bank = {}, professions = {}, recipes = {}, reagents = {},
        },
    },
    recipeBook = {
        Tailoring = {
            ["Bolt of Linen Cloth"] = { item = 2996, spell = 2963, mats = "2589:2" },
            ["Linen Cloak"] = { item = 2569, spell = 2387, mats = "2996:1,2320:1" },
            ["Brown Linen Vest"] = { item = 2568, spell = 2385, mats = "2996:1,2320:1", source = "Trainer" },
        },
    },
    prices = {
        [2589] = { t = 1699900000, h = { 25, 30, 28 } },
        [2996] = { t = 1699900000, h = { 120, 110 } },
        [2320] = { t = 1699900000, h = { 40 } },
    },
    trainer = {
        ["Linen Cloak"] = { prof = "Tailoring", skill = 1, cost = 50, level = 0, npc = "Sample Trainer", zone = "Stormwind City", t = 1699900000 },
    },
    notes = {
        { char = "Tester Sample", level = 18, page = "Gear", zone = "Westfall", t = "2023-11-14 10:00", text = "A made-up note." },
    },
    -- Errors from an earlier session: the suites count only errors raised
    -- while they run, so these must never fail a test.
    errors = {
        { where = "lua", msg = "Interface/AddOns/CapybarasAlmanac/UI.lua:1: an old made-up error", n = 2, t = "2023-11-13 09:00" },
        { where = "loading saved recipes", msg = "an old made-up error", n = 1, t = "2023-11-14 09:30" },
    },
    ui = { fold = {}, dockOpen = {} },
}
