-- Disposition: what to do with an item. Compares vendor price, auction
-- value (after the AH cut) and expected disenchant value, and keeps
-- upgrades, quest items and reagents your recipes use.
local _, ns = ...
local C, D, P = ns.C, ns.Data, ns.Prices
local DS = {}
ns.Disposition = DS

DS.Labels = {
    KEEP = "|cff40c0ffKeep|r", VENDOR = "|cffc0c0c0Vendor|r",
    AH = "|cffffd700Auction|r", DE = "|cffb070ffDisenchant|r",
}

local function deRow(ilvl)
    for _, row in ipairs(D.Disenchant) do
        if ilvl >= row[1] and ilvl <= row[2] then return row end
    end
end

----------------------------------------------------------------------
-- WoW: Forever disenchant results, recorded as you disenchant and kept
-- (gathered once, like trainer prices). Grouped by weapon or armor, quality
-- and the disenchant table's item-level band:
--   ns.db.deLog["armor:2:b26"] = { n = disenchants, mats = { [id] = { times, qty, min, max } } }
-- The odds are always Forever's (fixed by item type, from the Forever
-- guide): a few dozen of your rolls would only add luck. Your results are a
-- check on WHICH material a band gives (see checkMaterials).
----------------------------------------------------------------------
local DE_SPELL = 13262
-- A material the table doesn't list must show up this many times, with the
-- table's own never showing up, before it replaces the table's.
local DE_SWAP_MIN = 3
-- Grouped by the table's own item-level bands ("armor:2:b26" = 26-30), so
-- one group never mixes two bands' materials. (Groups recorded before this,
-- "armor:2:25", stay in the log but aren't used for odds.)
local function deBucket(classID, quality, ilvl)
    local row = deRow(ilvl or 0)
    local band = row and row[1] or (math.floor((ilvl or 0) / 5) * 5)
    return (classID == 2 and "weapon" or "armor") .. ":" .. quality .. ":b" .. band
end
-- Which item: the name the cast reports when there is one, else the piece
-- of gear that left your bags (this client often reports no target).
local pendingDE
local deName
local function isDisenchant(spellID, name)
    if spellID == DE_SPELL then return true end
    deName = deName or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(DE_SPELL))
        or (GetSpellInfo and GetSpellInfo(DE_SPELL)) or "Disenchant"
    local n = name
    if type(spellID) == "number" then
        n = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID)) or n
    end
    return n == deName
end
local function gearInBags()
    local out = {}
    for _, bag in ipairs(C.BagIDs()) do
        for slot = 1, C.NumSlots(bag) do
            local i = C.SlotInfo(bag, slot)
            if i and i.link and (i.quality or 0) >= 2 and (i.quality or 0) <= 4 then
                local classID = select(12, C.GetItemInfo(i.link))
                if classID == 2 or classID == 4 then out[i.link] = (out[i.link] or 0) + (i.count or 1) end
            end
        end
    end
    return out
end
local function finishDE(p)
    if p.done or not p.loot then return end
    local link = p.link
    if not link and p.before then
        local now, gone = gearInBags(), {}
        for l, n in pairs(p.before) do
            if (now[l] or 0) < n then gone[#gone + 1] = l end
        end
        if #gone == 1 then link = gone[1] end
    end
    if not link then return end
    p.done = true
    local _, _, quality, ilvl, _, _, _, _, _, _, _, classID = C.GetItemInfo(link)
    if not quality then return end
    ilvl = C.EffectiveILvl and C.EffectiveILvl(link) or ilvl
    local key = deBucket(classID, quality, ilvl)
    ns.db.deLog = ns.db.deLog or {}
    local rec = ns.db.deLog[key] or { n = 0, mats = {} }
    ns.db.deLog[key] = rec
    rec.n = rec.n + 1
    local got = {}
    for _, l in ipairs(p.loot) do
        local id, qty = l[1], l[2]
        local m = rec.mats[id] or { 0, 0, qty, qty }
        m[1], m[2] = m[1] + 1, m[2] + qty
        m[3], m[4] = math.min(m[3], qty), math.max(m[4], qty)
        rec.mats[id] = m
        got[#got + 1] = qty .. " " .. DS.MatName(id)
    end
    ns:Recorded("de", string.format("%s disenchanted into %s (%d disenchant%s of this kind recorded; they check which materials it gives).",
        link, #got > 0 and table.concat(got, ", ") or "nothing", rec.n, rec.n > 1 and "s" or ""))
end
ns:On("UNIT_SPELLCAST_SENT", function(_, unit, ...)
    if unit ~= "player" then return end
    -- Modern clients: target, castGUID, spellID. Older: spellName, rank, target.
    local a, b, c = ...
    local modern = type(c) == "number"
    if not isDisenchant(modern and c or nil, not modern and a or nil) then return end
    local target = modern and a or c
    local p = { t = GetTime(), before = gearInBags(), castGUID = modern and b or nil }
    if type(target) == "string" and target ~= "" then
        for l in pairs(p.before) do
            if C.GetItemInfo(l) == target then p.link = l break end
        end
    end
    pendingDE = p
end)
local function onLoot()
    local p = pendingDE
    if not p or p.loot or GetTime() - p.t > 10 or not GetNumLootItems then return end
    -- Only loot that came out of an item (not a mob you looted meanwhile).
    if GetLootSourceInfo then
        local guid = GetLootSourceInfo(1)
        if type(guid) == "string" then
            ns.db.diag = ns.db.diag or {}
            ns.db.diag.deSource = guid:match("^(%a+)")
            if guid:find("^Creature") or guid:find("^Vehicle") or guid:find("^GameObject") or guid:find("^Player") then return end
        end
    end
    local loot = {}
    for i = 1, GetNumLootItems() do
        local id = C.ItemID(GetLootSlotLink(i))
        local _, _, qty = GetLootSlotInfo(i)
        if id then loot[#loot + 1] = { id, qty or 1 } end
    end
    if #loot == 0 then return end
    p.loot = loot
    pendingDE = nil
    if p.link then finishDE(p) return end
    -- Wait for the item to leave your bags.
    C_Timer.After(0.5, function() finishDE(p) end)
    C_Timer.After(2, function() finishDE(p) end)
    -- Loot window left open: the item may only go when it closes.
    C_Timer.After(8, function() finishDE(p) end)
end
ns:On("LOOT_READY", onLoot)
ns:On("LOOT_OPENED", onLoot)
-- A cast that didn't finish disenchants nothing.
-- (Only that cast: tapping Disenchant again mid-cast fails a second one.)
local function cancelDE(_, unit, castGUID, spellID)
    local p = pendingDE
    if unit ~= "player" or not p or p.loot then return end
    if p.castGUID then
        if castGUID == p.castGUID then pendingDE = nil end
    elseif spellID == nil or isDisenchant(spellID) then
        pendingDE = nil
    end
end
ns:On("UNIT_SPELLCAST_FAILED", cancelDE)
ns:On("UNIT_SPELLCAST_INTERRUPTED", cancelDE)

-- What kind of material an item is (dust, essence or shard), from the table.
local matKind
local function kindOf(id)
    if not matKind then
        matKind = { [D.NexusCrystal] = "shard" }
        for _, row in ipairs(D.Disenchant) do
            matKind[row[4][1]] = "dust"
            matKind[row[5][1]] = "essence"
            if row[7] then matKind[row[7][1]] = "essence" end
            if row[6] then matKind[row[6]] = "shard" end
        end
    end
    return matKind[id]
end
DS.MatKind = kindOf

-- Forever's odds, with your recorded disenchants as a check on the
-- materials: when yours keep giving a material the table doesn't list
-- (DE_SWAP_MIN times or more) and never the one it lists, that one is swapped
-- in, same odds. (How the weapon essences of item level 21-30 were found.)
local function checkMaterials(est, classID, quality, ilvl)
    local rec = ns.db and ns.db.deLog and ns.db.deLog[deBucket(classID, quality, ilvl)]
    if not rec or (rec.n or 0) == 0 then return est end
    est.recordedN = rec.n
    for _, o in ipairs(est) do
        if not rec.mats[o.id] then
            local best, bestN
            for id, m in pairs(rec.mats) do
                local listed = false
                for _, e in ipairs(est) do if e.id == id then listed = true end end
                if not listed and kindOf(id) == o.kind and m[1] >= DE_SWAP_MIN and (not bestN or m[1] > bestN) then
                    best, bestN = id, m[1]
                end
            end
            if best then
                local m = rec.mats[best]
                est.swapped = est.swapped or {}
                est.swapped[#est.swapped + 1] = { from = o.id, to = best }
                o.id, o.min, o.max = best, m[3], m[4]
            end
        end
    end
    return est
end

-- Possible disenchant results for one item.
-- Returns a list of { id, chance (0-1), min, max, avg }, and the skill needed.
-- Forever's odds; your own recorded disenchants check the materials.
function DS.DEOutcomes(linkOrID)
    local est, skill, classID, quality, ilvl = DS.DETable(linkOrID)
    if not est then return end
    return checkMaterials(est, classID, quality, ilvl), skill
end

-- The table's odds alone (also: class, quality and the item level used).
function DS.DETable(linkOrID)
    local _, _, quality, ilvl, _, _, _, _, equipLoc, _, _, classID = C.GetItemInfo(linkOrID)
    if not quality or quality < 2 or quality > 4 then return end
    if classID ~= 2 and classID ~= 4 then return end
    if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_BODY" or equipLoc == "INVTYPE_TABARD" then return end
    -- (The item level the recorder groups by, so the two always agree.)
    ilvl = (C.EffectiveILvl and C.EffectiveILvl(linkOrID)) or ilvl
    local row = deRow(ilvl or 0)
    if not row then return end
    local skill, dust, essence, shard = row[3], row[4], row[5], row[6]
    -- Forever: weapons of some bands give a lower essence (Data.lua).
    if classID == 2 and row[7] then essence = row[7] end
    local function out(list) return list, skill, classID, quality, ilvl end
    shard = shard or D.Disenchant[2][6]
    if quality == 2 then
        local odds = (classID == 2) and D.DEOdds.weapon or D.DEOdds.armor
        local list = {
            { id = dust[1], chance = odds.dust, min = dust[2], max = dust[3], kind = "dust" },
            { id = essence[1], chance = odds.essence, min = essence[2], max = essence[3], kind = "essence" },
        }
        if row[6] then
            list[3] = { id = shard, chance = odds.shard, min = 1, max = 1, kind = "shard" }
        else
            list[1].chance = list[1].chance + odds.shard
        end
        table.sort(list, function(a, b) return a.chance > b.chance end)
        return out(list)
    elseif quality == 3 then
        return out({ { id = shard, chance = 1, min = 1, max = 1, kind = "shard" } })
    end
    if (ilvl or 0) >= 56 then
        return out({ { id = D.NexusCrystal, chance = 1, min = 1, max = 2, kind = "shard" } })
    end
    return out({ { id = shard, chance = 1, min = 2, max = 4, kind = "shard" } })
end

-- Expected disenchant value of one item.
-- Returns value (copper), skill needed, partial (some mats unpriced), outcomes.
function DS.DEValue(linkOrID)
    local outcomes, skill = DS.DEOutcomes(linkOrID)
    if not outcomes then return end
    local total, partial = 0, false
    for _, o in ipairs(outcomes) do
        o.price = P.Market(o.id)
        if o.price then
            -- Recorded results know the average amount per disenchant.
            total = total + o.price * (o.avg or ((o.min + o.max) / 2 * o.chance))
        else
            partial = true
        end
    end
    return total, skill, partial, outcomes
end

function DS.MatName(id)
    local name = C.GetItemInfo(id)
    if not name then C.RequestLoad(id) end
    return name or ("item " .. id)
end

-- Human-readable disenchant odds, one line per result.
function DS.OddsLines(a)
    local out = {}
    if not a or not a.deOutcomes then return out end
    -- Only for players who can use them: none of your characters enchants,
    -- the odds are just noise (the disenchant value still shows).
    if not (ns.Professions.Rank("Enchanting") or DS.AltEnchanter()) then return out end
    for _, o in ipairs(a.deOutcomes) do
        local qty = (o.min == o.max) and tostring(o.min) or (o.min .. "-" .. o.max)
        out[#out + 1] = string.format("|cffffffff%3d%%|r  %sx %s  %s", math.floor(o.chance * 100 + 0.5), qty,
            DS.MatName(o.id), o.price and ("|cff909090" .. ns.Money(o.price) .. " each|r") or "|cff909090no price yet|r")
    end
    local note = "Forever's odds"
    for _, sw in ipairs(a.deOutcomes.swapped or {}) do
        note = note .. "; your " .. a.deOutcomes.recordedN .. " disenchants of this kind give " .. DS.MatName(sw.to)
            .. ", not " .. DS.MatName(sw.from)
    end
    out[#out + 1] = "|cff9a9ca3(" .. note .. ")|r"
    return out
end

-- Items you use rather than sell. Returns a reason, or nil.
-- Profession tools, by item ID and by exact name. Several are technically
-- weapons (Blacksmith Hammer is a mace, Mining Pick an axe), so they're
-- matched exactly rather than by item type.
local TOOL_IDS = {
    [5956] = "Blacksmithing", [2901] = "Mining", [7005] = "Skinning", [6219] = "Engineering",
    [10498] = "Engineering", [9149] = "Alchemy", [6256] = "Fishing", [6365] = "Fishing",
    [6366] = "Fishing", [6367] = "Fishing", [12225] = "Fishing", [19022] = "Fishing", [19970] = "Fishing",
    [6218] = "Enchanting", [6339] = "Enchanting", [11130] = "Enchanting", [11145] = "Enchanting",
    [16207] = "Enchanting", [6948] = "travel",
    [4471] = "campfire", [4470] = "campfire",  -- Flint and Tinder, Simple Wood (Forever: needed for campfires)
}
local TOOL_NAMES = {
    ["Blacksmith Hammer"] = "Blacksmithing", ["Mining Pick"] = "Mining", ["Skinning Knife"] = "Skinning",
    ["Arclight Spanner"] = "Engineering", ["Gyromatic Micro-Adjustor"] = "Engineering",
    ["Philosopher's Stone"] = "Alchemy", ["Hearthstone"] = "travel",
    ["Flint and Tinder"] = "campfire", ["Simple Wood"] = "campfire",
}
-- Name patterns for tool families (Forever may add new ones).
local TOOL_PATTERNS = {
    { "^Runed .* Rod$", "Enchanting" }, { "Fishing Pole$", "Fishing" }, { "Pickaxe$", "Mining" },
    { "Blacksmith Hammer$", "Blacksmithing" }, { "Mining Pick$", "Mining" }, { "Skinning Knife$", "Skinning" },
}
-- Trade goods subclass -> professions that use it.
local MATS = {
    [5] = { "Tailoring", "First Aid" }, [6] = { "Leatherworking" }, [7] = { "Blacksmithing", "Engineering" },
    [8] = { "Cooking" }, [9] = { "Alchemy" }, [10] = { "Alchemy", "Blacksmithing", "Leatherworking", "Tailoring", "Engineering" },
    [12] = { "Enchanting" }, [1] = { "Engineering" },
}
DS.ConsumableOutdated = 15  -- consumables this many levels below you: use them up, or drop them to make room

function DS.ToolFor(itemID, name)
    local prof = (itemID and TOOL_IDS[itemID]) or (name and TOOL_NAMES[name])
    if not prof and name then
        for _, p in ipairs(TOOL_PATTERNS) do
            if name:find(p[1]) then prof = p[2] break end
        end
    end
    return prof
end

function DS.KeepReason(name, classID, subclassID, reqLevel, itemID)
    local tool = DS.ToolFor(itemID, name)
    if tool == "travel" then return "you need this" end
    if tool == "campfire" then return "makes campfires for Cooking" end
    -- Blood Shards: Mangletooth, caged in Camp Taurajo (The Barrens, 44.6 59.2),
    -- trades them for free buffs (after "Blood Shards of Agamaggan"; Wowhead Forever quest 5052).
    if itemID == 5075 then return "trade them to Mangletooth in Camp Taurajo (The Barrens) for free buffs" end
    if tool then return tool .. " tool" end
    if classID == 0 then  -- potions, elixirs, food, water, bandages, scrolls
        -- Buff food and XP boosts are worth keeping at any level.
        local link = itemID and select(2, C.GetItemInfo(itemID))
        for _, line in ipairs(link and C.TooltipLines(link) or {}) do
            local l = line:lower()
            if l:find("experience", 1, true) then return "gives bonus experience" end
            if l:find("well fed", 1, true) then return "buff food" end
        end
        -- Low level for you now: still worth more used up than sold (a vendor
        -- pays a fraction of its price). The second value marks it as one
        -- Make room may drop when your bags are full.
        local level = UnitLevel("player")
        if (reqLevel or 0) > level then return "a consumable for level " .. reqLevel .. ": keep it for then" end
        if (reqLevel or 0) > 0 and reqLevel < level - DS.ConsumableOutdated then return "low level for you now, but worth more used up than sold", true end
        return "consumable you can use"
    end
    if classID == 5 then return "class or spell reagent" end
    if classID == 7 and MATS[subclassID] then
        for _, prof in ipairs(MATS[subclassID]) do
            if ns.Professions.Rank(prof) then return "material for your " .. prof end
        end
    end
    return nil
end

-- Class spell reagents: item ID -> { CLASS = "spell" }. Classic's; Forever
-- kept its reagent vendors and these spells' reagents.
DS.CLASS_REAGENTS = {
    [17056] = { PRIEST = "Levitate", MAGE = "Slow Fall" },              -- Light Feather
    [17028] = { PRIEST = "Prayer of Fortitude" },                         -- Holy Candle
    [17029] = { PRIEST = "Prayer of Fortitude and Shadow Protection" },  -- Sacred Candle
    [17020] = { MAGE = "Arcane Brilliance and Polymorph" },              -- Arcane Powder
    [17031] = { MAGE = "Teleport spells" },                               -- Rune of Teleportation
    [17032] = { MAGE = "Portal spells" },                                 -- Rune of Portals
    [17033] = { PALADIN = "Divine Intervention" },                        -- Symbol of Divinity
    [21177] = { PALADIN = "Greater Blessings" },                          -- Symbol of Kings
    [17030] = { SHAMAN = "Reincarnation" },                               -- Ankh
    [17058] = { SHAMAN = "Water Walking" },                               -- Fish Oil
    [17057] = { SHAMAN = "Water Breathing" },                             -- Shiny Fish Scales
    [5565]  = { WARLOCK = "Inferno" },                                    -- Infernal Stone
    [16583] = { WARLOCK = "Ritual of Doom" },                             -- Demonic Figurine
    [5140]  = { ROGUE = "Vanish" },                                       -- Flash Powder
    [5530]  = { ROGUE = "Blind" },                                        -- Blinding Powder
    [17034] = { DRUID = "Rebirth" }, [17035] = { DRUID = "Rebirth" },     -- Maple, Stranglethorn Seed
    [17036] = { DRUID = "Rebirth" }, [17037] = { DRUID = "Rebirth" },     -- Ashwood, Hornbeam Seed
    [17038] = { DRUID = "Rebirth" },                                      -- Ironwood Seed
    [17026] = { DRUID = "Gift of the Wild" },                             -- Wild Thornroot
    [17021] = { DRUID = "Gift of the Wild" },                             -- Wild Berries
    -- Not bought reagents, but just as needed by their class (they said
    -- "keep it or destroy it", 2026-12-06 sweep).
    [6265] = { WARLOCK = "Soul Shard spells" },                           -- Soul Shard
    [5175] = { SHAMAN = "Earth totems" }, [5176] = { SHAMAN = "Fire totems" },   -- Earth, Fire Totem
    [5177] = { SHAMAN = "Water totems" }, [5178] = { SHAMAN = "Air totems" },    -- Water, Air Totem
}

-- Your keep list: items you never want suggested for selling (any character).
--   ns.db.keep[itemID] = item name
function DS.IsKept(id) return id ~= nil and ns.db.keep ~= nil and ns.db.keep[id] ~= nil end
function DS.SetKept(id, on, name)
    if not id then return end
    ns.db.keep = ns.db.keep or {}
    ns.db.keep[id] = on and (name or C.GetItemInfo(id) or true) or nil
    ns:Fire("KEEP_CHANGED")
end

-- Advice is worked out once per item until something it depends on changes
-- (bags, prices, keep list, gear, professions). The Bags page, bag badges,
-- Money and tooltips all share it.
-- Each item's advice is stored by its link and stack size, so new loot is
-- worked out fresh without clearing the rest (a bag change used to redo all
-- of it, up to 200 ms after each loot).
-- (At most ~500 items' advice, kept by item and stack size; see ns.ItemKey.)
-- (The money plan, recipe products, the Bags page and tooltips all share it:
-- 600-1200 answers, so they don't push each other out; each answer is a
-- sizeable table, so not more: the 8000-item memory test keeps under 9 MB.)
local evalCache = ns.NewCache(600)
local function wipeEval() evalCache:Wipe() end
-- A quest turned in (a library book): "N more for Friend of the Library" changes.
ns:On("QUEST_TURNED_IN", wipeEval)
-- (Your spec and level change which items are upgrades; the auction house
-- cut and minimum gain are settings.)
-- (A weapon or armor skill learned changes what you can use: SPELLBOOK_CHANGED.)
for _, msg in ipairs({ "PRICES_CHANGED", "KEEP_CHANGED", "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "SETTINGS_CHANGED",
                       "SPELLBOOK_CHANGED" }) do
    ns:Listen(msg, wipeEval)
end
-- Profession rescans follow every craft; materials to keep only change when
-- you learn a recipe.
local learnedCount
ns:Listen("RECIPES_CHANGED", function()
    local n = 0
    for _, rec in pairs(ns.char and ns.char.recipes or {}) do
        for _, r in pairs(rec.list or {}) do if r.learned ~= false then n = n + 1 end end
    end
    if n ~= learnedCount then learnedCount = n wipeEval() end
end)
-- Ranks: only your Enchanting skill (what you can disenchant) and which
-- professions you have (materials and patterns to keep) matter here.
local profKey
ns:Listen("PROFESSIONS_CHANGED", function()
    local names = {}
    for _, p in ipairs(ns.char and ns.char.professions or {}) do names[#names + 1] = p.name end
    table.sort(names)
    local key = table.concat(names, ",") .. "|" .. tostring((ns.Professions.Rank("Enchanting")))
    if key ~= profKey then profKey = key wipeEval() end
end)
-- How many slots a bag has ("16 Slot Bag" on its tooltip), or nil.
function DS.BagSlots(link)
    for _, line in ipairs((C.TooltipLines(link))) do
        local n = line:match("^(%d+) Slot")
        if n then return tonumber(n) end
    end
end
-- The smallest bag you have equipped (bag slots 1-4), and whether a bag slot is empty.
function DS.SmallestEquippedBag()
    local num = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    if not num then return end
    local smallest, free
    for bag = 1, 4 do
        local n = num(bag) or 0
        if n == 0 then free = true
        elseif not smallest or n < smallest then smallest = n end
    end
    return smallest, free
end
-- Swapping a bag changes which bags count as upgrades.
ns:On("BAG_CONTAINER_UPDATE", wipeEval)
ns:On("PLAYERBANKBAGSLOTS_CHANGED", wipeEval)

local evaluate
-- item: { id, link, count, quality, bound, noValue }, and optionally
--   owner, ownerKey: another of your characters' item (the Money page): it's
--     judged for them (their Enchanting skill, the enchanter to mail it to),
--     without the upgrade check (that's only for the character you're on).
--   notOwned: an item you don't have (a tooltip for loot or an auction).
-- The one answer to "sell, keep or disenchant": the Bags page, bag badges,
-- tooltips and Money's Cash in all use it.
function DS.Evaluate(item)
    if not item then return end
    if item.owner == ns.char then item.owner, item.ownerKey = nil, nil end
    local key = tostring(ns.ItemKey(item.link or item.id)) .. "#" .. tostring(item.count or 1) .. (item.bound and "b" or "") .. (item.noValue and "n" or "") .. (item.notOwned and "o" or "") .. (item.atVendor and "v" or "")
        .. (item.owner and ("@" .. tostring(item.ownerKey)) or "")
    local hit = evalCache:Get(key)
    if hit ~= nil then return hit or nil end
    local a = evaluate(item)
    -- Items still loading aren't cached, so they're looked at again later.
    if a and not a.loading then evalCache:Set(key, a) end
    return a
end

-- A recipe pattern one of your characters has the profession for and hasn't
-- learned: returns that character's label, else nil.
local RECIPE_PROF = ns.Data.RecipeProf
function DS.PatternFor(name, subclassID, othersOnly)
    local prof = RECIPE_PROF[subclassID]
    if not (prof and name) then return end
    local recipeName = name:match("^[^:]+:%s*(.+)$") or name
    -- (Several could use it: the one with the highest skill.)
    local best, bestCh, bestRank
    for key, ch in pairs(ns.db.chars or {}) do
        if type(ch) == "table" and not (othersOnly and ch == ns.char) then
            for _, p in ipairs(ch.professions or {}) do
                if p.name == prof then
                    local rec = ch.recipes and ch.recipes[prof] and ch.recipes[prof].list
                    -- (Only once their recipe list was read: unread isn't "unlearned".)
                    local r = rec and rec[recipeName]
                    if rec and not (r and r.learned ~= false) and (not bestRank or (p.rank or 0) > bestRank) then
                        best, bestCh, bestRank = ns.CharLabel(ch, key), ch, p.rank or 0
                    end
                end
            end
        end
    end
    return best, bestCh, bestRank, prof
end

-- Another of your characters who already knows a pattern's recipe: their
-- label, or nil.
function DS.PatternKnownBy(name, subclassID)
    local prof = RECIPE_PROF[subclassID]
    if not (prof and name) then return end
    local recipeName = name:match("^[^:]+:%s*(.+)$") or name
    for key, ch in pairs(ns.db.chars or {}) do
        if type(ch) == "table" and ch ~= ns.char then
            local rec = ch.recipes and ch.recipes[prof] and ch.recipes[prof].list
            local r = rec and rec[recipeName]
            if r and r.learned ~= false then return ns.CharLabel(ch, key) end
        end
    end
end

-- The skill a pattern needs, from its tooltip ("Requires Tailoring (125)").
local function patternSkill(link, prof) return C.RecipeSkill(link, prof) end

-- " (needs Enchanting)", or " (needs 75 Enchanting)" when a skill level is known to matter.
function DS.NeedsText(a)
    if (a.deSkill or 1) <= 1 then return " (needs Enchanting)" end
    return " (needs " .. a.deSkill .. " Enchanting)"
end

-- Your best enchanter among your other characters: { label, rank } or nil.
-- (Same pick as the Money page's "Mail to enchanter", so the two agree.)
-- owner: whose item it is (default: the character you're on).
function DS.AltEnchanter(owner)
    owner = owner or ns.char
    local best
    for key, ch in pairs(ns.db.chars or {}) do
        if type(ch) == "table" and ch ~= owner then
            for _, p in ipairs(ch.professions or {}) do
                if p.name == "Enchanting" and (not best or (p.rank or 0) > best.rank) then
                    best = { label = ns.CharLabel(ch, key), rank = p.rank or 0 }
                end
            end
        end
    end
    return best
end

evaluate = function(item)
    local id = item.id or C.ItemID(item.link)
    if not id then return end
    local name, link, quality, _, reqLevel, _, _, _, equipLoc, _, sellPrice, classID, subclassID, bindType = C.GetItemInfo(item.link or id)
    if not name then C.RequestLoad(id) return end
    -- Not from your bags (a crafted result, loot): binds-on-pickup is bound.
    if item.bound == nil and bindType == 1 then item.bound = true end
    local s = ns.db.settings
    local count = item.count or 1
    local a = { id = id, link = item.link or link, count = count, quality = quality }
    a.vendor = item.noValue and 0 or (sellPrice or 0) * count

    local market, src, age = P.SellPrice(id)
    if market then
        a.market, a.ahSource, a.ahAge = market * count, src, age
        if not item.bound then a.ah = market * count * (1 - s.ahCutPct / 100) end
    end

    local owner = item.owner   -- (another character's item; nil: yours)
    local de, skill, partial, outcomes = DS.DEValue(a.link)
    if de then
        a.de, a.deSkill, a.dePartial, a.deOutcomes = de, skill, partial, outcomes
        local rank
        if owner then
            for _, p in ipairs(owner.professions or {}) do if p.name == "Enchanting" then rank = p.rank or 0 end end
        else
            rank = ns.Professions.Rank("Enchanting")
        end
        a.canDE = rank ~= nil and rank >= skill
    end

    local function decide(action, reason) a.action, a.reason = action, reason return a end

    if DS.IsKept(id) then a.kept = true return decide("KEEP", "on your keep list") end
    -- A pattern for one of your professions that you haven't learned: keep it.
    if classID == 9 and name then
        local prof = RECIPE_PROF[subclassID]
        local rank = prof and ns.Professions.Rank(prof)
        if rank then
            local recipeName = name:match("^[^:]+:%s*(.+)$") or name
            local r = ns.Professions.Recipe(prof, recipeName)
            if not (r and r.learned ~= false) then
                -- Can you learn it now? (A badge on it in your bags says so.)
                local need = patternSkill(a.link, prof)
                -- (Its skill unknown yet: no claim either way.)
                a.myPattern = { prof = prof, need = need, rank = rank, now = need ~= nil and rank >= need }
                if need and rank < need then
                    return decide("KEEP", "a " .. prof .. " pattern you haven't learned: at " .. prof .. " " .. need .. " (you're " .. rank .. ")")
                end
                return decide("KEEP", "a " .. prof .. " pattern you " .. (need and "can learn now" or "haven't learned"))
            end
        end
        -- Another of your characters could use it: mail it to them, if it can
        -- be mailed (not soulbound). On loot or an auction you're looking at:
        -- who hasn't learned it. Their skill against what it needs either way.
        -- At a vendor, a pattern that binds when bought: they can buy it
        -- themselves. (Loot that binds when picked up: only the looter can
        -- learn it, so nothing to say.)
        -- (Settings, "Your other characters' recipes": off says nothing about them.)
        local alt, _, altRank, altProf
        if ns.db.settings.altRecipes ~= false then alt, _, altRank, altProf = DS.PatternFor(name, subclassID, true) end
        local buyOnAlt = alt and item.bound and item.notOwned and item.atVendor
        if alt and (not item.bound or buyOnAlt) then
            local need = patternSkill(a.link, altProf)
            local skill = need and (" (" .. altProf .. " " .. need .. "; they have " .. (altRank or 0) .. ")") or ""
            a.altPattern = { label = alt, need = need, rank = altRank }
            if buyOnAlt then
                return decide("KEEP", alt .. " hasn't learned this pattern" .. skill .. "; it binds to whoever buys it, so buy it on them")
            end
            if item.notOwned then return decide("KEEP", alt .. " hasn't learned this pattern" .. skill) end
            return decide("KEEP", "a pattern " .. alt .. " hasn't learned: mail it to them" .. skill)
        end
    end
    -- A library book: what it's for, not just "quest item".
    local book = ns.QuestDB and ns.QuestDB.BookForItem and ns.QuestDB.BookForItem(id)
    if book then
        local advice = ns.QuestDB.BookAdvice and ns.QuestDB.BookAdvice()
        return decide("KEEP", "a library book" .. (advice and (": " .. advice) or ""))
    end
    if classID == 12 then return decide("KEEP", "quest item") end
    if ns.Crates then
        local action, why = ns.Crates.Advice(name, quality, a)
        if action then return decide(action, why) end
        local crate = ns.Crates.FillsHeldCrate(name)
        if crate then return decide("KEEP", "fills your " .. crate) end
    end
    -- Lockboxes and things you open (clams, satchels): never the vendor.
    -- Locked: a rogue picks it for free loot, through the trade window's
    -- "Will not be traded" slot (it stays yours). Not the auction house: on
    -- Forever it won't take a locked box (in game, 2026-12-06: "why is it
    -- telling me to vendor a lockbox?", then "AH says I can't put it up").
    if classID == 15 then   -- (Miscellaneous: where lockboxes and clams are)
        local locked, opens, quest
        for _, line in ipairs((C.TooltipLines(a.link))) do
            if line == "Locked" then locked = true end
            if line:find("Right Click to Open", 1, true) then opens = true end
            if line:find("This Item Begins a Quest", 1, true) then quest = true end
        end
        -- (2026-12-06 sweep: these fell through to "Vendor" or "destroy it".)
        if quest then return decide("KEEP", "starts a quest: right-click it to read it") end
        if subclassID == 5 then return decide("KEEP", "a mount: keep it") end
        if subclassID == 2 then
            if a.ah and not item.bound and not item.notOwned then return decide("AH", "a companion pet: they sell well on the auction house (or keep it)") end
            return decide("KEEP", "a companion pet: keep it, or list it on the auction house")
        end
        if not locked and name and (name:find("Lockbox$") or name:find("Junkbox$") or name:find("Locked Chest$")) and not opens then locked = true end
        if locked then
            a.lockbox = true
            local holder = owner or ns.char
            if holder and holder.class == "ROGUE" then return decide("KEEP", "a lockbox: pick its lock (Pick Lock), then open it") end
            -- (Not mailed: players got Economy Holds after mailing lockboxes,
            -- Nov 2026. And whoever opens it gets the loot, since Forever's
            -- Nov 22 hotfix: the rogue picks it, you open it.)
            local how = "in the trade window's \"Will not be traded\" slot, then open it yourself (the loot goes to whoever opens it)"
            for key, ch in pairs(ns.db.chars or {}) do
                if ch ~= holder and ch.class == "ROGUE" then
                    return decide("KEEP", "a lockbox: your rogue " .. ns.CharLabel(ch, key) .. " can pick it, or any rogue " .. how)
                end
            end
            return decide("KEEP", "a lockbox: ask a rogue to pick its lock " .. how)
        end
        if opens and not item.notOwned then return decide("KEEP", "open it: right-click it in your bags") end
    end
    -- Tabards: never sold. Your guild's (Guild Tabard) or a faction's you're
    -- with; a vendor pays next to nothing (2026-12-06: the guild tabard was
    -- suggested for the vendor).
    if equipLoc == "INVTYPE_TABARD" or id == 5976 then
        return decide("KEEP", (id == 5976 or name == "Guild Tabard") and "your guild's tabard" or "a tabard: wear it to show who you're with")
    end
    if quality == 0 then return decide("VENDOR", "junk") end
    -- Bags: bigger than one you're carrying (or a free bag slot)? Equip it.
    -- Otherwise an unbound bag usually sells for more on the auction house.
    if classID == 1 and (subclassID or 0) == 0 then
        local slots = DS.BagSlots(a.link)
        local smallest, free = DS.SmallestEquippedBag()
        if slots and not owner and (free or (smallest and slots > smallest)) then
            return decide("KEEP", free and ("a " .. slots .. "-slot bag: equip it in your empty bag slot")
                or ("a " .. slots .. "-slot bag, bigger than your " .. smallest .. "-slot one: equip it"))
        end
        if not item.bound then
            if a.ah and a.ah > a.vendor then return decide("AH", "bags sell well on the auction house") end
            if not a.ah then return decide("AH", "no price yet, but bags usually sell for more on the auction house than at a vendor") end
        end
    end
    local keep, spare = DS.KeepReason(name, classID, subclassID, reqLevel, id)
    if keep then
        if spare then
            a.spare = true
            if a.vendor > 0 then keep = keep .. " (a vendor pays " .. ns.Money(a.vendor) .. ")" end
        end
        return decide("KEEP", keep)
    end

    local isGear = equipLoc and equipLoc ~= "" and (classID == 2 or classID == 4)
    -- (Upgrades are this character's: another character's gear isn't compared
    -- with what you wear. That read two tooltips per item for nothing.)
    if isGear and ns.Gear and not owner then
        local cmp = ns.Gear.Compare(a.link)
        a.cmp = cmp
        if cmp and cmp.note == "equipped" and not owner then return decide("KEEP", "equipped") end
        -- Still loading its details (or what you wear there): keep it for now,
        -- never advise selling what may be an upgrade. Not cached.
        if cmp and cmp.partial and not owner and (cmp.delta or 0) > 0.5 then
            a.loading = true
            return decide("KEEP", "checking whether it's an upgrade...")
        end
        -- (Other characters' items aren't checked: upgrades are this character's.)
        if not owner and ns.Gear.IsUpgrade(cmp) then
            local when = cmp.note and (" (" .. cmp.note .. ")") or ""
            return decide("KEEP", (cmp.pct and ("upgrade " .. ns.Gear.UpText(cmp)) or "an upgrade") .. when)
        end
        -- Not for you, but tradeable: one of your other characters may wear
        -- it. (Your own bags only; not loot or auctions you're looking at.)
        local up = not owner and not item.bound and not item.notOwned and ns.Gear.AltUpgrade and ns.Gear.AltUpgrade(a.link)
        if up then
            a.mailGear = up
            local size = ns.Gear.SizeWord(up)
            local slot = (ns.Gear.SlotLabel(up.slot, a.link) or "gear"):lower()
            local what = (size and ("a " .. size:lower() .. " upgrade") or "an upgrade") .. " for their " .. slot
            return decide("KEEP", "mail it to " .. up.label .. ": " .. what .. (up.req and (" at level " .. up.req) or ""))
        end
    end
    -- Moonsilver Blade (Paladin quest chain): weaker than most two-handers,
    -- but its light only hits "certain enchanted targets", likely a later step.
    -- (After the gear check, so "equipped" and "upgrade" still show.)
    if id == 268484 then return decide("KEEP", "Paladin quest blade: may be needed later in the chain; sell it once the chain is done") end
    if ns.Professions.IsReagent(id) then return decide("KEEP", "used by your recipes") end
    -- A class spell's reagent (Light Feather for a priest's Levitate): keep
    -- it on that class, or mail it to an alt who is one. (In game,
    -- 2026-12-05: the Almanac said to sell a priest's Light Feathers.)
    -- Ammo: a hunter's arrows or bullets are kept (2026-12-06 sweep: they
    -- said "Vendor"). Anyone else's can go.
    if classID == 6 then
        local holder = owner or ns.char
        if holder and holder.class == "HUNTER" then return decide("KEEP", "ammo for your ranged weapon") end
    end
    local cr = DS.CLASS_REAGENTS[id]
    if cr then
        -- (The character holding it: another character's bags are theirs.)
        local holder = owner or ns.char
        local mine = holder and cr[holder.class]
        if mine then return decide("KEEP", "reagent for " .. (owner and "their " or "your ") .. mine) end
        for key, ch in pairs(ns.db.chars or {}) do
            if ch ~= holder and cr[ch.class] then
                return decide("KEEP", "reagent for " .. cr[ch.class] .. ": mail it to " .. ns.CharLabel(ch, key))
            end
        end
    end
    local alt = ns.Professions.AltReagentOf and ns.Professions.AltReagentOf(id)
    -- (Short: "mail to Peaches Inacastle". Audit, 2026-12-06.)
    if alt then return decide("KEEP", "mail to " .. alt:gsub(" %(.-%)$", "") .. ": they use it") end

    -- Mage comprehension scrolls (Forever: "Scroll: STHENIC LUNATE" style,
    -- the word in capitals). Mages use them; a vendor pays almost nothing.
    if name and name:match("^Scroll: [%u%s']+$") then
        local mage
        for key, ch in pairs(ns.db.chars or {}) do
            if ch.class == "MAGE" then mage = ns.CharLabel(ch, key) break end
        end
        if ns.char and ns.char.class == "MAGE" then return decide("KEEP", "a comprehension scroll for you to learn") end
        if mage then return decide("KEEP", "a mage comprehension scroll: mail it to " .. mage) end
        if a.ah and not item.bound then return decide("AH", "a mage comprehension scroll: mages buy these") end
        return decide("KEEP", "a mage comprehension scroll: give it to a guild mage, or list it on the auction house")
    end

    -- Pick the best paying option. Listing on the AH has to be worth the
    -- trip: it must beat the next best option by at least ahMinGain.
    local best, bestVal = "VENDOR", a.vendor
    -- Disenchanting means selling the materials, which pays the AH cut too.
    local deNet = a.de and a.de * (1 - s.ahCutPct / 100)
    if a.canDE and deNet and deNet > bestVal then best, bestVal = "DE", deNet end
    -- Only suggest the auction house when it's likely to sell: plain
    -- (white or gray) gear almost never does, and an item with just a couple
    -- of auctions up, seen on one day, probably isn't moving.
    local unlikely
    if a.ah then
        if (quality or 0) <= 1 and (classID == 2 or classID == 4) then
            unlikely = "plain gear rarely sells on the auction house"
        else
            local listings, days = P.Demand(id)
            if listings and listings < 3 and (days or 0) < 2 then
                unlikely = string.format("only %d on the auction house, so it may not sell", listings)
            end
        end
    end
    a.ahUnlikely = unlikely
    -- Recipes: never the vendor. You learn it, an alt of yours gets it (both
    -- kept above), it goes on the auction house, or it waits in the guild
    -- bank for a guildmate. (Their ingredients aren't included: a vendor is
    -- fine when the AH pays little.) (The owner, 2026-12-05.)
    -- (Your own items only: not a vendor's or the auction house's.)
    if classID == 9 and not item.bound and not item.notOwned and not item.atVendor then
        a.recipe = true
        if a.ah and not unlikely then return decide("AH", "a recipe: crafters buy these on the auction house") end
        if not a.ah then return decide("KEEP", "a recipe with no AH price yet: list it, or put it in your guild bank for a guildmate") end
        return decide("KEEP", "a recipe that may not sell here: put it in your guild bank for a guildmate")
    end
    -- Worth the trip when it pays clearly more: by your minimum gain, or (for
    -- cheap things) at least three times as much and 2s more.
    if a.ah and not unlikely and (a.ah >= bestVal + s.ahMinGain or (a.ah >= bestVal * 3 and a.ah >= bestVal + 200)) then
        best, bestVal = "AH", a.ah
    end

    if best == "VENDOR" and a.vendor == 0 and not a.ah and not a.de then
        -- Nothing will buy it: say what it's for, if anything.
        local usable
        for _, line in ipairs((C.TooltipLines(a.link))) do
            if line:find("^Use:") then usable = true break end
        end
        return decide("KEEP", usable and "has a Use effect; vendors won't buy it" or "vendors won't buy it; keep it or destroy it")
    end
    -- You don't enchant but another of your characters does: mail it to them
    -- when the materials pay clearly more (the Money page's rule).
    if a.de and not a.canDE and not item.bound and not item.notOwned then
        local alt = DS.AltEnchanter(owner)
        -- (Materials are sold on the AH too: compare after its cut.)
        if alt and alt.rank >= (a.deSkill or 999) and deNet > math.max(a.ah or 0, a.vendor) + (s.ahMinGain or 1000) / 2 then
            a.mailTo = alt.label
            return decide("KEEP", "mail it to " .. alt.label .. " to disenchant (~" .. ns.Money(deNet) .. " after AH fees)")
        end
    end
    local reason
    if best == "VENDOR" and not market and not item.bound then reason = "no AH price yet" end
    if unlikely and best ~= "AH" then reason = (reason and reason .. "; " or "") .. unlikely end
    -- The auction house pays a little more, but not enough to be worth listing.
    if best == "VENDOR" and a.ah and not unlikely and a.ah > a.vendor then
        reason = (reason and reason .. "; " or "") .. "the auction house only adds ~" .. ns.Money(a.ah - a.vendor) .. " after fees"
    end
    if a.de and not a.canDE and deNet > bestVal and not item.bound then
        local alt = DS.AltEnchanter(owner)
        local t
        if not alt then
            t = "you don't enchant (an enchanter could get ~" .. ns.Money(a.de) .. ")"
        elseif alt.rank < (a.deSkill or 0) then
            t = "disenchanting gets ~" .. ns.Money(a.de) .. " but " .. alt.label .. " needs " .. a.deSkill .. " Enchanting"
        else
            t = "disenchanting by " .. alt.label .. " gets only a little more (~" .. ns.Money(a.de) .. ")"
        end
        reason = (reason and reason .. "; " or "") .. t
    end
    -- An effect the score can't value: say so before anyone sells it.
    if a.cmp and a.cmp.effect and best ~= "KEEP" then
        reason = (reason and reason .. "; " or "") .. "it has an effect the Almanac can't value (" .. a.cmp.effect .. "): check it first"
    end
    -- Say why the vendor wins when nothing else explains it (a blue going to
    -- the vendor looks wrong without a reason).
    if best == "VENDOR" and not reason then
        local bits = {}
        if item.bound then bits[#bits + 1] = "soulbound, so not for the auction house" end
        if a.de and a.canDE then bits[#bits + 1] = "pays more than disenchanting (~" .. ns.Money(a.de) .. ")" end
        if #bits > 0 then reason = table.concat(bits, "; ") end
    end
    return decide(best, reason)
end

function DS.Describe(a)
    local parts = { "Vendor " .. ns.Money(a.vendor) }
    if a.market then
        parts[#parts + 1] = "AH " .. (a.ah and ("~" .. ns.Money(a.ah) .. " net") or "bound") .. " (" .. a.ahSource .. ")"
    end
    if a.de then
        parts[#parts + 1] = "DE ~" .. ns.Money(a.de) .. (a.dePartial and "?" or "") ..
            (a.canDE and "" or ns.Disposition.NeedsText(a))
    end
    local line = table.concat(parts, " | ")
    if a.action then
        line = line .. "  ->  " .. DS.Labels[a.action] .. (a.reason and (" (" .. a.reason .. ")") or "")
    end
    return line
end

-- Evaluate everything in your bags. Returns list, totals by action.
-- Stacks of the same item are one row (5 + 2 carcasses = 7); spots: the
-- bag slots it's in ({ bag, slot }).
local function mergedBags()
    local merged, byLink = {}, {}
    for _, item in ipairs(ns.char and ns.char.bags or {}) do
        local key = item.link or item.id
        local m = key and byLink[key]
        if m and not item.bound == not m.bound then
            m.count = (m.count or 1) + (item.count or 1)
        else
            m = {}
            for k, v in pairs(item) do m[k] = v end
            m.spots = {}
            merged[#merged + 1] = m
            if key then byLink[key] = m end
        end
        if item.bag and item.slot then m.spots[#m.spots + 1] = { bag = item.bag, slot = item.slot } end
    end
    return merged
end
function DS.EvaluateBags()
    local list, totals = {}, { KEEP = 0, VENDOR = 0, AH = 0, DE = 0 }
    local merged = mergedBags()
    for _, item in ipairs(merged) do
        local a = DS.Evaluate(item)
        if a then
            list[#list + 1] = a
            local v = (a.action == "AH" and a.ah) or (a.action == "DE" and a.de) or (a.action == "VENDOR" and a.vendor) or 0
            totals[a.action] = totals[a.action] + v
        end
    end
    local order = { AH = 1, DE = 2, VENDOR = 3, KEEP = 4 }
    table.sort(list, function(x, y)
        if order[x.action] ~= order[y.action] then return order[x.action] < order[y.action] end
        return (x.ah or x.de or x.vendor or 0) > (y.ah or y.de or y.vendor or 0)
    end)
    return list, totals
end

-- Bags full: what to drop first. Everything the advice doesn't say to keep,
-- cheapest per bag slot first: what you'd get for it (auction, disenchant or
-- vendor, whichever the advice picks) divided by the slots it takes.
-- Returns a list of { a = the advice, id, worth, perSlot, spots }.
function DS.MakeRoom()
    local out = {}
    for _, item in ipairs(mergedBags()) do
        local a = DS.Evaluate(item)
        -- (Plus low-level consumables: kept to use up, but fine to drop.)
        if a and (a.action ~= "KEEP" or a.spare) and not a.loading and #item.spots > 0 then
            local worth = (a.action == "AH" and a.ah) or (a.action == "DE" and a.de) or a.vendor or 0
            out[#out + 1] = { a = a, id = item.id, worth = worth, perSlot = worth / #item.spots, spots = item.spots }
        end
    end
    table.sort(out, function(x, y)
        if x.perSlot ~= y.perSlot then return x.perSlot < y.perSlot end
        if (x.a.quality or 0) ~= (y.a.quality or 0) then return (x.a.quality or 0) < (y.a.quality or 0) end
        return tostring(x.a.link) < tostring(y.a.link)
    end)
    return out
end

ns:Command("bags", "advice for every item in your bags: vendor, disenchant or auction", function()
    local list, totals = DS.EvaluateBags()
    for _, a in ipairs(list) do
        if a.action ~= "KEEP" then print("  " .. a.link .. (a.count > 1 and (" x" .. a.count) or "") .. "  " .. DS.Describe(a)) end
    end
    ns:Print(string.format("auction ~%s, disenchant ~%s, vendor %s.",
        ns.Money(totals.AH), ns.Money(totals.DE), ns.Money(totals.VENDOR)))
end)
