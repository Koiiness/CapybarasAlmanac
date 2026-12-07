-- QuestDB: quests you haven't picked up yet whose rewards are gear, from
-- QuestieDB (installed with Questie). Read through its public API
-- (_G.LibQuestieDB). Only a compact index of IDs is saved (ns.db.questIndex,
-- ns.db.patternNames); names and details are read from QuestieDB when shown.
--
-- Once per QuestieDB version (and when you reach levels it hasn't covered),
-- in small batches so the game doesn't stutter, it walks QuestieDB's items,
-- keeps armor and weapons a quest rewards, and saves them by required
-- level. After that, a login or level-up only filters that list: the quests
-- your race and class can take and haven't completed, near your level. Gear
-- research then scores those items like any other source.
local _, ns = ...
local QD = {}
ns.QuestDB = QD

QD.rewards = nil        -- list of { item, quest }
QD.status = "not installed"

function QD.Has()
    local L = _G.LibQuestieDB
    return L ~= nil and L.Item ~= nil and L.Quest ~= nil and L.Item.questRewards ~= nil
end

local function masks()
    local L = _G.LibQuestieDB
    local enum = L.Enum or {}
    local class = select(2, UnitClass("player"))
    local raceID = select(3, UnitRace("player"))
    local cm = enum.classKeys and enum.classKeys[class]
    local rm = enum.raceMaskById and enum.raceMaskById[raceID]
    return cm, rm
end

-- Quests handed in this session. Right after you hand one in, the game
-- doesn't say it's done yet (IsQuestFlaggedCompleted is false for a moment):
-- a redraw then (the XP you just got) kept the step you'd handed in as the
-- one to do (Test of Lore, 2026-12-06).
local turnedIn = {}
local function completed(qid)
    if turnedIn[qid] then return true end
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then return C_QuestLog.IsQuestFlaggedCompleted(qid) end
    return false
end

-- Does mask a share a bit with mask b? WoW's bit library is 32-bit, and
-- Forever's Skyborne races are bits 32 and 33 of a quest's race mask:
-- bit.band dropped them, so a Skyborne character matched no race-limited
-- quest (Hearts of Zeal was missing, 2026-12-06). Each mask is split into
-- its low 32 bits and the rest.
local TWO32 = 4294967296
local function anyBit(a, b)
    local ah, bh = math.floor(a / TWO32), math.floor(b / TWO32)
    if ah > 0 and bh > 0 and bit.band(ah, bh) ~= 0 then return true end
    return bit.band(a % TWO32, b % TWO32) ~= 0
end
QD.AnyBit = anyBit

-- The librarians (Owen Thadd in Undercity, and the Alliance one) offer
-- "Friend of the Library" only to someone who hands in library books; the
-- books are quests of their own, started by finding one in the world.
-- QuestieDB doesn't say so, so these wait until you've handed in a book.
-- (The book quests are the ones Research Access, a Mage quest, lists.)
local LIBRARY = { [78150] = true, [79536] = true, [82208] = true }
-- The librarians' rewards, by library books handed in (counted together;
-- warcraft.wiki.gg's pages for Forever's reward items). One item to choose
-- at each step. { books, quest (nil: not in Questie's data), name, reward }
QD.LIBRARY_STEPS = {
    { 10, 78150, "Friend of the Library", "a neck" },
    { 20, 79536, "Greater Friend of the Library", "a ring" },
    { 25, 82208, "Greater Friend of the Library", "a bow, shield or off-hand" },
    { 35, nil, "Greater Friend of the Library", "a level 60 reward" },
}
local STEP_BOOKS = {}
for _, st in ipairs(QD.LIBRARY_STEPS) do if st[2] then STEP_BOOKS[st[2]] = st[1] end end
local RESEARCH_ACCESS = 97286
local libraryBook
local function handedInBook()
    if libraryBook ~= nil then return libraryBook end
    local Q = _G.LibQuestieDB.Quest
    local ok, books = pcall(Q.preQuestSingle or error, RESEARCH_ACCESS)
    libraryBook = false
    for _, q in ipairs(ok and type(books) == "table" and books or {}) do
        if completed(q) then libraryBook = true break end
    end
    return libraryBook
end
ns:On("QUEST_TURNED_IN", function() libraryBook = nil end)

-- Library books: each one is a world object (a book, scrolls, a tome) that
-- starts a quest to bring it to your faction's librarian. Handing them in
-- unlocks Friend of the Library (two necks) and the quests after it.
-- All from Questie's Forever data: the book quests are the ones Research
-- Access lists, each with the object that starts it and where it lies.
-- QD.LibraryBooks() -> { books = { { id, name, item, spot, zone, enemy,
--   inLog, have } }, handed, handedNames, total, librarian = { name, spot } }
-- (Handed in: the game's own record of quests this character has done.)
-- Books you carry (or have in your log) first, then ones in your zone, then
-- zones at your level, then the rest; books in enemy capitals are left out.
local LIBRARIAN = { Horde = 211022, Alliance = 211033 }   -- Owen Thadd, Garion Wendell
local ENEMY_CAPITALS = {
    Horde = { ["Stormwind City"] = true, ["Ironforge"] = true, ["Darnassus"] = true },
    Alliance = { ["Orgrimmar"] = true, ["Undercity"] = true, ["Thunder Bluff"] = true },
}
local bookStatic   -- the books and where they are (never changes)
local function libraryStatic()
    if bookStatic then return bookStatic end
    local L = _G.LibQuestieDB
    local Q = L.Quest
    local ok, ids = pcall(Q.preQuestSingle or error, RESEARCH_ACCESS)
    if not (ok and type(ids) == "table") then return nil end
    local out = {}
    for _, q in ipairs(ids) do
        local okS, starters = pcall(Q.startedBy, q)
        local obj = okS and type(starters) == "table" and starters[2] and starters[2][1]
        local okO, objectives = pcall(Q.objectives or error, q)
        local item = okO and type(objectives) == "table" and objectives[3] and objectives[3][1] and objectives[3][1][1]
        local spot
        if obj and L.Object and L.Object.spawns then
            local okP, spawns = pcall(L.Object.spawns, obj)
            if okP and type(spawns) == "table" then
                for area, list in pairs(spawns) do
                    local pt = list[1]
                    if pt and pt[1] and pt[1] >= 0 then spot = { area = area, x = pt[1], y = pt[2] } break end
                end
            end
        end
        local name = Q.name(q)
        if spot then spot.label = name end
        out[#out + 1] = { id = q, name = name, item = item, spot = spot, zone = spot and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(spot.area) or nil }
    end
    bookStatic = out
    return out
end

-- The library book an item is (its quest's book), or nil: { id, name, item }.
function QD.BookForItem(itemID)
    if not (itemID and QD.Has()) then return end
    for _, b in ipairs(libraryStatic() or {}) do
        if b.item == itemID then return b end
    end
end

-- What to do with a library book in your bags, in a few words: "bring it to
-- Owen Thadd in Undercity (6 more for Friend of the Library)".
function QD.BookAdvice()
    local handed = QD.LibraryHanded()
    if not handed then return end
    local npc = LIBRARIAN[UnitFactionGroup("player")]
    local who = npc and _G.LibQuestieDB.Npc.name(npc)
    local spot = npc and ns.Pins and ns.Pins.ForNpc(npc)
    local city = spot and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(spot.area)
    local text = "bring it to " .. (who or "your librarian") .. (city and (" in " .. city) or "")
    for _, st in ipairs(QD.LIBRARY_STEPS) do
        if handed < st[1] then
            return text .. " (" .. (st[1] - handed) .. " more for " .. st[3] .. ", " .. st[4] .. ")"
        end
    end
    return text
end

-- How many library books this character has handed in (nil: unknown).
function QD.LibraryHanded()
    if not QD.Has() then return nil end
    local static = libraryStatic()
    if not static then return nil end
    local n = 0
    for _, b in ipairs(static) do if completed(b.id) then n = n + 1 end end
    return n
end

-- Where you really found a book: recorded when you click one (its quest is
-- offered), once for your account, and used for its row and map pin from
-- then on (Questie's spot can be a hill above a cave). On the book's own
-- zone map, so it lines up with the pins; the sub-zone and whether you were
-- indoors (a cave) say the rest.
--   ns.db.bookSpots[questID] = { x, y, sub, indoors, t }
-- qid: the book's quest; or itemID: the book itself (on WoW: Forever you
-- loot the book from where it lies; its quest comes from the librarian).
local function recordBookSpot(qid, itemID)
    if not ((qid or itemID) and QD.Has()) then return end
    local static = libraryStatic()
    local book
    for _, b in ipairs(static or {}) do
        if (qid and b.id == qid) or (itemID and b.item == itemID) then book = b break end
    end
    if not book then return end
    ns.db.bookSpots = ns.db.bookSpots or {}
    qid = book.id
    if ns.db.bookSpots[qid] then return end   -- (gathered once)
    local map = book.spot and ns.Pins and ns.Pins.UiMap(book.spot.area)
    map = map or (C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return end
    local x, y = pos:GetXY()
    if not (x and y) or (x == 0 and y == 0) then return end
    local sub = GetSubZoneText and GetSubZoneText() or nil
    ns.db.bookSpots[qid] = { x = math.floor(x * 1000 + 0.5) / 10, y = math.floor(y * 1000 + 0.5) / 10,
                             sub = (sub and sub ~= "") and sub or nil, indoors = (IsIndoors and IsIndoors()) or nil, t = time() }
    if ns.Recorded then ns:Recorded("book", "where " .. book.name .. " really is (for your other characters' map pins).") end
end
QD.RecordBookSpot = recordBookSpot
-- Looting a book ("You receive loot: [Secrets of the Dreamers]"): where you
-- stand is where it lies. (Not the book's quest: on WoW: Forever that comes
-- from the librarian, so it would record the librarian's spot.)
ns:On("CHAT_MSG_LOOT", function(_, msg)
    local prefix = LOOT_ITEM_SELF and LOOT_ITEM_SELF:match("^(.-)%%s")
    -- (No prefix, a language that puts the item first: can't tell yours from
    -- others', so nothing is recorded.)
    local own = prefix and prefix ~= "" and msg and msg:find(prefix, 1, true) == 1
    local id = own and msg:match("|Hitem:(%d+)")
    if id then recordBookSpot(nil, tonumber(id)) end
end)

-- In your bags? (C_Item.GetItemCount on newer clients: the old global may
-- be gone; and the addon's own bag snapshot, in case neither answers.)
-- bagIds: the addon's own bag snapshot as a set, made once per call.
local function haveItem(id, bagIds)
    for _, count in ipairs({ (C_Item and C_Item.GetItemCount) or false, GetItemCount or false }) do
        if count then
            local ok, n = pcall(count, id)
            if ok and type(n) == "number" and n > 0 then return true end
        end
    end
    return bagIds and bagIds[id] or false
end
local function bagIdSet()
    local set = {}
    for _, it in ipairs(ns.char and ns.char.bags or {}) do if it.id then set[it.id] = true end end
    return set
end

function QD.LibraryBooks()
    if not QD.Has() then return nil end
    local static = libraryStatic()
    if not static then return nil end
    local faction = UnitFactionGroup("player")
    local level = UnitLevel("player")
    local here = GetZoneText and GetZoneText() or nil
    local zl = ns.db.zoneLevels and ns.db.zoneLevels[faction]
    local band, hostile = {}, zl and zl.hostile or {}
    for _, z in ipairs(zl and zl.zones or {}) do band[z.name] = z end
    local books, handed, handedNames = {}, 0, {}
    -- How far each book is from you: each group lists the nearest first.
    local pCont, pX, pY = ns.Pins.PlayerWorldPos()
    local bagIds = bagIdSet()
    for _, b in ipairs(static) do
        local done = completed(b.id)
        if done then handed = handed + 1 handedNames[#handedNames + 1] = b.name end
        local capital = b.zone and ENEMY_CAPITALS[faction] and ENEMY_CAPITALS[faction][b.zone]
        if not done and b.spot and not capital then
            local z = b.zone and band[b.zone]
            -- Where you (or another of your characters) really found it wins.
            local rec = ns.db.bookSpots and ns.db.bookSpots[b.id]
            local fix = ns.Data.BookSpots and ns.Data.BookSpots[b.id]
            local spot = b.spot
            if rec and b.spot then
                spot = { area = b.spot.area, x = rec.x, y = rec.y, label = b.name, recorded = true }
            elseif fix and b.spot then
                spot = { area = b.spot.area, x = fix[1], y = fix[2], label = b.name }
            end
            local e = { id = b.id, name = b.name, item = b.item, spot = spot, zone = b.zone,
                        hint = (ns.Data.BookHints and ns.Data.BookHints[b.id])
                            or (rec and ((rec.indoors and "inside" or "") .. ((rec.indoors and rec.sub) and ", " or "") .. (rec.sub or ""))) or nil,
                        recorded = rec ~= nil,
                        enemy = b.spot and hostile[b.spot.area] or nil,
                        here = here ~= nil and b.zone == here,
                        lo = z and z.lo, hi = z and z.hi,
                        inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(b.id) ~= nil,
                        have = b.item ~= nil and haveItem(b.item, bagIds) }
            -- 1 carrying it, 2 in this zone, 3 a zone for your level, 4 the rest.
            if pCont and spot and ns.Pins then
                local cont, wx, wy = ns.Pins.SpotWorldPos(spot)
                if cont == pCont then e.dist = math.sqrt((wx - pX) ^ 2 + (wy - pY) ^ 2)
                elseif cont then e.otherContinent = true end
            end
            e.rank = (e.inLog or e.have) and 1 or e.here and 2
                or (z and level >= z.lo - 2 and level <= z.hi + 3) and 3 or 4
            books[#books + 1] = e
        end
    end
    table.sort(books, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        -- Nearest first (your continent before the others), then as before.
        if (a.otherContinent and 1 or 0) ~= (b.otherContinent and 1 or 0) then return not a.otherContinent end
        if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
        if (a.dist and 1 or 0) ~= (b.dist and 1 or 0) then return a.dist ~= nil end
        if (a.enemy and 1 or 0) ~= (b.enemy and 1 or 0) then return not a.enemy end
        if (a.lo or 99) ~= (b.lo or 99) then return (a.lo or 99) < (b.lo or 99) end
        return a.name < b.name
    end)
    local npc = LIBRARIAN[faction]
    local librarian = npc and { name = _G.LibQuestieDB.Npc.name(npc), spot = ns.Pins and ns.Pins.ForNpc(npc) }
    table.sort(handedNames)
    return { books = books, handed = handed, handedNames = handedNames, total = #static, librarian = librarian }
end

-- Can this character take the quest (ignoring level)?
-- evenDone: also one you've done (still yours to have done: a dungeon's
-- quests count the ones you did).
function QD.Available(qid, cm, rm, evenDone)
    local Q = _G.LibQuestieDB.Quest
    if not Q.Exists(qid) or (completed(qid) and not evenDone) then return false end
    if LIBRARY[qid] and not handedInBook() then return false end
    local races = Q.requiredRaces(qid)
    if races and races ~= 0 and rm and not anyBit(races, rm) then return false end
    local classes = Q.requiredClasses(qid)
    if classes and classes ~= 0 and cm and bit.band(classes, cm) == 0 then return false end
    local maxLevel = Q.requiredMaxLevel and Q.requiredMaxLevel(qid)
    if maxLevel and maxLevel > 0 and UnitLevel("player") > maxLevel then return false end
    return true
end

local areaName = ns.C.AreaName

-- The zone where you hand the quest in (its finishing NPC's zone), or nil.
function QD.TurnInArea(qid)
    local L = _G.LibQuestieDB
    if not (L and qid) then return end
    local ok, who = pcall(L.Quest.finishedBy, qid)
    local npc = ok and type(who) == "table" and who[1] and who[1][1]
    if not (npc and L.Npc and L.Npc.zoneID) then return end
    local okZ, zid = pcall(L.Npc.zoneID, npc)
    return okZ and areaName(zid) or nil
end

-- The earlier quest you still have to do before this one, or nil.
-- preQuestSingle: any one of them done is enough; preQuestGroup: all of them.
function QD.MissingPrereq(qid)
    local Q = _G.LibQuestieDB.Quest
    local single = Q.preQuestSingle and Q.preQuestSingle(qid)
    if type(single) == "table" and #single > 0 then
        for _, p in ipairs(single) do if completed(p) then single = nil break end end
        if single then return single[1] end
    end
    local group = Q.preQuestGroup and Q.preQuestGroup(qid)
    for _, p in ipairs(type(group) == "table" and group or {}) do
        if not completed(p) then return p end
    end
end

-- How a quest starts, in a few words, and a map spot for it:
-- "from Bashana Runetotem in Thunder Bluff", or for a quest that starts from
-- an item, "loot a Titan Relic from the Relic Guardian in Excavation Site:
-- Wetlands". Returns text, spot (either may be nil).
-- Where in the zone, as WoW's map shows it: " (54, 41)". Empty when the
-- spot isn't known. (In game, 2026-12-04: "from Dorn Plainstalker in
-- Thousand Needles" said the zone you were in, not where in it.)
local function coords(spot)
    if not (spot and spot.x and spot.y) then return "" end
    return string.format(" (%d, %d)", math.floor(spot.x + 0.5), math.floor(spot.y + 0.5))
end
QD.Coords = coords

local function startHow(qid)
    local L = _G.LibQuestieDB
    local Q, N, I, O = L.Quest, L.Npc, L.Item, L.Object
    local ok, who = pcall(Q.startedBy, qid)
    if not ok or type(who) ~= "table" then return end
    local Pins = ns.Pins
    local npc = who[1] and who[1][1]
    if npc and N then
        local name, zone = N.name(npc), areaName(N.zoneID(npc))
        local spot = Pins and Pins.ForNpc(npc)
        return "from " .. (name or "a quest giver") .. (zone and (" in " .. zone) or "") .. coords(spot), spot
    end
    local obj = who[2] and who[2][1]
    if obj and O then
        local okO, name = pcall(O.name, obj)
        return "from " .. ((okO and name) or "an object"), nil
    end
    local item = who[3] and who[3][1]
    if item and I then
        local itemName = I.name(item) or "an item"
        local article = itemName:match("^[AEIOUaeiou]") and "an " or "a "
        local okD, drops = pcall(I.npcDrops, item)
        local dropper = okD and type(drops) == "table" and drops[1]
        if dropper and N then
            local name, zone = N.name(dropper), areaName(N.zoneID(dropper))
            local spot = Pins and Pins.ForNpc(dropper)
            if not spot and zone and Pins then spot = Pins.ForDungeon(zone) end
            -- (No "the": many droppers are named bosses, "Charlga Razorflank".)
            return "loot " .. article .. itemName .. " from " .. (name or "an enemy")
                .. (zone and (" in " .. zone) or "") .. " (it starts the quest)", spot
        end
        local okV, vendors = pcall(I.vendors, item)
        local seller = okV and type(vendors) == "table" and vendors[1]
        if seller and N then
            return "buy " .. article .. itemName .. " from " .. (N.name(seller) or "a vendor") .. " (it starts the quest)", Pins and Pins.ForNpc(seller)
        end
        return "from " .. article .. itemName .. " (it starts the quest)", nil
    end
end

-- The first quest of a chain you can start now: this one when nothing before
-- it is missing, else the earliest missing step (a few steps back at most).
-- Returns { id, name, how, spot } or nil.
-- Every earlier quest still missing at one step: one of "any one of"
-- (preQuestSingle), or all of "all of" (preQuestGroup) that aren't done.
local function missingAll(qid)
    local Q = _G.LibQuestieDB.Quest
    local single = Q.preQuestSingle and Q.preQuestSingle(qid)
    if type(single) == "table" and #single > 0 then
        for _, p in ipairs(single) do if completed(p) then single = nil break end end
        if single then return { single[1] } end
    end
    local out = {}
    local group = Q.preQuestGroup and Q.preQuestGroup(qid)
    for _, p in ipairs(type(group) == "table" and group or {}) do
        if not completed(p) then out[#out + 1] = p end
    end
    return out
end
local function inLog(qid)
    return C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(qid) ~= nil or false
end

-- Where a quest's chain really starts, walking back up to 6 steps:
-- { id, name, how, spot, inLog, also = { { name, inLog } } (others needed at
--   that first step), path = { names, first step to the quest just before } }
-- (Heart of Disruption: Prison Break In and Key to the City, then Dalaran
-- Patrols, then Blood in the Streets.)
function QD.FirstStep(qid)
    local L = _G.LibQuestieDB
    if not (L and L.Quest and qid) then return end
    local id, path, firstLevel = qid, {}, nil
    for _ = 1, 6 do
        local missing = missingAll(id)
        if #missing == 0 then break end
        firstLevel = missing
        id = missing[1]
        table.insert(path, 1, id)
    end
    local how, spot = startHow(id)
    local function nameOf(q)
        local n = L.Quest.name(q) or ("quest " .. q)
        if q ~= qid and n == L.Quest.name(qid) then n = n .. " (first part)" end
        return n
    end
    local names = {}
    for i, q in ipairs(path) do names[i] = nameOf(q) end
    local function req(q) local ok, r = pcall(L.Quest.requiredLevel, q) return ok and tonumber(r) or nil end
    local also = {}
    for i = 2, #(firstLevel or {}) do
        also[#also + 1] = { name = nameOf(firstLevel[i]), inLog = inLog(firstLevel[i]), req = req(firstLevel[i]) }
    end
    return { id = id, name = nameOf(id), how = how, spot = spot, inLog = inLog(id), req = req(id), also = also, path = names }
end

-- The level a quest really needs: its own required level, or a higher one
-- for a step of its chain you haven't picked up yet (On Iron Pauldrons needs
-- 32 for Barbaric Battlements first). 0 when it needs none.
function QD.LevelNeeded(info)
    if not info then return 0 end
    local need = info.req or 0
    local f = info.first
    if f then
        if not f.inLog and (f.req or 0) > need then need = f.req end
        for _, a in ipairs(f.also or {}) do
            if not a.inLog and (a.req or 0) > need then need = a.req end
        end
    end
    return need
end

-- What to do next for a quest you can't pick up yet, the whole phrase: the
-- chain's first step(s). "finish Prison Break In first" (in your log), "get
-- Prison Break In first" (not yet), "get Prison Break In first, at level 30"
-- (too low), or both kinds: "finish Prison Break In and get Key to the City first".
local function joinNames(list)
    if #list <= 1 then return list[1] end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end
function QD.NextStepText(first)
    if not first then return end
    local finish, get, needLevel = {}, {}, 0
    local level = UnitLevel("player") or 0
    local function add(name, logged, req)
        if logged then finish[#finish + 1] = name
        else
            get[#get + 1] = name
            if req and req > level and req > needLevel then needLevel = req end
        end
    end
    add(first.name, first.inLog, first.req)
    for _, a in ipairs(first.also or {}) do add(a.name, a.inLog, a.req) end
    local parts = {}
    if #finish > 0 then parts[#parts + 1] = "finish " .. joinNames(finish) end
    if #get > 0 then parts[#parts + 1] = "get " .. joinNames(get) end
    return table.concat(parts, " and ") .. " first" .. (needLevel > 0 and (", at level " .. needLevel) or "")
end

-- The chain before a quest, in one line: "finish Prison Break In and Key to
-- the City (in your quest log), then Dalaran Patrols, then Blood in the
-- Streets"; or "start Elder Knowledge: loot a Titan Relic from ...".
function QD.ChainText(first)
    if not first then return end
    local firstNames = { first.name }
    local allInLog = first.inLog
    for _, a in ipairs(first.also or {}) do
        firstNames[#firstNames + 1] = a.name
        if not a.inLog then allInLog = false end
    end
    local head
    if allInLog then
        head = "finish " .. joinNames(firstNames) .. " (in your quest log)"
    else
        local lvl = (first.req and first.req > (UnitLevel("player") or 0)) and (" at level " .. first.req) or ""
        head = "start " .. joinNames(firstNames) .. lvl .. (first.how and (": " .. first.how) or "")
    end
    local rest = {}
    for i = 2, #(first.path or {}) do rest[#rest + 1] = first.path[i] end
    return head .. (#rest > 0 and (", then " .. table.concat(rest, ", then ")) or "")
end

----------------------------------------------------------------------
-- A quest chain as a track you fill in: every step, done ones included,
-- earliest first, each with where you are on it:
--   done   handed in                       (green check)
--   ready  in your log, objectives done    (yellow ?: hand it in)
--   active in your log                     (gray ?)
--   next   can be picked up now            (yellow !)
--   later  an earlier step comes first     (gray dot)
-- QD.Chain(qid) = { steps = { { id, name, state } ... }, target = qid } or
-- nil when the quest has no earlier steps. Worked out live (a few quest log
-- lookups), so it's right the moment you hand something in.
----------------------------------------------------------------------
local CHAIN_MAX = 10
local function prereqsOf(q)
    local Q = _G.LibQuestieDB.Quest
    local out = {}
    local single = Q.preQuestSingle and Q.preQuestSingle(q)
    if type(single) == "table" and #single > 0 then
        -- "Any one of": the one you did, else the first.
        local pick = single[1]
        for _, p in ipairs(single) do if completed(p) or inLog(p) then pick = p break end end
        out[#out + 1] = pick
    end
    local group = Q.preQuestGroup and Q.preQuestGroup(q)
    for _, p in ipairs(type(group) == "table" and group or {}) do out[#out + 1] = p end
    return out
end
local function isComplete(q)
    return C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(q) or false
end
function QD.Chain(qid)
    local L = _G.LibQuestieDB
    if not (L and L.Quest and qid) then return end
    if #prereqsOf(qid) == 0 then return end
    local order, seen, before = {}, {}, {}
    local function walk(q, depth)
        if seen[q] or depth > 8 or #order >= CHAIN_MAX then return end
        seen[q] = true
        before[q] = prereqsOf(q)
        for _, p in ipairs(before[q]) do walk(p, depth + 1) end
        order[#order + 1] = q
    end
    walk(qid, 0)
    local steps, byId = {}, {}
    -- Steps that share a name are numbered: Forever's Test of Lore chain has
    -- five quests called "Test of Lore" (they all read "(first part)").
    local names, count = {}, {}
    for i, q in ipairs(order) do
        local okN, name = pcall(L.Quest.name, q)
        names[i] = okN and name or ("quest " .. q)
        count[names[i]] = (count[names[i]] or 0) + 1
    end
    local seenName = {}
    for i, q in ipairs(order) do
        local st = { id = q, name = names[i] }
        if count[st.name] == 2 then
            -- (Two: "An Unholy Alliance (first part)", then the quest itself.)
            if not seenName[st.name] then seenName[st.name] = true st.name = st.name .. " (first part)" end
        elseif count[st.name] > 2 then
            seenName[st.name] = (seenName[st.name] or 0) + 1
            st.name = string.format("%s (part %d of %d)", st.name, seenName[st.name], count[st.name])
        end
        if completed(q) then st.state = "done"
        elseif inLog(q) then st.state = isComplete(q) and "ready" or "active"
        else
            local ready = true
            for _, p in ipairs(before[q] or {}) do if not completed(p) then ready = false end end
            st.state = ready and "next" or "later"
        end
        steps[i], byId[q] = st, st
    end
    return { steps = steps, target = qid, byId = byId }
end

local ICON = {
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    ready = "Interface\\GossipFrame\\ActiveQuestIcon",
    active = "Interface\\GossipFrame\\IncompleteQuestIcon",
    next = "Interface\\GossipFrame\\AvailableQuestIcon",
    later = "Interface\\COMMON\\Indicator-Gray",
}
QD.ChainIcons = ICON
local function icon(state, size)
    return "|T" .. ICON[state] .. ":" .. (size or 12) .. ":" .. (size or 12) .. "|t"
end
-- The track: one icon per step, joined by short gray lines. A long chain
-- (more than 5 steps) folds runs of the same state into one icon and a
-- count ("check x2 -- ? -- dot x5"), so it stays on one line (in game,
-- 2026-12-05: Test of Lore's 8 steps wrapped, a lone dot on the next line).
function QD.ChainTrack(chain, size)
    if not chain then return end
    local parts = {}
    if #chain.steps <= 5 then
        for i, st in ipairs(chain.steps) do parts[i] = icon(st.state, size) end
    else
        local i, steps = 1, chain.steps
        while i <= #steps do
            local j = i
            while steps[j + 1] and steps[j + 1].state == steps[i].state do j = j + 1 end
            parts[#parts + 1] = icon(steps[i].state, size) .. ((j > i) and ("|cff9a9ca3x" .. (j - i + 1) .. "|r") or "")
            i = j + 1
        end
    end
    return table.concat(parts, "|cff6a6a6a--|r")
end
-- How far along: "step 4 of 5" (the first step not done).
function QD.ChainStepText(chain)
    if not chain then return end
    local n = #chain.steps
    for i, st in ipairs(chain.steps) do
        if st.state ~= "done" then return "step " .. i .. " of " .. n end
    end
    return "all " .. n .. " steps done"
end

-- Who hands a quest in, and where: name, zone, spot.
local function finisher(q)
    local L = _G.LibQuestieDB
    local ok, who = pcall(L.Quest.finishedBy, q)
    local npc = ok and type(who) == "table" and who[1] and who[1][1]
    if not (npc and L.Npc) then return end
    local okN, name = pcall(L.Npc.name, npc)
    local okZ, zid = pcall(L.Npc.zoneID, npc)
    return npc, okN and name or nil, okZ and areaName(zid) or nil
end
local function starterNpc(q)
    local L = _G.LibQuestieDB
    local ok, who = pcall(L.Quest.startedBy, q)
    return ok and type(who) == "table" and who[1] and who[1][1] or nil
end

-- What to do right now, in words, where (a map spot) and for which step
-- (the spot's quest name): one phrase per
-- step you can act on. "Hand in Blood in the Streets to Image of Archmage
-- Modera (Silverpine Forest), who then gives you Heart of Disruption".
function QD.ChainNext(chain)
    if not chain then return end
    local level = UnitLevel("player") or 0
    local Pins = ns.Pins
    local phrases, spot, spotFor = {}, nil, nil
    local steps = chain.steps
    for i, st in ipairs(steps) do
        if st.state == "ready" then
            local npc, who, zone = finisher(st.id)
            -- ("to Image of Archmage Modera in Silverpine Forest (45, 38)")
            local sp = npc and Pins and Pins.ForNpc(npc)
            local text = "hand in " .. st.name .. (who and (" to " .. who) or "") .. (zone and (" in " .. zone) or "") .. coords(sp)
            -- The next step from the same person: one trip.
            local nxt = steps[i + 1]
            if npc and nxt and nxt.state ~= "done" and starterNpc(nxt.id) == npc then
                text = text .. ", who then gives you " .. nxt.name
            end
            phrases[#phrases + 1] = text
            if not spot and npc and Pins then spot, spotFor = Pins.ForNpc(npc), st.name end
        elseif st.state == "active" then
            phrases[#phrases + 1] = "finish " .. st.name .. " (in your quest log)"
            if not spot and Pins and Pins.ForQuestObjective then spot, spotFor = Pins.ForQuestObjective(st.id), st.name end
        elseif st.state == "next" then
            local how, sp = startHow(st.id)
            local okR, req = pcall(_G.LibQuestieDB.Quest.requiredLevel, st.id)
            req = okR and tonumber(req) or 0
            -- ("from Magus ... in Hillsbrad", or a quest that starts from an
            -- item: "start it: loot a Small Scroll from ...".)
            local text = (how and not how:find("^from ")) and ("start " .. st.name .. ": " .. how)
                or ("pick up " .. st.name .. (how and (" " .. how) or ""))
            phrases[#phrases + 1] = text .. (req > level and (" at level " .. req) or "")
            if not spot and sp then spot, spotFor = sp, st.name end
        end
    end
    if #phrases == 0 then return end
    local text = phrases[1]
    if #phrases == 2 then text = phrases[1] .. " and " .. phrases[2]
    elseif #phrases > 2 then text = table.concat(phrases, "; ") end
    return text, spot, spotFor
end

-- The chain as lines for a row's details: each step with its icon.
local STATE_WORDS = { done = "done", ready = "ready to hand in", active = "in your quest log", next = "pick it up", later = "" }
function QD.ChainLines(chain)
    local out = {}
    if not chain then return out end
    for i, st in ipairs(chain.steps) do
        local w = STATE_WORDS[st.state]
        out[#out + 1] = icon(st.state, 14) .. " " .. i .. ". " .. st.name .. ((w ~= "" and ("  |cff9a9ca3" .. w .. "|r")) or "")
    end
    return out
end

-- Is the quest's giver friendly to you (or not an NPC)?
local function friendlyStart(qid)
    local L = _G.LibQuestieDB
    local ok, who = pcall(L.Quest.startedBy, qid)
    local npc = ok and type(who) == "table" and who[1] and who[1][1]
    if not (npc and L.Npc.friendlyToFaction) then return true end
    local mine = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local okF, f = pcall(L.Npc.friendlyToFaction, npc)
    return not okF or f == nil or f:find(mine, 1, true) ~= nil
end

-- Quests worth doing for a reward that isn't armor or a weapon: a bag, a
-- recipe, a handy item (D.QuestExtras). Only quests you can take now or
-- within a couple of levels, that you haven't done, from a friendly giver.
-- Returns a list of { item, quest, kind = "bag" | "recipe" | "handy" }.
-- (Whether the reward is good for you, a bigger bag or a recipe for your
-- profession, is Quests.WorthDoing's call: it needs the item's details.)
local extrasCache, dungeonCache = nil, {}
function QD.ClearQuestCaches() extrasCache = nil wipe(dungeonCache) end
function QD.Extras()
    if extrasCache then return extrasCache end
    local X = ns.Data.QuestExtras
    if not (X and QD.Has()) then return {} end
    local L = _G.LibQuestieDB
    local I, Q = L.Item, L.Quest
    local level = UnitLevel("player")
    local cm, rm = masks()
    local out, seen = {}, {}
    local function consider(id, kind)
        local ok, quests = pcall(I.questRewards, id)
        for _, q in ipairs(ok and type(quests) == "table" and quests or {}) do
            local ql, req = Q.questLevel(q) or 0, Q.requiredLevel(q) or 0
            if not seen[q .. ":" .. id] and req <= level + 2 and ql <= level + 5 and ql >= level - 15
                and QD.Available(q, cm, rm) and friendlyStart(q) then
                seen[q .. ":" .. id] = true
                out[#out + 1] = { item = id, quest = q, kind = kind, level = ql, req = req }
            end
        end
    end
    for _, id in ipairs(X.bags or {}) do consider(id, "bag") end
    for _, id in ipairs(X.recipes or {}) do consider(id, "recipe") end
    for _, id in ipairs(X.handy or {}) do consider(id, "handy") end
    extrasCache = out
    return out
end

-- A dungeon's quests you can still do (from the zone scan): a list of
-- QD.Info tables, ones in your log first, then by level. Empty until the
-- zone scan has run.
local function normName(n) return (n or ""):lower():gsub("^the ", ""):gsub("[^%a]", "") end
-- A dungeon's quest IDs (the scan's, ones you've done included).
local function dungeonIDs(key)
    local out = {}
    for name, ids in pairs(QD.dungeonQuestIDs or {}) do
        local k = normName(name)
        -- (The same dungeon, or one of its wings: "Scarlet Monastery - Library".)
        if k == key or (#key > 4 and k:find(key, 1, true) == 1) or (#k > 4 and key:find(k, 1, true) == 1) then
            for _, q in ipairs(ids) do out[#out + 1] = q end
        end
    end
    return out
end
-- A dungeon's quests for you at any level, as { lo, hi } quest levels (its
-- wings together), or nil when Questie knows none. From the zone scan.
function QD.DungeonQuestRange(dungeon)
    if not (dungeon and QD.dungeonQuestRange) then return end
    local key = normName(dungeon)
    local out
    for name, r in pairs(QD.dungeonQuestRange) do
        local k = normName(name)
        if k == key or (#key > 4 and k:find(key, 1, true) == 1) or (#k > 4 and key:find(k, 1, true) == 1) then
            out = out or { lo = r.lo, hi = r.hi }
            out.lo, out.hi = math.min(out.lo, r.lo), math.max(out.hi, r.hi)
        end
    end
    return out
end

-- How many of a dungeon's quests you've done (each name once: QuestieDB has
-- copies of some for each place you can take them; repeatables left out).
function QD.DungeonQuestsDone(dungeon)
    if not (dungeon and QD.dungeonQuestIDs) then return 0 end
    local key = normName(dungeon)
    local hit = dungeonCache[key .. ":done"]
    if hit then return hit end
    local Q = _G.LibQuestieDB.Quest
    local names, n = {}, 0
    for _, q in ipairs(dungeonIDs(key)) do
        local okF, flags = pcall(Q.specialFlags or error, q)
        local repeatable = okF and type(flags) == "number" and flags % 2 == 1
        if completed(q) and not repeatable then
            local okN, name = pcall(Q.name, q)
            name = okN and name or q
            if not names[name] then names[name] = true n = n + 1 end
        end
    end
    dungeonCache[key .. ":done"] = n
    return n
end
function QD.DungeonQuests(dungeon)
    if not (dungeon and QD.dungeonQuestIDs) then return {} end
    local key = normName(dungeon)
    if dungeonCache[key] then return dungeonCache[key] end
    local out = {}
    for _, q in ipairs(dungeonIDs(key)) do
        local ok, info = ns.Try("QuestDB.Info", QD.Info, q)
        if ok and info and not completed(q) then out[#out + 1] = info end
    end
    -- One of each: QuestieDB has a copy of some quests per place you can take
    -- them (The Sparklematic 5200! at three machines; you can only do one),
    -- linked as "exclusive to" each other. The first (lowest ID) is the
    -- original. Repeatable turn-ins ("More Sparklematic Action") are left out.
    local Q = _G.LibQuestieDB.Quest
    -- (A copy already in your log wins; one you've done rules out the others.)
    table.sort(out, function(a, b)
        if (a.inLog and true or false) ~= (b.inLog and true or false) then return a.inLog and true or false end
        return a.id < b.id
    end)
    local kept, seenID, seenName = {}, {}, {}
    for _, info in ipairs(out) do
        local okF, flags = pcall(Q.specialFlags or error, info.id)
        local repeatable = okF and type(flags) == "number" and flags % 2 == 1
        local okX, excl = pcall(Q.exclusiveTo or error, info.id)
        excl = okX and type(excl) == "table" and excl or {}
        local doneOther = false
        for _, x in ipairs(excl) do if completed(x) then doneOther = true end end
        if not repeatable and not doneOther and not seenID[info.id] and not seenName[info.name] then
            kept[#kept + 1] = info
            seenName[info.name] = true
            for _, x in ipairs(excl) do seenID[x] = true end
        end
    end
    out = kept
    table.sort(out, function(a, b)
        if (a.inLog and true or false) ~= (b.inLog and true or false) then return a.inLog and true or false end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.name < b.name
    end)
    dungeonCache[key] = out
    return out
end
-- How a quest starts, for display: "from X in Zone", or how its item starts it.
function QD.StartText(qid) return (startHow(qid)) end

-- Display details for a quest: name, levels, where it starts, prerequisites.
local infoCache = {}
function QD.Info(qid)
    if not qid then return nil end
    if infoCache[qid] then return infoCache[qid] end
    local L = _G.LibQuestieDB
    local Q, N = L.Quest, L.Npc
    local info = { id = qid, name = Q.name(qid) or ("Quest " .. qid), level = Q.questLevel(qid), req = Q.requiredLevel(qid) }
    local starters = Q.startedBy(qid)
    local npc = starters and starters[1] and starters[1][1]
    if npc and N then
        info.starter = N.name(npc)
        info.zone = areaName(N.zoneID(npc))
    elseif starters and starters[3] and starters[3][1] then
        info.starter = "an item"
    end
    local area = areaName(Q.zoneOrSort(qid))
    info.zone = info.zone or area
    info.area = area   -- where QuestieDB files it (a dungeon's name for dungeon quests)
    local flags = Q.questFlags and Q.questFlags(qid)
    if flags and bit.band(flags, 64) ~= 0 then info.raid = true end
    local missing = QD.MissingPrereq(qid)
    if missing then
        info.needs = Q.name(missing)
        -- Two parts with one name (An Unholy Alliance): "its first part".
        if info.needs == info.name then info.needs = "its first part" end
        -- Where the chain really starts: the earlier quest may begin from an
        -- item that drops somewhere else (Elder Knowledge starts from a
        -- Titan Relic in Excavation Site: Wetlands, not in Thunder Bluff).
        local first = QD.FirstStep(qid)
        if first and first.id ~= qid then info.first = first end
        -- The short label: what you actually do next ("finish Prison Break
        -- In"), not just the quest right before this one.
        info.nextStep = (info.first and QD.NextStepText(info.first)) or ("do " .. info.needs .. " first")
    end
    -- A librarian's reward: what it really takes is library books handed in
    -- (not the quest before it): info.books = how many more.
    if STEP_BOOKS[qid] then
        local handed = QD.LibraryHanded()
        if handed then
            info.books = math.max(0, STEP_BOOKS[qid] - handed)
            info.needs, info.first = nil, nil
        end
    end
    info.inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(qid) ~= nil
    infoCache[qid] = info
    return info
end

----------------------------------------------------------------------
-- Saved quest index (ns.db.questIndex): what never changes in QuestieDB,
-- so a level-up (or the next login) only filters it again instead of
-- reading all of QuestieDB:
--   rewards: armor and weapons a quest rewards, by required level
--   zones[faction]: quests your faction can take, with level, zone and
--            required level
-- Only levels within reach of your characters are kept (lo..hi); a level
-- outside that window reads QuestieDB again once and widens it. Keyed by
-- QuestieDB's version and size.
----------------------------------------------------------------------
local INDEX_VERSION = 1
local B36 = function(n) return ns.B36(n) end
local function dbKey(n) return ns.AddOnVersion("QuestieDB") .. ":" .. tostring(n) end
local function questIndex()
    local t = ns.db.questIndex
    if type(t) ~= "table" or t.v ~= INDEX_VERSION then
        t = { v = INDEX_VERSION }
        ns.db.questIndex = t
    end
    return t
end
-- A saved part, if it's for this QuestieDB and covers levels lo..hi.
local function savedPart(part, key, lo, hi)
    if type(part) ~= "table" or part.key ~= key or type(part.data) ~= "string" then return end
    local plo, phi = tonumber(part.lo), tonumber(part.hi)
    if not (plo and phi) or plo > lo or phi < hi then return end
    return part
end
-- The levels your characters (of this faction, when given) are at.
local function charLevels(faction)
    local lo, hi = UnitLevel("player"), UnitLevel("player")
    for _, c in pairs(ns.db.chars or {}) do
        if type(c) == "table" and tonumber(c.level) and (not faction or c.faction == faction) then
            lo, hi = math.min(lo, c.level), math.max(hi, c.level)
        end
    end
    return lo, hi
end
QD.CharLevels = charLevels

-- rewards.data: "rl=id,id|rl=id,id" (base 36). Item IDs with required level in [from, to].
local function unpackRewards(data, from, to)
    local out = {}
    for rl, list in data:gmatch("([%w]+)=([^|]*)") do
        local l = tonumber(rl, 36)
        if l and l >= from and l <= to then
            for id in list:gmatch("[%w]+") do out[#out + 1] = tonumber(id, 36) end
        end
    end
    return out
end
local function packRewards(byLevel)
    local levels, parts = {}, {}
    for rl in pairs(byLevel) do levels[#levels + 1] = rl end
    table.sort(levels)
    for _, rl in ipairs(levels) do
        local ids = byLevel[rl]
        table.sort(ids)
        local enc = {}
        for i, id in ipairs(ids) do enc[i] = B36(id) end
        parts[#parts + 1] = B36(rl) .. "=" .. table.concat(enc, ",")
    end
    return table.concat(parts, "|")
end
-- zones data: "ql=zone:q,q.req;zone:q|ql=..." (base 36). The required level
-- is kept only when it can matter (above the quest's level - 3).
local function unpackZones(data, from, to, each)
    for ql, rest in data:gmatch("([%w]+)=([^|]*)") do
        local l = tonumber(ql, 36)
        if l and l >= from and l <= to then
            for zone, list in rest:gmatch("([%w]+):([^;]*)") do
                local z = tonumber(zone, 36)
                for q, req in list:gmatch("([%w]+)%.?([%w]*)") do
                    each(tonumber(q, 36), l, req ~= "" and tonumber(req, 36) or 0, z)
                end
            end
        end
    end
end
local function packZones(entries)
    local byLevel = {}
    for _, e in ipairs(entries) do
        local q, ql, req, zone = e[1], e[2], e[3], e[4]
        local zs = byLevel[ql] or {}
        byLevel[ql] = zs
        zs[zone] = zs[zone] or {}
        table.insert(zs[zone], { q, req })
    end
    local levels, parts = {}, {}
    for ql in pairs(byLevel) do levels[#levels + 1] = ql end
    table.sort(levels)
    for _, ql in ipairs(levels) do
        local zones, zparts = {}, {}
        for z in pairs(byLevel[ql]) do zones[#zones + 1] = z end
        table.sort(zones)
        for _, z in ipairs(zones) do
            local list = byLevel[ql][z]
            table.sort(list, function(a, b) return a[1] < b[1] end)
            local enc = {}
            for i, x in ipairs(list) do enc[i] = B36(x[1]) .. ((x[2] > ql - 3) and ("." .. B36(x[2])) or "") end
            zparts[#zparts + 1] = B36(z) .. ":" .. table.concat(enc, ",")
        end
        parts[#parts + 1] = B36(ql) .. "=" .. table.concat(zparts, ";")
    end
    return table.concat(parts, "|")
end
QD.PackRewards, QD.UnpackRewards, QD.PackZones, QD.UnpackZones = packRewards, unpackRewards, packZones, unpackZones

-- Runs fn(item) over a list a slice per frame (at most ~2 ms), then done().
local function sliced(label, list, fn, done)
    local i, ticker = 0, nil
    ticker = C_Timer.NewTicker(0.05, ns.Timed(label, function()
        if InCombatLockdown() then return end
        local n, stopAt = 0, ns.Now() + 2
        while i < #list and n < 150 and ns.Now() < stopAt do
            i, n = i + 1, n + 1
            pcall(fn, list[i])
        end
        if i >= #list then
            ticker:Cancel()
            done()
        end
    end))
end

local scanning = false
-- Read the first time something needs it (the gear research, the Quests
-- page), not at login. A level-up only marks the lists out of date
-- (QD.rewardsStale, QD.zonesStale): they're read again, in the background,
-- the next time they're needed; the old lists stand meanwhile.
function QD.StartScan()
    if scanning or (QD.rewards and not QD.rewardsStale) then return end
    if not QD.Has() then
        -- Questie can finish loading its database after us: look again a few times.
        QD.status = "not installed"
        QD.retries = (QD.retries or 0) + 1
        if QD.retries <= 6 then C_Timer.After(10, QD.StartScan) end
        return
    end
    local L = _G.LibQuestieDB
    local ok, ids = pcall(L.Item.GetAllIds)
    if not ok or type(ids) ~= "table" then QD.status = "couldn't read QuestieDB" return end
    scanning = true
    QD.status = "reading quests..."
    local level = UnitLevel("player")
    -- (Rewards up to the research's Coming soon horizon: R.Bands().ahead.)
    local ahead = ns.Research and ns.Research.Bands and ns.Research.Bands(level).ahead or 5
    local from, to = level - 10, math.min(60, level + math.max(5, ahead))
    local cm, rm = masks()
    local I = L.Item
    local out = {}
    -- A gear item a quest rewards, at a level near yours: the quests you can take.
    -- (Its details are loaded by the research, only for quests near your level.)
    local function consider(id)
        for _, q in ipairs(I.questRewards(id) or {}) do
            if QD.Available(q, cm, rm) then
                out[#out + 1] = { item = id, quest = q }
            end
        end
    end
    local function finish()
        scanning = false
        QD.rewards, QD.rewardsStale = out, nil
        QD.status = #out .. " quest rewards near your level"
        if ns.Research then ns.Research.Invalidate() end
        if ns.RefreshUI then ns.RefreshUI("QUESTDB") end   -- (Questie's status line)
    end
    local key = dbKey(#ids)
    local saved = savedPart(questIndex().rewards, key, math.max(0, from), to)
    if saved then
        sliced("background scan: quest rewards (saved)", unpackRewards(saved.data, from, to), consider, finish)
        return
    end
    -- Read every QuestieDB item once; keep the ones for your characters' levels.
    local cLo, cHi = charLevels()
    local lo, hi = math.max(0, math.min(cLo, level) - 10), math.min(60, math.max(cHi, level) + 15)
    local byLevel = {}
    sliced("background scan: quest rewards", ids, function(id)
        local cls = I.class(id)
        if cls == 2 or cls == 4 then
            local rl = I.requiredLevel(id) or 0
            if rl >= lo and rl <= hi and I.questRewards(id) then
                byLevel[rl] = byLevel[rl] or {}
                table.insert(byLevel[rl], id)
                if rl <= to and rl >= from then consider(id) end
            end
        end
    end, function()
        questIndex().rewards = { key = key, lo = lo, hi = hi, t = time(), data = packRewards(byLevel) }
        finish()
    end)
end

-- Start a little after login; rescan when you level up or finish a quest.
----------------------------------------------------------------------
-- Questing zones: quests you can take at your level that you haven't done,
-- grouped by zone, so the plan can say "Quest in Desolace: 14 quests".
----------------------------------------------------------------------
QD.zones = nil    -- list of { name, count, quests = { id... } }, most quests first
local zoneScanning = false

-- Not leveling zones: capitals, battlegrounds, dungeons and raids.
local NOT_LEVELING = { ["Orgrimmar"] = true, ["Thunder Bluff"] = true, ["Undercity"] = true,
    ["Stormwind City"] = true, ["Ironforge"] = true, ["Darnassus"] = true, ["Crafting"] = true,
    ["Warsong Gulch"] = true, ["Arathi Basin"] = true, ["Alterac Valley"] = true }
local function isLevelingZone(name)
    if not name or NOT_LEVELING[name] then return false end
    if ns.Research and ns.Research.Dungeons then
        local key = name:lower():gsub("^the ", "")
        for _, d in ipairs(ns.Research.Dungeons()) do
            if d.name:lower():gsub("^the ", "") == key then return false end
        end
    end
    return true
end

function QD.StartZoneScan()
    if zoneScanning or (QD.zones and not QD.zonesStale) or not QD.Has() then return end
    local L = _G.LibQuestieDB
    local Q, N = L.Quest, L.Npc
    local ok, ids = pcall(Q.GetAllIds)
    if not ok or type(ids) ~= "table" then return end
    zoneScanning = true
    -- (The dungeon list it sorts quests by. AtlasLoot's fuller one can
    -- arrive mid-scan: then the scan runs again once it's done. In game,
    -- 2026-12-05: a scan that started on the game's shorter list missed
    -- Scarlet Monastery and Razorfen Kraul, and kept that.)
    local atlasAtStart = ns.Research and ns.Research.atlasDungeons
    local level = UnitLevel("player")
    local faction = UnitFactionGroup("player")
    local myFaction = faction == "Horde" and "H" or "A"
    local cm, rm = masks()
    local byZone = {}
    -- Dungeon quests (QuestieDB files them under the dungeon): kept apart, for
    -- the dungeon suggestions, from a little below your level to well above
    -- it (a chain for a dungeon is worth starting early).
    local byDungeon, dungeonOf = {}, {}
    local function dungeonName(zone)
        local d = dungeonOf[zone]
        if d == nil then
            local name = areaName(zone)
            d = (name and ns.Research and ns.Research.IsDungeon and ns.Research.IsDungeon(name)) and name or false
            dungeonOf[zone] = d
        end
        return d
    end
    -- Worth doing now: not gray, not more than 3 levels above you, one you
    -- can take and haven't done, and not already in your log.
    -- Every dungeon's quests for you at any level, as a level range: so a
    -- dungeon with none near your level can say why (none known, all below
    -- you, or from a higher level). (2026-12-06: "no quests left for your
    -- level: does that mean some in the future, I did them all, or they're
    -- too low?")
    local dungeonRange = {}
    local function consider(q, ql, req, zone)
        local dzone = dungeonName(zone)
        if dzone and QD.Available(q, cm, rm, true) and friendlyStart(q) then
            local r = dungeonRange[dzone]
            if not r then r = { lo = ql, hi = ql } dungeonRange[dzone] = r end
            r.lo, r.hi = math.min(r.lo, ql), math.max(r.hi, ql)
        end
        local dn = ql >= level - 5 and ql <= level + 12 and dzone
        -- (Ones you've done too: the dungeon says how many you did.)
        if dn and QD.Available(q, cm, rm, true) then
            byDungeon[dn] = byDungeon[dn] or {}
            table.insert(byDungeon[dn], q)
        end
        if not (ql >= level - 3 and ql <= level + 3 and req <= level) then return end
        if QD.Available(q, cm, rm) then
            local inLog = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(q)
            if not inLog then
                local z = byZone[zone]
                if not z then z = { area = zone, quests = {} } byZone[zone] = z end
                z.quests[#z.quests + 1] = q
            end
        end
    end
    local function finish()
        zoneScanning = false
        local list = {}
        local hostileZones = ns.db.zoneLevels and ns.db.zoneLevels[faction] and ns.db.zoneLevels[faction].hostile or {}
        for area, z in pairs(byZone) do
            z.name = areaName(area) or ("Zone " .. area)
            if not hostileZones[area] and isLevelingZone(z.name) then
                z.count = #z.quests
                list[#list + 1] = z
            end
        end
        table.sort(list, function(a, b)
            if a.count ~= b.count then return a.count > b.count end
            return a.name < b.name
        end)
        QD.zones, QD.zonesStale = list, nil
        QD.dungeonQuestIDs = byDungeon
        QD.dungeonQuestRange = dungeonRange
        if (ns.Research and ns.Research.atlasDungeons) ~= atlasAtStart then QD.zonesStale = true end
        -- (Developer builds: which dungeons the scan found quests for, to
        -- check one that says "no quests left" in game.)
        if ns.dev and ns.db.diag then
            local found = {}
            for dn, ids in pairs(byDungeon) do found[dn] = table.concat(ids, ",") end
            ns.db.diag.dungeonQuests = { t = date("%H:%M:%S"), level = level, found = found }
        end
        if QD.ClearQuestCaches then QD.ClearQuestCaches() end
        if ns.RefreshUI then ns.RefreshUI("QUESTDB") end
    end
    -- Forever zone level ranges come from the same pass (levels of every quest
    -- in each zone). Quests don't change, so this is worked out once per
    -- Questie database and kept (ns.db.zoneLevels).
    local zl = ns.db.zoneLevels and ns.db.zoneLevels[faction]
    local ZONE_VERSION = 5   -- bump to work zone levels out again
    -- (Worked out again once AtlasLoot's dungeon list is in, if it was done
    -- without it: with only the game's list, Gnomeregan and Uldaman were
    -- taken for questing zones.)
    local haveAtlas = ns.Research and ns.Research.atlasDungeons ~= nil
    local levelsByZone = (type(zl) ~= "table" or zl.n ~= #ids or zl.v ~= ZONE_VERSION
        or (haveAtlas and not zl.atlas)) and {} or nil
    -- The saved quest index answers when it covers your level.
    local key = dbKey(#ids)
    local zones = questIndex().zones
    local saved = not levelsByZone and type(zones) == "table" and savedPart(zones[faction], key, math.max(1, level - 3), level + 3)
    if saved then
        local list = {}
        -- (A little wider than the zones need: dungeon quests further ahead too.)
        unpackZones(saved.data, level - 5, level + 12, function(q, ql, req, zone) list[#list + 1] = { q, ql, req, zone } end)
        sliced("background scan: zones (saved)", list, function(e) consider(e[1], e[2], e[3], e[4]) end, finish)
        return
    end
    -- Read every QuestieDB quest; keep the ones for your characters' levels.
    local cLo, cHi = charLevels(faction)
    local lo, hi = math.max(1, math.min(cLo, level) - 3), math.min(63, math.max(cHi, level) + 13)
    local static = {}
    -- Which faction each zone's quests are for, to leave out the other
    -- faction's zones (Elwynn Forest for the Horde, Durotar for the Alliance).
    local sides = levelsByZone and {} or nil
    local fm = L.Enum and L.Enum.factionRaceMasks or {}
    local otherFaction = myFaction == "H" and "A" or "H"
    local function questSide(q, npc)
        local races = Q.requiredRaces(q)
        if races and races ~= 0 and fm.Alliance and fm.Horde then
            local a, h = anyBit(races, fm.Alliance), anyBit(races, fm.Horde)
            if a and not h then return "A" end
            if h and not a then return "H" end
        end
        local f = npc and N.friendlyToFaction and N.friendlyToFaction(npc)
        if f == "A" or f == "H" then return f end
    end
    sliced("background scan: zones", ids, function(q)
        local ql, req = Q.questLevel(q), Q.requiredLevel(q) or 0
        if not ql or ql <= 0 then return end
        local keep = ql >= lo and ql <= hi
        if not (keep or levelsByZone) then return end
        local starters = Q.startedBy(q)
        local npc = starters and starters[1] and starters[1][1]
        -- Skip quests given by NPCs hostile to your faction.
        local friendly = not npc or not N.friendlyToFaction or (N.friendlyToFaction(npc) or "AH"):find(myFaction, 1, true)
        -- Where the quest takes place; the quest giver's zone only when unknown
        -- (class quests from city trainers would otherwise land in the city).
        local where = Q.zoneOrSort(q)
        local zone = (where and where > 0 and where) or (npc and N.zoneID(npc))
        if not (zone and zone > 0) then return end
        local side = questSide(q, npc)
        if sides then
            -- (Neutral quests count too: Searing Gorge has 7 Alliance quests
            -- and 24 for both, and isn't Alliance land.)
            local z = sides[zone] or { A = 0, H = 0, N = 0 }
            z[side or "N"] = z[side or "N"] + 1
            sides[zone] = z
        end
        if not friendly or side == otherFaction then return end
        if levelsByZone and ql <= 60 and not (Q.requiredClasses and (Q.requiredClasses(q) or 0) > 0)
            and not (Q.requiredSkill and Q.requiredSkill(q)) then
            local t = levelsByZone[zone] or {}
            t[#t + 1] = ql
            levelsByZone[zone] = t
        end
        if keep then static[#static + 1] = { q, ql, req, zone } end
        consider(q, ql, req, zone)
    end, function()
        if levelsByZone then
            local zones, hostile, minor = {}, {}, {}
            for area, z in pairs(sides) do
                -- Mostly the other faction's quests: their territory.
                if z[otherFaction] >= 5 and z[myFaction] + z.N < z[otherFaction] * 0.25 then hostile[area] = true end
            end
            for area, t in pairs(levelsByZone) do
                local name = areaName(area) or ("Zone " .. area)
                if #t >= 10 and not hostile[area] and isLevelingZone(name) then
                    table.sort(t)
                    -- The zone's core band: the narrowest level range holding 60% of
                    -- its quests. Big zones like The Barrens also have a few quests
                    -- for much higher levels; those don't stretch the range.
                    local need = math.max(1, math.ceil(#t * 0.6))
                    local zlo, zhi = t[1], t[#t]
                    for i = 1, #t - need + 1 do
                        local j = i + need - 1
                        if t[j] - t[i] < zhi - zlo then zlo, zhi = t[i], t[j] end
                    end
                    -- Quests spread over every level: a hub, not a leveling zone.
                    if zhi - zlo <= 15 then
                        zones[#zones + 1] = { name = name, lo = zlo, hi = math.max(zhi, zlo + 2), quests = #t }
                    end
                elseif #t >= 3 and not hostile[area] and isLevelingZone(name) then
                    -- A zone with only a few quests for you (Searing Gorge,
                    -- Burning Steppes for the Horde): not a questing zone, but
                    -- its level still says whether its flight path is safe.
                    -- (They were listed as "Safe to reach" at level 32.)
                    table.sort(t)
                    local mid = t[math.ceil(#t / 2)]
                    minor[name] = { lo = math.max(t[1], mid - 5), hi = math.max(t[#t], mid) }
                end
            end
            table.sort(zones, function(a, b)
                if a.lo ~= b.lo then return a.lo < b.lo end
                return a.name < b.name
            end)
            ns.db.zoneLevels = ns.db.zoneLevels or {}
            ns.db.zoneLevels[faction] = { n = #ids, v = ZONE_VERSION, t = time(), zones = zones, hostile = hostile, minor = minor, atlas = haveAtlas or nil }
            ns:Recorded("zones", string.format("WoW: Forever level ranges for %d %s questing zones, from Questie's quests (done once).", #zones, faction))
        end
        local qi = questIndex()
        if type(qi.zones) ~= "table" then qi.zones = {} end
        qi.zones[faction] = { key = key, lo = lo, hi = hi, t = time(), data = packZones(static) }
        finish()
    end)
end

----------------------------------------------------------------------
-- Pattern sources: where to get the recipe item (Pattern:, Plans:, ...)
-- for a recipe you haven't learned: vendors, mob drops, quests, objects.
-- Forever's client doesn't report recipe sources, so this fills the gap.
----------------------------------------------------------------------
local RECIPE_PREFIXES = { "Pattern: ", "Plans: ", "Formula: ", "Recipe: ", "Schematic: ", "Manual: ", "Design: ", "Technique: " }
QD.nameIndexReady = false

-- Builds QuestieDB's item name index in small steps so there's no freeze.
function QD.BuildNameIndex()
    if QD.nameIndexReady or QD.nameIndexBuilding or not QD.Has() then return end
    -- A failed build waits five minutes before trying again.
    if QD.nameIndexFailedAt and GetTime() - QD.nameIndexFailedAt < 300 then return end
    local I = _G.LibQuestieDB.Item
    if not I.BuildNameIndexAsync then
        QD.nameIndexReady = I.IdsByName ~= nil
        return
    end
    QD.nameIndexBuilding = true
    local co = coroutine.create(function() I.BuildNameIndexAsync(120) end)
    local ticker
    ticker = C_Timer.NewTicker(0.05, ns.Timed("background scan: item names", function()
        if InCombatLockdown() then return end
        local ok = coroutine.resume(co)
        if not ok or coroutine.status(co) == "dead" then
            ticker:Cancel()
            QD.nameIndexBuilding = false
            QD.nameIndexReady = ok
            if not ok then QD.nameIndexFailedAt = GetTime() end
            if ok then
                if QD.ClearSourceCache then QD.ClearSourceCache() end
                ns:Fire("PATTERN_SOURCES_READY")
            end
            -- (The gear research doesn't read pattern sources: they're looked up
            -- when a recipe is shown, so only the page redraws.)
            if ns.RefreshUI then ns.RefreshUI("QUESTDB") end
        end
    end))
end

-- Which pattern items teach a recipe is looked up by name, which needs
-- QuestieDB's name index (slow to build). Each answer is saved
-- (ns.db.patternNames, keyed by QuestieDB's version and size): the recipe
-- name's hash -> the pattern item IDs, or "none". Later sessions answer from
-- it without the index; vendors and drops are read by item ID, which is quick.
local PATTERN_NAMES_VERSION = 1
local savedNames   -- { pos = { hash = "id,id" }, neg = { hash = true } }, or false
local function itemsKey()
    local L = _G.LibQuestieDB
    local ok, ids = pcall(L.Item.GetAllIds)
    return (ok and type(ids) == "table") and dbKey(#ids) or nil
end
local function patternNames()
    if savedNames ~= nil then return savedNames end
    local key = itemsKey()
    if not key then savedNames = false return false end
    local t = ns.SavedCache("patternNames", PATTERN_NAMES_VERSION, key)
    savedNames = { pos = ns.UnpackMap(t.pos), neg = {} }
    if type(t.neg) == "string" then
        for h in t.neg:gmatch("[%w]+") do savedNames.neg[h] = true end
    end
    return savedNames
end
-- Written back once, at logout (a few thousand short entries at most).
local namesChanged = false
ns:On("PLAYER_LOGOUT", function()
    if not (namesChanged and savedNames) then return end
    local t = ns.SavedCache("patternNames", PATTERN_NAMES_VERSION, itemsKey())
    t.pos = ns.PackMap(savedNames.pos)
    local neg = {}
    for h in pairs(savedNames.neg) do neg[#neg + 1] = h end
    table.sort(neg)
    t.neg = table.concat(neg, ",")
end)
-- The saved pattern item IDs for a recipe: ids (or nil for "none"), and
-- whether the saved answers knew.
local function savedPatternIds(recipeName)
    local sv = patternNames()
    if not sv then return nil, false end
    local h = ns.Hash36(recipeName)
    local pos = sv.pos[h]
    if pos then
        local ids = {}
        for id in pos:gmatch("[%w]+") do ids[#ids + 1] = tonumber(id, 36) end
        -- (Checked against the pattern's name: a hash can be shared.)
        local ok, name = pcall(_G.LibQuestieDB.Item.name, ids[1])
        if ok and type(name) == "string" and name:sub(-#recipeName - 2) == ": " .. recipeName then return ids, true end
        return nil, false
    end
    if sv.neg[h] then return nil, true end
    return nil, false
end
local function rememberPatternIds(recipeName, ids)
    local sv = patternNames()
    if not sv then return end
    local h = ns.Hash36(recipeName)
    if ids then
        local enc = {}
        for i, id in ipairs(ids) do enc[i] = ns.B36(id) end
        sv.pos[h], sv.neg[h] = table.concat(enc, ","), nil
    elseif not sv.pos[h] then
        sv.neg[h] = true
    end
    namesChanged = true
end

local sourceCache = {}
function QD.ClearSourceCache() wipe(sourceCache) end
-- Is where to get this recipe's pattern known without QuestieDB's name index?
function QD.PatternKnown(recipeName)
    if not (recipeName and QD.Has()) then return false end
    if QD.nameIndexReady or sourceCache[recipeName] ~= nil then return true end
    local _, known = savedPatternIds(recipeName)
    return known
end
-- Returns { itemID, vendors = {..}, drops = {..}, quests = {..}, objects = {..}, favor = bool } or nil.
function QD.PatternSources(recipeName)
    if not (recipeName and QD.Has()) then return end
    local cached = sourceCache[recipeName]
    if cached ~= nil then return cached or nil end
    local L = _G.LibQuestieDB
    local I, N, Q, O = L.Item, L.Npc, L.Quest, L.Object
    local ids, known = savedPatternIds(recipeName)
    if not known then
        if not QD.nameIndexReady then QD.BuildNameIndex() return end
        for _, pre in ipairs(RECIPE_PREFIXES) do
            local ok, r = pcall(I.IdsByName, pre .. recipeName)
            if ok and r and #r > 0 then ids = r break end
        end
        rememberPatternIds(recipeName, ids)
    end
    if not ids then sourceCache[recipeName] = false return end
    local myFaction = UnitFactionGroup("player") == "Horde" and "H" or "A"
    local favorVendors = {}
    for _, v in ipairs(ns.Crates and ns.Crates.Vendors or {}) do favorVendors[v] = true end
    local out = { itemID = ids[1], vendors = {}, drops = {}, quests = {}, objects = {}, favor = false }
    local seen = {}
    local function npcEntry(npc)
        local name = N.name(npc)
        if not name or seen[name] then return end
        seen[name] = true
        local f = N.friendlyToFaction and N.friendlyToFaction(npc)
        return { name = name, npc = npc, zone = areaName(N.zoneID(npc)), friendly = (f == nil) or f:find(myFaction, 1, true) ~= nil,
                 lo = N.minLevel and N.minLevel(npc), hi = N.maxLevel and N.maxLevel(npc) }
    end
    for _, id in ipairs(ids) do
        pcall(function()
            for _, npc in ipairs(I.vendors(id) or {}) do
                local e = npcEntry(npc)
                if e then
                    out.vendors[#out.vendors + 1] = e
                    if favorVendors[e.name] then out.favor = true end
                end
            end
            for _, npc in ipairs(I.npcDrops(id) or {}) do
                local e = npcEntry(npc)
                if e then out.drops[#out.drops + 1] = e end
            end
            for _, q in ipairs(I.questRewards(id) or {}) do out.quests[#out.quests + 1] = Q.name(q) or ("quest " .. q) end
            if O then
                for _, o in ipairs(I.objectDrops(id) or {}) do out.objects[#out.objects + 1] = O.name(o) or "an object" end
            end
        end)
    end
    -- Vendors friendly to you first.
    table.sort(out.vendors, function(a, b)
        if a.friendly ~= b.friendly then return a.friendly end
        return a.name < b.name
    end)
    sourceCache[recipeName] = out
    return out
end

-- Does a Merchant's Favor vendor sell this recipe's pattern? true/false, or
-- nil while QuestieDB's item names are still being read. The light version
-- of PatternSources(...).favor: only the pattern's vendors, not every enemy
-- that drops it. That's fixed game data, so each answer is saved for good
-- (the Professions page asks it for every recipe you haven't learned: the
-- full lookup for ~160 recipes took ~80 ms on the first draw of a session).
local FAVOR_VERSION = 1
local favorSaved, favorChanged
local function favorStore()
    if favorSaved == nil then
        local t = ns.SavedCache("patternFavor", FAVOR_VERSION, itemsKey())
        favorSaved = {}
        for h in (type(t.yes) == "string" and t.yes or ""):gmatch("[%w]+") do favorSaved[h] = true end
        for h in (type(t.no) == "string" and t.no or ""):gmatch("[%w]+") do favorSaved[h] = false end
    end
    return favorSaved
end
function QD.PatternFavor(recipeName)
    if not (recipeName and QD.Has()) then return end
    local cached = sourceCache[recipeName]
    if cached ~= nil then return cached and cached.favor or false end
    local store = favorStore()
    local h = ns.Hash36(recipeName)
    if store[h] ~= nil then return store[h] end
    local L = _G.LibQuestieDB
    local ids, known = savedPatternIds(recipeName)
    if not known then
        if not QD.nameIndexReady then QD.BuildNameIndex() return end
        for _, pre in ipairs(RECIPE_PREFIXES) do
            local ok, r = pcall(L.Item.IdsByName, pre .. recipeName)
            if ok and r and #r > 0 then ids = r break end
        end
        rememberPatternIds(recipeName, ids)
    end
    local favorVendors = {}
    for _, v in ipairs(ns.Crates and ns.Crates.Vendors or {}) do favorVendors[v] = true end
    local favor = false
    for _, id in ipairs(ids or {}) do
        local ok, vendors = pcall(L.Item.vendors, id)
        for _, npc in ipairs(ok and vendors or {}) do
            local okN, name = pcall(L.Npc.name, npc)
            if okN and name and favorVendors[name] then favor = true end
        end
    end
    store[h], favorChanged = favor, true
    return favor
end
-- Written back once, at logout.
ns:On("PLAYER_LOGOUT", function()
    if not (favorChanged and favorSaved) then return end
    local t = ns.SavedCache("patternFavor", FAVOR_VERSION, itemsKey())
    local yes, no = {}, {}
    for h, v in pairs(favorSaved) do if v then yes[#yes + 1] = h else no[#no + 1] = h end end
    table.sort(yes) table.sort(no)
    t.yes, t.no = table.concat(yes, ","), table.concat(no, ",")
end)

-- A world drop (many kinds of enemies): where to look. The zone with the
-- most of them near your level, and their levels:
-- "level 30-35 enemies in Arathi Highlands". nil when there's no zone.
function QD.WorldDropWhere(s)
    if not (s and #s.drops > 3) then return end
    local level = UnitLevel("player")
    local zones = {}
    for _, d in ipairs(s.drops) do
        if d.zone then
            local z = zones[d.zone] or { name = d.zone, n = 0, near = 0 }
            zones[d.zone] = z
            z.n = z.n + 1
            local lo, hi = d.lo or d.hi, d.hi or d.lo
            if lo then
                z.lo, z.hi = math.min(z.lo or lo, lo), math.max(z.hi or hi, hi)
                if hi >= level - 5 and lo <= level + 3 then z.near = z.near + 1 end
            end
        end
    end
    local best
    for _, z in pairs(zones) do
        if not best or z.near > best.near or (z.near == best.near and z.n > best.n) then best = z end
    end
    if not best then return end
    local levels = best.lo and (best.lo == best.hi and ("level " .. best.lo) or ("level " .. best.lo .. "-" .. best.hi)) or nil
    return (levels and (levels .. " enemies in ") or "enemies in ") .. best.name
end

-- One line: "sold by X (Zone); drops from Y (Zone) and 4 more; quest reward: Z".
function QD.PatternSourceText(recipeName)
    local s = QD.PatternSources(recipeName)
    if not s then return end
    local parts = {}
    local function list(entries, verb, max)
        if #entries == 0 then return end
        local names = {}
        for i = 1, math.min(max, #entries) do
            local e = entries[i]
            names[#names + 1] = e.name .. (e.zone and (" (" .. e.zone .. ")") or "")
        end
        local more = #entries - max
        parts[#parts + 1] = verb .. " " .. table.concat(names, ", ") .. (more > 0 and (" and " .. more .. " more") or "")
    end
    -- Only vendors who'll sell to you (when there are any).
    local mine = {}
    for _, v in ipairs(s.vendors) do if v.friendly then mine[#mine + 1] = v end end
    if #mine > 0 then list(mine, "sold by", 2)
    elseif #s.vendors > 0 then parts[#parts + 1] = "sold only to the other faction" end
    if #s.drops > 3 then
        local where = QD.WorldDropWhere(s)
        parts[#parts + 1] = "world drop" .. (where and (": try " .. where) or "") .. " (" .. #s.drops .. " kinds of enemies drop it)"
    else list(s.drops, "drops from", 2) end
    if #s.quests > 0 then parts[#parts + 1] = "quest reward: " .. table.concat(s.quests, ", ", 1, math.min(2, #s.quests)) end
    if #s.objects > 0 then parts[#parts + 1] = "found in " .. s.objects[1] end
    if #parts == 0 then return end
    return table.concat(parts, "; ") .. (s.favor and " |cffffd100(Merchant's Favor)|r" or "")
end

-- Quest rewards (for the gear research) and questing zones (for the plan and
-- the Quests page) are read the first time they're asked for, a slice per
-- frame. The item name index (for pattern sources) likewise, the first time
-- something asks for a pattern's source.
function QD.Ensure() if not scanning and (not QD.rewards or QD.rewardsStale) then QD.StartScan() end end
function QD.EnsureZones() if not zoneScanning and (not QD.zones or QD.zonesStale) then QD.StartZoneScan() end end
ns:On("PLAYER_LEVEL_UP", function()
    -- Out of date (levels moved), read again when next needed.
    if QD.rewards then QD.rewardsStale = true end
    if QD.zones then QD.zonesStale = true end
    wipe(infoCache)
end)
ns:On("QUEST_TURNED_IN", function(_, qid)
    if qid then
        turnedIn[qid] = true
        -- (Only until the game says so itself: a repeatable quest is offered
        -- again, and stayed hidden all session. Review, 2026-12-06.)
        C_Timer.After(10, function() turnedIn[qid] = nil wipe(infoCache) QD.ClearQuestCaches() end)
    end
    wipe(infoCache) QD.ClearQuestCaches()
end)
ns:On("QUEST_ACCEPTED", function() wipe(infoCache) QD.ClearQuestCaches() end)
-- (And whenever the quest log itself changed: a quest that left it or came
-- into it a moment after the event above, read again.)
ns:Listen("QUESTS_CHANGED", function() wipe(infoCache) QD.ClearQuestCaches() end)
ns:Listen("LEVEL_CHANGED", function() QD.ClearQuestCaches() end)
