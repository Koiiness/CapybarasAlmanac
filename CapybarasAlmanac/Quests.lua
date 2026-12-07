-- Quests: XP rate and time to level, quest log triage by difficulty,
-- completed-quest XP, and zone suggestions for your level.
local _, ns = ...
local C = ns.C
local Q = {}
ns.Quests = Q

-- One wording for group quests, used by the Quests page and the Overview.
function Q.GroupLabel(q)
    if q.raid then return "raid quest" end
    local n = q.group or 0
    if q.dungeon or n >= 5 then return "dungeon quest: bring a group" end
    if n > 1 then return "group quest for " .. n .. " players: bring help" end
    return "elite or group quest: bring help"
end

----------------------------------------------------------------------
-- XP tracking (this session)
----------------------------------------------------------------------
local session = { start = nil, xpGained = 0, lastXP = nil, lastMax = nil }

local function onXP()
    local xp, max = UnitXP("player"), UnitXPMax("player")
    if session.lastXP then
        local gained = xp - session.lastXP
        if gained < 0 then gained = (session.lastMax - session.lastXP) + xp end  -- leveled up
        if gained > 0 then session.xpGained = session.xpGained + gained end
    end
    session.lastXP, session.lastMax = xp, max
end

ns:Listen("READY", function()
    session.start = GetTime()
    session.lastXP, session.lastMax = UnitXP("player"), UnitXPMax("player")
end)
ns:On("PLAYER_XP_UPDATE", onXP)

function Q.XPStats()
    local xp, max = UnitXP("player"), UnitXPMax("player")
    local elapsed = session.start and (GetTime() - session.start) or 0
    local perHour = elapsed > 60 and (session.xpGained / elapsed * 3600) or nil
    local toGo = max - xp
    return {
        xp = xp, max = max, toGo = toGo, rested = GetXPExhaustion() or 0,
        perHour = perHour, eta = (perHour and perHour > 0) and (toGo / perHour * 3600) or nil,
        sessionXP = session.xpGained, elapsed = elapsed,
    }
end

----------------------------------------------------------------------
-- Quest log triage
----------------------------------------------------------------------
local function grayLevel(level)
    if GetQuestGreenRange then
        local ok, range = pcall(GetQuestGreenRange)
        if ok and range then return level - range - 1 end
    end
    if level <= 5 then return 0 end
    if level <= 39 then return level - math.floor(level / 10) - 5 end
    return level - math.floor(level / 5) - 1
end

-- Returns a category: "red", "orange", "yellow", "green", "gray"
function Q.Difficulty(qLevel)
    local level = UnitLevel("player")
    local diff = (qLevel or level) - level
    if diff >= 5 then return "red" end
    if diff >= 3 then return "orange" end
    if diff >= -2 then return "yellow" end
    if (qLevel or level) > grayLevel(level) then return "green" end
    return "gray"
end
Q.DiffHex = { red = "ff2020", orange = "ff8040", yellow = "ffff00", green = "40c040", gray = "808080" }

local ADVICE = {
    red = "too hard for now; group up or come back later",
    orange = "doable with care or a friend",
    yellow = "best XP for your level",
    green = "quick and easy",
    gray = "little XP now; fine to drop",
}

-- Is this a dungeon, raid or group quest? One answer for every page.
-- Returns kind ("raid", "dungeon", "group" or nil), group size, dungeon name.
-- Sources: the game's quest tag, the quest log (its suggested group size and
-- the dungeon header it's filed under), and QuestieDB (the dungeon it's filed under).
function Q.GroupInfo(questID, zone, group)
    local R = ns.Research
    local isDungeon = R and R.IsDungeon or function() return false end
    local tag
    if questID and C_QuestLog and C_QuestLog.GetQuestTagInfo then
        local ok, t = pcall(C_QuestLog.GetQuestTagInfo, questID)
        tag = ok and t and t.tagID or nil
    elseif questID and GetQuestTagInfo then
        local ok, t = pcall(GetQuestTagInfo, questID)
        tag = ok and t or nil
    end
    -- Questie's corrected tags (it fixes quests the game mislabels, e.g. Elite).
    if not tag and questID and _G.QuestieLoader and _G.QuestieLoader.ImportModule then
        local ok, QDB = pcall(_G.QuestieLoader.ImportModule, _G.QuestieLoader, "QuestieDB")
        if ok and QDB and QDB.GetQuestTagInfo then
            local ok2, t = pcall(QDB.GetQuestTagInfo, questID)
            if ok2 then tag = t end
        end
    end
    if tag == 62 or tag == 88 or tag == 89 then return "raid", 10 end
    local info
    if questID and ns.QuestDB and _G.LibQuestieDB then
        local ok, i = ns.Try("QuestDB.Info", ns.QuestDB.Info, questID)
        info = ok and i or nil
    end
    if info and info.raid then return "raid", 10 end
    local where = (info and info.area and isDungeon(info.area) and info.area) or (zone and isDungeon(zone) and zone) or nil
    if tag == 81 or where or (group or 0) >= 5 then return "dungeon", 5, where end
    if tag == 1 or (group or 0) > 1 then return "group", math.max(group or 0, 2) end
end

function Q.Triage()
    local out = { complete = {}, active = {}, completeXP = 0 }
    for _, q in ipairs(C.GetQuests()) do
        if not q.header and q.title then
            q.diff = Q.Difficulty(q.level)
            q.xp = C.QuestRewardXP(q.questID)
            q.advice = ADVICE[q.diff]
            -- Dungeon quests (a 5-player group): say so whatever your play style.
            local kind, size, where = Q.GroupInfo(q.questID, q.zone, q.group)
            q.groupKind = kind   -- ("group": elite or a group quest, even with no player count)
            if kind == "dungeon" or kind == "raid" then q.group, q.dungeon = math.max(q.group or 0, size), where or q.dungeon end
            -- Handed in inside a dungeon: not a quick turn-in.
            if q.complete and ns.QuestDB and ns.QuestDB.TurnInArea and ns.Research and ns.Research.IsDungeon then
                local area = ns.QuestDB.TurnInArea(q.questID)
                if area and ns.Research.IsDungeon(area) then q.turnInDungeon = area end
            end
            if (q.group or 0) >= 5 then
                q.advice = Q.GroupLabel(q)
            elseif (q.group or 0) > 1 or kind == "group" then
                -- The player count only when the game says it.
                q.advice = Q.GroupLabel(q)
                if ns:PlayStyle() == "solo" and (q.diff == "yellow" or q.diff == "green") then q.diff = "orange" end
            end
            if q.complete then
                table.insert(out.complete, q)
                out.completeXP = out.completeXP + (q.xp or 0)
            else
                table.insert(out.active, q)
            end
        end
    end
    local order = { yellow = 1, green = 2, orange = 3, red = 4, gray = 5 }
    table.sort(out.active, function(a, b)
        if order[a.diff] ~= order[b.diff] then return order[a.diff] < order[b.diff] end
        return (a.xp or 0) > (b.xp or 0)
    end)
    return out
end

-- Zones for your level, best first: zones with the most quests you can still
-- do right now (QD.zones), with their Forever level band (ns.db.zoneLevels),
-- then other zones whose level band fits. Both come from Questie's Forever
-- quest data and use the same filters (faction, no capitals or dungeons).
-- Returns { name, lo, hi, count } list. readOnly: use what's known (the
-- level-up card, chat), without starting a Questie read.
function Q.ZoneList(readOnly)
    local level = UnitLevel("player")
    local zl = ns.db.zoneLevels and ns.db.zoneLevels[UnitFactionGroup("player")]
    local band = {}
    for _, z in ipairs(zl and zl.zones or {}) do band[z.name] = z end
    local out, seen = {}, {}
    local QD = ns.QuestDB
    -- (Read from Questie the first time they're asked for; the page redraws then.)
    if QD and QD.EnsureZones and not readOnly then QD.EnsureZones() end
    for _, z in ipairs(QD and QD.zones or {}) do
        if z.count >= 3 then
            local b = band[z.name]
            local lo, hi = b and b.lo, b and b.hi
            -- No band for this zone (e.g. Mulgore): the levels of the quests
            -- it has for you now.
            if not lo then
                local L = _G.LibQuestieDB
                local ql = L and L.Quest and L.Quest.questLevel
                for _, qid in ipairs(type(ql) == "function" and z.quests or {}) do
                    local ok, lv = pcall(ql, qid)
                    if ok and type(lv) == "number" and lv > 0 then
                        lo, hi = math.min(lo or lv, lv), math.max(hi or lv, lv)
                    end
                end
            end
            out[#out + 1] = { name = z.name, lo = lo, hi = hi, count = z.count, qz = z }
            seen[z.name] = true
        end
    end
    for _, z in ipairs(zl and zl.zones or {}) do
        if not seen[z.name] and level >= z.lo - 1 and level <= z.hi - 1 then
            out[#out + 1] = { name = z.name, lo = z.lo, hi = z.hi, count = 0 }
        end
    end
    -- Zones you already have quests in first, then the best fit for your
    -- level (nearest the middle of its range), then the most quests.
    local active = {}
    for _, q in ipairs(C.GetQuests()) do
        if q.zone and not q.header then active[q.zone] = (active[q.zone] or 0) + 1 end
    end
    local function fit(z)
        if not (z.lo and z.hi) then return 99 end
        return math.abs((z.lo + z.hi) / 2 - level)
    end
    -- Zones you've outgrown (quests gray for you) only if you still have quests there.
    local kept = {}
    for _, z in ipairs(out) do
        if (active[z.name] or 0) > 0 or not z.hi or z.hi >= level - 2 then kept[#kept + 1] = z end
    end
    out = kept
    table.sort(out, function(a, b)
        local oa, ob = (a.hi and a.hi < level - 2) or false, (b.hi and b.hi < level - 2) or false
        if oa ~= ob then return ob end   -- outgrown zones last
        local aa, ab = active[a.name] or 0, active[b.name] or 0
        if (aa > 0) ~= (ab > 0) then return aa > 0 end
        local fa, fb = fit(a), fit(b)
        if fa ~= fb then return fa < fb end
        return a.count > b.count
    end)
    return out
end

-- Short text form for chat and cards: "Westfall (Lvl 10–20)".
function Q.Zones(readOnly)
    local out = {}
    for _, z in ipairs(Q.ZoneList(readOnly)) do
        out[#out + 1] = z.lo and (z.name .. " (" .. ns.LevelRange(z.lo, z.hi) .. ")") or z.name
    end
    return out
end

----------------------------------------------------------------------
-- Level-up checklist
----------------------------------------------------------------------
ns:On("PLAYER_LEVEL_UP", function(_, newLevel)
    -- The level-up card covers this; chat only when cards are turned off.
    if ns.db.settings.celebrate ~= false then return end
    C_Timer.After(3, function()
        local tips = {}
        if newLevel and newLevel % 2 == 0 then tips[#tips + 1] = "new spells may be at your class trainer" end
        local ups = ns.Gear and ns.Gear.BagUpgrades() or {}
        if #ups > 0 then tips[#tips + 1] = #ups .. " gear upgrade(s) in your bags (/ca gear)" end
        local zones = Q.Zones(true)
        if #zones > 0 then tips[#tips + 1] = "good zones: " .. table.concat(zones, ", ", 1, math.min(3, #zones)) end
        if #tips > 0 then ns:Print("level " .. (newLevel or UnitLevel("player")) .. "! " .. table.concat(tips, "; ") .. ".") end
    end)
end)

ns:Command("quests", "triage your quest log and show XP rate and zones", function()
    local s = Q.XPStats()
    local t = Q.Triage()
    ns:Print(string.format("%d XP to go. %s/hour this session, level in %s. Rested: %d.",
        s.toGo, s.perHour and math.floor(s.perHour) or "--", ns.Duration(s.eta), s.rested))
    if #t.complete > 0 then
        print(string.format("  Turn in %d completed quest(s) for %d XP (%.0f%% of this level).",
            #t.complete, t.completeXP, s.max > 0 and t.completeXP / s.max * 100 or 0))
    end
    for _, q in ipairs(t.active) do
        print(string.format("  |cff%s[%d] %s|r  %s", Q.DiffHex[q.diff], q.level or 0, q.title, q.advice))
    end
    local zones = Q.Zones()
    if #zones > 0 then print("  Zones for your level: " .. table.concat(zones, ", ")) end
end)

----------------------------------------------------------------------
-- Quest rewards: items offered by quests in your log (rewards and the
-- "choose one" items), so gear research can suggest them.
----------------------------------------------------------------------
local rewardCache, rewardTime
function Q.RewardItems()
    if rewardCache and GetTime() - rewardTime < 30 then return rewardCache end
    local out = {}
    if not GetQuestLogItemLink then return out end
    local modern = C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.GetSelectedQuest
    local previous = modern and C_QuestLog.GetSelectedQuest() or (GetQuestLogSelection and GetQuestLogSelection())
    local index = 0
    for _, q in ipairs(C.GetQuests()) do
        index = index + 1
        if not q.header and q.questID then
            local ok = pcall(function()
                local nChoices, nRewards
                if modern then
                    C_QuestLog.SetSelectedQuest(q.questID)
                    nChoices = GetNumQuestLogChoices(q.questID, false) or 0
                    nRewards = GetNumQuestLogRewards(q.questID) or 0
                elseif SelectQuestLogEntry then
                    SelectQuestLogEntry(index)
                    nChoices = GetNumQuestLogChoices() or 0
                    nRewards = GetNumQuestLogRewards() or 0
                end
                for i = 1, nChoices or 0 do
                    local link = GetQuestLogItemLink("choice", i)
                    if link then out[#out + 1] = { id = C.ItemID(link), link = link, quest = q.title, choice = true, complete = q.complete, group = q.group, questID = q.questID, level = q.level, zone = q.zone } end
                end
                for i = 1, nRewards or 0 do
                    local link = GetQuestLogItemLink("reward", i)
                    if link then out[#out + 1] = { id = C.ItemID(link), link = link, quest = q.title, complete = q.complete, group = q.group, questID = q.questID, level = q.level, zone = q.zone } end
                end
            end)
            if not ok then break end
        end
    end
    if modern and previous then pcall(C_QuestLog.SetSelectedQuest, previous)
    elseif SelectQuestLogEntry and previous then pcall(SelectQuestLogEntry, previous) end
    rewardCache, rewardTime = out, GetTime()
    return out
end

-- QUEST_LOG_UPDATE fires constantly (every kill toward an objective); the
-- log is looked at a moment after a burst, and QUESTS_CHANGED fires only when
-- the quests in your log (or their completion) actually changed. Quest
-- rewards and gear research are redone then, and the Quests page and the
-- Overview redraw.
local lastLog
local function logSignature()
    local parts = {}
    local n = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
    for i = 1, n do
        local id, done
        if C_QuestLog and C_QuestLog.GetInfo then
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader then id = info.questID done = C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) end
        elseif GetQuestLogTitle then
            local _, _, _, isHeader, _, complete, _, qid = GetQuestLogTitle(i)
            if not isHeader then id, done = qid, complete end
        end
        if id then parts[#parts + 1] = id .. (done and "+" or "") end
    end
    return table.concat(parts, ",")
end
local function checkLog()
    local ok, sig = pcall(logSignature)
    if ok and sig == lastLog then return end
    lastLog = ok and sig or nil
    rewardCache = nil
    if ns.Research then ns.Research.Invalidate() end
    ns:Fire("QUESTS_CHANGED")
end
ns:On("QUEST_LOG_UPDATE", function() ns:Debounce("questlog", 1, checkLog) end)

----------------------------------------------------------------------
-- Worth doing: quests (and chains) whose reward isn't armor or a weapon
-- but is worth having: a bag bigger than one you carry, a recipe for a
-- profession you have and haven't learned, a handy item you don't own.
-- Candidates come from QuestDB.Extras; this decides whether each is good
-- for you, which needs the item's details (asked for when missing).
-- Returns a list of { item, link, quest = QuestDB.Info, kind, why, score }.
----------------------------------------------------------------------
local RECIPE_PROF = ns.Data.RecipeProf
-- The skill a recipe needs, from its tooltip ("Requires Blacksmithing (125)").
-- Tooltip facts per item never change: read once (Worth doing redraws often).
local tipFacts = {}
local function once(kind, link, fn)
    local id = C.ItemID(link)
    if not id then return fn() end
    local k = kind .. ":" .. id
    local hit = tipFacts[k]
    if hit ~= nil then return hit or nil end
    local v = fn()
    -- (Only a finished read is kept: an item still loading answers nil.)
    if v ~= nil then tipFacts[k] = v end
    return v
end
local function recipeSkill(link, prof) return C.RecipeSkill(link, prof) end
-- A handy item's own words: its first "Use:" line.
local function useText(link)
    for _, line in ipairs((C.TooltipLines(link))) do
        local u = line:match("^Use: (.+)")
        if u then return u end
    end
end
function Q.WorthDoing()
    local QD = ns.QuestDB
    if not (QD and QD.Has and QD.Has() and QD.Extras) then return {} end
    local out = {}
    local level = UnitLevel("player")
    local count = (C_Item and C_Item.GetItemCount) or GetItemCount
    for _, e in ipairs(QD.Extras()) do
        local name, link, _, _, _, _, _, _, _, _, _, classID, subclassID = C.GetItemInfo(e.item)
        if not name then
            C.RequestLoad(e.item)
        elseif not (count and count(e.item, true) > 0) then
            local why, score
            if e.kind == "bag" and classID == 1 and (subclassID or 0) == 0 then
                -- Bigger than one you carry (or a free bag slot): worth the quest.
                local DS = ns.Disposition
                local slots = once("slots", link, function() return DS.BagSlots(link) end)
                local smallest, free = DS.SmallestEquippedBag()
                if slots and (free or (smallest and slots > smallest)) then
                    why = free and string.format("a %d-slot bag for your empty bag slot", slots)
                        or string.format("a %d-slot bag, bigger than your %d-slot one", slots, smallest)
                    score = 30 + slots
                end
            elseif e.kind == "recipe" and classID == 9 then
                local prof = RECIPE_PROF[subclassID]
                local PR = ns.Professions
                local rank = prof and PR.Rank(prof)
                local recipe = name:match("^[^:]+:%s*(.+)$") or name
                local r = rank and PR.Recipe(prof, recipe)
                if rank and not (r and r.learned ~= false) then
                    local skill = once("skill", link, function() return recipeSkill(link, prof) end)
                    -- Within reach of your skill (you'll get there by the time it's done).
                    if not skill or skill <= rank + 50 then
                        -- "Blacksmithing 155", green when you can learn it now,
                        -- red when your skill isn't there yet (2026-12-06:
                        -- "a Blacksmithing recipe (needs 155, you're 166)").
                        why = skill and string.format("|cff%s%s %d|r recipe", skill <= rank and "4cff4c" or "ff5050", prof, skill)
                            or string.format("a %s recipe", prof)
                        score = 20 - math.max(0, (skill or rank) - rank) / 10
                    end
                end
            elseif e.kind == "handy" then
                local use = once("use", link, function() return useText(link) end)
                why = use and ("Use: " .. use) or "a handy item"
                score = 10
            end
            if why then
                local ok, info = ns.Try("QuestDB.Info", QD.Info, e.quest)
                if ok and info then
                    -- (Later: the quest, or the start of its chain, needs a higher level.)
                    local need = QD.LevelNeeded and QD.LevelNeeded(info) or (info.req or 0)
                    out[#out + 1] = { item = e.item, link = link, kind = e.kind, why = why, score = score, quest = info,
                                      soon = need > level, needLevel = need }
                end
            end
        end
    end
    -- Ones you can pick up straight away before ones behind a chain (its
    -- earlier steps come first): quicker to get.
    table.sort(out, function(a, b)
        if a.soon ~= b.soon then return not a.soon end
        local ac, bc = a.quest.needs ~= nil, b.quest.needs ~= nil
        if ac ~= bc then return bc end
        if a.score ~= b.score then return a.score > b.score end
        return (a.quest.level or 0) < (b.quest.level or 0)
    end)
    return out
end

-- Where to go for a quest, in a few words: where its chain starts when an
-- earlier quest is missing, else who gives it and where.
function Q.WhereToStart(info)
    if not info then return end
    if info.inLog then return "in your quest log" end
    if info.books and info.books > 0 then
        return "hand in " .. info.books .. " more library book" .. (info.books > 1 and "s" or "") .. " (Quests, Library)"
    end
    if info.needs then
        -- The chain as a track, and what to do now (live: right the moment
        -- you hand a step in).
        local QDx = ns.QuestDB
        local ok, chain = ns.Try("QuestDB.Chain", QDx.Chain, info.id)
        local nextText = ok and chain and QDx.ChainNext(chain)
        if nextText then return QDx.ChainTrack(chain) .. "  " .. nextText end
        return (info.first and QDx.ChainText(info.first)) or ("do " .. info.needs .. " first")
    end
    -- (QuestDB's wording also covers quests that start from an item or object.)
    local how = ns.QuestDB.StartText and ns.QuestDB.StartText(info.id)
    return how or ((info.starter and ("from " .. info.starter) or "") .. (info.zone and (" in " .. info.zone) or ""))
end
