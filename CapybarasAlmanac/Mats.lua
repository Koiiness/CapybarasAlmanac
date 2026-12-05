-- Mats: how you'd get the materials for a recipe, and what that costs you
-- in gold and in leveling time.
--
-- For each material: what your characters already hold, then the cheapest
-- way to get the rest: a vendor, gathering it yourself, farming mobs at your
-- level (you get XP anyway), the auction house, or grinding mobs far below
-- you (slow, and it takes time away from leveling).
local _, ns = ...
local C, D = ns.C, ns.Data
local MA = {}
ns.Mats = MA

-- How much effort each way of getting a material is (lower is better).
local EFFORT = { have = 0, vendor = 1, gather = 2, farm = 3, ah = 4, grind = 6, unknown = 5 }
MA.Effort = EFFORT

-- Items held by each of your characters: { [itemID] = { total, by = { [label] = n } } }
local holdCache, holdTime
function MA.Holdings()
    if holdCache and GetTime() - holdTime < 5 then return holdCache end
    local out = {}
    for key, char in pairs(ns.db.chars) do
        if type(char) == "table" then
            local label = ns.CharLabel(char, key)
            for _, where in ipairs({ "bags", "bank" }) do
                for _, item in ipairs(char[where] or {}) do
                    if item.id then
                        local h = out[item.id]
                        if not h then h = { total = 0, by = {} } out[item.id] = h end
                        h.total = h.total + (item.count or 1)
                        h.by[label] = (h.by[label] or 0) + (item.count or 1)
                    end
                end
            end
        end
    end
    holdCache, holdTime = out, GetTime()
    return out
end

-- Gathering professions your characters have, by item.
local function gatherer(itemID)
    for prof, list in pairs(D.Gathering) do
        for _, g in ipairs(list) do
            if g[1] == itemID then
                for key, char in pairs(ns.db.chars) do
                    for _, p in ipairs(char.professions or {}) do
                        if p.name == prof and (p.rank or 0) >= g[3] then
                            return { who = ns.CharLabel(char, key), prof = prof, me = (char == ns.char) }
                        end
                    end
                end
                return { prof = prof, needSkill = g[3] }  -- nobody can gather it yet
            end
        end
    end
end

-- Vendors and mob drops for a material from QuestieDB.
-- A common material (cloth, leather) drops from hundreds of NPCs, so each
-- drop keeps only what picks the one to show (its NPC and level range); its
-- name and zone are read for that one only (dropPlace). And the reading can
-- be done a piece at a time (MA.WarmSources), so the money plan's background
-- work can stop between pieces instead of reading them all in one frame.
local qdCache, reading = {}, {}
local function readNpc(N, npc)
    -- Rare spawns aren't something to farm (rank 2 rare elite, 4 rare).
    local rank = type(N.rank) == "function" and N.rank(npc) or nil
    if rank == 2 or rank == 4 then return end
    return { npc = npc, lo = N.minLevel(npc), hi = N.maxLevel(npc) }
end
local function areaOf(N, npc)
    local ok, zid = pcall(N.zoneID, npc)
    return ok and zid and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zid) or nil
end
-- Reads more of a material's sources until done (true) or past `deadline`
-- (ns.Now() milliseconds; false: call again to go on).
function MA.WarmSources(itemID, deadline)
    if qdCache[itemID] ~= nil then return true end
    local L = _G.LibQuestieDB
    if not (L and L.Item and L.Npc) then return true end
    local I, N = L.Item, L.Npc
    local st = reading[itemID]
    if not st then
        local out = { vendors = {}, drops = {} }
        local myFaction = UnitFactionGroup("player") == "Horde" and "H" or "A"
        -- (Few vendors sell one thing: read at once.)
        local okV, vendors = pcall(I.vendors, itemID)
        for _, npc in ipairs(okV and type(vendors) == "table" and vendors or {}) do
            local okF, f = pcall(function() return N.friendlyToFaction and N.friendlyToFaction(npc) end)
            if not (okF and f) or f:find(myFaction, 1, true) then
                local okN, name = pcall(N.name, npc)
                out.vendors[#out.vendors + 1] = { name = okN and name or nil, zone = areaOf(N, npc) }
            end
        end
        local okD, drops = pcall(I.npcDrops, itemID)
        st = { out = out, list = okD and type(drops) == "table" and drops or {}, i = 1 }
        reading[itemID] = st
    end
    local list, out = st.list, st.out
    while st.i <= #list do
        local ok, d = pcall(readNpc, N, list[st.i])
        if ok and d then out.drops[#out.drops + 1] = d end
        st.i = st.i + 1
        if st.i % 25 == 0 and ns.Now() > deadline then return false end
    end
    qdCache[itemID], reading[itemID] = out, nil
    return true
end
local function questieSources(itemID)
    if qdCache[itemID] == nil then MA.WarmSources(itemID, math.huge) end
    return qdCache[itemID] or nil
end
-- The name and zone of the drop that's shown (read once, then kept).
local function dropPlace(d)
    if d.name == nil then
        local N = _G.LibQuestieDB and _G.LibQuestieDB.Npc
        local ok, name = pcall(function() return N.name(d.npc) end)
        d.name = ok and name or false
        d.zone = N and areaOf(N, d.npc) or nil
    end
    return d.name or "an enemy", d.zone
end

-- How to get `qty` of a material. Returns
-- { id, name, qty, have, missing, holders, how, effort, cost (gold to spend), value (market value of all qty), text }
-- A recipe one of your characters knows that makes this item from
-- materials you already have. Returns "Smelt Copper (Name)" or nil.
-- Learned recipes by the item they make (built once, redone when recipes change).
local makers
ns:Listen("PROFESSIONS_CHANGED", function() makers = nil end)
ns:Listen("RECIPES_CHANGED", function() makers = nil end)
local function makersOf(itemID)
    if not makers then
        makers = {}
        for key, ch in pairs(ns.db.chars or {}) do
            for _, rec in pairs(ch.recipes or {}) do
                for name, r in pairs(rec.list or {}) do
                    if r.item and r.learned ~= false then
                        makers[r.item] = makers[r.item] or {}
                        table.insert(makers[r.item], { name = name, r = r, ch = ch, key = key })
                    end
                end
            end
        end
    end
    return makers[itemID]
end
function MA.MakeFrom(itemID, qty, depth)
    depth = depth or 0
    if depth > 2 then return end
    local list = makersOf(itemID)
    if not list then return end
    local hold = MA.Holdings()
    for _, m0 in ipairs(list) do
        local mats = ns.Professions.Mats(m0.r)
        local enough = #mats > 0
        for _, m in ipairs(mats) do
            local h = hold[m.id]
            local have = h and h.total or 0
            -- Not enough on hand: can you make the rest (Copper Ore -> Copper Bar)?
            if have < m.qty * qty and not MA.MakeFrom(m.id, m.qty * qty - have, depth + 1) then enough = false break end
        end
        if enough then
            return m0.name .. ((m0.ch == ns.char) and "" or (" (" .. ns.CharLabel(m0.ch, m0.key) .. ")"))
        end
    end
end

function MA.Source(itemID, qty)
    local level = UnitLevel("player")
    local name = C.GetItemInfo(itemID)
    if not name then C.RequestLoad(itemID) end
    local h = MA.Holdings()[itemID]
    local have = h and h.total or 0
    local s = { id = itemID, name = name or "...", qty = qty, have = have, missing = math.max(0, qty - have), holders = h and h.by }
    local market = ns.Prices.Market(itemID)
    local sell = select(11, C.GetItemInfo(itemID))
    s.value = (market or (sell and sell * 4) or 0) * qty

    if s.missing == 0 then
        s.how, s.effort, s.cost = "have", EFFORT.have, 0
        return s
    end
    local q = questieSources(itemID)
    local g = gatherer(itemID)
    -- 1. A vendor sells it.
    if q and #q.vendors > 0 then
        -- One in the zone you're in, else in a capital, else the first.
        local here = GetRealZoneText and GetRealZoneText()
        local CAPITAL = { Orgrimmar = true, ["Thunder Bluff"] = true, Undercity = true, Stormwind = true,
                          ["Stormwind City"] = true, Ironforge = true, Darnassus = true }
        local v
        for _, x in ipairs(q.vendors) do if x.zone and x.zone == here then v = x break end end
        if not v then for _, x in ipairs(q.vendors) do if x.zone and CAPITAL[x.zone] then v = x break end end end
        v = v or q.vendors[1]
        s.how, s.effort, s.cost = "vendor", EFFORT.vendor, (sell and sell * 4 or market or 0) * s.missing
        s.where = (v.name or "a vendor") .. (v.zone and (" (" .. v.zone .. ")") or "") .. (#q.vendors > 2 and " or other vendors" or "")
        return s
    end
    -- 1b. You can make it from what you have (Smelt Copper with your ore).
    local mk = MA.MakeFrom(itemID, s.missing)
    if mk then
        s.how, s.effort, s.cost, s.where = "make", EFFORT.vendor, 0, mk
        return s
    end
    -- 2. One of your characters can gather it.
    if g and g.who then
        s.how, s.effort, s.cost, s.where = "gather", EFFORT.gather, 0, g.who .. ", " .. g.prof
        return s
    end
    -- 3. Mobs drop it. At your level it's free XP; far below you it's a grind.
    local bestDrop
    for _, d in ipairs(q and q.drops or {}) do
        local mid = ((d.lo or 0) + (d.hi or d.lo or 0)) / 2
        local gap = level - mid
        if not bestDrop or math.abs(gap) < math.abs(bestDrop.gap) then bestDrop = { d = d, gap = gap } end
    end
    if bestDrop and bestDrop.gap <= 5 and bestDrop.gap >= -3 then
        local d = bestDrop.d
        local name, zone = dropPlace(d)
        s.how, s.effort, s.cost = "farm", EFFORT.farm, 0
        s.where = name .. (d.lo and string.format(" (level %d%s)", d.lo, (d.hi and d.hi ~= d.lo) and ("-" .. d.hi) or "") or "")
            .. (zone and (" in " .. zone) or "")
        return s
    end
    -- 4. The auction house.
    if market then
        s.how, s.effort, s.cost = "ah", EFFORT.ah, market * s.missing
        return s
    end
    -- 5. Only from mobs far below you (or above you).
    if bestDrop then
        local d = bestDrop.d
        local name, zone = dropPlace(d)
        s.how, s.effort, s.cost = "grind", EFFORT.grind, 0
        s.where = name .. (d.lo and string.format(" (level %d)", d.lo) or "") .. (zone and (" in " .. zone) or "")
        s.tooHigh = bestDrop.gap < -3
        return s
    end
    s.how, s.effort, s.cost = "unknown", EFFORT.unknown, 0
    if g and g.needSkill then s.where = g.prof .. " " .. g.needSkill end
    return s
end

local HOW_TEXT = {
    have = "|cff4cff4chave|r", vendor = "|cffd0d0d0vendor|r", gather = "|cff80d4ffgather|r", make = "|cff4cff4cmake|r",
    farm = "|cff80d4fffarm|r", ah = "|cffffd700AH|r", grind = "|cffff8040grind|r", unknown = "|cff9a9a9a?|r",
}

-- One readable line for a material: "4 Wool Cloth: have 12" / "2 Iron Ore: AH ~30s".
function MA.Text(s)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(s.id)
    local head = (icon and ("|T" .. icon .. ":14:14|t ") or "") .. s.qty .. " " .. s.name .. ": "
    if s.how == "have" then
        local who = {}
        if s.holders then
            for label, n in pairs(s.holders) do
                if label ~= ns.CharLabel(ns.char, ns:CharKey()) then who[#who + 1] = label:match("^(%S+ %S+)") or label end
            end
        end
        return head .. HOW_TEXT.have .. (#who > 0 and ("|cff9a9a9a (on " .. table.concat(who, ", ") .. ")|r") or "")
    end
    local got = s.have > 0 and ("have " .. s.have .. ", ") or ""
    local detail = ""
    if s.how == "vendor" then detail = " ~" .. ns.Money(s.cost) .. (s.where and (" at " .. s.where) or "")
    elseif s.how == "gather" or s.how == "farm" or s.how == "grind" or s.how == "make" then detail = s.where and (" " .. s.where) or ""
    elseif s.how == "ah" then detail = " ~" .. ns.Money(s.cost)
    elseif s.how == "unknown" and s.where then detail = " (needs " .. s.where .. ")" end
    return head .. got .. HOW_TEXT[s.how] .. "|cff9a9a9a" .. detail .. "|r"
end

-- The short form, for a glance: the item's icon, how many you're missing,
-- and how to get them ("|T..|t 2 vendor ~72c"). Names and places are in the
-- recipe's details on the Professions page.
function MA.Short(s)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(s.id)
    local head = (icon and ("|T" .. icon .. ":14:14|t") or s.name) .. " " .. (s.missing or s.qty)
    local cost = (s.how == "vendor" or s.how == "ah") and s.cost and s.cost > 0 and ("|cff9a9a9a ~" .. ns.Money(s.cost) .. "|r") or ""
    return head .. " " .. HOW_TEXT[s.how] .. cost
end

local VERDICT = {
    [0] = { "Materials in your bags", "4cff4c" },
    [1] = { "Cheap to make", "4cff4c" },
    [2] = { "Gather the mats", "80d4ff" },
    [3] = { "Farm while leveling", "80d4ff" },
    [4] = { "Buy mats on the AH", "ffd700" },
    [5] = { "Mats source unknown", "9a9a9a" },
    [6] = { "Grind (slow, no XP)", "ff8040" },
}

-- Plan for a recipe: per-material sources and an overall verdict.
-- Returns { mats = {...}, effort, verdict, color, spend (gold out of pocket), value (market value of all mats), expensive }
function MA.Plan(r, sellValue)
    local plan = { mats = {}, effort = 0, spend = 0, value = 0 }
    for _, m in ipairs(ns.Professions.Mats(r)) do
        local s = MA.Source(m.id, m.qty)
        plan.mats[#plan.mats + 1] = s
        plan.effort = math.max(plan.effort, s.effort)
        plan.spend = plan.spend + (s.cost or 0)
        plan.value = plan.value + (s.value or 0)
    end
    if #plan.mats == 0 then plan.effort = EFFORT.unknown end
    local v = VERDICT[plan.effort] or VERDICT[5]
    plan.verdict, plan.color = v[1], v[2]
    -- Expensive: it would dip into your gold safety net, or costs more than the item sells for.
    if plan.spend > 0 then
        local ok, why = true, nil
        if ns.Gold then ok, why = ns.Gold.Affordable(plan.spend) end
        if not ok or (sellValue and plan.spend > sellValue) then
            plan.expensive = true
            plan.expensiveWhy = why or "costs more than it sells for"
        end
    end
    return plan
end

function MA.Line(plan)
    local parts = {}
    for _, s in ipairs(plan.mats) do parts[#parts + 1] = MA.Text(s) end
    return #parts > 0 and table.concat(parts, "    ") or "|cff9a9a9amaterials not recorded yet|r"
end

function MA.Summary(plan)
    local text = "|cff" .. plan.color .. plan.verdict .. "|r"
    if plan.spend > 0 then text = text .. "|cff9a9a9a, spend ~" .. ns.Money(plan.spend) .. "|r" end
    if plan.expensive then text = text .. " |cffffd100(" .. (plan.expensiveWhy or "pricey") .. ")|r" end
    return text
end

ns:Listen("BAGS_CHANGED", function() holdCache = nil end)
