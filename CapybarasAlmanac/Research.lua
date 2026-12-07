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

-- Rebuilding is done in the background (a few ms a frame) when something
-- changes; until it's done the last answer is used. breathe() hands the
-- frame back when the slice is used up (only inside the background worker;
-- anywhere else it does nothing).
local sliceEnd = math.huge
local function breathe()
    if ns.Now() > sliceEnd and coroutine.running() then coroutine.yield() end
end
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

-- Does AtlasLoot have a loot list for this dungeon (or one of its wings)?
-- (A dungeon with a list but no upgrades for you isn't "not recorded".)
function R.HasLoot(name)
    local named = R.atlasLootNames
    if not (named and name) then return false end
    local k = norm(name)
    if named[k] then return true end
    for dk in pairs(named) do
        if #k > 4 and #dk > 4 and (k:find(dk, 1, true) == 1 or dk:find(k, 1, true) == 1) then return true end
    end
    return false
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
local isDungeonCache, isDungeonFor = {}, nil
function R.IsDungeon(name)
    if not name then return false end
    -- (A fuller list, AtlasLoot's, arrived: ask again. A "no" from the game's
    -- shorter list stuck: Gnomeregan wasn't a dungeon, so its quests were
    -- missing and it was listed as a questing zone. In game, 2026-12-04.)
    if isDungeonFor ~= R.atlasDungeons then wipe(isDungeonCache) isDungeonFor = R.atlasDungeons end
    local v = isDungeonCache[name]
    if v == nil then
        -- The name, a part of one ("Scarlet Monastery - Graveyard"), or the
        -- dungeon its wings are named after ("Scarlet Monastery": QuestieDB
        -- files its quests there), but not a zone that's only the end of a
        -- dungeon's name ("Wetlands" is not "Excavation Site: Wetlands").
        local k = norm(name)
        v = false
        for _, d in ipairs(R.Dungeons()) do
            local dk = norm(d.name)
            if dk ~= "" and (k == dk or (#dk > 4 and k:find(dk, 1, true) == 1) or (#k > 4 and dk:find(k, 1, true) == 1)) then
                v = true break
            end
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
-- Read into memory once per session, by the research worker (a slice per
-- frame), the first time the window is open; only the pattern-drop index
-- (pattern name hash -> item ID) is saved, see R.PatternDrop.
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
    local horde = UnitFactionGroup("player") == "Horde"
    local hk, ak = _G.ATLASLOOT_IT_HORDE or 901, _G.ATLASLOOT_IT_ALLIANCE or 902
    local myKey, otherKey = horde and hk or ak, horde and ak or hk
    for key, content in pairs(db) do
        if type(key) == "string" and type(content) == "table" and type(content.items) == "table" then
            local instance = cleanName(content.name) or key
            local lr = type(content.LevelRange) == "table" and content.LevelRange or nil
            local lo, hi = lr and (lr[2] or lr[1]), lr and (lr[3] or lr[2])
            local raid = key:find("Raid") ~= nil or RAIDS[instance] == true
            if lo then dungeons[#dungeons + 1] = { name = instance, enter = lr[1], lo = lo, hi = hi, raid = raid, source = "atlasloot" } end
            for _, boss in ipairs(content.items) do
                breathe()   -- (read in slices inside the research worker: ~1 MB of data)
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
                                -- AtlasLoot's faction versions: { n, [HORDE] = id,
                                -- [ALLIANCE] = id } is your side's item; { n, id,
                                -- [HORDE] = true } is that side's only. (Both were
                                -- read wrong: neither version, or the other side's.)
                                if type(e) == "table" then
                                    local mine = e[myKey]
                                    if type(mine) == "number" then id = mine
                                    elseif e[otherKey] == true and mine ~= true then id = nil end
                                end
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
    -- The zone scan files dungeon quests by this list: read again with it.
    if ns.QuestDB and ns.QuestDB.zones then ns.QuestDB.zonesStale = true end
    -- (A scan running now notices the new list when it finishes.)
    -- Which dungeons have a loot list (R.HasLoot).
    local named = {}
    for _, e in ipairs(list) do named[norm(e.instance)] = true end
    R.atlasLootNames = named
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
    if not R.atlas then
        -- Inside the research worker the scan pauses between slices, and
        -- Lua 5.1 can't pause across a pcall: call it directly there (the
        -- worker catches errors). Elsewhere it runs in one go, guarded.
        local ok
        if coroutine.running() then
            R.ScanAtlasLoot()
            ok = true
        else
            ok = ns.Try("Research.ScanAtlasLoot", R.ScanAtlasLoot)
        end
        if ok then R.atlasTried = true end
    end
    if journalTried then return end
    journalTried = true
    -- Read once per class and game build. (Instances but no loot: the
    -- journal hadn't loaded yet, so it's read again next session.)
    local e = journalStore()[select(3, UnitClass("player"))]
    if type(e) == "table" and type(e.loot) == "table" and e.build == gameBuild()
        and (#e.loot > 0 or (tonumber(e.instances) or 0) == 0) then return end
    ns.Try("Research.ScanJournal", R.ScanJournal)
end

-- (Reads the dungeon loot sources now, in one go: for checking the addon.
-- The research worker does this itself, in slices.)
function R.ReadSources() ensureJournal() end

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
-- Is the window (or its docked panel) open? Research only runs then.
local function windowOpen() return ns.UIShown ~= nil and ns.UIShown() end
local waiting = 0
-- Items still not in after a settled answer (they may never load): only a
-- new burst on top of these holds the lists back.
local stuckWaiting = 0
-- How many items' details are still loading (the gear lists settle once this is 0).
function R.Waiting() return waiting end
-- For showing: only counts down while a check is running (each rebuild
-- recounts, and items still loading their text came and went, so the raw
-- number jumped up and down). Starts over once the answer has settled.
local shownWaiting
function R.WaitingShown()
    local n = math.max(0, waiting - stuckWaiting)
    if R.Settled and R.Settled() then shownWaiting = nil return n end
    if n > 0 then shownWaiting = math.min(shownWaiting or n, n) end
    return shownWaiting or n
end
-- Items we asked the game to load: { n = times asked, at = when last }.
-- Asked again at most every 2 seconds, up to 3 times; an item counts as
-- loading until 5 seconds after the last ask. (By time, not by pass: right
-- after login the research runs several passes a second, and counting
-- passes gave up on quest rewards within 2 seconds.)
local pending = {}
local ASK_EVERY, ASK_TIMES, ASK_WAIT = 2, 3, 5
-- Items the game says don't exist (IDs from addon data that Forever doesn't
-- have): never asked for again this session.
local missing = {}
local wantLoad   -- (below)

-- Ask the game for an item's details (the research is looked at again
-- when they arrive; see GET_ITEM_INFO_RECEIVED below).
-- An item whose details arrived but still reads as unknown isn't asked for
-- again at once (that looped: in game, 2026-12-04, about 220 items were
-- asked for over and over, ~74 arrivals a second, and the Gear page sat on
-- "Checking" for its whole minute). It gets another round after REASK_AFTER
-- seconds (the game does forget items), and doesn't count as waiting.
local REASK_AFTER = 30
R.reasks = 0
wantLoad = function(itemID)
    if missing[itemID] then return end
    local now = GetTime()
    local p = pending[itemID]
    if p and p.got then
        if now - p.got < REASK_AFTER then R.reasks = R.reasks + 1 return end
        p.n, p.at, p.got = 0, -math.huge, nil
    end
    if not p then p = { n = 0, at = -math.huge } pending[itemID] = p end
    -- (In batches: at most 1500 asked for at once.)
    if p.n < ASK_TIMES and now - p.at >= ASK_EVERY and waiting < 1500 then
        p.n, p.at = p.n + 1, now
        C.RequestLoad(itemID)
    end
    if p.n < ASK_TIMES or now - p.at < ASK_WAIT then waiting = waiting + 1 end
end

-- An item's required level: a fact that never changes, so it's saved once
-- (ns.db.itemReq, by item ID, at most REQ_MAX items) for the auction house
-- and crafted gear, which are judged by it before their details load.
-- nil while unknown.
local REQ_VERSION, REQ_MAX = 1, 5000
local function reqStore()
    local t = ns.db.itemReq
    if type(t) ~= "table" or t.v ~= REQ_VERSION or type(t.ids) ~= "table" then
        t = { v = REQ_VERSION, ids = {}, n = 0 }
        ns.db.itemReq = t
    end
    return t
end
function R.ReqLevel(itemID)
    if type(itemID) ~= "number" then return end
    local _, _, _, _, rl = C.GetItemInfo(itemID)
    if not (ns.db) then return rl end
    local t = reqStore()
    if type(rl) == "number" then
        if t.ids[itemID] ~= rl then
            if t.ids[itemID] == nil then t.n = (tonumber(t.n) or 0) + 1 end
            t.ids[itemID] = rl
            if t.n > REQ_MAX then
                -- Full: keep the items that still have a price (the rest come back when seen again).
                local n = 0
                for id in pairs(t.ids) do
                    if ns.db.prices[id] then n = n + 1 else t.ids[id] = nil end
                end
                t.n = n
                if n > REQ_MAX then t.ids, t.n = {}, 0 end
            end
        end
        return rl
    end
    local v = t.ids[itemID]
    if type(v) == "number" and v >= 0 and v <= 100 then return v end
end

local instantInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local function slotsFor(itemID)
    -- Not something you wear (a potion from a recipe, a bag): skipped without
    -- loading it. (The game knows this at once.)
    -- Gear goes in its slot at once too, loaded or not: when its details
    -- arrive only that slot is worked out again (see GET_ITEM_INFO_RECEIVED).
    if instantInfo then
        local _, _, _, loc = instantInfo(itemID)
        if loc ~= nil and not D.EquipSlots[loc] then return end
        if loc ~= nil then return D.EquipSlots[loc] end
    end
    local _, _, _, _, _, _, _, _, equipLoc = C.GetItemInfo(itemID)
    if equipLoc == nil then wantLoad(itemID) return end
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

----------------------------------------------------------------------
-- Candidates: what you can do at your level. The owner's rule is to
-- encourage playing (dungeons, quests, crafting) over buying, so each kind
-- is judged by whether you can really go and get it (WoW: Forever numbers;
-- f = floor(level / 10), so the bands narrow as you level):
--   dungeons  "now": from 2 levels below its recommended range to 2 above;
--             a quick run below (up to 5 above) only for a Big upgrade
--             ("quick run, no XP"); a wide range (more than 8 levels, like
--             Maraudon) only for items you can wear within level-7..level+2;
--             no raids below 55. "Coming soon": the next 2 dungeons that
--             open within max(4, 8 - f) levels, and always the very next one.
--   quests    in your log always; others: you meet the required level and
--             the quest is level-(4+f) to level+3 now, up to level+max(4, 8-f)
--             soon; a dungeon quest only if its dungeon is one for "now"
--   crafting  recipes your characters know, or can learn within 15 skill
--             now (25 soon), never past a trainer rank their level can't
--             train yet; the item's required level from level-(3+f) to
--             level+max(4, 8-f)
--   auction   gear needing level-(3+f) to level+2 (+3 from level 40); an
--             item whose required level isn't known yet isn't a candidate
--             (it's asked for, and saved once known: R.ReqLevel)
-- R.ComingSoon and the plan's "soon" use the same horizon (R.Bands().ahead).
-- What's judged without loading the item (a dungeon's range, a quest's
-- level) is filtered here; what needs the item (its required level) again
-- in forSlot, once it's loaded.
----------------------------------------------------------------------
function R.Bands(level)
    level = level or UnitLevel("player")
    local f = math.floor(level / 10)
    return { level = level, f = f, ahead = math.max(4, 8 - f), questBelow = 4 + f, craftBelow = 3 + f,
             ahBelow = 3 + f, ahAbove = level < 40 and 2 or 3, craftNow = 15, craftSoon = 25 }
end
-- A dungeon you can run now (its range, from 2 below to 2 above).
function R.DungeonNow(lo, hi, raid, level)
    level = level or UnitLevel("player")
    if raid and level < 55 then return false end
    if not lo then return raid and level >= 55 or false end   -- (a raid or world boss without a range)
    return level >= lo - 2 and level <= (hi or lo) + 2
end
-- Below its range, but close enough for a quick run (for a Big upgrade only).
local function dungeonQuick(lo, hi, raid, level)
    return not raid and hi ~= nil and level > hi + 2 and level <= hi + 5
end
-- The next dungeons to open up ("Coming soon"): by name (norm), each with
-- the levels until it opens. Your faction's, not raids before 55.
local function soonDungeons(level)
    local b = R.Bands(level)
    local faction = UnitFactionGroup("player")
    local out, n = {}, 0
    for _, d in ipairs(R.Dungeons()) do
        if d.lo and d.lo - 2 > level and not (d.raid and level < 55) and not (d.faction and faction and d.faction ~= faction) then
            n = n + 1
            -- The very next one always; up to 2 within the horizon.
            if n == 1 or (n <= 2 and d.lo - 2 <= level + b.ahead) then out[norm(d.name)] = d.lo - 2 - level end
            if n >= 2 then break end
        end
    end
    return out
end
R.SoonDungeons = soonDungeons
-- Is this dungeon a candidate, and how: "now", "quick" or "soon" (nil: no).
local function dungeonCandidate(name, lo, hi, raid, level, soon)
    if R.DungeonNow(lo, hi, raid, level) then return "now" end
    if dungeonQuick(lo, hi, raid, level) then return "quick" end
    if name and soon[norm(name)] then return "soon" end
end
-- The highest skill a character can train at their level (Data.lua
-- ProfessionTiers: Journeyman at 10, Expert at 20, Artisan at 35).
local function skillCap(level)
    local cap = 75
    for _, t in ipairs(D.ProfessionTiers or {}) do
        if (level or 0) >= t.level then cap = math.max(cap, t.max + 75) end
    end
    return cap
end
R.SkillCap = skillCap
local function profRank(char, prof)
    for _, p in ipairs(char and char.professions or {}) do
        if p.name == prof then return p.rank or 0 end
    end
end
-- A recipe a character doesn't know yet: the skill it needs and how far
-- off it is for them (nil, nil when not known).
local function recipeGap(char, prof, name, itemID)
    local train = ns.Professions.TrainInfo(name, itemID, prof)
    local skill = train and train.skill
    if not skill then return end
    local have = profRank(char, prof) or 0
    return skill, math.max(0, skill - have)
end

-- An AtlasLoot entry only the other faction can get: a quest marked
-- "(Alliance Quest)", "Quest Rewards - Alliance Only" or "Horde Only Quest
-- Rewards", or a dungeon deep
-- in the other faction's land (The Deadmines for the Horde). (In game,
-- 2026-12-04: a Horde paladin was shown Sword of Serenity, an "Alliance
-- Only" Cathedral reward.)
function R.OtherFaction(e)
    local mine = UnitFactionGroup("player")
    if not (e and mine) then return false end
    local b = e.boss or ""
    local side = b:match("%((%a+) Quest%)") or b:match("(%a+) Only")
    local home = e.instance and D.DungeonFaction[e.instance]
    if home and home ~= mine then side = home end
    return (side == "Alliance" or side == "Horde") and side ~= mine
end

local function buildIndex()
    waiting = 0
    local counts = { quest = 0, dungeon = 0, ah = 0, craft = 0 }
    local bySlot = {}
    local level = UnitLevel("player")
    local b = R.Bands(level)
    local soon = soonDungeons(level)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for _, q in ipairs(ns.Quests and ns.Quests.RewardItems() or {}) do
        if q.id then
            -- QuestieDB knows the quest's level and whether it's done in a dungeon.
            local info
            if q.questID and ns.QuestDB and ns.QuestDB.Info and _G.LibQuestieDB then
                local ok, i = ns.Try("QuestDB.Info", ns.QuestDB.Info, q.questID)
                info = ok and i or nil
            end
            -- (In your log: always a candidate.)
            local kind, size, where = ns.Quests.GroupInfo(q.questID, q.zone, q.group)
            add(bySlot, q.id, { kind = "quest", quest = q.title or q.quest, choice = q.choice, complete = q.complete,
                                 group = size or q.group, questID = q.questID, qlevel = q.level or (info and info.level),
                                 dungeon = (kind == "dungeon") and (where or "a dungeon") or nil, raid = kind == "raid" or nil })
            counts.quest = counts.quest + 1
        end
    end
    -- Quests you haven't picked up yet (QuestieDB): near your level, and a
    -- dungeon quest only when its dungeon is one to run now.
    for _, rw in ipairs(ns.QuestDB and ns.QuestDB.rewards or {}) do
        breathe()
        local ok, info = ns.Try("QuestDB.Info", ns.QuestDB.Info, rw.quest)
        local ql = ok and info and tonumber(info.level)
        if ok and info and not info.inLog and not (ql and (ql < level - b.questBelow or ql > level + b.ahead))
            and not (info.raid and level < 55) then
            local k, _, w = ns.Quests.GroupInfo(rw.quest)
            local dungeon = k == "dungeon" and (w or "a dungeon") or nil
            local dlo, dhi = dungeonLevels(w)
            if not (dungeon and dlo and not R.DungeonNow(dlo, dhi, false, level)) then
                add(bySlot, rw.item, { kind = "quest", quest = info.name, questID = rw.quest, pickup = true, starter = info.starter,
                                       zone = info.zone, needs = info.needs, qlevel = info.level,
                                       -- (Its chain's first step may need a higher level than it does.)
                                       req = ns.QuestDB.LevelNeeded and ns.QuestDB.LevelNeeded(info) or info.req,
                                       firstHow = info.first and info.first.how, books = info.books,
                                       chain = info.first and ns.QuestDB.ChainText(info.first) or nil, nextStep = info.nextStep,
                                       dungeon = dungeon, raid = info.raid })
                counts.quest = counts.quest + 1
            end
        end
    end
    -- AtlasLoot entries: the other faction's are skipped (R.OtherFaction).
    for _, e in ipairs(R.atlas or {}) do
        -- (AtlasLoot gives every dungeon a range: one without is a raid or world boss.)
        local how = not R.OtherFaction(e)
            and dungeonCandidate(e.instance, e.lo, e.hi, e.raid or not e.lo, level, soon)
        if how then
            add(bySlot, e.id, { kind = "dungeon", instance = e.instance, boss = e.boss, lo = e.lo, hi = e.hi, rate = e.rate,
                                raid = e.raid, atlas = true, quick = how == "quick" or nil, soon = how == "soon" or nil })
            counts.dungeon = counts.dungeon + 1
        end
    end
    -- Forever's new dungeons (not loaded by AtlasLoot; see Data.lua).
    for _, d in ipairs(D.ForeverDungeons) do
        local how = dungeonCandidate(d.name, d.lo, d.hi, d.raid, level, soon)
        for _, bb in ipairs(how and d.loot or {}) do
            for _, id in ipairs(bb[2]) do
                if not R.atlasByItem[id] then
                    add(bySlot, id, { kind = "dungeon", instance = d.name, boss = bb[1], lo = d.lo, hi = d.hi, raid = d.raid, atlas = true,
                                      quick = how == "quick" or nil, soon = how == "soon" or nil })
                    counts.dungeon = counts.dungeon + 1
                end
            end
        end
    end
    for _, l in ipairs(journalLoot() or {}) do
        local lo, hi
        if type(l) == "table" then lo, hi = dungeonLevels(l.instance) end
        local how = type(l) == "table" and type(l.id) == "number" and dungeonCandidate(l.instance, lo, hi, false, level, soon)
        if how then
            add(bySlot, l.id, { kind = "dungeon", instance = l.instance, boss = l.boss, lo = lo, hi = hi,
                                quick = how == "quick" or nil, soon = how == "soon" or nil })
            counts.dungeon = counts.dungeon + 1
        end
    end
    for id, rec in pairs(ns.db.seenLoot or {}) do
        local lo, hi = dungeonLevels(rec.instance)
        local how = dungeonCandidate(rec.instance, lo, hi, false, level, soon)
        if how then
            local kills = rec.boss and ns.db.seenKills and ns.db.seenKills[rec.boss]
            local observed = (kills and kills >= 3) and math.min(100, rec.n / kills * 100) or nil
            add(bySlot, id, { kind = "dungeon", instance = rec.instance, boss = rec.boss, lo = lo, hi = hi, seen = rec.n,
                              rate = observed, observed = observed ~= nil, kills = kills,
                              quick = how == "quick" or nil, soon = how == "soon" or nil })
            counts.dungeon = counts.dungeon + 1
        end
    end
    -- Crafting: what your characters know, or can learn soon at their level.
    for key, char in pairs(ns.db.chars) do
        local cap = skillCap(tonumber(char.level) or level)
        for prof, rec in pairs(char.recipes or {}) do
            for name, r in pairs(rec.list or {}) do
                breathe()
                if r.item then
                    local learned = r.learned ~= false
                    local ok = true
                    if not learned then
                        local skill, gap = recipeGap(char, prof, name, r.item)
                        -- (Skill not known: kept, as before; its "where" says so.)
                        if skill and (gap > b.craftSoon or skill > cap) then ok = false end
                    end
                    -- Required level in the band (checked again in forSlot once loaded).
                    local req = ok and R.ReqLevel(r.item)
                    if req and (req < level - b.craftBelow or req > level + b.ahead) then ok = false end
                    if ok then
                        add(bySlot, r.item, { kind = "craft", prof = prof, recipe = name, learned = learned,
                                              source = r.source, who = ns.CharLabel(char, key), mine = (char == ns.char) })
                        counts.craft = counts.craft + 1
                    end
                end
            end
        end
    end
    -- The auction house: gear for your level band only, judged by its
    -- required level (saved once known; until then it's asked for and left out).
    for itemID in pairs(ns.db.prices) do
        breathe()
        local classID = instant and select(6, instant(itemID))
        if classID == nil or classID == 2 or classID == 4 then
            local req = R.ReqLevel(itemID)
            if req == nil then
                wantLoad(itemID)
            elseif req >= level - b.ahBelow and req <= level + b.ahAbove then
                add(bySlot, itemID, { kind = "ah" })
                counts.ah = counts.ah + 1
            end
        end
    end
    return bySlot, counts
end

-- Nothing built yet (just logged in): start building in the background and
-- answer "nothing yet" meanwhile, so the first page open doesn't freeze.
local EMPTY = {}
function R.BuildIndex()
    -- A page asked for research: bring it up to date in the background
    -- (only while the window is open; see kick).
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

-- Where a recipe's pattern comes from: Research owns the answer.
--   R.PatternWay(recipe, train)            the easiest way, in a few words
--   R.PatternWays(recipe, train, source)   every way, one line each (details)
-- Both apply the same faction rule: a vendor who won't sell to you, or a
-- dungeon deep in the other faction's land (The Deadmines for the Horde),
-- isn't a way for you.
local function myDungeon(instance)
    local home = instance and D.DungeonFaction[instance]
    return not (home and home ~= UnitFactionGroup("player"))
end
-- The AtlasLoot drop for a pattern, when it's somewhere you'd go.
local function patternDropForYou(recipe)
    local drop = R.PatternDrop(recipe)
    if drop and myDungeon(drop.instance) then return drop end
end
R.PatternDropForYou = patternDropForYou

-- Every way to get a recipe, one readable line each, easiest first: your
-- trainer, where the pattern is sold or drops (Questie), a dungeon drop
-- (AtlasLoot), the auction house. source: the profession window's own
-- source text for the recipe, if any.
function R.PatternWays(recipe, train, source)
    local out = {}
    local QD = ns.QuestDB
    local qdText = QD and QD.PatternSourceText and QD.PatternSourceText(recipe)
    if train and (train.fromTrainer or not qdText) then out[#out + 1] = ns.Professions.TrainText(train) end
    if source and source ~= "" then out[#out + 1] = source end
    if qdText then out[#out + 1] = qdText end
    local drop = patternDropForYou(recipe)
    if drop then
        out[#out + 1] = "drops in " .. drop.instance .. (drop.boss and (", " .. drop.boss) or "")
            .. (drop.rate and (" " .. R.FormatRate(drop.rate)) or "")
    end
    local patternID, price = ns.Prices.PatternFor(recipe)
    if price then out[#out + 1] = "pattern on the AH ~" .. ns.Money(price)
    elseif patternID then out[#out + 1] = "pattern seen on the AH" end
    return out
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
    local drop = patternDropForYou(recipe)
    if drop then return "pattern drops in " .. drop.instance end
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
-- How much more skill you need for a recipe you don't know yet (0 for an
-- alt's recipe: they're the one to learn it). Just the number, without
-- R.CraftHow's sentence and its pattern lookups (R.Reachable asks this for
-- every craft find, every slot).
function R.CraftGap(src, itemID)
    local train = ns.Professions.TrainInfo(src.recipe, itemID, src.prof)
    return train and src.mine and train.gap or 0
end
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

-- Where to get an item, in one short line, for its tooltip ("Get it from
-- ..."). Only reads the last answer (it never starts the research): the
-- same pick R.BestNow makes for the item, worded by R.Describe's short form.
-- Returns the text, or nil when the research hasn't seen the item.
function R.WhereFor(itemID)
    if not itemID then return end
    -- Every way the research found it (any slot it fits).
    local finds = { quest = {}, dungeon = {}, ah = {}, craft = {} }
    local any = false
    for key, out in pairs(R.memo) do
        if key:find(":3$") then
            for kind, list in pairs(out) do
                for _, f in ipairs(list) do
                    if f.id == itemID and finds[kind] then finds[kind][#finds[kind] + 1] = f any = true end
                end
            end
        end
    end
    -- Not in the lists (not among a slot's best few): its sources in the index.
    if not any and index then
        local _, link, _, _, reqLevel = C.GetItemInfo(itemID)
        if link then reqLevel = ns.Gear.UseLevel(link) end   -- (armor your class learns later counts as later)
        local cmp = link and ns.Gear.Compare(link)
        for _, slots in pairs(index) do
            local e = slots[itemID]
            if e and cmp then
                for _, src in ipairs(e.sources or {}) do
                    local list = finds[src.kind]
                    if list then list[#list + 1] = { id = itemID, link = link, cmp = cmp, source = src, reqLevel = reqLevel or 0 } any = true end
                end
                break
            end
        end
    end
    if not any then return end
    -- The same choice as the Gear page; something for later (none reachable
    -- now): a quest or dungeon first, the auction house last.
    local best = R.BestNow(finds)
    if not best then
        for _, kind in ipairs({ "quest", "dungeon", "craft", "ah" }) do
            if finds[kind][1] then best = finds[kind][1] break end
        end
    end
    return best and R.Describe(best, "short", { plain = true })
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
-- your bags (you won the roll), redo the lists. The memo keeps each slot's
-- lists at several sizes (the same finds again), so the check uses one set
-- of the items found (and their names: Forever has some items twice under
-- one name). Bags says which items changed; only those are looked at. With
-- the window closed it's left until the window opens (once, over the set).
local findIDs, findNames, findsOf
local function findSet()
    if findsOf == R.memo and findIDs then return findIDs, findNames end
    findIDs, findNames, findsOf = {}, {}, R.memo
    for _, out in pairs(R.memo) do
        for _, list in pairs(out) do
            for _, f in ipairs(list) do
                local id = rawget(f, "id")
                if id then
                    findIDs[id] = true
                    local n = type(f.link) == "string" and f.link:match("%[(.-)%]")
                    if n then findNames[n] = true end
                end
            end
        end
    end
    return findIDs, findNames
end
R.FindSet = findSet
local ownCheckPending = false
local function checkOwned(changed)
    local ids, names = findSet()
    if changed then
        for id in pairs(changed) do
            local n = C.GetItemInfo(id)
            if (ids[id] or (n and names[n])) then
                -- (The find itself, or one sharing its name.)
                for fid in pairs(ids) do
                    if (fid == id or (n and C.GetItemInfo(fid) == n)) and owned(fid) then refresh("owned " .. fid) return end
                end
            end
        end
        return
    end
    for id in pairs(ids) do
        if owned(id) then refresh("owned " .. id) return end
    end
end
ns:Listen("BAGS_CHANGED", function(changed)
    if not next(R.memo) then return end
    if not windowOpen() then ownCheckPending = true return end
    checkOwned(type(changed) == "table" and changed or nil)
end)
-- The window opened: bring the research up to date (it only runs while
-- the window is open), and catch up on loot picked up meanwhile.
ns:Listen("UI_SHOWN", function()
    if ownCheckPending then ownCheckPending = false pcall(checkOwned, nil) end
    kick()
end)
function R.Worth(itemID, link, reqLevel, cmp)
    if not (link and cmp) then return false end
    local level = UnitLevel("player")
    if (reqLevel or 0) > level + R.Bands(level).ahead then return false end
    -- The one upgrade rule, as worth chasing (not your armor type: never).
    if not ns.Gear.IsUpgrade(cmp, true) then return false end
    if owned(itemID) then return false end
    return true
end

-- The candidate rules that need the item's required level (see R.Bands):
-- crafted and auction gear in their bands, and a wide-range dungeon's
-- drops only near your level.
local function sourceFits(src, req, level, b)
    if src.kind == "craft" then return req >= level - b.craftBelow and req <= level + b.ahead end
    if src.kind == "ah" then return req >= level - b.ahBelow and req <= level + b.ahAbove end
    if src.kind == "dungeon" and src.lo and src.hi and src.hi - src.lo > 8 and not src.soon then
        return req >= level - 7 and req <= level + 2
    end
    return true
end
-- Of two sources of one kind, the more useful: a recipe you know, a
-- dungeon for your level (not a quick run or one for later).
local function better(s, prev)
    if not prev then return true end
    if s.kind == "craft" then return s.mine and s.learned and not (prev.mine and prev.learned) end
    if s.kind == "dungeon" then return not (s.quick or s.soon) and (prev.quick or prev.soon) end
    return false
end
local standInsFor   -- (below, with the saved list)
local function forSlot(idx, slot, perKind)
    local level = UnitLevel("player")
    local b = R.Bands(level)
    local out = { quest = {}, dungeon = {}, ah = {}, craft = {} }
    for itemID, e in pairs(idx[slot] or {}) do
        breathe()
        local _, link, _, _, reqLevel = C.GetItemInfo(itemID)
        if link then reqLevel = ns.Gear.UseLevel(link) end   -- (armor your class learns later counts as later)
        if not link then wantLoad(itemID) end   -- (placed by its slot; details still loading)
        if link and (reqLevel or 0) <= level + b.ahead then
            local cmp = ns.Gear.Compare(link)
            if cmp and cmp.partial then waiting = waiting + 1 end
            if R.Worth(itemID, link, reqLevel, cmp) and (cmp.slot == slot or PAIRED[slot] == cmp.slot) then
                local seenKind = {}
                for _, s in ipairs(e.sources) do
                    -- Keep the most useful source of each kind that fits the rules.
                    if sourceFits(s, reqLevel or 0, level, b) and better(s, seenKind[s.kind]) then seenKind[s.kind] = s end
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
    -- Finds from the saved list whose items haven't loaded yet this session
    -- stand in for them (worked out for the same gear, spec and level), so a
    -- row never goes away just because its item is still loading.
    for _, f in ipairs(standInsFor and standInsFor(slot) or {}) do
        local list = out[f.source.kind]
        local dup = false
        for _, x in ipairs(list or {}) do if x.id == f.id then dup = true break end end
        if list and not dup then
            wantLoad(f.id)
            list[#list + 1] = f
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
    -- (The count of items loading only while it's shown: "Checking N items".)
    local parts = { provisional and "p" or "s", provisional and tostring(waiting) or "" }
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
            -- Dungeon loot (AtlasLoot, the journal) is read here the first
            -- time, a slice per frame; Questie's quest rewards are read the
            -- first time research needs them (they arrive a moment later).
            ensureJournal()
            if ns.QuestDB and ns.QuestDB.Ensure then ns.QuestDB.Ensure() end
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
        -- (Only items beyond those that were stuck last time count: after the
        -- one-minute give-up the lists stay held back for a later burst, as
        -- the game forgets items and they reload, instead of showing a pass
        -- with every unloaded dungeon drop missing.)
        stuckWaiting = math.min(stuckWaiting, waiting)
        if waiting - stuckWaiting > LOADING then loadSince = loadSince or GetTime() else loadSince = nil end
        local loading = loadSince ~= nil and (GetTime() - loadSince) < LOAD_GIVE_UP
        if loading and (savedShown or (index and not provisional)) then
            -- Keep the settled (or saved) lists on screen; the new candidates
            -- already answer tooltips.
            if savedShown or not index then index, R.Counts = idx, counts provisional = true end
        else
            index, R.Counts, R.memo = idx, counts, memo
            provisional = loading
            if not loading then stuckWaiting, loadSince = waiting, nil end
            savedShown = false
            -- A settled answer: saved for the next login (Phase 3), and
            -- told to those waiting for it (the dungeon you're in).
            if not loading then
                local sig = rebuildSig
                ns:Debounce("research-save", 1, function() saveLastGear(sig) end)
                ns:Debounce("research-ready", 0, function() ns:Fire("RESEARCH_READY") end)
            end
        end
        if loading then
            -- Look again soon (items keep arriving), rather than waiting
            -- for the 20-second arrival rebuild.
            ns:Debounce("research-settle", 3, function() refresh("settle") end)
        end
        if not dirty then self:Hide() end
        -- Redraw only when the answer is different from the one on screen.
        local sig = answerSig(R.memo, R.Counts)
        if ns.dev then
            local n = { quest = 0, dungeon = 0, ah = 0, craft = 0 }
            for _, out in pairs(R.memo or {}) do for k, l in pairs(out) do n[k] = (n[k] or 0) + #l end end
            -- (And what the quest finds come from: QuestieDB's reward list, and
            -- how many quest candidates this pass had.)
            local QD = ns.QuestDB
            ns.Trace("pass", (R.memo == memo) and "shown" or "kept", "waiting " .. waiting .. " reask " .. R.reasks .. (loading and " loading" or "") .. (provisional and " prov" or "") .. (savedShown and " saved" or ""),
                string.format("q%d d%d ah%d c%d", n.quest, n.dungeon, n.ah, n.craft),
                (sig ~= lastAnswer and "CHANGED" or "same") .. string.format(" | quest candidates %d, QuestieDB %s (%s rewards)",
                    counts and counts.quest or -1, tostring(QD and QD.status), QD and QD.rewards and #QD.rewards or "no"))
        end
        if sig ~= lastAnswer then
            lastAnswer = sig
            if ns.RefreshUI then ns.RefreshUI("RESEARCH") end
        end
    end
end)
-- Something changed: mark it out of date. It's redone in the background
-- only while the window (or its docked panel) is open; opening it brings
-- the research up to date. Tooltips, the Character window's slot hover and
-- dungeon arrival only read the last answer, so nothing runs while you just play.
refresh = function(why)
    if ns.dev then ns.Trace("refresh", why) end
    dirty = true
    if windowOpen() then worker:Show() end
end
kick = function()
    if not windowOpen() then return end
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
-- It's the best find per slot with where to get it (and the slot's best
-- find of each kind), kept with a signature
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
    local ok, s, _, _, guess = ns.Try("GetSpec", ns.GetSpec, ns)
    parts[#parts + 1] = ok and s and (tostring(s.name) .. "/" .. tostring(s.role) .. "/" .. tostring(s.w) .. (guess and "?" or "")) or "?"
    for _, slot in ipairs(D.SlotOrder) do
        local link = GetInventoryItemLink("player", slot)
        parts[#parts + 1] = link and (link:match("item:[%-%d:]+") or link) or ""
    end
    -- Which add-ons the answer could read: an answer worked out without
    -- AtlasLoot or Questie isn't shown once they're installed (or the other
    -- way round); the research starts over instead.
    parts[#parts + 1] = (R.HasAtlasLoot() and "A" or "-") .. ((ns.QuestDB and ns.QuestDB.Has()) and "Q" or "-")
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
-- A saved find's comparison: the saved numbers. They were worked out for
-- the same level, spec and equipped items (the saved list shows only while
-- those match), so they're still right; working them out again meant
-- reading every item's tooltip on the first draw after login, a hitch.
-- Each saved find: { n = "slot,itemID,reqLevel,delta,size,pct,cmpSlot,offType", link, src }.
local function savedNums(s)
    local t = {}
    for x in (type(s.n) == "string" and s.n or ""):gmatch("([^,]*),?") do t[#t + 1] = tonumber(x) or false end
    return t[1] or nil, t[2] or nil, t[3] or 0, t[4] or 0, t[5] or nil, t[6] or nil, t[7] or nil, t[8] == 1
end
local function savedCmp(s)
    local _, _, _, delta, size, pct, slot, offType = savedNums(s)
    return { delta = delta, size = size, pct = pct, slot = slot, offType = offType or nil,
             current = slot and GetInventoryItemLink("player", slot) or nil, saved = true }
end
local SAVED_MT = { __index = function(f, k)
    if k == "cmp" then
        local cmp = savedCmp(rawget(f, "saved"))
        rawset(f, "cmp", cmp)
        return cmp
    end
end }
-- The saved finds as stand-ins, by slot: only those whose item hasn't
-- loaded yet, only for the gear, spec and level they were worked out for,
-- and never a quest you've done since.
local standCache
standInsFor = function(slot)
    local store = ns.db and ns.db.lastGear
    local e = type(store) == "table" and store.v == LASTGEAR_VERSION and ns.char and store[ns:CharKey()]
    if type(e) ~= "table" or type(e.list) ~= "table" or type(e.sig) ~= "string" then return nil end
    if e.sig ~= R.GearSig() then return nil end
    if not (standCache and standCache.e == e and standCache.t == e.t) then
        standCache = { e = e, t = e.t, bySlot = {} }
        for _, sv in ipairs(e.list) do
            local sl, id, req
            if type(sv) == "table" then sl, id, req = savedNums(sv) end
            local kind = type(sv) == "table" and type(sv.src) == "table" and sv.src.kind
            if sl and id and kind and type(sv.link) == "string" then
                local t = standCache.bySlot[sl] or {}
                standCache.bySlot[sl] = t
                t[#t + 1] = { id = id, req = req, sv = sv, kind = kind }
            end
        end
    end
    local out = {}
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    for _, x in ipairs(standCache.bySlot[slot] or {}) do
        local qid = x.sv.src.questID
        if not C.GetItemInfo(x.id) and not (x.kind == "quest" and qid and done and done(qid)) then
            local src = {}
            for k, v in pairs(x.sv.src) do src[k] = v end
            out[#out + 1] = setmetatable({ id = x.id, link = x.sv.link, reqLevel = x.req, source = src, saved = x.sv, standIn = true }, SAVED_MT)
        end
    end
    return out
end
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
    if type(e) ~= "table" or type(e.list) ~= "table" or type(e.sig) ~= "string" or #e.list == 0 then return end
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
    if ns.dev then ns.Trace("saved answer shown") end
end
-- Saved after a fresh answer settles, for the signature it was worked out for.
saveLastGear = function(sig)
    if not (sig and index and not provisional and not savedShown and ns.char) then return end
    if rebuild or R.GearSig() ~= sig then return end   -- (worked out for gear you no longer wear)
    local list = {}
    local kept = {}
    local function keep(slot, f)
        -- (f.cmp: a stand-in's saved numbers come through its metatable.)
        local cmp = f and f.cmp
        if not (cmp and type(f.id) == "number" and f.link) then return end
        local k = slot .. ":" .. f.id .. ":" .. tostring((f.source or {}).kind)
        if kept[k] then return end
        kept[k] = true
        local src = {}
        for k, v in pairs(f.source or {}) do
            local t = type(v)
            if t == "string" or t == "number" or t == "boolean" then src[k] = v end
        end
        local n = { slot, f.id, f.reqLevel or 0, math.floor((cmp.delta or 0) * 100 + 0.5) / 100,
                    cmp.size and math.floor(cmp.size + 0.5) or "", cmp.pct and math.floor(cmp.pct * 10 + 0.5) / 10 or "", cmp.slot or "",
                    cmp.offType and 1 or "" }
        for i = 1, 8 do n[i] = tostring(n[i]) end
        list[#list + 1] = { n = table.concat(n, ","), link = f.link, src = src }
    end
    for _, slot in ipairs(D.SlotOrder) do
        local ok, best = ns.Try("Research.BestNow", R.BestNow, slot)
        best = ok and best or nil
        keep(slot, best)
        -- Also each slot's best find of every kind (the best you can get now,
        -- and the best for later when that's another): Overview's rows, Coming
        -- up and the Gear page's other ways are made from these, so they show
        -- right after login, and they stand in for items still loading (see
        -- standInsFor). They never change the best find: it was picked with
        -- them in the list.
        local okF, finds = ns.Try("Research.ForSlot", R.ForSlot, slot, 3)
        for _, kind in ipairs(KINDS) do
            local found = okF and finds and finds[kind] or {}
            local now
            for _, f in ipairs(found) do if R.Reachable(f) then now = f break end end
            if now then keep(slot, now) end
            if found[1] then keep(slot, found[1]) end
        end
    end
    -- (Nothing found isn't worth showing next login: it would read as
    -- "nothing to chase" before this session's research has looked.)
    lastGearStore()[ns:CharKey()] = #list > 0 and { sig = sig, t = time(), list = list } or nil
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
    if src.kind == "dungeon" then
        -- Raids aren't somewhere you can go until 55.
        if (src.raid or not src.lo) and level < 55 then return false end
        -- "Now": from 2 levels below its range (the same rule as Coming soon).
        if src.lo and level < src.lo - 2 then return false end
        -- Below its range: a quick run (no XP) only for a Big upgrade.
        if src.hi and level > src.hi + 2 then
            if level > src.hi + 5 or ns.Gear.SizeWord(f.cmp) ~= "Big" then return false end
        end
        -- A wide range (Maraudon, SM Cathedral): only what you can wear near your level.
        if src.lo and src.hi and src.hi - src.lo > 8 and ((f.reqLevel or 0) < level - 7 or (f.reqLevel or 0) > level + 2) then return false end
    end
    -- A quest you can't pick up yet, or well above you, belongs to later.
    if src.kind == "quest" and ((src.req and src.req > level) or (src.qlevel and src.qlevel > level + 3)) then return false end
    -- A recipe you'd need a lot more skill for isn't a "now" upgrade.
    if src.kind == "craft" and not src.learned then
        local ok, gap = ns.Try("Research.CraftGap", R.CraftGap, src, f.id)
        if ok and (gap or 0) > R.Bands(level).craftNow then return false end
    end
    return true
end

-- Slots dungeons rarely fill early on (necklaces and trinkets drop late,
-- head pieces below 25): there the auction house may fill an empty or
-- clearly weak slot (an item 5 or more levels behind) even when a smaller
-- upgrade from elsewhere exists.
local AH_SLOTS = { [2] = true, [13] = true, [14] = true }
local function ahSlotException(slot, level)
    if not slot then return false end
    if not (AH_SLOTS[slot] or (slot == 1 and level < 25)) then return false end
    local link = GetInventoryItemLink("player", slot)
    if not link then return true end
    local _, _, _, ilvl, req = C.GetItemInfo(link)
    if req and req > 0 then return req <= level - 5 end
    return ilvl ~= nil and ilvl < level - 5
end
R.AHSlotException = ahSlotException

-- The one best thing to chase for a slot, the same everywhere (the Gear
-- page, the slot's hover in the Character window, an item's tooltip): the
-- biggest upgrade you can get now. Ties go to a quest or dungeon, then
-- crafting. When one of your professions can make it (or an alt already
-- knows how), making it beats buying it.
-- The auction house is the exception, not the plan: it costs gold that's
-- better spent on training and repairs, and dungeons and quests are the fun
-- part. It's suggested only when nothing else is within reach for the
-- slot, or it's clearly better (half again) and you can afford it without
-- touching your safety net (and see ahSlotException). The same item from a
-- dungeon or quest shows as that, not the auction house.
-- R.BestNow(slot), or R.BestNow(finds, slot) for lists already in hand.
local AH_MUCH_BETTER = 1.5
function R.BestNow(slotOrFinds, slot)
    local finds = type(slotOrFinds) == "table" and slotOrFinds or R.ForSlot(slotOrFinds, 3)
    slot = slot or (type(slotOrFinds) == "number" and slotOrFinds) or nil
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
        local factor = ahSlotException(slot, UnitLevel("player")) and 1 or AH_MUCH_BETTER
        if not other or (affordable and ah.cmp.delta >= other.cmp.delta * factor and ah.cmp.delta > other.cmp.delta) then best = ah end
    end
    if best and (best.source or {}).kind ~= "craft" then
        for _, f in ipairs(finds.craft or {}) do
            local s = f.source or {}
            if f.id == best.id and (s.mine or s.learned) and R.Reachable(f) then return f end
        end
    end
    return best
end
-- The best of each way for a slot, for the Gear page's "other ways" line:
-- { quest = f, dungeon = f, craft = f, ah = f } (what you can get now). The
-- auction house is there only by the same rule as BestNow: when nothing
-- else is within reach, or BestNow picked it.
function R.OptionsFor(slot, finds)
    finds = finds or R.ForSlot(slot, 3)
    local out = {}
    for _, kind in ipairs(KINDS) do
        for _, f in ipairs(finds[kind] or {}) do
            if R.Reachable(f) and (not out[kind] or f.cmp.delta > out[kind].cmp.delta) then out[kind] = f end
        end
    end
    if out.ah and (out.quest or out.dungeon or out.craft) then
        local best = R.BestNow(finds, slot)
        if not (best and best.source and best.source.kind == "ah") then out.ah = nil end
    end
    return out
end
R.Best = R.BestNow

-- What you'd want from one dungeon: upgrades for your spec and recipe
-- patterns you haven't learned, each with its boss and drop chance.
-- Returns a list of { link, id, boss, rate, cmp (gear), pattern (true), prof,
-- source }, and whether it's the full answer (the research has run this
-- session). It only reads what the research found, never starts it: before
-- that only the saved lists' finds are known, so "nothing here" can't be said.
function R.WantedHere(instance)
    if not instance or instance == "" then return {}, false end
    local key = norm(instance)
    local function here(name)
        local k = norm(name)
        return k ~= "" and (k == key or (#k > 5 and #key > 5 and (k:find(key, 1, true) or key:find(k, 1, true))))
    end
    local out, seen = {}, {}
    -- Gear upgrades.
    if index then
        for _, slots in pairs(index) do
            for itemID, e in pairs(slots) do
                if not seen[itemID] then
                    for _, src in ipairs(e.sources) do
                        if src.kind == "dungeon" and here(src.instance) then
                            local _, link, _, _, reqLevel = C.GetItemInfo(itemID)
                            if link then reqLevel = ns.Gear.UseLevel(link) end   -- (armor your class learns later counts as later)
                            local cmp = link and ns.Gear.Compare(link)
                            if R.Worth(itemID, link, reqLevel, cmp) then
                                seen[itemID] = true
                                out[#out + 1] = { id = itemID, link = link, boss = src.boss, rate = src.rate, cmp = cmp, source = src }
                            end
                            break
                        end
                    end
                end
            end
        end
    else
        -- (Only the lists saved last session: each slot's best finds.)
        for _, o in pairs(R.memo) do
            for _, f in ipairs(o.dungeon or {}) do
                local src = f.source or {}
                if not seen[f.id] and here(src.instance) and f.cmp then
                    seen[f.id] = true
                    out[#out + 1] = { id = f.id, link = f.link, boss = src.boss, rate = src.rate, cmp = f.cmp, source = src }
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
                out[#out + 1] = { id = e.id, link = link, boss = e.boss, rate = e.rate, pattern = true, prof = prof,
                                  source = { kind = "dungeon", instance = e.instance, boss = e.boss, rate = e.rate } }
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.cmp ~= nil) ~= (b.cmp ~= nil) then return a.cmp ~= nil end
        if a.cmp and b.cmp and a.cmp.delta ~= b.cmp.delta then return a.cmp.delta > b.cmp.delta end
        return (a.rate or 0) > (b.rate or 0)
    end)
    -- Full: the research ran (and settled), with the dungeon loot read.
    local full = index ~= nil and not provisional and (R.atlas ~= nil or R.atlasTried or not R.HasAtlasLoot())
    return out, full
end

-- Coming soon: upgrades you can't wear yet but will within `levels` levels,
-- soonest first. Each entry is a ForSlot entry plus .slot.
-- (levels: how far ahead; by default the candidates' own horizon, R.Bands().ahead.)
function R.ComingSoon(levels)
    local level = UnitLevel("player")
    local b = R.Bands(level)
    levels = levels or b.ahead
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
                -- A recipe you'd need much more skill (and the pattern) for isn't
                -- "level N brings": only one your trainer teaches, within 25 skill.
                local farCraft = false
                if src.kind == "craft" and not src.learned then
                    local train = ns.Professions.TrainInfo(src.recipe, e.id, src.prof)
                    farCraft = not (train and train.fromTrainer and (train.gap or 0) <= b.craftSoon)
                end
                -- (A quick run below your level is for now, not later.)
                if when > level and when <= level + levels and not seen[e.id] and not raidLater and not farCraft and not src.quick then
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
        local req = ns.Gear.UseLevel(u.link)
        local id = C.ItemID(u.link)
        if req == nextL and not seen[id] then seen[id] = true out.items[#out.items + 1] = u.link end
    end
    for _, e in ipairs(R.ComingSoon(1)) do
        if #out.items < 3 and not seen[e.id] then seen[e.id] = true out.items[#out.items + 1] = e.link end
    end
    return out
end

-- Where to get it: the one wording every page uses.
--   R.Describe(f)                 the long form: one line and a detail line
--                                 ("How to learn it: ...") for the Gear page's rows
--   R.Describe(f, "short", opts)  one plain line: "Uldaman · Ironaya · 38% drop ·
--                                 Lvl 41-51 · bring a group" (rows, tooltips, cards)
-- opts (short form): noBoss (narrow docked page), here (the dungeon you're in:
-- just boss and drop chance), plain (no colors, for item tooltips).
local function hue(hex, text, opts) if opts and opts.plain then return text end return "|cff" .. hex .. text .. "|r" end
-- "Bring a group" as a small icon on screen (words in plain text: chat,
-- shared notes). The orange words were the loudest thing on every dungeon
-- row (audit, 2026-12-06).
local function groupMark(opts)
    if opts and opts.plain then return "bring a group" end
    return ns.GROUP_ICON or "|TInterface\\Icons\\INV_Misc_GroupNeedMore:14:14:0:0:64:64:5:59:5:59|t"
end
-- A quest source's chain right now: its track and what to do next ("hand
-- in Blood in the Streets to ..."). Live, not the text saved with the
-- research (that was right when the research ran). nil: no chain.
function R.ChainNow(src)
    local QDx = ns.QuestDB
    if not (src and src.questID and QDx and QDx.Chain) then return end
    local ok, chain = ns.Try("QuestDB.Chain", QDx.Chain, src.questID)
    if not (ok and chain) then return end
    local nextText = QDx.ChainNext(chain)
    return nextText and (QDx.ChainTrack(chain) .. "  " .. nextText) or nil
end
-- Where gear sold on the auction house also drops out in the world (Forever's
-- QuestieDB): the enemies nearest your level, how many others, and chests or
-- lockboxes. Nil when nothing drops it or Questie isn't there. Fixed game
-- data: read once per item. (2026-12-06: a Kaleidoscope Chain said only
-- "Auction house"; "it should say where it drops and say or buy on AH".)
local worldDrops = {}
function R.WorldDrop(itemID)
    local hit = worldDrops[itemID]
    if hit ~= nil then return hit or nil end
    local L = _G.LibQuestieDB
    if not (itemID and L and L.Item and L.Item.npcDrops and L.Npc) then return nil end
    local I, N = L.Item, L.Npc
    local out = { mobs = {}, total = 0 }
    local okD, drops = pcall(I.npcDrops, itemID)
    for _, npc in ipairs(okD and type(drops) == "table" and drops or {}) do
        out.total = out.total + 1
        local ok, e = pcall(function()
            local lo, hi, zid = N.minLevel(npc), N.maxLevel(npc), N.zoneID(npc)
            local zone = zid and ns.C.AreaName(zid)
            -- Inside a dungeon: Forever's data has its spawns at -1, -1.
            local inside
            local okS, sp = pcall(function() return N.spawns and N.spawns(npc) end)
            if okS and type(sp) == "table" then
                inside = true
                for _, pts in pairs(sp) do
                    for _, pt in ipairs(type(pts) == "table" and pts or {}) do
                        if type(pt) == "table" and pt[1] and pt[1] >= 0 then inside = false end
                    end
                end
            end
            if lo and zone then return { name = N.name(npc), lo = lo, hi = hi or lo, zone = zone, dungeon = inside or nil } end
        end)
        if ok and e and e.name then out.mobs[#out.mobs + 1] = e end
    end
    local okO, objs = pcall(function() return I.objectDrops and I.objectDrops(itemID) end)
    out.chests = okO and type(objs) == "table" and #objs > 0 or nil
    local okI, boxes = pcall(function() return I.itemDrops and I.itemDrops(itemID) end)
    for _, b in ipairs(okI and type(boxes) == "table" and boxes or {}) do
        local okN, name = pcall(I.name, b)
        if okN and name and name:find("Lockbox") then out.lockboxes = true else out.containers = true end
    end
    if out.total == 0 and not out.chests and not out.lockboxes and not out.containers then
        worldDrops[itemID] = false
        return nil
    end
    local level = UnitLevel("player")
    local function off(e) return math.abs((e.lo + e.hi) / 2 - level) end
    -- Out in the world first (no group needed), then nearest your level.
    table.sort(out.mobs, function(a, b)
        if (a.dungeon or false) ~= (b.dungeon or false) then return not a.dungeon end
        if off(a) ~= off(b) then return off(a) < off(b) end
        return a.name < b.name
    end)
    worldDrops[itemID] = out
    return out
end
-- "Bloodscalp Shaman (33-34, Stranglethorn Vale), ... and 4 more, chests
-- and lockboxes" (n enemies named; short: just the first's name and zone).
local function dropText(wd, n, short)
    local bits = {}
    for i = 1, math.min(n, #wd.mobs) do
        local e = wd.mobs[i]
        bits[#bits + 1] = short and (e.name .. " in " .. e.zone)
            or (e.name .. " (" .. (e.lo == e.hi and e.lo or (e.lo .. "-" .. e.hi)) .. ", " .. e.zone .. (e.dungeon and ", dungeon" or "") .. ")")
    end
    local more = wd.total - #bits
    local text = table.concat(bits, ", ")
    if more > 0 then text = text .. (text ~= "" and (short and " and others" or (" and " .. more .. " more")) or (more .. " enemies")) end
    if short then return text ~= "" and text or nil end
    local extra = {}
    if wd.chests then extra[#extra + 1] = "chests" end
    if wd.lockboxes then extra[#extra + 1] = "lockboxes" end
    if wd.containers then extra[#extra + 1] = "containers" end
    if #extra > 0 then text = text .. (text ~= "" and ", " or "") .. table.concat(extra, " and ") end
    return text
end

local function shortForm(f, opts)
    opts = opts or {}
    local src = f.source or {}
    local parts = {}
    local function add(x) if x and x ~= "" then parts[#parts + 1] = x end end
    -- The group icon sticks to the part before it (no " · ", no line break
    -- between): it wrapped onto a line of its own (tour, 2026-12-06).
    local function addMark(m)
        if opts.plain or #parts == 0 then add(m) else parts[#parts] = parts[#parts] .. "\194\160" .. m end
    end
    if src.kind == "dungeon" then
        if not opts.here then add(src.instance or "Dungeon") end
        -- (brief: the place and its group icon only; the boss, drop chance
        -- and levels are in the row's details. Audit, 2026-12-06.)
        if not opts.noBoss and not opts.brief then add(src.boss) end
        if not opts.brief then add(src.rate and (R.FormatRate(src.rate) .. " drop") or (opts.here and "drop chance unknown" or nil)) end
        if not opts.here then
            if not opts.brief then add((src.lo and src.hi) and ("Lvl\194\160" .. src.lo .. "-" .. src.hi) or nil) end
            if src.raid then add(hue("f0a040", "raid", opts)) else addMark(groupMark(opts)) end
        end
    elseif src.kind == "quest" then
        if src.pickup and (src.books or 0) > 0 then
            -- A librarian's reward: library books to hand in first.
            add("Quest: " .. (src.quest or "?"))
            add(hue("f0a040", "hand in " .. src.books .. " more library book" .. (src.books > 1 and "s" or ""), opts))
        elseif src.pickup and src.needs then
            -- Can't pick it up yet: say what comes first (the details say where it starts).
            add("Quest: " .. (src.quest or "?") .. (src.qlevel and (" [" .. src.qlevel .. "]") or ""))
            add(hue("f0a040", R.ChainNow(src) or src.nextStep or ("do " .. src.needs .. " first"), opts))
        elseif src.pickup then add("Quest: " .. (src.quest or "?") .. (src.qlevel and (" [" .. src.qlevel .. "]") or "")) add(src.zone)
        else add((src.quest or "Quest") .. (src.complete and " (ready to turn in)" or " (in your log)")) end
        if src.raid then add(hue("f0a040", "raid", opts))
        elseif src.dungeon or (src.group or 0) >= 5 then addMark(groupMark(opts)) end
    elseif src.kind == "ah" then
        local price = ns.Prices.Market(f.id)
        local _, days = ns.Prices.Demand(f.id)
        -- Drops out in the world too: where first, then "or buy" it.
        local wd = R.WorldDrop(f.id)
        local drop = wd and dropText(wd, 1, true)
        if drop then
            add("Drops: " .. drop)
            add("or buy " .. (price and ("about " .. ns.Money(price)) or "on the auction house")
                .. ((price and days and days < 2) and hue("9a9ca3", " (seen once)", opts) or ""))
        else
            add("Auction house")
            add(price and ("about " .. ns.Money(price) .. ((days and days < 2) and hue("9a9ca3", " (seen once)", opts) or "")))
        end
        if price and price > GetMoney() then add(hue("f0a040", "can't afford yet (you have " .. ns.Money(GetMoney()) .. ")", opts))
        elseif price and ns.Gold and not ns.Gold.Affordable(price) then add(hue("f0a040", "dips into your safety net", opts)) end
    else
        if src.learned then
            add(src.prof or "Craft")
            add(src.mine and "you know it" or ((src.who or "an alt") .. " knows it"))
        else
            local ok, how = ns.Try("Research.CraftHow", R.CraftHow, src, f.id)
            how = ok and how or nil
            -- (brief: just "Blacksmithing 165"; where the pattern drops is in
            -- the details. Audit, 2026-12-06.)
            if how and opts.brief then how = how:match("^(.-) · ") or how end
            add(how or (src.prof or "Craft"))
        end
    end
    local text = table.concat(parts, "  ·  ")
    if opts.plain then text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    return text
end
function R.Describe(entry, form, opts)
    if form == "short" then return shortForm(entry, opts) end
    local s = entry.source
    local text
    local detail
    if s.kind == "quest" and s.pickup then
        text = "pick up " .. (s.quest or "a quest") .. (s.qlevel and (" [" .. s.qlevel .. "]") or "")
            .. (s.starter and (" from " .. s.starter) or "") .. (s.zone and (" in " .. s.zone) or "")
        if (s.books or 0) > 0 then
            text = text .. " |cffff8040(hand in " .. s.books .. " more library book" .. (s.books > 1 and "s" or "") .. " first)|r"
            detail = "|cffffd100Library books:|r find them out in the world; the Quests page's Library tab shows where."
        elseif s.needs then
            text = text .. " |cffff8040(" .. (R.ChainNow(s) or s.nextStep
                or (s.needs == s.quest and "do its earlier part first") or ("do " .. s.needs .. " first")) .. ")|r"
            -- The chain, step by step (live).
            local okC, chain = false, nil
            if s.questID and ns.QuestDB.Chain then okC, chain = ns.Try("QuestDB.Chain", ns.QuestDB.Chain, s.questID) end
            if okC and chain then detail = "|cffffd100The chain:|r\n  " .. table.concat(ns.QuestDB.ChainLines(chain), "\n  ")
            elseif s.chain then detail = "|cffffd100The chain before it:|r " .. s.chain
            elseif s.firstHow then detail = "|cffffd100Start with " .. s.needs .. ":|r " .. s.firstHow end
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
        local wd = R.WorldDrop(entry.id)
        if wd then
            text = "drops from " .. dropText(wd, 3) .. "; or " .. (price and ("buy it for about " .. ns.Money(price)) or "buy it on the auction house")
        end
    else
        local who = s.mine and "You" or s.who
        if s.learned then
            text = s.prof .. ": " .. who .. (s.mine and " know" or " knows") .. " this recipe"
        else
            text = s.prof .. ": " .. (s.mine and "learn" or (s.who .. " could learn")) .. " " .. s.recipe
            local train = ns.Professions.TrainInfo(s.recipe, entry.id, s.prof)
            local parts = R.PatternWays(s.recipe, train, s.source)
            if #parts > 0 then
                detail = "|cffffd100How to learn it:|r " .. table.concat(parts, "; ")
            elseif ns.QuestDB and ns.QuestDB.Has() and not ns.QuestDB.nameIndexReady and not ns.QuestDB.PatternKnown(s.recipe) then
                detail = "|cff9a9a9aLooking up where to get the pattern...|r"
            else
                -- Without AtlasLoot or Questie the addon can't know where a
                -- pattern drops or is sold: say so, never guess "trainer".
                local missing = R.MissingSources()
                if #missing > 0 then
                    local fixes = {}
                    for _, m in ipairs(missing) do fixes[#fixes + 1] = m.fix end
                    detail = "|cfff0a040Where the pattern drops or is sold isn't known: " .. table.concat(fixes, "; ")
                        .. " (free on CurseForge), then /reload.|r"
                else
                    detail = "|cff9a9a9aNo vendor or drop known for this pattern; it's probably taught by your trainer.|r"
                end
            end
        end
    end
    local req = entry.reqLevel > UnitLevel("player") and ("  |cffff8040usable at level " .. entry.reqLevel .. "|r") or ""
    local label = (s.kind == "ah" and R.WorldDrop(entry.id)) and "|cffffd700World drop|r" or R.KindLabel[s.kind]
    return label .. ": " .. text .. req, detail
end

-- Gear sources the addon can't see at all: an add-on not installed, or
-- installed but not usable (AtlasLoot's dungeon module turned off,
-- QuestieDB unreadable). { { what = "dungeon drops", fix = "install
-- AtlasLoot Classic Forever" }, ... }. (Questie still reading isn't missing.)
function R.MissingSources()
    local out = {}
    if not R.HasAtlasLoot() then
        out[#out + 1] = { what = "dungeon drops", fix = "install AtlasLoot Classic Forever" }
    elseif not R.atlas and R.atlasStatus ~= "not installed" and not R.atlasStatus:find("^reading") then
        out[#out + 1] = { what = "dungeon drops", fix = "AtlasLoot: " .. R.atlasStatus }
    end
    local QD = ns.QuestDB
    if not (QD and QD.Has()) then
        out[#out + 1] = { what = "quest rewards", fix = "install Questie" }
    elseif not QD.rewards and QD.status and QD.status:find("^couldn't") then
        out[#out + 1] = { what = "quest rewards", fix = "Questie: " .. QD.status }
    end
    return out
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
                if not d.raid and (not d.faction or d.faction == faction) and R.DungeonNow(d.lo, d.hi, false, level) then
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
    if waiting - stuckWaiting > 0 then hints[#hints + 1] = "Checking " .. R.WaitingShown() .. " items; this page fills in as they load." end
    return hints
end

-- An item we're waiting for arrives (not every item any addon loads):
--   * once an answer has settled: only the slots holding it are worked out
--     again, the arrivals of a second batched together (a whole rebuild
--     redoes all 19 slots);
--   * before that (just logged in, lots still loading): a whole rebuild, at
--     most every 5 seconds.
local lastArrivalRebuild = 0
local arrived = {}
local function patchArrived()
    if not next(arrived) then return end
    -- (Not settled, or a rebuild running: the whole research goes again.)
    if not (index and not provisional and not savedShown) or rebuild or not windowOpen() then
        wipe(arrived)
        refresh("arrived")
        return
    end
    local slots, unplaced = {}, false
    for id in pairs(arrived) do
        local placed = false
        for _, slot in ipairs(D.SlotOrder) do
            if index[slot] and index[slot][id] then slots[slot], placed = true, true end
        end
        -- (A saved find standing in for it: its slot too.)
        for slot, list in pairs(standCache and standCache.bySlot or {}) do
            for _, x in ipairs(list) do if x.id == id then slots[slot], placed = true, true end end
        end
        -- (One the game couldn't place without loading it: it isn't in the
        -- research yet, so the whole research goes again.)
        if not placed then unplaced = true end
    end
    wipe(arrived)
    if unplaced then refresh("arrived") return end
    if not next(slots) then return end
    local before = waiting   -- (a patch doesn't recount what's still loading)
    for slot in pairs(slots) do
        local prefix = slot .. ":"
        for k in pairs(R.memo) do
            if type(k) == "string" and k:sub(1, #prefix) == prefix then R.memo[k] = nil end
        end
        R.memo[slot .. ":" .. PER_KIND] = forSlot(index, slot, PER_KIND)
    end
    waiting = before
    local sig = answerSig(R.memo, R.Counts)
    if ns.dev then
        local n = 0
        for _ in pairs(slots) do n = n + 1 end
        ns.Trace("patch", n .. " slot(s)", sig ~= lastAnswer and "CHANGED" or "same")
    end
    if sig ~= lastAnswer then
        lastAnswer = sig
        local saveSig = R.GearSig()
        ns:Debounce("research-save", 1, function() saveLastGear(saveSig) end)
        if ns.RefreshUI then ns.RefreshUI("RESEARCH") end
    end
end
R.PatchArrived = patchArrived   -- (for checking the addon: the tests call it)
ns:On("GET_ITEM_INFO_RECEIVED", function(_, itemID, success)
    -- (An item the game doesn't have: drop it, and don't redo the research
    -- for it. Clearing it here made it asked for again every 5 seconds.)
    if itemID and success == false and pending[itemID] then missing[itemID] = true return end
    if itemID and pending[itemID] and not pending[itemID].got then
        -- (Kept, marked as arrived: see wantLoad.)
        pending[itemID].got = GetTime()
        if index and not provisional and not savedShown then
            arrived[itemID] = true
            ns:Debounce("research-patch", 1, patchArrived)
            return
        end
        local wait = math.max(2, 5 - (GetTime() - lastArrivalRebuild))
        ns:Debounce("research", wait, function()
            lastArrivalRebuild = GetTime()
            refresh("arrived")   -- (the page redraws when the rebuild finishes, if anything changed)
        end)
    end
end)
ns:On("EJ_LOOT_DATA_RECIEVED", function() refresh("journal") end)
-- What the research reads: candidates (above), your gear and level, spec,
-- prices, recipes learned and the quest log (Quests.lua calls Invalidate
-- when its quests change).
ns:Listen("PRICES_CHANGED", function() refresh("prices") end)
ns:Listen("GEAR_CHANGED", function() refresh("gear") end)
ns:Listen("SPEC_CHANGED", function() refresh("spec") end)
ns:Listen("SPELLBOOK_CHANGED", function() refresh("spellbook") end)   -- (a weapon or armor skill learned)
function R.Invalidate(why) refresh(why or "invalidate") end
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
    if n ~= lastLearned then lastLearned = n refresh("recipes") end
end)

----------------------------------------------------------------------
-- Plan: roll every slot's upgrades up into "do these quests" and "run
-- these dungeons", best first.
----------------------------------------------------------------------
-- Steady order: rows keep the order they were last shown in unless one has
-- clearly overtaken another (STEADY: 15% higher score), so small changes
-- (an item's details arriving, a price moving) don't swap rows around, and
-- a new row needs the same lead to go ahead of one already shown.
-- list: sorted best first; prev: { [name] = position last time }.
local STEADY = 1.15
function R.SteadyOrder(list, prev)
    local out = {}
    for _, x in ipairs(list) do
        local i = #out + 1
        out[i] = x
        -- Move back ahead of rows that were behind it last time, unless they
        -- now beat it clearly.
        while i > 1 do
            local a, b = out[i - 1], out[i]
            -- (A row new to the list comes after every row shown before it.)
            local pa, pb = prev[a.name] or math.huge, prev[b.name] or math.huge
            if pb < pa and (a.score or 0) <= (b.score or 0) * STEADY then
                out[i - 1], out[i] = b, a
                i = i - 1
            else
                break
            end
        end
    end
    for k in pairs(prev) do prev[k] = nil end
    for i, x in ipairs(out) do prev[x.name] = i end
    return out
end
local shownQuests, shownDungeons = {}, {}
function R.Plan()
    local level = UnitLevel("player")
    local b = R.Bands(level)
    local dungeons, quests = {}, {}
    local seenItem = {}
    for _, slot in ipairs(D.SlotOrder) do
        local finds = R.ForSlot(slot, 3)
        for _, f in ipairs(finds.dungeon) do
            local s = f.source
            local key = s.instance or "?"
            -- When it fits (the candidate rules, see R.Bands): now, soon (one of
            -- the next dungeons to open), or a quick run below your level (no
            -- XP) for a Big upgrade only. Raids only from level 55.
            local when, inLevels, below = "now", nil, false
            if s.lo and level < s.lo - 2 then when, inLevels = "soon", s.lo - 2 - level end   -- same rule as Gear and Coming soon
            if s.hi and level > s.hi + 2 then below = true end
            local skip = (inLevels and not s.soon and inLevels > b.ahead) or (s.raid and level < 55)
                or (below and (level > s.hi + 5 or ns.Gear.SizeWord(f.cmp) ~= "Big"))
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
                      starter = f.source.starter, zone = f.source.zone, needs = f.source.needs, firstHow = f.source.firstHow, chain = f.source.chain, nextStep = f.source.nextStep, req = req,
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
    -- One quick run below your level at most (the best), for its Big upgrade.
    local kept, quick = {}, false
    for _, d in ipairs(dl) do
        if not d.below then kept[#kept + 1] = d
        elseif not quick then quick = true kept[#kept + 1] = d end
    end
    dl = R.SteadyOrder(kept, shownDungeons)
    table.sort(ql, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.name < b.name end)
    ql = R.SteadyOrder(ql, shownQuests)
    return { dungeons = dl, quests = ql }
end
