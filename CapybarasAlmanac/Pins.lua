-- Pins: put a pin on the map for a quest giver, vendor, dungeon entrance or
-- questing hub, and say how to get there ("Fly to Thalon in Desolace, then
-- head southeast about 600 yards").
--
-- Positions come from Questie's WoW: Forever database (NPC spawns, quest
-- givers, dungeon entrances) and Questie's zone lookup. The pin is the game's
-- own map waypoint, so it shows on the world map and minimap with the game's
-- navigation arrow. TomTom is used when the game has no waypoints.
local _, ns = ...
local PN = {}
ns.Pins = PN

local function DB() return _G.LibQuestieDB end
local areaName = ns.C.AreaName
-- Who takes a quest in, even when Questie has no map spot for them (inside a
-- dungeon): "Deathstalker Adamant, Shadowfang Keep".
function PN.TurnInText(qid)
    local L = DB()
    if not (L and qid) then return end
    local ok, who = pcall(L.Quest.finishedBy, qid)
    local npc = ok and type(who) == "table" and who[1] and who[1][1]
    if not npc then return end
    local N = L.Npc
    if not (N and N.name) then return end
    local okN, name = pcall(N.name, npc)
    local okZ, zid = pcall(function() return N.zoneID and N.zoneID(npc) end)
    local zone = okZ and zid and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zid) or nil
    if not (okN and name) then return end
    return name .. (zone and (", " .. zone) or "")
end

-- "Wharfmaster Dizzywig, Ratchet" style: who and where, for a list row.
function PN.WhoWhere(spot)
    if not spot then return end
    local zone = areaName(spot.area)
    return (spot.label or "?") .. (zone and (", " .. zone) or "")
end

-- Questie's zone lookup (area ID <-> map ID, dungeon entrances), when Questie is loaded.
local function zoneDB()
    local QL = _G.QuestieLoader
    if not (QL and QL.ImportModule) then return end
    local ok, z = pcall(QL.ImportModule, QL, "ZoneDB")
    return ok and z or nil
end

function PN.Available()
    return DB() ~= nil and zoneDB() ~= nil
end

function PN.UiMap(areaId)
    local z = zoneDB()
    if not (z and z.GetUiMapIdByAreaId and areaId) then return end
    local ok, map = pcall(z.GetUiMapIdByAreaId, z, areaId)
    return ok and map or nil
end

----------------------------------------------------------------------
-- Finding places. A spot is { area, x, y (0-100), label }.
----------------------------------------------------------------------
local function firstSpawn(spawns, preferArea)
    if type(spawns) ~= "table" then return end
    local function pick(area, list)
        for _, c in ipairs(list or {}) do
            if c[1] and c[1] >= 0 and c[2] and c[2] >= 0 then return { area = area, x = c[1], y = c[2] } end
        end
    end
    if preferArea and spawns[preferArea] then
        local s = pick(preferArea, spawns[preferArea])
        if s then return s end
    end
    for area, list in pairs(spawns) do
        local s = pick(area, list)
        if s then return s end
    end
end

function PN.ForNpc(npc)
    local L = DB()
    if not (L and npc) then return end
    local N = L.Npc
    local ok, spawns = pcall(N.spawns, npc)
    if not ok then return end
    local s = firstSpawn(spawns, N.zoneID and N.zoneID(npc))
    if s then
        s.label = N.name(npc)
        -- (How to reach them, when the map spot doesn't say: Data NpcHints.)
        s.hint = ns.Data.NpcHints and ns.Data.NpcHints[npc] or nil
    end
    return s
end

local function forObject(obj)
    local L = DB()
    if not (L and L.Object and obj) then return end
    local ok, spawns = pcall(L.Object.spawns, obj)
    if not ok then return end
    local s = firstSpawn(spawns)
    if s then s.label = L.Object.name and L.Object.name(obj) end
    return s
end

-- Where a quest starts (or, with turnIn, where it's handed in).
function PN.ForQuest(qid, turnIn)
    local L = DB()
    if not (L and qid) then return end
    local Q = L.Quest
    -- A quest you can't pick up yet: where its chain starts instead.
    if not turnIn and ns.QuestDB and ns.QuestDB.FirstStep and ns.QuestDB.MissingPrereq then
        local okP, missing = ns.Try("QuestDB.MissingPrereq", ns.QuestDB.MissingPrereq, qid)
        -- The chain's next step: who to hand in to, where to pick up, or
        -- where its objectives are.
        if okP and missing and ns.QuestDB.Chain then
            local okC, chain = ns.Try("QuestDB.Chain", ns.QuestDB.Chain, qid)
            local sp, stepName
            if okC and chain then _, sp, stepName = ns.QuestDB.ChainNext(chain) end
            if sp then sp.quest = stepName return sp end
        end
        if okP and missing then
            -- (No spot known for that first step: no pin, rather than one at
            -- a quest giver who has nothing for you yet.)
            local okF, first = ns.Try("QuestDB.FirstStep", ns.QuestDB.FirstStep, qid)
            if okF and first and first.spot then first.spot.quest = first.name end
            return okF and first and first.spot or nil
        end
    end
    local ok, who = pcall(turnIn and Q.finishedBy or Q.startedBy, qid)
    if not ok or type(who) ~= "table" then return end
    local npc = who[1] and who[1][1]
    local s = npc and PN.ForNpc(npc)
    if not s and who[2] and who[2][1] then s = forObject(who[2][1]) end
    if s then s.quest = Q.name(qid) end
    return s
end

-- A dungeon's entrance. A wing ("Scarlet Monastery - Armory") uses its
-- dungeon's: Forever's list has one "Scarlet Monastery" (tour, 2026-12-06:
-- its wings were the only dungeon rows with no map pin).
local function norm(name) return (name or ""):lower():gsub("^the ", ""):gsub("[^%a]", "") end
function PN.ForDungeon(name)
    local z = zoneDB()
    if not (z and z.GetDungeons and name) then return end
    local ok, dungeons = pcall(z.GetDungeons, z)
    if not ok or type(dungeons) ~= "table" then return end
    local function find(key, label)
        for _, d in pairs(dungeons) do
            if type(d) == "table" and d[1] and norm(d[1]) == key and type(d[4]) == "table" then
                local e = d[4][1]
                if e and e[1] and e[2] then return { area = e[1], x = e[2], y = e[3], label = (label or d[1]) .. " entrance" } end
            end
        end
    end
    local whole = name:match("^(.-)%s+%-%s+.+$")
    return find(norm(name)) or (whole and find(norm(whole), name)) or nil
end

-- A questing zone: the quest giver with the most quests for you there.
function PN.ForZone(qz)
    local L = DB()
    if not (L and qz and qz.quests) then return end
    local Q, N = L.Quest, L.Npc
    -- Only quest givers who stand in this zone: Forever files some quests
    -- under a zone they don't start in (two Test of Lore steps are filed
    -- under Thousand Needles but start in Stonetalon, which put this pin
    -- in the wrong zone).
    local here = {}
    local function inZone(npc)
        if here[npc] == nil then
            local okZ, zid = pcall(N.zoneID, npc)
            here[npc] = (okZ and zid == qz.area) or false
        end
        return here[npc]
    end
    local count, best, bestN = {}, nil, 0
    for _, q in ipairs(qz.quests) do
        local ok, who = pcall(Q.startedBy, q)
        local npc = ok and type(who) == "table" and who[1] and who[1][1]
        if npc and (not qz.area or inZone(npc)) then
            count[npc] = (count[npc] or 0) + 1
            if count[npc] > bestN then best, bestN = npc, count[npc] end
        end
    end
    local s = best and PN.ForNpc(best)
    if s then s.label = (s.label or "Quest giver") .. string.format(" (%d quest%s)", bestN, bestN > 1 and "s" or "") end
    return s
end

----------------------------------------------------------------------
-- Flight masters for your faction, gathered once from Questie's data and kept
-- (ns.db.flightMasters), for "fly to X" directions.
----------------------------------------------------------------------
local fmScanning = false
local function scanFlightMasters()
    local L = DB()
    if fmScanning or not (L and L.Npc and L.Enum and L.Enum.npcFlags) then return end
    local FM = L.Enum.npcFlags.FLIGHT_MASTER
    if not FM then return end
    local faction = UnitFactionGroup("player")
    ns.db.flightMasters = ns.db.flightMasters or {}
    ns.db.weaponMasterList = ns.db.weaponMasterList or {}
    local have = ns.db.flightMasters[faction]
    local haveWM = ns.db.weaponMasterList[faction]
    local ok, ids = pcall(L.Npc.GetAllIds)
    if not ok or type(ids) ~= "table" then return end
    if have and have.n == #ids and haveWM and haveWM.n == #ids then return end
    local wm = {}   -- weapon masters (same pass: "Weapon Master" under their name)
    fmScanning = true
    local mine = faction == "Horde" and "H" or "A"
    local N, list, i = L.Npc, {}, 0
    local ticker
    ticker = C_Timer.NewTicker(0.05, ns.Timed("background scan: flight masters", function()
        if InCombatLockdown() then return end
        local n = 0
        local stopAt = ns.Now() + 2   -- at most ~2 ms per frame
        while i < #ids and n < 150 and ns.Now() < stopAt do
            i, n = i + 1, n + 1
            local id = ids[i]
            local okS, subName = pcall(N.subName, id)
            if okS and subName == "Weapon Master" then
                local f = N.friendlyToFaction and N.friendlyToFaction(id)
                if not f or f:find(mine, 1, true) then
                    local s = PN.ForNpc(id)
                    if s then wm[#wm + 1] = { npc = id, area = s.area, x = s.x, y = s.y, name = N.name(id) } end
                end
            end
            local okF, flags = pcall(N.npcFlags, id)
            if okF and flags and bit.band(flags, FM) ~= 0 then
                local f = N.friendlyToFaction and N.friendlyToFaction(id)
                if not f or f:find(mine, 1, true) then
                    local s = PN.ForNpc(id)
                    if s then list[#list + 1] = { area = s.area, x = s.x, y = s.y, name = N.name(id) } end
                end
            end
        end
        if i >= #ids then
            ticker:Cancel()
            fmScanning = false
            ns.db.flightMasters[faction] = { n = #ids, list = list }
            ns.db.weaponMasterList[faction] = { n = #ids, list = wm }
            ns:Recorded("flight", string.format("%d %s flight masters, for map directions (done once).", #list, faction))
        end
    end))
end
ns:Listen("READY", function() C_Timer.After(40, function() pcall(scanFlightMasters) end) end)

----------------------------------------------------------------------
-- World positions: where a map spot is (continent, x, y in yards), so
-- distances can be compared (Library books, flight paths). nil when the
-- game can't say (inside an instance, an older client).
----------------------------------------------------------------------
function PN.WorldPos(map, x, y)
    if not (map and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, cont, wp = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x, y))
    if not (ok and cont and wp) then return end
    local wx, wy
    if wp.GetXY then wx, wy = wp:GetXY() else wx, wy = wp.x, wp.y end
    if not (wx and wy) then return end
    return cont, wx, wy
end
-- (A spot's world position never changes: worked out once per spot, which
-- saves a Questie lookup and a map call per book and flight master per draw.)
local spotWorldCache = {}
function PN.SpotWorldPos(spot)
    if not spot then return end
    local k = tostring(spot.area) .. ":" .. tostring(spot.x) .. ":" .. tostring(spot.y)
    local hit = spotWorldCache[k]
    if hit then
        if hit[1] then return hit[1], hit[2], hit[3] end
        return
    end
    local cont, wx, wy = PN.WorldPos(PN.UiMap(spot.area), spot.x / 100, spot.y / 100)
    -- (Not knowable yet, Questie's zones not loaded: asked again next time.)
    if cont or PN.Available() then spotWorldCache[k] = { cont, wx, wy } end
    return cont, wx, wy
end
function PN.PlayerWorldPos()
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then return end
    local x, y = pos:GetXY()
    return PN.WorldPos(map, x, y)
end

----------------------------------------------------------------------
-- Flight paths: which of your faction's flight masters this character
-- hasn't flown from yet, nearest first.
-- Which you know comes from the game whenever you open a flight map (each
-- known node's spot is saved per character, char.flightNodes); the flight
-- masters are Questie's (scanFlightMasters above). A known node within
-- 250 yards of a flight master is that flight master.
----------------------------------------------------------------------
-- Druid-only flights (Moonglade): only druids can use them.
local DRUID_ONLY = { ["Bunthen Plainswind"] = true, ["Silva Fil'naveth"] = true }
local KNOWN_YARDS = 250
local function recordFlightPaths()
    local c = ns.char
    if not c then return end
    local mapID = GetTaxiMapID and GetTaxiMapID()
    if not mapID then return end
    local nodes = {}
    local function add(px, py, name)
        local cont, wx, wy = PN.WorldPos(mapID, px, py)
        if cont then nodes[#nodes + 1] = { cont = cont, x = math.floor(wx + 0.5), y = math.floor(wy + 0.5), name = name } end
    end
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
        local S = Enum and Enum.FlightPathState or {}
        local current, reachable = S.Current or 0, S.Reachable or 1
        local ok, all = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
        for _, n in ipairs(ok and type(all) == "table" and all or {}) do
            if (n.state == current or n.state == reachable) and n.position then
                local px, py = n.position:GetXY()
                add(px, py, n.name)
            end
        end
    elseif NumTaxiNodes and TaxiNodeGetType and TaxiNodePosition then
        for i = 1, NumTaxiNodes() do
            local t = TaxiNodeGetType(i)
            if t == "CURRENT" or t == "REACHABLE" then
                local px, py = TaxiNodePosition(i)
                if px then add(px, py, TaxiNodeName and TaxiNodeName(i)) end
            end
        end
    end
    if #nodes == 0 then return end
    -- A flight map shows only the continent you're on: saved per continent,
    -- so opening one in Kalimdor doesn't forget what you have elsewhere.
    local by = PN.FlightNodesByContinent(c)
    by[nodes[1].cont] = nodes
    c.flightPaths, c.flightNodes, c.flightSeen = by, nil, time()
    if ns.RefreshUI then ns.RefreshUI("FLIGHTS") end
end
PN.RecordFlightPaths = recordFlightPaths
-- A character's known flight path spots by continent: { [continent] = nodes }
-- (char.flightPaths). Saves from before kept one list for whichever
-- continent (char.flightNodes): grouped the same way.
function PN.FlightNodesByContinent(c)
    if not c then return {} end
    if type(c.flightPaths) == "table" then return c.flightPaths end
    local by = {}
    for _, n in ipairs(type(c.flightNodes) == "table" and c.flightNodes or {}) do
        if n.cont then by[n.cont] = by[n.cont] or {} table.insert(by[n.cont], n) end
    end
    return by
end
local CONTINENT_NAMES = { [0] = "Eastern Kingdoms", [1] = "Kalimdor" }
ns:On("TAXIMAP_OPENED", function() C_Timer.After(0.2, function() pcall(recordFlightPaths) end) end)

-- { list = { { name, zone, spot, lo, hi, dist, otherContinent, rank } },
--   known, total, seen } or nil (no flight masters read yet). seen: a flight
-- map has been opened on this character, so known/unknown is real.
-- rank: 2 in this zone, 3 safe to reach (zones up to ~3 levels above you,
-- capitals and zones without a level band), 4 later (higher-level zones).
function PN.FlightPaths()
    local faction = UnitFactionGroup("player")
    local fms = ns.db.flightMasters and ns.db.flightMasters[faction]
    if not (fms and fms.list) then return end
    local c = ns.char
    local byCont = PN.FlightNodesByContinent(c)
    local level, here = UnitLevel("player"), GetZoneText and GetZoneText() or nil
    local zl = ns.db.zoneLevels and ns.db.zoneLevels[faction]
    local band = {}
    for name, z in pairs(zl and zl.minor or {}) do band[name] = z end
    for _, z in ipairs(zl and zl.zones or {}) do band[z.name] = z end
    local pc, px, py = PN.PlayerWorldPos()
    -- Continents with no flight map opened yet: not "missing", just unchecked.
    local list, known, total, unchecked = {}, 0, 0, {}
    for _, f in ipairs(fms.list) do
        if not (DRUID_ONLY[f.name] and not (c and c.class == "DRUID")) then
            local spot = { area = f.area, x = f.x, y = f.y, label = "Flight master " .. f.name }
            local cont, wx, wy = PN.SpotWorldPos(spot)
            local nodes = cont and byCont[cont]
            local isKnown = false
            for _, n in ipairs(nodes or {}) do
                if (n.x - wx) ^ 2 + (n.y - wy) ^ 2 < KNOWN_YARDS ^ 2 then isKnown = true break end
            end
            if not cont then
                -- (Can't place it on the map: neither missing nor known.)
            elseif next(byCont) and not nodes then
                local name = CONTINENT_NAMES[cont] or ("continent " .. cont)
                unchecked[name] = (unchecked[name] or 0) + 1
            elseif isKnown then
                total, known = total + 1, known + 1
            else
                total = total + 1
                local zone = areaName(f.area)
                local z = zone and band[zone]
                local e = { name = f.name, zone = zone, spot = spot, lo = z and z.lo, hi = z and z.hi }
                if pc and cont == pc then e.dist = math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
                elseif cont then e.otherContinent = true end
                e.rank = (zone and zone == here) and 2 or ((not z or z.lo <= level + 3) and 3 or 4)
                list[#list + 1] = e
            end
        end
    end
    table.sort(list, function(a, b)
        if a.rank ~= b.rank then return a.rank < b.rank end
        if (a.otherContinent and 1 or 0) ~= (b.otherContinent and 1 or 0) then return not a.otherContinent end
        if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
        if (a.dist and 1 or 0) ~= (b.dist and 1 or 0) then return a.dist ~= nil end
        if (a.lo or 0) ~= (b.lo or 0) then return (a.lo or 0) < (b.lo or 0) end
        return a.name < b.name
    end)
    local uncheckedList = {}
    for name, n in pairs(unchecked) do uncheckedList[#uncheckedList + 1] = { name = name, count = n } end
    table.sort(uncheckedList, function(a, b) return a.name < b.name end)
    return { list = list, known = known, total = total, seen = next(byCont) ~= nil, unchecked = uncheckedList }
end

----------------------------------------------------------------------
-- Directions
----------------------------------------------------------------------
local DIRS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }
local function compass(dx, dy)
    -- Map y grows southward.
    local a = math.deg(math.atan2(dx, -dy)) % 360
    return DIRS[math.floor((a + 22.5) / 45) % 8 + 1]
end
local function yards(map, dx, dy)
    if not (C_Map and C_Map.GetMapWorldSize and map) then return end
    local ok, w, h = pcall(C_Map.GetMapWorldSize, map)
    if not ok or not w or w <= 0 then return end
    return math.sqrt((dx / 100 * w) ^ 2 + (dy / 100 * h) ^ 2)
end
local function rough(yd)
    if not yd then return "" end
    if yd < 60 then return " (very close)" end
    return string.format(" about %d yards", math.floor(yd / 50 + 0.5) * 50)
end

-- One line: how to get from where you are to the spot (and how to reach it,
-- when the map spot doesn't say: spot.hint).
local directions
function PN.Directions(spot)
    local text = directions(spot)
    if text and spot.hint then text = text .. " " .. spot.hint end
    return text
end
directions = function(spot)
    if not spot then return end
    local zone = areaName(spot.area) or "?"
    local where = string.format("%s, %d %d", zone, spot.x, spot.y)
    local map = PN.UiMap(spot.area)
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if map and here == map and C_Map.GetPlayerMapPosition then
        local pos = C_Map.GetPlayerMapPosition(map, "player")
        if pos then
            local px, py = pos:GetXY()
            local dx, dy = spot.x - px * 100, spot.y - py * 100
            return "It's in this zone: head " .. compass(dx, dy) .. rough(yards(map, dx, dy)) .. " (" .. where .. ")."
        end
    end
    local fms = ns.db.flightMasters and ns.db.flightMasters[UnitFactionGroup("player")]
    local best, bestD
    for _, f in ipairs(fms and fms.list or {}) do
        if f.area == spot.area then
            local d = (f.x - spot.x) ^ 2 + (f.y - spot.y) ^ 2
            if not bestD or d < bestD then best, bestD = f, d end
        end
    end
    if best then
        local dx, dy = spot.x - best.x, spot.y - best.y
        local yd = yards(map, dx, dy)
        if yd and yd < 60 then return "Fly to " .. best.name .. " in " .. zone .. "; it's right there (" .. where .. ")." end
        return "Fly to " .. best.name .. " in " .. zone .. ", then head " .. compass(dx, dy) .. rough(yd) .. " (" .. where .. ")."
    end
    return "It's in " .. where .. "."
end

----------------------------------------------------------------------
-- Our own pin on the world map, drawn on the map canvas, so it shows even
-- when the client doesn't draw the game's waypoint pin.
----------------------------------------------------------------------
local current      -- { map, x, y (0-1), label }
local mapPin
local function ensureMapPin()
    if mapPin or not (WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child) then return mapPin end
    local canvas = WorldMapFrame.ScrollContainer.Child
    mapPin = CreateFrame("Button", nil, canvas)
    mapPin:SetSize(36, 36)
    mapPin:SetFrameLevel(canvas:GetFrameLevel() + 50)
    mapPin.glow = mapPin:CreateTexture(nil, "BACKGROUND")
    mapPin.glow:SetTexture("Interface\\Cooldown\\star4")
    mapPin.glow:SetBlendMode("ADD")
    mapPin.glow:SetPoint("CENTER")
    mapPin.glow:SetSize(64, 64)
    mapPin.glow:SetVertexColor(1, 0.85, 0.3, 0.9)
    mapPin.icon = mapPin:CreateTexture(nil, "ARTWORK")
    mapPin.icon:SetTexture("Interface\\WorldMap\\UI-WorldMap-QuestIcon")
    mapPin.icon:SetAllPoints()
    mapPin.label = mapPin:CreateFontString(nil, "OVERLAY", "GameFontNormalOutline")
    mapPin.label:SetPoint("TOP", mapPin, "BOTTOM", 0, -2)
    mapPin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(current and current.label or "Capybaras' Almanac pin", 1, 1, 1)
        GameTooltip:AddLine("Click to clear this pin.", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    mapPin:SetScript("OnLeave", GameTooltip_Hide)
    mapPin:SetScript("OnClick", function() PN.Clear() end)
    mapPin:Hide()
    -- Keep it placed and sized while the map is open (cheap; only runs when shown).
    WorldMapFrame:HookScript("OnUpdate", function()
        if not current then mapPin:Hide() return end
        if WorldMapFrame:GetMapID() ~= current.map then
            mapPin:Hide()
            local lp = ns.db and ns.db.diag and ns.db.diag.lastPin
            if lp then lp.otherMap = WorldMapFrame:GetMapID() end
            return
        end
        local w, h = canvas:GetWidth(), canvas:GetHeight()
        local scale = WorldMapFrame.ScrollContainer.GetCanvasScale and WorldMapFrame.ScrollContainer:GetCanvasScale() or 1
        mapPin:SetScale(1 / math.max(scale, 0.1))
        mapPin:ClearAllPoints()
        mapPin:SetPoint("CENTER", canvas, "TOPLEFT", current.x * w * scale, -current.y * h * scale)
        mapPin.label:SetText(current.label or "")
        mapPin:Show()
        if ns.db and ns.db.diag and ns.db.diag.lastPin and not ns.db.diag.lastPin.drawn then
            ns.db.diag.lastPin.drawn = { w = w, h = h, scale = scale }
        end
    end)
    return mapPin
end

ns:On("ADDON_LOADED", function(_, name)
    if name == "Blizzard_WorldMap" then ensureMapPin() end
end)
if WorldMapFrame then C_Timer.After(1, ensureMapPin) end

function PN.Clear()
    current = nil
    PN.ourWaypoint = nil
    if mapPin then mapPin:Hide() end
    if C_Map and C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
end
ns:Command("clearpin", "remove the Capybaras' Almanac map pin", function() PN.Clear() ns:Print("pin cleared.") end)

-- A waypoint this addon set is "tainted" in WoW's eyes: opening the map in
-- combat with it on then trips WoW's own map ("Interface action failed",
-- ADDON_ACTION_BLOCKED SetPassThroughButtons; in game, 2026-12-05, 12:13).
-- So it's lifted as combat starts and put back when it ends, unless you set
-- a waypoint of your own meanwhile.
local function isOurs()
    local w = PN.ourWaypoint
    local cur = w and C_Map and C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    if not (cur and cur.uiMapID == w.map and cur.position) then return false end
    local x, y = cur.position.x, cur.position.y
    if cur.position.GetXY then x, y = cur.position:GetXY() end
    return math.abs((x or 0) - w.x) < 0.001 and math.abs((y or 0) - w.y) < 0.001
end
local liftedForCombat
ns:On("PLAYER_REGEN_DISABLED", function()
    if not (C_Map and C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() and isOurs()) then return end
    liftedForCombat = PN.ourWaypoint
    pcall(C_Map.ClearUserWaypoint)
end)
ns:On("PLAYER_REGEN_ENABLED", function()
    local w = liftedForCombat
    liftedForCombat = nil
    if not (w and PN.ourWaypoint == w and C_Map and C_Map.SetUserWaypoint and UiMapPoint) then return end
    if C_Map.HasUserWaypoint and C_Map.HasUserWaypoint() then return end   -- (you set one of your own)
    if pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(w.map, w.x, w.y)) and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
end)

----------------------------------------------------------------------
-- Show it
----------------------------------------------------------------------
-- Pins the spot, opens the map there, and prints the directions.
local showAfterCombat
local lastSaid   -- (the spot whose directions were last printed, and when)
function PN.Show(spot)
    if not spot then ns:Print("couldn't find that place on the map.") return false end
    -- Map waypoints and the map itself wait until combat ends (setting them
    -- in combat can set off WoW's "Interface action failed" for its own map).
    if InCombatLockdown() then
        showAfterCombat = spot
        ns:Print((spot.label and (spot.label .. ": ") or "") .. "pinned on your map when combat ends.")
        return false
    end
    local map = PN.UiMap(spot.area)
    local pinned = false
    if map and C_Map and C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(map) then
        pinned = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, spot.x / 100, spot.y / 100))
        if pinned then PN.ourWaypoint = { map = map, x = spot.x / 100, y = spot.y / 100 } end
        if pinned and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
        end
    end
    if not pinned and _G.TomTom and _G.TomTom.AddWaypoint and map then
        pinned = pcall(_G.TomTom.AddWaypoint, _G.TomTom, map, spot.x / 100, spot.y / 100, { title = spot.label })
    end
    if map then
        current = { map = map, x = spot.x / 100, y = spot.y / 100, label = spot.label }
        pinned = true
    end
    -- The directions line once per spot: tapping the same quest again re-pins
    -- it and opens the map, without the same line in chat each time.
    local say = string.format("%s|%s|%s|%s", tostring(spot.area), tostring(spot.x), tostring(spot.y), tostring(spot.label))
    if not (lastSaid and lastSaid.key == say and GetTime() - lastSaid.t < 60) then
        local dir = PN.Directions(spot)
        ns:Print((spot.label and (spot.label .. ": ") or "") .. (dir or "") .. (pinned and " Pinned on your map." or ""))
    end
    lastSaid = { key = say, t = GetTime() }
    if map and not InCombatLockdown() then
        if OpenWorldMap then pcall(OpenWorldMap, map)
        elseif WorldMapFrame and ShowUIPanel then ShowUIPanel(WorldMapFrame) WorldMapFrame:SetMapID(map) end
    end
    -- The world map loads on demand: create the pin once it exists.
    ensureMapPin()
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.lastPin = { map = map, area = spot.area, x = spot.x, y = spot.y, pinned = pinned,
        shownMap = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID() or nil,
        canvas = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child ~= nil,
        pinFrame = mapPin ~= nil, waypointApi = (C_Map and C_Map.SetUserWaypoint) ~= nil,
        superTrack = (C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint) ~= nil, t = date("%H:%M:%S") }
    return pinned
end

ns:On("PLAYER_REGEN_ENABLED", function()
    if showAfterCombat then local spot = showAfterCombat showAfterCombat = nil PN.Show(spot) end
end)

-- Where to go for a quest in your log: its objective (the creature to kill,
-- the object to use, or a creature that drops the item), or where to hand it
-- in once it's done. Also asks the game to track the quest.
function PN.ForQuestObjective(questID)
    local L = DB()
    if not (L and questID) then return end
    local ok, obj = pcall(L.Quest.objectives, questID)
    if not ok or type(obj) ~= "table" then return end
    local creatures, objects, items = obj[1], obj[2], obj[3]
    local id = creatures and creatures[1] and creatures[1][1]
    local s = id and PN.ForNpc(id)
    if not s and objects and objects[1] and objects[1][1] then s = forObject(objects[1][1]) end
    if not s and items and items[1] and items[1][1] and L.Item and L.Item.npcDrops then
        local okD, drops = pcall(L.Item.npcDrops, items[1][1])
        if okD and type(drops) == "table" and drops[1] then s = PN.ForNpc(drops[1]) end
    end
    if s then s.label = (s.label or "Objective") .. " (" .. (L.Quest.name(questID) or "quest") .. ")" end
    return s
end

function PN.TrackQuest(questID, complete)
    if not questID then return end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, questID) end
    local spot = complete and PN.ForQuest(questID, true) or PN.ForQuestObjective(questID) or PN.ForQuest(questID, true)
    if spot then return PN.Show(spot) end
    ns:Print("couldn't find where that quest takes place; your quest log's map button may show it.")
    if not InCombatLockdown() and OpenWorldMap then pcall(OpenWorldMap) end
end

