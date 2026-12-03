-- Training: WoW: Forever class training prices, gathered once and kept.
--
-- Trainer prices never change, so every class trainer visit (by any of your
-- characters) adds to one permanent price book per class, on top of the
-- built-in Forever prices for every class.
-- Nothing is ever wiped: a later visit only adds spells the book is missing.
--   ns.db.trainingDB[CLASS] = { t, by, spells = { ["Name~Rank"] = { name, rank, level, cost } } }
--   ns.char.learned          = { ["Name~Rank"] = true }  what this character has bought
local _, ns = ...
local T = {}
ns.Training = T

local function key(name, rank) return name .. "~" .. (rank or "") end
local function niceClass(c) return c and (c:sub(1, 1) .. c:sub(2):lower()) or "" end

-- Each class's price book, and what's still to buy, are worked out once and
-- kept until something they read changes: the price book (a trainer visit),
-- what you've learned (a trainer visit, your spellbook,
-- talents) or your level.
local bookCache, upcomingCache = {}, {}
local function forgetTraining() wipe(bookCache) wipe(upcomingCache) end
T.Forget = forgetTraining
for _, msg in ipairs({ "TRAINING_CHANGED", "LEVEL_CHANGED" }) do ns:Listen(msg, forgetTraining) end
for _, ev in ipairs({ "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "PLAYER_LEVEL_UP",
                      "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
    ns:On(ev, forgetTraining)
end
-- (SPELLS_CHANGED fires on every stance or form change: only a real
-- spellbook change counts, see Gear.lua's SPELLBOOK_CHANGED.)
ns:Listen("SPELLBOOK_CHANGED", forgetTraining)

-- The built-in Forever list (DataTraining.lua): every rank with its spell ID,
-- level and base price. Prices you actually paid (recorded at a trainer) win;
-- otherwise base price times your reputation discount (learned from what
-- you paid, e.g. 90%). Spells the list doesn't have are added from recordings.
local function staticBook(class)
    local D = ns.Data
    local list = D.TrainingSpells and D.TrainingSpells[class]
    if not list then return end
    local costs = (D.TrainingCost and D.TrainingCost[class]) or {}
    local db = ns.db.trainingDB and ns.db.trainingDB[class]
    local rec = db and db.spells or {}
    -- What you paid, by name and level (recordings number ranks differently).
    local paid = {}
    for _, r in pairs(rec) do
        -- Only what you paid yourself sets prices (not old guild shares).
        if r.src ~= "guild" and r.name and (r.level or 0) > 0 and (r.cost or 0) > 0 then paid[r.name .. "@" .. r.level] = r.cost end
    end
    local book, n, ratios, names = {}, 0, {}, {}
    for _, sp in ipairs(list) do
        names[sp[1]] = true
        local races
        if sp.races then races = {} for _, r in ipairs(sp.races) do races[r] = true end end
        for _, r in ipairs(sp[2]) do
            local rank, level, id, own = r[1], r[2], r[3], r[4]
            -- Unknown for this class at that level: the paladin/priest price (a
            -- close estimate; Forever's per-level prices are similar across classes).
            local function guess(lv)
                local a1 = D.TrainingCost and D.TrainingCost.PALADIN and D.TrainingCost.PALADIN[lv]
                local a2 = D.TrainingCost and D.TrainingCost.PRIEST and D.TrainingCost.PRIEST[lv]
                if a1 and a2 then return math.floor((a1 + a2) / 2) end
                return a1 or a2
            end
            local base = own or costs[level] or guess(level)
            local p = paid[sp[1] .. "@" .. (level or 0)]
            if p and base and base > 0 then ratios[#ratios + 1] = p / base end
            book[sp[1] .. "~Rank " .. rank] = { name = sp[1], rank = "Rank " .. rank, level = level, spellID = id,
                base = base, paid = p, talent = sp.talent or nil, racial = races and true or nil, races = races }
            n = n + 1
        end
    end
    -- Your discount: the typical paid/base ratio (none seen: full price).
    table.sort(ratios)
    local disc = ratios[1] and ratios[math.ceil(#ratios / 2)] or 1
    if disc > 1.05 or disc < 0.7 then disc = 1 end
    for _, e in pairs(book) do
        e.cost = e.paid or (e.base and math.floor(e.base * disc + 0.5)) or nil
        e.estimated = not e.paid and e.base ~= nil or nil
    end
    -- Anything recorded that the list doesn't know (Forever additions).
    for k, r in pairs(rec) do
        if r.name and not names[r.name] and not book[k] then book[k] = r n = n + 1 end
    end
    return book, n
end

-- The class's price book: built-in prices (Data.lua) plus everything recorded.
local buildBook
function T.Book(class)
    local hit = bookCache[class or "?"]
    if not hit then
        local b, n = buildBook(class)
        hit = { b, n }
        bookCache[class or "?"] = hit
    end
    return hit[1], hit[2]
end
buildBook = function(class)
    local sb, sn = staticBook(class)
    if sb then
        -- Levels for prices without one (the per-level tables have gaps for
        -- some classes): left as unknown cost, counted as 0.
        return sb, sn
    end
    local book, n = {}, 0
    for k, s in pairs(ns.Data.ForeverTraining[class] or {}) do book[k] = s n = n + 1 end
    local db = ns.db.trainingDB and ns.db.trainingDB[class]
    for k, s in pairs(db and db.spells or {}) do
        local built = book[k]
        if not built then
            n = n + 1
            book[k] = s
        else
            -- Recorded prices win; talent and racial flags from either source count.
            local races
            for r in pairs(built.races or {}) do races = races or {} races[r] = true end
            for r in pairs(s.races or {}) do races = races or {} races[r] = true end
            book[k] = { name = s.name, rank = s.rank, cost = s.cost or built.cost,
                        level = ((s.level or 0) > 0 and s.level) or built.level,
                        talent = s.talent or built.talent, racial = s.racial or built.racial, races = races }
        end
    end
    -- Spells you've already learned show level 0 at the trainer. Forever's
    -- prices are standard per level, so the price tells the level.
    local levelFor = {}
    for _, s in pairs(book) do
        if (s.level or 0) > 0 and (s.cost or 0) > 0 then levelFor[s.cost] = s.level end
    end
    for k, s in pairs(book) do
        if (s.level or 0) == 0 and levelFor[s.cost] then
            book[k] = { name = s.name, rank = s.rank, cost = s.cost, talent = s.talent, racial = s.racial, races = s.races,
                        level = levelFor[s.cost], guessedLevel = true }
        end
    end
    return book, n
end



-- At login, the built-in training lists keep only your class's (about
-- 230 KB less in memory). The old Priest-only price list (Data.lua
-- ForeverTraining) is kept only for a Priest.
local function trimStatic(class)
    local D = ns.Data
    if not (class and D.TrainingSpells and D.TrainingSpells[class]) then return end   -- (your class's list missing: keep all)
    for c in pairs(D.TrainingSpells) do
        if c ~= class then D.TrainingSpells[c] = nil end
    end
    if D.KeepForeverTraining then D.KeepForeverTraining(class) end
end
T.TrimStatic = trimStatic
ns:Listen("READY", function() trimStatic(ns.char and ns.char.class) end)


-- Your own trainer visits (by == "you") always win: they add or correct
-- entries. Guildmates' shares only fill gaps: they never change an entry you
-- have, and anything odd (made-up races, formatting codes, prices that don't
-- fit Forever's) is ignored.
local function merge(class, spells, by)
    ns.db.trainingDB = ns.db.trainingDB or {}
    local db = ns.db.trainingDB[class]
    if not db then
        db = { spells = {} }
        ns.db.trainingDB[class] = db
    end
    db.spells = db.spells or {}
    local added = 0
    for _, s in ipairs(spells) do
        local k = key(s.name, s.rank)
        local have = db.spells[k]
        if not have or have.src == "guild" then
            -- New, or replacing an old guild share.
            if s.level and s.cost then
                db.spells[k] = { name = s.name, rank = s.rank ~= "" and s.rank or nil, level = s.level, cost = s.cost, talent = s.talent,
                                 races = s.races, racial = s.racial }
                added = added + 1
            end
        else
            -- Your own visit: correct the price, and fill in a level once seen.
            if s.cost and s.cost > 0 and have.cost ~= s.cost then have.cost = s.cost added = added + 1 end
            if (have.level or 0) == 0 and (s.level or 0) > 0 then have.level = s.level added = added + 1 end
            if s.talent and not have.talent then have.talent = true added = added + 1 end
            if s.racial and not have.racial then have.racial = true added = added + 1 end
            for race in pairs(s.races or {}) do
                have.races = have.races or {}
                if not have.races[race] then have.races[race] = true added = added + 1 end
            end
        end
    end
    if added > 0 then db.t, db.by = time(), by forgetTraining() end
    return added
end

----------------------------------------------------------------------
-- Recording at your class trainer
----------------------------------------------------------------------
local function record()
    local diag = { t = date("%Y-%m-%d %H:%M"), api = {} }
    for _, fn in ipairs({ "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceCost",
                          "GetTrainerServiceLevelReq", "GetTrainerServiceSkillReq", "IsTradeskillTrainer",
                          "GetTrainerServiceTypeFilter", "SetTrainerServiceTypeFilter" }) do
        diag.api[fn] = _G[fn] ~= nil
    end
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.trainer = diag
    if not (GetNumTrainerServices and GetTrainerServiceInfo and ns.char) then return end
    diag.tradeskill = IsTradeskillTrainer and IsTradeskillTrainer() or false
    if diag.tradeskill then return end
    -- Learned and future spells show too while reading (C.WithAllTrainerFilters).
    local started = ns.dev and ns.Now()
    local all = {}
    diag.sample = {}
    local STATUS = { used = true, available = true, unavailable = true, header = true }
    ns.C.WithAllTrainerFilters(function()
        diag.services = GetNumTrainerServices()
        for i = 1, diag.services do
            -- Classic clients: name, rank, status. Forever: name, status, icon (no rank).
            local name, a, b = GetTrainerServiceInfo(i)
            local rank, status
            if STATUS[a] then status = a else rank, status = a, b end
            if name and status ~= "header" then
                local skillName = GetTrainerServiceSkillReq and GetTrainerServiceSkillReq(i)
                -- Profession recipes are handled in Professions.lua; class spells only here.
                if not (skillName and ns.Data.ProfessionNames[skillName]) then
                    local s = { name = name, rank = (rank and rank ~= "") and rank or nil, status = status, order = i,
                                level = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i) or 0,
                                cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0 }
                    all[#all + 1] = s
                    if #diag.sample < 5 then
                        diag.sample[#diag.sample + 1] = string.format("%s | %s | %s | lvl %s | %s", name, tostring(a), tostring(b), tostring(s.level), tostring(s.cost))
                    end
                end
            end
        end
    end)
    if started then ns.Measure("trainer: read spells", started) started = ns.Now() end
    -- No ranks from the game: number them by price within each spell (higher
    -- ranks always cost more; the trainer lists every rank).
    local byName = {}
    for _, s in ipairs(all) do
        byName[s.name] = byName[s.name] or {}
        table.insert(byName[s.name], s)
    end
    local level = UnitLevel("player")
    local learned, locked = {}, {}
    -- Spells that are talents in Forever's tree (whether you have them or not).
    local talentNames = {}
    local trees = ns.C.GetTalentTrees()
    for _, tree in ipairs(trees and trees.trees or {}) do
        for _, t in ipairs(tree.talents) do talentNames[t.name] = true end
    end
    for name, list in pairs(byName) do
        local ranked = list[1].rank ~= nil
        if not ranked then
            table.sort(list, function(x, y)
                if x.cost ~= y.cost then return x.cost < y.cost end
                return x.order < y.order
            end)
        end
        -- A spell you can't train although you're high enough, with no rank
        -- learned or available, comes from a talent you don't have.
        local any, blocked = false, false
        for _, s in ipairs(list) do
            if s.status == "used" or s.status == "available" then any = true end
            if s.status == "unavailable" and s.level > 0 and s.level <= level then blocked = true end
        end
        if blocked and not any then locked[name] = true end
        -- Talent spells (the talent teaches the first rank) are flagged so they
        -- only count for characters with the talent. Ranks stay numbered from 1
        -- by price either way, so every character records the same keys.
        local isTalent = talentNames[name] or locked[name]
        for i, s in ipairs(list) do
            if not ranked then s.rank = "Rank " .. i end
            s.talent = isTalent or nil
            if s.status == "used" then learned[key(s.name, s.rank)] = true end
        end
    end
    diag.recorded = #all
    if #all == 0 then return end

    -- Racial spells: each spell remembers which races' trainers list it. A spell
    -- in the price book that this trainer doesn't list for your race is racial.
    local race = select(2, UnitRace("player"))
    local seen = {}
    for _, s in ipairs(all) do
        s.races = race and { [race] = true } or nil
        seen[key(s.name, s.rank)] = true
    end
    local db = ns.db.trainingDB and ns.db.trainingDB[ns.char.class]
    if race and db and db.spells then
        for k, sp in pairs(db.spells) do
            if not seen[k] and not (sp.races and sp.races[race]) then sp.racial = true end
        end
    end
    for k, sp in pairs(ns.Data.ForeverTraining[ns.char.class] or {}) do
        if race and not seen[k] and not (sp.races and sp.races[race]) then
            all[#all + 1] = { name = sp.name, rank = sp.rank, level = sp.level, cost = sp.cost, racial = true, races = sp.races }
        end
    end

    -- What you've bought, and talent spells the trainer can't teach you: as
    -- one string each, to tell whether this visit changed anything.
    local function setSig(t)
        local keys = {}
        for k in pairs(t or {}) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        return table.concat(keys, ",")
    end
    local learnedChanged = setSig(ns.char.learned) ~= setSig(learned) or setSig(ns.char.trainerLocked) ~= setSig(locked)
        or ns.char.learned == nil
    ns.char.learned = learned
    ns.char.trainerLocked = locked
    ns.char.trainedAt = level
    forgetTraining()
    ns.char.training = nil   -- replaced by the class price book
    local class = ns.char.class
    local added = merge(class, all, "you")
    if started then ns.Measure("trainer: price book", started) started = ns.Now() end
    ns:Debug(string.format("trainer: %d class spells seen, %d new to the price book.", #all, added))
    if added > 0 then
        local cls = (UnitClass("player")) or class
        ns:Recorded("trainer", string.format("WoW: Forever %s training prices (%d new). Your safety net now uses them.", cls, added))
    end
    if added > 0 or learnedChanged then ns:Fire("TRAINING_CHANGED") end
    if started then ns.Measure("trainer: what listens", started) end
end
local lastRecord = 0
local function recordSafely()
    lastRecord = GetTime()
    local ok, err = pcall(record)
    if not ok then ns:LogError("class trainer", err) end
end
ns:On("TRAINER_SHOW", function() C_Timer.After(0.6, recordSafely) end)
-- Buying a spell updates what this character has learned. (Recording changes
-- the trainer's filters, which also fires TRAINER_UPDATE; those are ignored.)
ns:On("TRAINER_UPDATE", function()
    if GetTime() - lastRecord < 2 or GetTime() - (ns.trainerReadAt or 0) < 2 then return end
    ns:Debounce("trainer-update", 1, recordSafely)
end)
-- Learning a spell (buying it at the trainer) always re-reads the trainer, so
-- what you bought leaves the safety net even if you buy several quickly.
local trainerOpen = false
ns:On("TRAINER_SHOW", function() trainerOpen = true end)
ns:On("TRAINER_CLOSED", function() trainerOpen = false end)
local function onLearned()
    if not trainerOpen then return end
    ns:Debounce("trainer-learned", 1.2, function() if trainerOpen then lastRecord = 0 recordSafely() end end)
end
ns:On("LEARNED_SPELL_IN_TAB", onLearned)
ns:On("LEARNED_SPELL_IN_SKILL_LINE", onLearned)

----------------------------------------------------------------------
-- What's coming
----------------------------------------------------------------------
-- Spells this character hasn't bought yet, up to level upTo.
-- Returns total, items (sorted by level), known (real prices), source text,
-- and the talent spells left out because you don't have the talent.
local buildUpcoming
function T.Upcoming(upTo, fromLevel)
    local k = tostring(upTo) .. "|" .. tostring(fromLevel) .. "|" .. tostring(UnitLevel("player")) .. "|" .. tostring(ns.char and ns.char.class)
    local hit = upcomingCache[k]
    if not hit then
        hit = { buildUpcoming(upTo, fromLevel) }
        hit.n = table.maxn(hit)
        upcomingCache[k] = hit
    end
    return unpack(hit, 1, hit.n)
end
buildUpcoming = function(upTo, fromLevel)
    local level = UnitLevel("player")
    local class = ns.char and ns.char.class
    if not class then return 0, {}, false, nil end
    local book, n = T.Book(class)
    if n > 0 then
        local learned = ns.char.learned
        -- Your spellbook tells what you have (when it shows ranks or the book has
        -- spell IDs), so spells below your level count too, skipped below when
        -- you already have them. Otherwise only a trainer visit can tell.
        local hasIds = false
        for _, s in pairs(book) do if s.spellID then hasIds = true break end end
        local from = fromLevel or ((learned or hasIds) and 1 or level + 1)
        -- Talent spells (seen locked at a trainer) only count if you have the
        -- talent: this character's own trainer visit says so, else the spellbook.
        local locked = ns.char.trainerLocked
        local myRace = select(2, UnitRace("player"))
        local knownNames
        local function knows(name)
            if not knownNames then
                knownNames = {}
                local ok, names = ns.Try("Gear.SpellbookNames", ns.Gear.SpellbookNames)
                for _, nm in ipairs(ok and names or {}) do knownNames[nm] = true end
                local talents = ns.C.GetTalentTrees()
                for _, tree in ipairs(talents and talents.trees or {}) do
                    for _, t in ipairs(tree.talents) do
                        if t.rank > 0 then knownNames[t.name] = true end
                    end
                end
                -- Couldn't read the spellbook: don't leave anything out.
                if not next(knownNames) then knownNames = setmetatable({}, { __index = function() return true end }) end
            end
            return knownNames[name]
        end
        local total, items, skipped = 0, {}, {}
        -- A spell you have a higher rank of is done too (you can't need rank 2 after buying rank 3).
        local bestRank = {}
        for k in pairs(learned or {}) do
            local nm, r = k:match("^(.-)~Rank (%d+)$")
            if nm then bestRank[nm] = math.max(bestRank[nm] or 0, tonumber(r)) end
        end
        -- And what your spellbook says you have right now (no trainer visit needed):
        -- the same or a higher rank, or that exact rank's spell ID.
        local okB, bookRanks, bookIds = ns.Try("Gear.SpellbookRanks", ns.Gear.SpellbookRanks)
        if not okB then bookRanks, bookIds = {}, {} end
        -- Highest rank you have of each spell, by its spell IDs.
        local knownMax = {}
        local isKnown = IsPlayerSpell or IsSpellKnown
        for _, e in pairs(book) do
            if e.spellID and (bookIds[e.spellID] or (isKnown and isKnown(e.spellID))) then
                local rr = tonumber(tostring(e.rank):match("(%d+)")) or 1
                if rr > (knownMax[e.name] or 0) then knownMax[e.name] = rr end
            end
        end
        local function haveHigher(s)
            local r = s.rank and tonumber(tostring(s.rank):match("(%d+)"))
            if s.spellID then
                -- Exact: you have this rank or a higher one (by spell ID).
                return (knownMax[s.name] or 0) >= (r or 1)
            end
            if r and bookRanks[s.name] and bookRanks[s.name] >= r then return true end
            return r and bestRank[s.name] and bestRank[s.name] >= r
        end
        for k, s in pairs(book) do
            if s.level >= from and s.level <= upTo and (s.cost or 0) > 0 and not (learned and learned[k] and not s.spellID) and not haveHigher(s) then
                local skip
                -- (An empty "locked" list from a trainer visit means nothing to go
                -- on: fall back to checking your spells for the talent.)
                if locked and next(locked) then skip = locked[s.name]
                else skip = s.talent and not knows(s.name) end
                if s.racial and not (s.races and s.races[myRace]) then
                    -- Another race's spell: not yours to buy, nothing to mention.
                elseif skip then
                    skipped[s.name] = true
                else
                    total = total + s.cost
                    items[#items + 1] = s
                end
            end
        end
        local skippedNames = {}
        for name in pairs(skipped) do skippedNames[#skippedNames + 1] = name end
        table.sort(skippedNames)
        table.sort(items, function(a, b)
            if a.level ~= b.level then return a.level < b.level end
            return a.name < b.name
        end)
        local db = ns.db.trainingDB and ns.db.trainingDB[class]
        local source
        if learned then source = "Forever prices from your class trainer"
        elseif db and db.by == "you" then source = "Forever prices from another of your " .. niceClass(class) .. "s"
        else source = "Forever trainer prices" end
        return total, items, true, source, skippedNames
    end
    -- No price book for this class yet: Forever prices are standardized per
    -- level, so estimate from what other classes pay at each level.
    local perLevel = {}
    for c in pairs(RAID_CLASS_COLORS or {}) do
        if c ~= class then
            local b = T.Book(c)
            local byLevel = {}
            for _, s in pairs(b) do
                if (s.cost or 0) > 0 then
                    local x = byLevel[s.level] or { cost = 0, n = 0 }
                    x.cost, x.n = x.cost + s.cost, x.n + 1
                    byLevel[s.level] = x
                end
            end
            for l, x in pairs(byLevel) do
                local p = perLevel[l] or { cost = 0, n = 0, classes = 0 }
                p.cost, p.n, p.classes = p.cost + x.cost, p.n + x.n, p.classes + 1
                perLevel[l] = p
            end
        end
    end
    if not next(perLevel) then return 0, {}, false, nil end
    local total, items = 0, {}
    for l = (fromLevel or level + 1), upTo do
        if l % 2 == 0 then
            local p = perLevel[l]
            for d = 2, 20, 2 do
                if p then break end
                p = perLevel[l - d] or perLevel[l + d]
            end
            if p then
                local spells = math.max(1, math.floor(p.n / p.classes + 0.5))
                local cost = math.floor(p.cost / p.classes)
                total = total + cost
                items[#items + 1] = { name = string.format("About %d new spell%s", spells, spells > 1 and "s" or ""),
                                      level = l, cost = cost, estimate = true }
            end
        end
    end
    if total == 0 then return 0, {}, false, nil end
    return total, items, false, "estimated from other classes' Forever prices"
end

-- Classes with a price book, and how many spells each has.
-- What you can train right now and haven't: spells at or below your level.
-- Each says which talent tree it's on (its spellbook tab, from the rank you
-- have) and whether that's your spec's; a brand-new spell has no tab yet.
-- Returns nil, or { list = { { name, rank, level, cost, tab, forSpec, new } },
--   cost, specCost (just yours), forSpec (how many are for your spec or new), spec }.
function T.TrainNow()
    local level = UnitLevel("player")
    local ok, _, items = ns.Try("Training.Upcoming", T.Upcoming, level)
    if not ok then return end
    local okT, tabs = ns.Try("Gear.SpellbookTabs", ns.Gear.SpellbookTabs)
    tabs = okT and tabs or {}
    -- (Spellbook not readable: no tree for anything, and nothing called new.)
    local readTabs = next(tabs) ~= nil
    local okG, general = ns.Try("Gear.SpellbookGeneralTab", ns.Gear.SpellbookGeneralTab)
    general = okG and general or nil
    local okS, spec = ns.Try("GetSpec", ns.GetSpec, ns)
    local specWord = okS and spec and spec.name and tostring(spec.name):match("^(%a+)")
    local list, cost, forSpec, specCost = {}, 0, 0, 0
    for _, s in ipairs(items or {}) do
        if not s.estimate and (s.level or 99) <= level then
            local tab = tabs[s.name]
            local mine = not specWord or not tab or tab == general or tab:find(specWord, 1, true) ~= nil
            list[#list + 1] = { name = s.name, rank = s.rank, level = s.level, cost = s.cost or 0, tab = tab,
                                forSpec = mine, new = readTabs and tab == nil }
            cost = cost + (s.cost or 0)
            if mine then forSpec, specCost = forSpec + 1, specCost + (s.cost or 0) end
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b)
        if a.forSpec ~= b.forSpec then return a.forSpec end
        if a.level ~= b.level then return a.level > b.level end
        return a.name < b.name
    end)
    return { list = list, cost = cost, specCost = specCost, forSpec = forSpec, spec = specWord }
end



ns:Listen("READY", function()
    -- Older versions kept the price book as a list, and a per-character to-buy list.
    for c, db in pairs(ns.db.trainingDB or {}) do
        if db.spells and #db.spells > 0 then
            local list = db.spells
            db.spells = {}
            merge(c, list, "you")
        end
    end
    ns.db.trainingPrice = nil
    -- The first Forever recordings saved the trainer's status ("used") as the
    -- rank, which merged every rank of a spell into one. Drop those; the next
    -- trainer visit records them properly.
    for _, db in pairs(ns.db.trainingDB or {}) do
        for k, sp in pairs(db.spells or {}) do
            if sp.rank == "used" or sp.rank == "available" or sp.rank == "unavailable" then db.spells[k] = nil end
        end
    end
    for _, char in pairs(ns.db.chars or {}) do
        if char.learned and not char.trainerLocked then char.learned, char.trainedAt = nil, nil end
    end
    -- Guild sharing is gone (every class's Forever prices are built in):
    -- drop what guildmates sent; your own trainer visits stay.
    for _, db in pairs(ns.db.trainingDB or {}) do
        for k, sp in pairs(db.spells or {}) do
            if sp.src == "guild" then db.spells[k] = nil end
        end
        if db.by and db.by ~= "you" then db.by = nil end
    end
    ns.db.settings.guildShare = nil
end)
