-- Research: where to get an upgrade for each gear slot. Sources:
--   * dungeons: the in-game dungeon journal (when the client has one) plus
--     every equippable item seen dropping in a dungeon you were in
--   * crafting: recipes your characters know or can still learn, with where
--     the pattern comes from and what it costs on the AH
--   * auction house: items seen in price scans
-- For each slot the best item from each source is kept, so you can compare.
local _, ns = ...
local C, D = ns.C, ns.Data
local R = {}
ns.Research = R

local KINDS = { "quest", "dungeon", "ah", "craft" }
R.KindLabel = { quest = "|cffffff00Quest|r", dungeon = "|cffff8040Dungeon|r", ah = "|cffffd700Auction house|r", craft = "|cff40c0ffCraft|r" }

----------------------------------------------------------------------
-- Dungeon data
----------------------------------------------------------------------
-- Every dungeon and raid with Forever level ranges, from (best first):
--   1. the game's dungeon finder, when this client has one
--   2. AtlasLoot Forever (read in R.ScanAtlasLoot)
--   3. Forever's new dungeons (Data.lua ForeverDungeons)
-- Each: { name, enter, lo, hi, raid, faction, source }
local function norm(name)
    return (name or ""):lower():gsub("^the ", ""):gsub("[^%a]", "")
end
local dungeonCache, dungeonAtlas
local function gameDungeons(add)
    if not (GetLFDChoiceOrder and GetLFGDungeonInfo) then return end
    local ok, ids = pcall(function()
        local t = {}
        local r = GetLFDChoiceOrder(t)
        return type(r) == "table" and r or t
    end)
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.lfg = { ok = ok, n = ok and #ids or 0 }
    if not ok then return end
    for _, id in ipairs(ids) do
        local name, _, _, minL, maxL, _, minRec, maxRec = GetLFGDungeonInfo(id)
        if name and minL and minL > 0 and minL <= 60 then
            local lo = (minRec and minRec > 0) and minRec or minL
            local hi = (maxRec and maxRec > 0) and maxRec or maxL or lo
            add({ name = name, enter = minL, lo = lo, hi = math.min(hi, 60), source = "game" })
        end
    end
end
function R.Dungeons()
    if dungeonCache and dungeonAtlas == R.atlasDungeons then return dungeonCache end
    local list, seen = {}, {}
    local function add(d)
        local k = norm(d.name)
        if k == "" or seen[k] then return end
        seen[k] = true
        d.faction = d.faction or D.DungeonFaction[d.name]
        list[#list + 1] = d
    end
    pcall(gameDungeons, add)
    for _, d in ipairs(R.atlasDungeons or {}) do add(d) end
    for _, d in ipairs(D.ForeverDungeons) do
        add({ name = d.name, enter = d.enter, lo = d.lo, hi = d.hi, raid = d.raid, source = "forever" })
    end
    table.sort(list, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        return a.name < b.name
    end)
    dungeonCache, dungeonAtlas = list, R.atlasDungeons
    return list
end

local function dungeonLevels(name)
    if not name then return end
    local k = norm(name)
    for _, d in ipairs(R.Dungeons()) do
        local dk = norm(d.name)
        if k == dk or (#k > 4 and #dk > 4 and (k:find(dk, 1, true) or dk:find(k, 1, true))) then return d.lo, d.hi end
    end
end

-- Is this the name of a dungeon or raid we know?
local isDungeonCache = {}
function R.IsDungeon(name)
    if not name then return false end
    local v = isDungeonCache[name]
    if v == nil then
        -- The name, or a part of one ("Scarlet Monastery - Graveyard"), but
        -- not a zone that's only part of a dungeon's name ("Wetlands" is not
        -- "Excavation Site: Wetlands").
        local k = norm(name)
        v = false
        for _, d in ipairs(R.Dungeons()) do
            local dk = norm(d.name)
            if dk ~= "" and (k == dk or (#dk > 4 and k:find(dk, 1, true) == 1)) then v = true break end
        end
        -- Only remember "yes", and "no" once the dungeon list is filled in.
        if v or #R.Dungeons() > 0 then isDungeonCache[name] = v end
    end
    return v
end

function R.HasJournal()
    return EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex and EJ_SelectInstance and EJ_GetNumLoot
        and C_EncounterJournal and C_EncounterJournal.GetLootInfoByIndex and true or false
end

-- Dungeon journal loot, saved per class: ns.db.journal = { v = 2, [classID] =
-- { t, build, loot, instances } }. Read once per class and kept until the
-- game's build changes (loot doesn't change otherwise).
local JOURNAL_VERSION = 2
local function gameBuild()
    return GetBuildInfo and tostring((select(4, GetBuildInfo()))) or "?"
end
local function journalStore()
    local j = ns.db.journal
    if type(j) ~= "table" or j.v ~= JOURNAL_VERSION then
        local old = type(j) == "table" and j or {}
        j = { v = JOURNAL_VERSION }
        -- Before: one class only, read again every 7 days. It moves into its
        -- class's slot (counted as this build's if it was still fresh).
        if type(old.loot) == "table" and type(old.class) == "number" then
            local fresh = type(old.t) == "number" and time() - old.t < 7 * 86400
            j[old.class] = { t = old.t, loot = old.loot, instances = old.instances, build = fresh and gameBuild() or nil }
        end
        ns.db.journal = j
    end
    return j
end
R.JournalStore = journalStore
ns:Listen("READY", function() journalStore() end)   -- (moves an old save over at login)
-- This class's journal loot (a list of { id, instance, boss }), or nil.
local function journalLoot()
    local e = journalStore()[select(3, UnitClass("player"))]
    return type(e) == "table" and type(e.loot) == "table" and e.loot or nil
end

-- Reads every dungeon's loot for your class into ns.db.journal. Skipped
-- while the journal window is open so it doesn't change what you're viewing.
function R.ScanJournal()
    if not R.HasJournal() or InCombatLockdown() then return false end
    if EncounterJournal and EncounterJournal:IsShown() then return false end
    local classID = select(3, UnitClass("player"))
    local loot, instances = {}, 0
    for tier = 1, EJ_GetNumTiers() do
        EJ_SelectTier(tier)
        local i = 1
        while true do
            local instanceID, name = EJ_GetInstanceByIndex(i, false)
            if not instanceID then break end
            EJ_SelectInstance(instanceID)
            if EJ_SetLootFilter then EJ_SetLootFilter(classID, 0) end
            if C_EncounterJournal.ResetSlotFilter then C_EncounterJournal.ResetSlotFilter() end
            for j = 1, EJ_GetNumLoot() do
                local info = C_EncounterJournal.GetLootInfoByIndex(j)
                if info and info.itemID then
                    local boss = info.encounterID and EJ_GetEncounterInfo and EJ_GetEncounterInfo(info.encounterID)
                    loot[#loot + 1] = { id = info.itemID, instance = name, boss = boss }
                end
            end
            instances = instances + 1
            i = i + 1
        end
    end
    -- (Found nothing, e.g. the journal hadn't loaded yet: keep what we had.)
    local old = journalStore()[classID]
    if #loot == 0 and type(old) == "table" and type(old.loot) == "table" and #old.loot > 0 then return true end
    journalStore()[classID] = { t = time(), build = gameBuild(), loot = loot, instances = instances }
    return true
end

----------------------------------------------------------------------
-- AtlasLoot Classic Forever (optional). Its dungeon module holds every
-- dungeon and raid with bosses, items, Forever level ranges and drop rates.
-- Read into memory once per session; only the pattern-drop index (pattern
-- name hash -> item ID) is saved, see R.PatternDrop.
----------------------------------------------------------------------
local AL_MODULE = "AtlasLootClassic_DungeonsAndRaids"
R.atlas = nil       -- list of { id, instance, boss, lo, hi, rate, raid }
R.atlasByItem = {}  -- itemID -> first entry
R.atlasStatus = "not installed"

local function cleanName(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return strtrim(s)
end

function R.HasAtlasLoot()
    return _G.AtlasLoot ~= nil and _G.AtlasLoot.ItemDB ~= nil
end

-- Raids (AtlasLoot's module keys don't say so): not somewhere to go before the level cap.
local RAIDS = { ["Molten Core"] = true, ["Onyxia's Lair"] = true, ["Blackwing Lair"] = true, ["Zul'Gurub"] = true,
                ["Ruins of Ahn'Qiraj"] = true, ["Temple of Ahn'Qiraj"] = true, ["Naxxramas"] = true,
                ["Ahn'Qiraj"] = true, ["Upper Blackrock Spire"] = false }

function R.ScanAtlasLoot()
    if R.atlas then return true end
    if not R.HasAtlasLoot() then R.atlasStatus = "not installed" return false end
    if InCombatLockdown() then return false end
    if not C.IsAddOnLoaded(AL_MODULE) then
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        if load then pcall(load, AL_MODULE) end
        if not C.IsAddOnLoaded(AL_MODULE) then
            R.atlasStatus = "its Dungeons and Raids module is disabled"
            return false
        end
    end
    local AL = _G.AtlasLoot
    local db = AL.ItemDB:Get(AL_MODULE)
    if type(db) ~= "table" then R.atlasStatus = "no dungeon data found" return false end
    local Droprate = AL.Data and AL.Data.Droprate
    local list, byItem, dungeons = {}, {}, {}
    for key, content in pairs(db) do
        if type(key) == "string" and type(content) == "table" and type(content.items) == "table" then
            local instance = cleanName(content.name) or key
            local lr = type(content.LevelRange) == "table" and content.LevelRange or nil
            local lo, hi = lr and (lr[2] or lr[1]), lr and (lr[3] or lr[2])
            local raid = key:find("Raid") ~= nil or RAIDS[instance] == true
            if lo then dungeons[#dungeons + 1] = { name = instance, enter = lr[1], lo = lo, hi = hi, raid = raid, source = "atlasloot" } end
            for _, boss in ipairs(content.items) do
                if type(boss) == "table" then
                    local npc = boss.npcID
                    if type(npc) == "table" then npc = npc[1] end
                    local bossName = cleanName(boss.name)
                    -- A rare spawn may not be there when you go: say so.
                    if bossName and boss.specialType == "rare" then bossName = bossName .. " (rare spawn)" end
                    local seen = {}
                    for dk, entries in pairs(boss) do
                        if type(dk) == "number" and type(entries) == "table" then
                            for _, e in ipairs(entries) do
                                local id = type(e) == "table" and e[2]
                                if type(id) == "number" and id > 0 and not seen[id] then
                                    seen[id] = true
                                    local rate = Droprate and npc and Droprate:GetData(npc, id) or nil
                                    local entry = { id = id, instance = instance, boss = bossName, lo = lo, hi = hi,
                                                    rate = rate, raid = raid }
                                    list[#list + 1] = entry
                                    if not byItem[id] then byItem[id] = entry end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    R.atlas, R.atlasByItem, R.atlasDungeons = list, byItem, dungeons
    R.atlasStatus = #list > 0 and ("" .. #list .. " drops") or "no drops found"
    -- Pattern drops are known now ("drops in ..." for recipes to get); told a
    -- moment later, as this can run in the middle of drawing a page.
    if #list > 0 then
        ns:Debounce("atlas-patterns", 0.1, function()
            ns:Fire("PATTERN_SOURCES_READY")
            if ns.RefreshUI then ns.RefreshUI("QUESTDB") end
        end)
    end
    return #list > 0
end

-- Where a pattern for this recipe drops, from AtlasLoot ("Pattern: X" items).
-- Building the index needs every pattern's name, which loads slowly, so
-- once complete it's saved (ns.db.patternDrops: recipe name hash -> pattern
-- item ID, keyed by AtlasLoot's version and drop count) and later sessions
-- answer from it without loading any names.
local PATTERN_DROPS_VERSION = 1
local patternIndex, savedDrops
local function dropsKey() return ns.AddOnVersion("AtlasLootClassic") .. ":" .. #(R.atlas or {}) end
local function savedDropMap()
    if savedDrops then return savedDrops end
    local t = ns.db.patternDrops
    if type(t) == "table" and t.v == PATTERN_DROPS_VERSION and t.key == dropsKey() and type(t.map) == "string" then
        savedDrops = ns.UnpackMap(t.map)
    else
        savedDrops = false
    end
    return savedDrops
end
local function saveDropIndex(index)
    local map = {}
    for short, e in pairs(index) do
        if type(e) == "table" and e.id then map[ns.Hash36(short)] = ns.B36(e.id) end
    end
    local t = ns.SavedCache("patternDrops", PATTERN_DROPS_VERSION, dropsKey())
    t.map = ns.PackMap(map)
    t.t = time()
    savedDrops = map
end
function R.PatternDrop(recipeName)
    if not recipeName or not R.atlas then return end
    local key = recipeName:lower()
    if not patternIndex then
        local saved = savedDropMap()
        if saved then
            local id = saved[ns.Hash36(key)]
            id = id and tonumber(id, 36)
            local e = id and R.atlasByItem[id]
            if not e then return end
            -- (Checked against the pattern's name when it's loaded.)
            local name = C.GetItemInfo(id)
            local short = name and name:match("^[^:]+: (.+)$")
            if short and short:lower() ~= key then return end
            return e
        end
        patternIndex = {}
        local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        for _, e in ipairs(R.atlas) do
            local classID = instant and select(6, instant(e.id))
            if classID == 9 then
                local name = C.GetItemInfo(e.id)
                if name then
                    local short = name:match("^[^:]+: (.+)$")
                    if short then patternIndex[short:lower()] = e end
                else
                    C.RequestLoad(e.id)
                    patternIndex.__incomplete = true
                end
            end
        end
        if not patternIndex.__incomplete then saveDropIndex(patternIndex) end
    end
    return patternIndex[key]
end
-- Pattern names still loading: rebuild the pattern index once they've arrived.
ns:On("GET_ITEM_INFO_RECEIVED", function()
    if patternIndex and patternIndex.__incomplete then
        ns:Debounce("pattern-index", 3, function() patternIndex = nil end)
    end
end)

function R.FormatRate(rate)
    if not rate then return nil end
    if rate >= 10 then return string.format("%.0f%%", rate) end
    return string.format("%.1f%%", rate)
end

local journalTried = false
local function ensureJournal()
    if not R.atlas then pcall(R.ScanAtlasLoot) end
    if journalTried then return end
    journalTried = true
    -- Read once per class and game build. (Instances but no loot: the
    -- journal hadn't loaded yet, so it's read again next session.)
    local e = journalStore()[select(3, UnitClass("player"))]
    if type(e) == "table" and type(e.loot) == "table" and e.build == gameBuild()
        and (#e.loot > 0 or (tonumber(e.instances) or 0) == 0) then return end
    pcall(R.ScanJournal)
end

-- Remember equippable items that drop in dungeons (yours or your group's).
local function rememberDrop(link, who)
    local id = C.ItemID(link)
    if not id then return end
    local classID = select(12, C.GetItemInfo(id))
    if classID and classID ~= 2 and classID ~= 4 then return end  -- gear only
    local inInstance, kind = IsInInstance()
    if not inInstance or (kind ~= "party" and kind ~= "raid") then return end
    local instance = GetInstanceInfo()
    ns.db.seenLoot = ns.db.seenLoot or {}
    local rec = ns.db.seenLoot[id]
    if not rec then rec = { instance = instance, n = 0 } ns.db.seenLoot[id] = rec end
    rec.n = rec.n + 1
    rec.t = time()
    if who then rec.boss = who end
end

local countedCorpses = {}
ns:On("LOOT_READY", function()
    if not GetNumLootItems then return end
    local who = UnitExists("target") and UnitIsDead("target") and ns.Readable(UnitName("target")) or nil
    -- Count each looted corpse once, to work out drop rates from what you see.
    -- (In instances WoW may hide the name and GUID; then we skip counting.)
    local guid = who and ns.Readable(UnitGUID("target"))
    local inInstance = IsInInstance()
    if guid and inInstance and not countedCorpses[guid] then
        countedCorpses[guid] = true
        ns.db.seenKills = ns.db.seenKills or {}
        ns.db.seenKills[who] = (ns.db.seenKills[who] or 0) + 1
    end
    for i = 1, GetNumLootItems() do
        local link = GetLootSlotLink(i)
        if link then rememberDrop(link, who) end
    end
end)
ns:On("CHAT_MSG_LOOT", function(_, msg)
    for link in (msg or ""):gmatch("|Hitem:[^|]+|h") do rememberDrop(link) end
end)

-- Loot memory: forget drops not seen for 90 days, and kill counts for mobs
-- that never dropped gear we remembered (trash).
ns:Listen("READY", function()
    local cutoff, bosses = time() - 90 * 86400, {}
    for id, rec in pairs(ns.db.seenLoot or {}) do
        if (rec.t or 0) < cutoff then ns.db.seenLoot[id] = nil
        elseif rec.boss then bosses[rec.boss] = true end
    end
    for name in pairs(ns.db.seenKills or {}) do
        if not bosses[name] then ns.db.seenKills[name] = nil end
    end
end)

----------------------------------------------------------------------
-- Candidate index: slot -> itemID -> { sources }
----------------------------------------------------------------------
local index
local savedShown = false   -- R.memo is the last answer saved at logout (see below)
local trySaved             -- shows the saved answer when it still fits (below)
local refresh   -- marks the research out of date (defined below)
local kick      -- starts the background rebuild if it's out of date (below)
local waiting = 0
-- How many items' details are still loading (the gear lists settle once this is 0).
function R.Waiting() return waiting end
-- For showing: only counts down while a check is running (each rebuild
-- recounts, and items still loading their text came and went, so the raw
-- number jumped up and down). Starts over once the answer has settled.
local shownWaiting
function R.WaitingShown()
    if R.Settled and R.Settled() then shownWaiting = nil return waiting end
    if waiting > 0 then shownWaiting = math.min(shownWaiting or waiting, waiting) end
    return shownWaiting or waiting
end
-- Items we asked the game to load, and how many index builds have waited on
-- each. Items that never load (bad IDs) are given up on after 3 tries.
local pending = {}

local instantInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function slotsFor(itemID)
    -- Not something you wear (a potion from a recipe, a bag): skipped without
    -- loading it. (The game knows this at once.)
    if instantInfo then
        local _, _, _, loc = instantInfo(itemID)
        if loc ~= nil and not D.EquipSlots[loc] then return end
    end
    local _, _, _, _, _, _, _, _, equipLoc = C.GetItemInfo(itemID)
    if equipLoc == nil then
        local tries = (pending[itemID] or 0) + 1
        if tries <= 3 then
            pending[itemID] = tries
            if waiting < 1500 then C.RequestLoad(itemID) end  -- load in batches
            waiting = waiting + 1
        end
        return
    end
    return D.EquipSlots[equipLoc]
end

local function add(bySlot, itemID, source)
    local slots = slotsFor(itemID)
    if not slots then return end
    for _, slot in ipairs(slots) do
        bySlot[slot] = bySlot[slot] or {}
        local e = bySlot[slot][itemID]
        if not e then e = { id = itemID, sources = {} } bySlot[slot][itemID] = e end
        table.insert(e.sources, source)
    end
end

R.Counts = { quest = 0, dungeon = 0, ah = 0, craft = 0 }
R.memo = {}

-- Rebuilding is done in the background (a few ms a frame) when something
-- changes; until it's done the last answer is used. breathe() hands the
-- frame back when the slice is used up (only inside the background worker).
local sliceEnd = math.huge
local function breathe()
    if ns.Now() > sliceEnd and coroutine.running() then coroutine.yield() end
end

-- Only candidates near your level are looked at, judged by what's known
-- without loading the item: a dungeon's level range, a quest's level, an
-- item's level when the game has it. (Everything AtlasLoot lists is ~3800
-- items; loading them all made the first answer take a minute.) The band
-- covers what the pages show: now, Coming soon (4-6 levels ahead), and the
-- plan's dungeons "soon" (up to 8 levels ahead). It moves when you level.
local BAND_BELOW, BAND_ABOVE = 10, 8
R.Band = { below = BAND_BELOW, above = BAND_ABOVE }
local function dungeonInBand(lo, hi, raid, level)
    if lo and lo > level + BAND_ABOVE then return false end
    if hi and hi < level - BAND_BELOW then return false end
    -- Raids aren't somewhere to go before level 55 (see R.Reachable).
    if raid and level < 55 then return false end
    return true
end
R.DungeonInBand = dungeonInBand
local function buildIndex()
    waiting = 0
    local counts = { quest = 0, dungeon = 0, ah = 0, craft = 0 }
    local bySlot = {}
    local level = UnitLevel("player")
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for _, q in ipairs(ns.Quests and ns.Quests.RewardItems() or {}) do
        if q.id then
            -- QuestieDB knows the quest's level and whether it's done in a dungeon.
            local info
            if q.questID and ns.QuestDB and ns.QuestDB.Info and _G.LibQuestieDB then
                local ok, i = pcall(ns.QuestDB.Info, q.questID)
                info = ok and i or nil
            end
            local kind, size, where = ns.Quests.GroupInfo(q.questID, q.zone, q.group)
            add(bySlot, q.id, { kind = "quest", quest = q.title or q.quest, choice = q.choice, complete = q.complete,
                                 group = size or q.group, questID = q.questID, qlevel = q.level or (info and info.level),
                                 dungeon = (kind == "dungeon") and (where or "a dungeon") or nil, raid = kind == "raid" or nil })
            counts.quest = counts.quest + 1
        end
    end
    -- Quests you haven't picked up yet (QuestieDB).
    for _, rw in ipairs(ns.QuestDB and ns.QuestDB.rewards or {}) do
        local ok, info = pcall(ns.QuestDB.Info, rw.quest)
        local ql = ok and info and tonumber(info.level)
        if ok and info and not info.inLog and not (ql and (ql < level - BAND_BELOW or ql > level + BAND_ABOVE)) then
            add(bySlot, rw.item, { kind = "quest", quest = info.name, questID = rw.quest, pickup = true, starter = info.starter,
                                   zone = info.zone, needs = info.needs, qlevel = info.level, req = info.req,
                                   dungeon = (function() local k, _, w = ns.Quests.GroupInfo(rw.quest) return k == "dungeon" and (w or "a dungeon") or nil end)(),
                                   raid = info.raid })
            counts.quest = counts.quest + 1
        end
    end
    -- AtlasLoot lists faction quests as "Quest Name (Alliance Quest)": skip the other side's.
    local myFaction = UnitFactionGroup("player")
    for _, e in ipairs(R.atlas or {}) do
        local side = e.boss and e.boss:match("%((%a+) Quest%)")
        -- Dungeons deep in the other faction's land (The Deadmines for Horde).
        local home = D.DungeonFaction[e.instance]
        if home and myFaction and home ~= myFaction then side = home end
        -- (AtlasLoot gives every dungeon a range: one without is a raid or world boss.)
        if not (side and myFaction and (side == "Alliance" or side == "Horde") and side ~= myFaction)
            and dungeonInBand(e.lo, e.hi, e.raid or not e.lo, level) then
            add(bySlot, e.id, { kind = "dungeon", instance = e.instance, boss = e.boss, lo = e.lo, hi = e.hi, rate = e.rate,
                                raid = e.raid, atlas = true })
            counts.dungeon = counts.dungeon + 1
        end
    end
    -- Forever's new dungeons (not loaded by AtlasLoot; see Data.lua).
    for _, d in ipairs(D.ForeverDungeons) do
        for _, b in ipairs(dungeonInBand(d.lo, d.hi, d.raid, level) and d.loot or {}) do
            for _, id in ipairs(b[2]) do
                if not R.atlasByItem[id] then
                    add(bySlot, id, { kind = "dungeon", instance = d.name, boss = b[1], lo = d.lo, hi = d.hi, raid = d.raid, atlas = true })
                    counts.dungeon = counts.dungeon + 1
                end
            end
        end
    end
    for _, l in ipairs(journalLoot() or {}) do
        local lo, hi
        if type(l) == "table" then lo, hi = dungeonLevels(l.instance) end
        if type(l) == "table" and type(l.id) == "number" and dungeonInBand(lo, hi, false, level) then
            add(bySlot, l.id, { kind = "dungeon", instance = l.instance, boss = l.boss, lo = lo, hi = hi })
            counts.dungeon = counts.dungeon + 1
        end
    end
    for id, rec in pairs(ns.db.seenLoot or {}) do
        local lo, hi = dungeonLevels(rec.instance)
        if dungeonInBand(lo, hi, false, level) then
        local kills = rec.boss and ns.db.seenKills and ns.db.seenKills[rec.boss]
        local observed = (kills and kills >= 3) and math.min(100, rec.n / kills * 100) or nil
        add(bySlot, id, { kind = "dungeon", instance = rec.instance, boss = rec.boss, lo = lo, hi = hi, seen = rec.n,
                          rate = observed, observed = observed ~= nil, kills = kills })
        counts.dungeon = counts.dungeon + 1
        end
    end
    for key, char in pairs(ns.db.chars) do
        for prof, rec in pairs(char.recipes or {}) do
            for name, r in pairs(rec.list or {}) do
                breathe()
                if r.item then
                    add(bySlot, r.item, { kind = "craft", prof = prof, recipe = name, learned = r.learned ~= false,
                                          source = r.source, who = ns.CharLabel(char, key), mine = (char == ns.char) })
                    counts.craft = counts.craft + 1
                end
            end
        end
    end
    for itemID in pairs(ns.db.prices) do
        breathe()
        -- Gear only (known without loading the item), and when its level is
        -- known, near yours.
        local classID = instant and select(6, instant(itemID))
        local reqLevel
        if classID == nil or classID == 2 or classID == 4 then
            local _, _, _, _, rl, _, _, _, _, _, _, cid = C.GetItemInfo(itemID)
            classID, reqLevel = cid or classID, rl
        end
        if (classID == nil or classID == 2 or classID == 4)
            and not (reqLevel and (reqLevel > level + 6 or reqLevel < level - 15)) then
            add(bySlot, itemID, { kind = "ah" })
            counts.ah = counts.ah + 1
        end
    end
    return bySlot, counts
end

-- Nothing built yet (just logged in): start building in the background and
-- answer "nothing yet" meanwhile, so the first page open doesn't freeze.
local EMPTY = {}
function R.BuildIndex()
    -- Something asked for research: bring it up to date in the background.
    if kick then kick() end
    if index then return index end
    return EMPTY
end
function R.Ready() return index ~= nil end
-- Settled: built, and not still waiting on lots of item details (which would
-- reshuffle the lists as they arrive, and leave most slots empty). Gives up
-- waiting after a minute: some items never load. Meanwhile the answer saved
-- last session is shown when it still fits (see trySaved).
local provisional, loadSince = false, nil
local LOADING = 20
local LOAD_GIVE_UP = 60
function R.Settled()
    if trySaved then trySaved() end
    return savedShown or (index ~= nil and not provisional)
end
-- True while the pages show the answer saved last session (only the best
-- find per slot; the full lists follow once the research has run).
function R.FromSaved()
    if trySaved then trySaved() end
    return savedShown
end

-- The easiest way to get a recipe, in a few words ("trainer",
-- "pattern sold by Gor'mak (The Barrens)", "pattern: world drop"), or nil.
function R.PatternWay(recipe, train)
    if train and train.fromTrainer then return "trainer" end
    local QD = ns.QuestDB
    -- Still reading QuestieDB's item names: say nothing yet rather than a
    -- second-best answer that changes a minute later.
    -- (Answers saved in an earlier session don't need the index.)
    if QD and QD.Has and QD.Has() and not QD.nameIndexReady and not (QD.PatternKnown and QD.PatternKnown(recipe)) then
        if QD.BuildNameIndex then QD.BuildNameIndex() end   -- (starts it; the page redraws when it's ready)
        return nil
    end
    local s = QD and QD.PatternSources and QD.PatternSources(recipe)
    if s then
        local v = s.vendors[1]
        if v and v.friendly then
            return "pattern sold by " .. v.name .. (v.zone and (" (" .. v.zone .. ")") or "")
                .. (s.favor and " for Merchant's Favor (from crate turn-ins)" or "")
        end
        if s.quests[1] then return "pattern from the quest " .. s.quests[1] end
    end
    local drop = R.PatternDrop(recipe)
    local home = drop and D.DungeonFaction[drop.instance]
    if drop and not (home and home ~= UnitFactionGroup("player")) then return "pattern drops in " .. drop.instance end
    if s and #s.drops > 0 then
        if #s.drops > 3 then
            -- A world drop is luck: where to try, and the auction house price.
            local where = QD.WorldDropWhere and QD.WorldDropWhere(s)
            local _, ahPrice = ns.Prices.PatternFor(recipe)
            return "pattern: world drop" .. (where and (", try " .. where) or "")
                .. (ahPrice and (", or AH ~" .. ns.Money(ahPrice)) or "")
        end
        local d = s.drops[1]
        return "pattern drops from " .. d.name .. (d.zone and (" (" .. d.zone .. ")") or "")
    end
    local _, ahPrice = ns.Prices.PatternFor(recipe)
    if ahPrice then return "pattern on AH ~" .. ns.Money(ahPrice) end
    if s and s.vendors[1] then return "pattern sold only to the other faction" end
    -- Otherwise unknown: say nothing rather than guess "trainer" (only a
    -- trainer you've visited counts).
end

-- For a recipe you don't know yet: one short line saying how to get it,
-- e.g. "Blacksmithing 125 (you're 92) · trainer" or "pattern: sold by X (Zone)".
-- Also returns the skill gap, so callers can leave far-off recipes for later.
function R.CraftHow(src, itemID)
    local parts = {}
    local function add(x) if x and x ~= "" then parts[#parts + 1] = x end end
    local train = ns.Professions.TrainInfo(src.recipe, itemID, src.prof)
    local who = src.mine and "" or ((src.who or "an alt") .. ": ")
    if train then
        add(who .. string.format("%s %d", src.prof or "skill", train.skill)
            .. (train.gap > 0 and string.format(" (%s %d)", src.mine and "you're" or "at", train.have) or ""))
    else
        add(who .. (src.prof or "craft"))
    end
    -- One source, the easiest for you, in a fixed order so every view agrees:
    -- your trainer, a vendor of your faction, a quest, a dungeon, a world drop, the AH.
    local how = R.PatternWay(src.recipe, train)
    if how then add(how) end
    return table.concat(parts, " · "), train and src.mine and train.gap or 0
end

-- Where to get an item, in one short line ("City of Dalaran · Arcane Anomaly · 39%").
function R.WhereFor(itemID)
    if kick then kick() end   -- a tooltip asked: bring the research up to date
    if not (index and itemID) then return end
    for _, slots in pairs(index) do
        local e = slots[itemID]
        if e and e.sources and e.sources[1] then
            -- The easiest way to get it: a recipe you know, then a quest,
            -- a dungeon, the auction house, and last a recipe to learn.
            local function rank(x)
                if x.kind == "craft" and x.learned and x.mine then return 1 end
                if x.kind == "quest" then return 2 end
                if x.kind == "dungeon" then return 3 end
                -- A recipe for your own profession, within reach: make it.
                if x.kind == "craft" and x.mine and not x.learned then
                    local ok, _, gap = pcall(R.CraftHow, x, itemID)
                    if ok and (gap or 0) <= 15 then return 3.5 end
                end
                if x.kind == "ah" then return 4 end
                if x.kind == "craft" and x.learned then return 5 end
                return 6
            end
            local s = e.sources[1]
            for _, x in ipairs(e.sources) do if rank(x) < rank(s) then s = x end end
            local parts = {}
            local function add(x) if x and x ~= "" then parts[#parts + 1] = x end end
            if s.kind == "dungeon" then add(s.instance) add(s.boss) add(s.rate and R.FormatRate(s.rate))
            elseif s.kind == "quest" then add("quest " .. (s.quest or "?")) add(s.zone)
            elseif s.kind == "ah" then add("the auction house")
            elseif s.learned then add((s.prof or "a profession") .. (s.mine and " (you know it)" or (" (" .. (s.who or "an alt") .. " knows it)")))
            else add((R.CraftHow(s, itemID))) end
            return table.concat(parts, " · ")
        end
    end
end

local PAIRED = { [11] = 12, [12] = 11, [13] = 14, [14] = 13 }

-- Upgrades for one slot. Returns { dungeon = {...}, ah = {...}, craft = {...} },
-- each a list of { id, link, cmp, source, reqLevel } sorted best first.
-- One rule for "worth chasing", used by What to chase, Wanted here and the
-- plan: a real upgrade for your spec, wearable within 5 levels, and not
-- something you already have (equipped, in your bags or bank).
local ownedNames   -- names of everything you have, rebuilt when bags or gear change
ns:Listen("BAGS_CHANGED", function() ownedNames = nil end)
ns:Listen("GEAR_CHANGED", function() ownedNames = nil end)
local function owned(itemID)
    local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(itemID, true)) or (GetItemCount and GetItemCount(itemID, true)) or 0
    if count > 0 then return true end
    for _, g in pairs(ns.char and ns.char.gear or {}) do
        if g.link and C.ItemID(g.link) == itemID then return true end
    end
    -- Forever has some items twice under one name (an old and a new ID):
    -- owning either counts.
    local name = C.GetItemInfo(itemID)
    if name and not ownedNames then
        ownedNames = {}
        for _, list in ipairs({ ns.char and ns.char.bags or {}, ns.char and ns.char.bank or {}, ns.char and ns.char.gear or {} }) do
            for _, it in pairs(list) do
                local n = it.link and it.link:match("%[(.-)%]")
                if n then ownedNames[n] = true end
            end
        end
    end
    return name and ownedNames[name] or false
end
R.Owned = owned
-- Looting doesn't rebuild the research, so when something it lists is now in
-- your bags (you won the roll), redo the lists.
ns:Listen("BAGS_CHANGED", function()
    for _, out in pairs(R.memo) do
        for _, list in pairs(out) do
            for _, f in ipairs(list) do
                if owned(f.id) then refresh() return end
            end
        end
    end
end)
function R.Worth(itemID, link, reqLevel, cmp)
    if not (link and cmp) then return false end
    if (reqLevel or 0) > UnitLevel("player") + 5 then return false end
    if cmp.unusable or cmp.partial or cmp.note == "equipped" then return false end
    -- Not your armor type: don't send you hunting for it.
    if cmp.offType then return false end
    if cmp.delta <= 0.5 then return false end
    -- Tiny gains from stats your spec barely uses don't count.
    if cmp.pct and cmp.pct < 1 then return false end
    if owned(itemID) then return false end
    return true
end

local function forSlot(idx, slot, perKind)
    local level = UnitLevel("player")
    local out = { quest = {}, dungeon = {}, ah = {}, craft = {} }
    for itemID, e in pairs(idx[slot] or {}) do
        breathe()
        local _, link, _, _, reqLevel = C.GetItemInfo(itemID)
        if link and (reqLevel or 0) <= level + 5 then
            local cmp = ns.Gear.Compare(link)
            if cmp and cmp.partial then waiting = waiting + 1 end
            if R.Worth(itemID, link, reqLevel, cmp) and (cmp.slot == slot or PAIRED[slot] == cmp.slot) then
                local seenKind = {}
                for _, s in ipairs(e.sources) do
                    -- Keep the most useful source of each kind (a recipe you know beats one you don't).
                    local prev = seenKind[s.kind]
                    if not prev or (s.kind == "craft" and s.mine and s.learned) then seenKind[s.kind] = s end
                end
                -- You can make it yourself: that's the way to get it (no AH or drop runs).
                local own = seenKind.craft and seenKind.craft.mine and seenKind.craft.learned
                for kind, s in pairs(seenKind) do
                    if not own or kind == "craft" then
                        table.insert(out[kind], { id = itemID, link = link, cmp = cmp, source = s, reqLevel = reqLevel or 0 })
                    end
                end
            end
        end
    end
    for _, kind in ipairs(KINDS) do
        table.sort(out[kind], function(a, b)
            if a.cmp.delta ~= b.cmp.delta then return a.cmp.delta > b.cmp.delta end
            return a.id < b.id
        end)
        for i = #out[kind], perKind + 1, -1 do out[kind][i] = nil end
    end
    return out
end

-- Every slot's lists are worked out with up to 3 per kind (what every page
-- shows); a shorter list is the first entries of those.
local PER_KIND = 3
function R.ForSlot(slot, perKind)
    ensureJournal()
    trySaved()
    perKind = perKind or 2
    local idx = R.BuildIndex()
    local key = slot .. ":" .. perKind
    if R.memo[key] then return R.memo[key] end
    local full = R.memo[slot .. ":" .. PER_KIND]
    if not full then
        full = forSlot(idx, slot, math.max(PER_KIND, perKind))
        if idx ~= EMPTY and perKind <= PER_KIND then R.memo[slot .. ":" .. PER_KIND] = full end
    end
    local out = full
    if perKind < PER_KIND then
        out = {}
        for _, kind in ipairs(KINDS) do
            out[kind] = {}
            for i = 1, math.min(perKind, #(full[kind] or {})) do out[kind][i] = full[kind][i] end
        end
    end
    if idx ~= EMPTY then R.memo[key] = out end
    return out
end

-- The research's answer as one string, to tell whether a rebuild changed
-- anything the pages show (and skip the redraw when it didn't).
local function answerSig(memo, counts)
    local parts = { provisional and "p" or "s", tostring(waiting) }
    for _, kind in ipairs(KINDS) do parts[#parts + 1] = tostring(counts and counts[kind]) end
    for _, slot in ipairs(D.SlotOrder) do
        local out = memo and memo[slot .. ":" .. PER_KIND]
        for _, kind in ipairs(KINDS) do
            for _, f in ipairs(out and out[kind] or {}) do
                local s = f.source or {}
                parts[#parts + 1] = table.concat({ slot, kind, f.id, string.format("%.2f", f.cmp and f.cmp.delta or 0),
                    tostring(f.cmp and f.cmp.size), tostring(f.cmp and f.cmp.note), tostring(s.instance or s.quest or s.recipe),
                    tostring(s.learned), tostring(s.complete), tostring(s.rate), tostring(f.reqLevel) }, "~")
            end
        end
    end
    return table.concat(parts, "|")
end
local lastAnswer

-- Background rebuild: the new index and every slot's lists, then swapped in.
local rebuild, dirty, failedAt, rebuildSig
local saveLastGear   -- (below)
local worker = CreateFrame("Frame")
worker:Hide()
worker:SetScript("OnUpdate", function(self)
    if not rebuild then
        dirty = false
        rebuildSig = R.GearSig()
        rebuild = coroutine.create(function()
            local idx, counts = buildIndex()
            local memo = {}
            for _, slot in ipairs(D.SlotOrder) do
                memo[slot .. ":" .. PER_KIND] = forSlot(idx, slot, PER_KIND)
            end
            return idx, counts, memo
        end)
    end
    sliceEnd = ns.Now() + 3
    local ok, idx, counts, memo = coroutine.resume(rebuild)
    sliceEnd = math.huge
    if not ok then
        rebuild = nil
        failedAt = GetTime()
        self:Hide()
        ns:LogError("gear research", idx)
        index = nil
        return
    end
    if coroutine.status(rebuild) == "dead" then
        rebuild = nil
        -- Still loading lots of items: keep showing the last settled answer
        -- (no reshuffling); with none yet, the pages say "Checking...".
        if waiting > LOADING then loadSince = loadSince or GetTime() else loadSince = nil end
        local loading = loadSince ~= nil and (GetTime() - loadSince) < LOAD_GIVE_UP
        if loading and (savedShown or (index and not provisional)) then
            -- Keep the settled (or saved) lists on screen; the new candidates
            -- already answer tooltips.
            if savedShown or not index then index, R.Counts = idx, counts provisional = true end
        else
            index, R.Counts, R.memo = idx, counts, memo
            provisional = loading
            savedShown = false
            -- A settled answer: saved for the next login (Phase 3).
            if not loading then
                local sig = rebuildSig
                ns:Debounce("research-save", 1, function() saveLastGear(sig) end)
            end
        end
        if loading then
            -- Look again soon (items keep arriving), rather than waiting
            -- for the 20-second arrival rebuild.
            ns:Debounce("research-settle", 3, function() refresh() end)
        end
        if not dirty then self:Hide() end
        -- Redraw only when the answer is different from the one on screen.
        local sig = answerSig(R.memo, R.Counts)
        if sig ~= lastAnswer then
            lastAnswer = sig
            if ns.RefreshUI then ns.RefreshUI("RESEARCH") end
        end
    end
end)
-- Something changed: mark it out of date. It's redone in the background
-- only while the window is open, or the next time something asks for it
-- (a page, a tooltip), so nothing runs while you just play.
refresh = function()
    dirty = true
    if ns.UIShown and ns.UIShown() then worker:Show() end
end
kick = function()
    -- (After an error, wait a minute before trying again.)
    if failedAt and GetTime() - failedAt < 60 then return end
    -- (The answer saved last session stands until something it depends on changes.)
    if (dirty or not (index or savedShown)) and not worker:IsShown() then
        dirty = true
        worker:Show()
    end
end

----------------------------------------------------------------------
-- The last gear list, saved per character (ns.db.lastGear), so What to
-- chase shows at once after login instead of "Checking your options...".
-- It's the best find per slot with where to get it, kept with a signature
-- of your level, spec and equipped items. It's shown only while those are
-- the same, and replaced as soon as a fresh answer settles.
----------------------------------------------------------------------
local LASTGEAR_VERSION = 1
local sigCache, sigAt
-- Level, spec and the 19 equipped items (their item strings, so a name
-- still loading doesn't change it).
function R.GearSig()
    local now = GetTime()
    if sigCache and sigAt == now then return sigCache end
    local parts = { tostring(UnitLevel("player")) }
    local ok, s, _, _, guess = pcall(ns.GetSpec, ns)
    parts[#parts + 1] = ok and s and (tostring(s.name) .. "/" .. tostring(s.role) .. "/" .. tostring(s.w) .. (guess and "?" or "")) or "?"
    for _, slot in ipairs(D.SlotOrder) do
        local link = GetInventoryItemLink("player", slot)
        parts[#parts + 1] = link and (link:match("item:[%-%d:]+") or link) or ""
    end
    -- (Saved as a short hash with the length: it's only ever compared.)
    local full = table.concat(parts, "|")
    sigCache, sigAt = ns.Hash36(full) .. ":" .. #full, now
    return sigCache
end
local function lastGearStore()
    local t = ns.db.lastGear
    if type(t) ~= "table" or t.v ~= LASTGEAR_VERSION then
        t = { v = LASTGEAR_VERSION }
        ns.db.lastGear = t
    end
    return t
end
-- A saved find's comparison: worked out again for just this item (cheap),
-- or the saved numbers while its details are still loading.
-- Each saved find: { n = "slot,itemID,reqLevel,delta,size,pct,cmpSlot", link, src }.
local function savedNums(s)
    local t = {}
    for x in (type(s.n) == "string" and s.n or ""):gmatch("([^,]*),?") do t[#t + 1] = tonumber(x) or false end
    return t[1] or nil, t[2] or nil, t[3] or 0, t[4] or 0, t[5] or nil, t[6] or nil, t[7] or nil
end
local function savedCmp(s)
    local cmp = s.link and ns.Gear.Compare(s.link)
    if cmp and not cmp.partial and not cmp.unusable and (cmp.delta or 0) > 0 then return cmp end
    local _, _, _, delta, size, pct, slot = savedNums(s)
    return { delta = delta, size = size, pct = pct, slot = slot,
             current = slot and GetInventoryItemLink("player", slot) or nil, saved = true }
end
local SAVED_MT = { __index = function(f, k)
    if k == "cmp" then
        local cmp = savedCmp(rawget(f, "saved"))
        rawset(f, "cmp", cmp)
        return cmp
    end
end }
local savedSig, savedCheckedAt
trySaved = function()
    if savedShown then
        -- Gear, spec or level changed since: never show it for those.
        if R.GearSig() ~= savedSig then
            savedShown, R.memo, lastAnswer = false, {}, nil
            if ns.RefreshUI then ns.RefreshUI("RESEARCH") end
        end
        return
    end
    -- (Also while the first research is still loading items: the saved
    -- answer beats "Checking your options...".)
    if (index and not provisional) or not ns.char then return end
    -- (Looked at once a second at most, until the research has run.)
    local now = GetTime()
    if savedCheckedAt and now - savedCheckedAt < 1 then return end
    savedCheckedAt = now
    local store = ns.db.lastGear
    local e = type(store) == "table" and store.v == LASTGEAR_VERSION and store[ns:CharKey()]
    if type(e) ~= "table" or type(e.list) ~= "table" or type(e.sig) ~= "string" then return end
    local sig = R.GearSig()
    if e.sig ~= sig then return end
    local memo = {}
    for _, slot in ipairs(D.SlotOrder) do memo[slot .. ":" .. PER_KIND] = { quest = {}, dungeon = {}, ah = {}, craft = {} } end
    for _, s in ipairs(e.list) do
        local slot, id, req
        if type(s) == "table" then slot, id, req = savedNums(s) end
        local lists = slot and memo[slot .. ":" .. PER_KIND]
        local kind = lists and type(s.src) == "table" and s.src.kind
        if kind and lists[kind] and id and type(s.link) == "string" then
            local src = {}
            for k, v in pairs(s.src) do src[k] = v end
            local list = lists[kind]
            list[#list + 1] = setmetatable({ id = id, link = s.link, reqLevel = req, source = src, saved = s }, SAVED_MT)
        end
    end
    R.memo, savedShown, savedSig, lastAnswer = memo, true, sig, nil
end
-- Saved after a fresh answer settles, for the signature it was worked out for.
saveLastGear = function(sig)
    if not (sig and index and not provisional and not savedShown and ns.char) then return end
    if rebuild or R.GearSig() ~= sig then return end   -- (worked out for gear you no longer wear)
    local list = {}
    for _, slot in ipairs(D.SlotOrder) do
        local ok, f = pcall(R.BestNow, slot)
        local cmp = ok and f and rawget(f, "cmp")
        if cmp and type(f.id) == "number" and f.link then
            local src = {}
            for k, v in pairs(f.source or {}) do
                local t = type(v)
                if t == "string" or t == "number" or t == "boolean" then src[k] = v end
            end
            local n = { slot, f.id, f.reqLevel or 0, math.floor((cmp.delta or 0) * 100 + 0.5) / 100,
                        cmp.size and math.floor(cmp.size + 0.5) or "", cmp.pct and math.floor(cmp.pct * 10 + 0.5) / 10 or "", cmp.slot or "" }
            for i = 1, 7 do n[i] = tostring(n[i]) end
            list[#list + 1] = { n = table.concat(n, ","), link = f.link, src = src }
        end
    end
    lastGearStore()[ns:CharKey()] = { sig = sig, t = time(), list = list }
end
R.SaveLastGear = saveLastGear
-- Gear, spec or level changed: the saved answer goes if it no longer fits
-- (the first look at your gear after login fires these too, unchanged).
for _, msg in ipairs({ "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED" }) do
    ns:Listen(msg, function() if savedShown then trySaved() end end)
end
-- Characters that were deleted (Settings > reset) don't keep a saved list.
ns:Listen("READY", function()
    local t = ns.db.lastGear
    if type(t) ~= "table" then return end
    for key in pairs(t) do
        if key ~= "v" and not (ns.db.chars and ns.db.chars[key]) then t[key] = nil end
    end
end)

-- Can you go and get this now? (Level, dungeon range, a quest you can pick
-- up, a recipe within reach of your skill.)
function R.Reachable(f)
    local level = UnitLevel("player")
    if not f or (f.reqLevel or 0) > level then return false end
    local src = f.source or {}
    -- Same rule as Coming soon: a dungeon is "now" from 2 levels below its minimum.
    if src.kind == "dungeon" and src.lo and src.lo > level + 2 then return false end
    -- Raids aren't somewhere you can go until the level cap.
    if src.kind == "dungeon" and (src.raid or not src.lo) and level < 55 then return false end
    -- A quest you can't pick up yet, or well above you, belongs to later.
    if src.kind == "quest" and ((src.req and src.req > level) or (src.qlevel and src.qlevel > level + 3)) then return false end
    -- A recipe you'd need a lot more skill for isn't a "now" upgrade.
    if src.kind == "craft" and not src.learned then
        local ok, _, gap = pcall(R.CraftHow, src, f.id)
        if ok and (gap or 0) > 15 then return false end
    end
    return true
end

-- The one best thing to chase for a slot, the same everywhere (the Gear
-- page, the slot's hover in the Character window): the biggest upgrade you
-- can get now. When one of your professions can make it (or an alt already
-- knows how), making it beats buying it.
-- The auction house is the exception, not the plan: it costs gold that's
-- better spent on training and repairs, and dungeons and quests are the fun
-- part. It's suggested only when nothing else is within reach for the
-- slot, or it's clearly better (half again) and you can afford it without
-- touching your safety net. The same item from a dungeon or quest shows as
-- that, not the auction house.
local AH_MUCH_BETTER = 1.5
function R.BestNow(slotOrFinds)
    local finds = type(slotOrFinds) == "table" and slotOrFinds or R.ForSlot(slotOrFinds, 3)
    local function bestOf(kinds)
        local b
        for _, kind in ipairs(kinds) do
            for _, f in ipairs(finds[kind] or {}) do
                if R.Reachable(f) and (not b or f.cmp.delta > b.cmp.delta) then b = f end
            end
        end
        return b
    end
    local other = bestOf({ "quest", "dungeon", "craft" })
    local ah = bestOf({ "ah" })
    if ah then
        -- The same item from a quest or dungeon: that's the way to get it.
        for _, kind in ipairs({ "quest", "dungeon" }) do
            for _, f in ipairs(finds[kind] or {}) do
                if f.id == ah.id and R.Reachable(f) then ah = nil other = f break end
            end
            if not ah then break end
        end
    end
    local best = other
    if ah then
        local price = ns.Prices.Market(ah.id)
        local affordable = not price or not ns.Gold or not ns.Gold.Affordable or ns.Gold.Affordable(price)
        if not other or (affordable and ah.cmp.delta >= other.cmp.delta * AH_MUCH_BETTER) then best = ah end
    end
    if best and (best.source or {}).kind ~= "craft" then
        for _, f in ipairs(finds.craft or {}) do
            local s = f.source or {}
            if f.id == best.id and (s.mine or s.learned) and R.Reachable(f) then return f end
        end
    end
    return best
end
R.Best = R.BestNow

-- Coming soon: upgrades you can't wear yet but will within `levels` levels,
-- soonest first. Each entry is a ForSlot entry plus .slot.
-- What you'd want from one dungeon: upgrades for your spec and recipe
-- patterns you haven't learned, each with its boss and drop chance.
-- Returns a list of { link, id, boss, rate, cmp (gear), pattern (true), prof }.
function R.WantedHere(instance)
    if not instance or instance == "" then return {} end
    ensureJournal()
    local key = norm(instance)
    local function here(name)
        local k = norm(name)
        return k ~= "" and (k == key or (#k > 5 and #key > 5 and (k:find(key, 1, true) or key:find(k, 1, true))))
    end
    local out, seen = {}, {}
    local level = UnitLevel("player")
    -- Gear upgrades.
    for _, slots in pairs(R.BuildIndex()) do
        for itemID, e in pairs(slots) do
            if not seen[itemID] then
                for _, src in ipairs(e.sources) do
                    if src.kind == "dungeon" and here(src.instance) then
                        local _, link, _, _, reqLevel = C.GetItemInfo(itemID)
                        local cmp = link and ns.Gear.Compare(link)
                        if R.Worth(itemID, link, reqLevel, cmp) then
                            seen[itemID] = true
                            out[#out + 1] = { id = itemID, link = link, boss = src.boss, rate = src.rate, cmp = cmp }
                        end
                        break
                    end
                end
            end
        end
    end
    -- Recipe patterns for your professions that you haven't learned.
    local unlearned = {}
    for prof, rec in pairs(ns.char and ns.char.recipes or {}) do
        for name, r in pairs(rec.list or {}) do
            if r.learned == false then unlearned[name:lower()] = prof end
        end
    end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for _, e in ipairs(R.atlas or {}) do
        if not seen[e.id] and here(e.instance) and instant and select(6, instant(e.id)) == 9 then
            local name, link = C.GetItemInfo(e.id)
            local short = name and name:match("^[^:]+: (.+)$")
            local prof = short and unlearned[short:lower()]
            if prof and not owned(e.id) then
                seen[e.id] = true
                out[#out + 1] = { id = e.id, link = link, boss = e.boss, rate = e.rate, pattern = true, prof = prof }
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.cmp ~= nil) ~= (b.cmp ~= nil) then return a.cmp ~= nil end
        if a.cmp and b.cmp and a.cmp.delta ~= b.cmp.delta then return a.cmp.delta > b.cmp.delta end
        return (a.rate or 0) > (b.rate or 0)
    end)
    return out
end

function R.ComingSoon(levels)
    local level = UnitLevel("player")
    levels = levels or 4
    local out, seen = {}, {}
    for _, slot in ipairs(D.SlotOrder) do
        for _, list in pairs(R.ForSlot(slot, 3)) do
            for _, e in ipairs(list) do
                local src = e.source or {}
                local raidLater = src.kind == "dungeon" and (src.raid or not src.lo) and level < 55
                -- When you can really get it: wearable, and the dungeon or quest within reach.
                local when = math.max(e.reqLevel, (src.kind == "dungeon" and src.lo and src.lo - 2) or 0,
                    (src.kind == "quest" and src.req) or 0, (src.kind == "quest" and src.qlevel and src.qlevel - 3) or 0)
                e.when = when
                -- A recipe you'd need much more skill (and the pattern) for isn't "level N brings".
                -- Only a recipe your trainer teaches (one you've visited), within 15 skill.
                local farCraft = false
                if src.kind == "craft" and not src.learned then
                    local train = ns.Professions.TrainInfo(src.recipe, e.id, src.prof)
                    farCraft = not (train and train.fromTrainer and (train.gap or 0) <= 15)
                end
                if when > level and when <= level + levels and not seen[e.id] and not raidLater and not farCraft then
                    seen[e.id] = true
                    e.slot = slot
                    out[#out + 1] = e
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.when ~= b.when then return a.when < b.when end
        -- Biggest gain first (as the Big / Good / Small word); unmeasured last.
        local pa, pb = a.cmp.size or a.cmp.pct or 0, b.cmp.size or b.cmp.pct or 0
        if pa ~= pb then return pa > pb end
        return a.id < b.id
    end)
    return out
end

-- What the next level brings: talent point, trainer spells, gear that unlocks.
function R.NextLevel()
    local level = UnitLevel("player")
    local nextL = level + 1
    local out = { level = nextL, items = {} }
    if nextL >= 10 then out.talent = true end
    -- Class training comes at even levels.
    out.trainingLevel = (nextL % 2 == 0) and nextL or (nextL + 1)
    local _, upcoming = ns.Training.Upcoming(nextL, nextL)
    for _, s in ipairs(upcoming) do
        if not s.estimate then
            out.spells = out.spells or {}
            out.spells[#out.spells + 1] = s.name
        end
    end
    -- Gear already in your bags that unlocks at the next level, then other finds.
    local seen = {}
    for _, u in ipairs(ns.Gear.BagUpgrades()) do
        local req = select(5, C.GetItemInfo(u.link)) or 0
        local id = C.ItemID(u.link)
        if req == nextL and not seen[id] then seen[id] = true out.items[#out.items + 1] = u.link end
    end
    for _, e in ipairs(R.ComingSoon(1)) do
        if #out.items < 3 and not seen[e.id] then seen[e.id] = true out.items[#out.items + 1] = e.link end
    end
    return out
end

-- One line saying where to get it and what it costs.
function R.Describe(entry)
    local s = entry.source
    local text
    local detail
    if s.kind == "quest" and s.pickup then
        text = "pick up " .. (s.quest or "a quest") .. (s.qlevel and (" [" .. s.qlevel .. "]") or "")
            .. (s.starter and (" from " .. s.starter) or "") .. (s.zone and (" in " .. s.zone) or "")
        if s.needs then
            text = text .. " |cffff8040(" .. (s.needs == s.quest and "do its earlier part first" or ("do " .. s.needs .. " first")) .. ")|r"
        end
        if s.req and s.req > UnitLevel("player") then text = text .. " |cffff8040(available at level " .. s.req .. ")|r" end
    elseif s.kind == "quest" then
        text = (s.quest or "a quest in your log") .. (s.choice and " (pick it as your reward)" or " (reward)")
            .. (s.complete and "  |cff4cff4cready to turn in|r" or "")
    elseif s.kind == "dungeon" then
        text = (s.instance or "a dungeon") .. (s.boss and (", " .. s.boss) or "")
            .. ((s.lo and s.hi) and string.format(" (levels %d-%d)", s.lo, s.hi) or (s.lo and string.format(" (level %d+)", s.lo) or ""))
            .. (s.seen and string.format(", seen drop %d time%s", s.seen, s.seen > 1 and "s" or "") or "")
        if s.rate then
            text = text .. "  |cffffffff" .. R.FormatRate(s.rate) .. " drop chance|r"
                .. (s.observed and string.format(" |cff9a9a9a(from %d kills you saw)|r", s.kills) or "")
        end
        if s.raid then text = text .. " |cff9a9a9a(raid)|r" end
    elseif s.kind == "ah" then
        local price = ns.Prices.Market(entry.id)
        text = price and ("buy for about " .. ns.Money(price)) or "seen listed"
    else
        local who = s.mine and "You" or s.who
        if s.learned then
            text = s.prof .. ": " .. who .. (s.mine and " know" or " knows") .. " this recipe"
        else
            text = s.prof .. ": " .. (s.mine and "learn" or (s.who .. " could learn")) .. " " .. s.recipe
            local parts = {}
            if s.source and s.source ~= "" then parts[#parts + 1] = s.source end
            local qdText = ns.QuestDB and ns.QuestDB.PatternSourceText(s.recipe)
            if qdText then parts[#parts + 1] = "pattern " .. qdText end
            local train = ns.Professions.TrainInfo(s.recipe, entry.id, s.prof)
            if train and (train.fromTrainer or not qdText) then table.insert(parts, 1, ns.Professions.TrainText(train)) end
            local drop = R.PatternDrop(s.recipe)
            if drop then
                parts[#parts + 1] = "pattern drops in " .. drop.instance .. (drop.boss and (", " .. drop.boss) or "")
                    .. (drop.rate and (" " .. R.FormatRate(drop.rate)) or "")
            end
            local patternID, price = ns.Prices.PatternFor(s.recipe)
            if price then parts[#parts + 1] = "pattern on AH ~" .. ns.Money(price)
            elseif patternID then parts[#parts + 1] = "pattern seen on AH" end
            if #parts > 0 then
                detail = "|cffffd100How to learn it:|r " .. table.concat(parts, "; ")
            elseif ns.QuestDB and ns.QuestDB.Has() and not ns.QuestDB.nameIndexReady and not ns.QuestDB.PatternKnown(s.recipe) then
                detail = "|cff9a9a9aLooking up where to get the pattern...|r"
            else
                detail = "|cff9a9a9aNo vendor or drop known for this pattern; it's probably taught by your trainer.|r"
            end
        end
    end
    local req = entry.reqLevel > UnitLevel("player") and ("  |cffff8040usable at level " .. entry.reqLevel .. "|r") or ""
    return R.KindLabel[s.kind] .. ": " .. text .. req, detail
end

-- Explains which sources have no data yet and how to fill them.
function R.MissingData()
    local hints = {}
    local c = R.Counts
    if ns.QuestDB and not ns.QuestDB.rewards then
        -- Questie turned up after the first look: start reading it now.
        if ns.QuestDB.Has() and ns.QuestDB.status == "not installed" then
            ns.QuestDB.status = "reading quests..."
            C_Timer.After(0, ns.QuestDB.StartScan)
        end
        hints[#hints + 1] = ns.QuestDB.Has() and ("Questie: " .. ns.QuestDB.status:gsub("%.+$", "") .. ".")
            or "Quests you haven't picked up: install Questie to see which quests reward upgrades."
    end
    if not R.atlas then
        hints[#hints + 1] = R.HasAtlasLoot() and ("AtlasLoot: " .. R.atlasStatus .. ".")
            or "Dungeon loot: install AtlasLoot Classic Forever for every dungeon's drops and drop rates."
    end
    if c.dungeon == 0 then
        do
            local level, faction, list = UnitLevel("player"), UnitFactionGroup("player"), {}
            for _, d in ipairs(R.Dungeons()) do
                if not d.raid and (not d.faction or d.faction == faction) and level >= d.lo - 2 and level <= d.hi then
                    list[#list + 1] = string.format("%s (%d-%d)", d.name, d.lo, d.hi)
                end
            end
            hints[#hints + 1] = "Dungeon loot: nothing known yet, so drops are learned as you see them. "
                .. "Run a dungeon and every item that drops is remembered. Dungeons for your level: "
                .. (#list > 0 and table.concat(list, ", ") or "none") .. "."
        end
    end
    if c.ah == 0 and not TSM_API then
        hints[#hints + 1] = "Auction house: no gear prices yet. Open the auction house and a full scan runs by itself."
    end
    local missing = {}
    for _, p in ipairs(ns.char.professions or {}) do
        local craftsGear = p.name == "Tailoring" or p.name == "Leatherworking" or p.name == "Blacksmithing" or p.name == "Engineering"
        if craftsGear and not ns.char.recipes[p.name] then missing[#missing + 1] = p.name end
    end
    if #missing > 0 then
        hints[#hints + 1] = "Crafting: open your " .. table.concat(missing, " and ") .. " window once so craftable gear can be suggested."
    end
    if waiting > 0 then hints[#hints + 1] = "Checking " .. R.WaitingShown() .. " items; this page fills in as they load." end
    return hints
end

-- Rebuild only when an item we're waiting for arrives (not for every item
-- any addon loads).
-- Items keep arriving for a while (Questie asks for thousands), so this is
-- at most every 20 seconds once settled (each rebuild redoes every slot's
-- research), and every 5 while lots are still loading after login.
local lastArrivalRebuild = 0
ns:On("GET_ITEM_INFO_RECEIVED", function(_, itemID)
    if itemID and pending[itemID] then
        pending[itemID] = nil
        local gap = (waiting > LOADING) and 5 or 20
        local wait = math.max(2, gap - (GetTime() - lastArrivalRebuild))
        ns:Debounce("research", wait, function()
            lastArrivalRebuild = GetTime()
            refresh()   -- (the page redraws when the rebuild finishes, if anything changed)
        end)
    end
end)
ns:On("EJ_LOOT_DATA_RECIEVED", function() refresh() end)
-- What the research reads: candidates (above), your gear and level, spec,
-- prices, recipes learned and the quest log (Quests.lua calls Invalidate
-- when its quests change).
ns:Listen("PRICES_CHANGED", function() refresh() end)
ns:Listen("GEAR_CHANGED", function() refresh() end)
ns:Listen("SPEC_CHANGED", function() refresh() end)
function R.Invalidate() refresh() end
-- Profession rescans happen after every craft; crafting sources only change
-- when you learn a recipe (on any of your characters).
local lastLearned
ns:Listen("RECIPES_CHANGED", function()
    local n = 0
    for _, char in pairs(ns.db.chars or {}) do
        for _, rec in pairs(char.recipes or {}) do
            for _, r in pairs(rec.list or {}) do if r.learned ~= false then n = n + 1 end end
        end
    end
    if n ~= lastLearned then lastLearned = n refresh() end
end)

----------------------------------------------------------------------
-- Plan: roll every slot's upgrades up into "do these quests" and "run
-- these dungeons", best first.
----------------------------------------------------------------------
function R.Plan()
    local level = UnitLevel("player")
    local dungeons, quests = {}, {}
    local seenItem = {}
    for _, slot in ipairs(D.SlotOrder) do
        local finds = R.ForSlot(slot, 3)
        for _, f in ipairs(finds.dungeon) do
            local s = f.source
            local key = s.instance or "?"
            -- When it fits: now (in range or a quick run below you), soon (within
            -- 6 levels), or not at all. Raids only from level 55.
            local when, inLevels, below = "now", nil, false
            if s.lo and level < s.lo - 2 then when, inLevels = "soon", s.lo - 2 - level end   -- same rule as Gear and Coming soon
            if s.hi and level > s.hi + 4 then below = true end
            local skip = (inLevels and inLevels > 6) or (s.raid and level < 55)
            if not skip then
                local d = dungeons[key]
                if not d then
                    d = { name = key, lo = s.lo, hi = s.hi, items = {}, score = 0, when = when, inLevels = inLevels, below = below }
                    dungeons[key] = d
                end
                local k = key .. ":" .. f.id
                if not seenItem[k] then
                    seenItem[k] = true
                    local chance = s.rate and math.min(1, s.rate / 100) or 0.15
                    d.score = d.score + f.cmp.delta * (0.5 + chance)
                    d.items[#d.items + 1] = { f = f, slot = slot }
                end
            end
        end
        for _, f in ipairs(finds.quest) do
            local key = f.source.quest or "?"
            local q = quests[key]
            if not q then
                local req = f.source.req
                -- A quest well above you (red in your log) is for later, like one you can't pick up yet.
                local ql = f.source.qlevel
                if ql and ql > level + 3 and (not req or req < ql - 3) then req = ql - 3 end
                q = { name = key, items = {}, score = 0, complete = f.source.complete, pickup = f.source.pickup, questID = f.source.questID,
                      starter = f.source.starter, zone = f.source.zone, needs = f.source.needs, req = req,
                      group = f.source.group, dungeon = f.source.dungeon, raid = f.source.raid,
                      when = (req and req > level) and "soon" or "now", inLevels = (req and req > level) and (req - level) or nil }
                quests[key] = q
            end
            local k = key .. ":" .. f.id
            if not seenItem[k] then
                seenItem[k] = true
                q.score = q.score + f.cmp.delta
                q.items[#q.items + 1] = { f = f, slot = slot, choice = f.source.choice }
            end
        end
    end
    local dl, ql = {}, {}
    for _, d in pairs(dungeons) do
        table.sort(d.items, function(a, b) return a.f.cmp.delta > b.f.cmp.delta end)
        dl[#dl + 1] = d
    end
    for _, q in pairs(quests) do
        table.sort(q.items, function(a, b) return a.f.cmp.delta > b.f.cmp.delta end)
        ql[#ql + 1] = q
    end
    table.sort(dl, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
    table.sort(ql, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
    return { dungeons = dl, quests = ql }
end
