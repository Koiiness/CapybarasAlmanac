-- Professions: skill levels, known recipes (recorded when you open a
-- profession window), the reagents those recipes use, and skill-up tips.
local ADDON, ns = ...
local C, D = ns.C, ns.Data
local PR = {}
ns.Professions = PR

local DIFF = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }
local DIFF_COLOR = { optimal = "ff8040", medium = "ffff00", easy = "40c040", trivial = "808080" }
PR.DiffColor = DIFF_COLOR

-- The open profession window knows your skill right after a craft, before
-- the profession list catches up. Kept here and applied on every snapshot.
local liveSkill = {}   -- profession name -> { rank, max }
-- PROFESSIONS_CHANGED fires only when a profession's rank or cap changed
-- (or one was learned or dropped): SKILL_LINES_CHANGED also fires for every
-- weapon skill point, and the profession window is rescanned after every craft.
local lastSkillSig
local function skillSig(list)
    local parts = {}
    for _, p in ipairs(list) do parts[#parts + 1] = tostring(p.name) .. "=" .. tostring(p.rank) .. "/" .. tostring(p.max) end
    table.sort(parts)
    return table.concat(parts, ",")
end
PR.SkillSig = skillSig
function PR.SnapshotSkills()
    if not ns.char then return end
    local list = C.GetProfessions()
    for _, p in ipairs(list) do
        local live = liveSkill[p.name]
        if live and live.rank and live.rank > (p.rank or 0) then p.rank = live.rank end
        if live and live.max and live.max > (p.max or 0) then p.max = live.max end
    end
    ns.char.professions = list
    local sig = skillSig(list)
    if sig ~= lastSkillSig then
        lastSkillSig = sig
        ns:Fire("PROFESSIONS_CHANGED")
    end
end

-- Reads your skill from the open profession window (modern clients).
local function readLiveSkill(T, profName)
    if not (T and profName) then return end
    local best
    for _, fn in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
        local ok, info = pcall(function() return T[fn] and T[fn]() end)
        if ok and info and (info.skillLevel or 0) > 0 then
            if not best or info.skillLevel > best.rank then
                best = { rank = info.skillLevel, max = info.maxSkillLevel }
            end
        end
    end
    if best then liveSkill[profName] = best end
    -- What the window reported, for checking from the saved file (developer builds).
    if ns.dev and ns.db then
        ns.db.diag = ns.db.diag or {}
        local d = { t = date("%H:%M:%S"), best = best and best.rank }
        for _, fn in ipairs({ "GetChildProfessionInfo", "GetBaseProfessionInfo" }) do
            local ok, info = pcall(function() return T[fn] and T[fn]() end)
            if ok and info then d[fn] = string.format("%s %s/%s", tostring(info.professionName), tostring(info.skillLevel), tostring(info.maxSkillLevel)) end
        end
        local snap
        for _, p in ipairs(C.GetProfessions() or {}) do if p.name == profName then snap = p.rank end end
        d.skillLine = snap
        ns.db.diag.liveSkill = ns.db.diag.liveSkill or {}
        ns.db.diag.liveSkill[profName] = d
    end
end

function PR.Rank(name)
    for _, p in ipairs(ns.char and ns.char.professions or {}) do
        if p.name == name then return p.rank, p.max end
    end
end

-- Strip color codes and line breaks from game text ("|cffffd200Vendor:|r Name|n...").
function PR.CleanText(s)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", ", "):gsub("\n", ", ")
    s = s:gsub("|T.-|t", ""):gsub("%s+", " "):gsub(",%s*,", ","):gsub("^[,%s]+", ""):gsub("[,%s]+$", "")
    return s
end

-- The skill you had when each recipe's color was read from the window, so
-- the game's own color can be trusted at that skill (see PR.Chance).
local profOf = setmetatable({}, { __mode = "k" })   -- recipe -> its profession
local function markSeen(rec, profName)
    for _, r in pairs(rec and rec.list or {}) do profOf[r] = profName end
end
-- How far Forever moved this recipe's profession's skill levels from the
-- recipe database's (see PR.LearnColors).
-- Known Forever shifts, used until this account has learned its own from
-- the game's colors (Tailoring's skill-ups sit 25 below the database's).
local KNOWN_SHIFT = { Tailoring = -25 }
function PR.ShiftFor(r)
    local p = profOf[r]
    local d = p and ns.db.profShift and ns.db.profShift[p]
    return (d and d.s) or (p and not (PR.ForeverRanges and PR.ForeverRanges()) and KNOWN_SHIFT[p]) or 0
end

-- What a profession's recipe list says, as one string: each recipe, whether
-- you know it, and its color. RECIPES_CHANGED fires only when a rescan reads
-- something different: crafting rescans the window after every craft, which
-- changes only how many you can make (nothing reads that but /ca prof, and
-- your bags changing says it anyway).
local function recipeSig(list)
    local parts = {}
    for name, r in pairs(list or {}) do
        parts[#parts + 1] = name .. (r.learned == false and "~" or ("=" .. tostring(r.diff)))
    end
    table.sort(parts)
    return table.concat(parts, ";")
end
PR.RecipeSig = recipeSig

local announced = {}
local function store(profName, recipes)
    if not profName or profName == "" or not next(recipes) then
        ns:Debug("recipe scan found nothing yet for", profName)
        return
    end
    local live = liveSkill[profName]
    local rank = live and live.rank or PR.Rank(profName)
    local old = ns.char.recipes[profName]
    local changed = not (old and old.list and recipeSig(old.list) == recipeSig(recipes))
    ns.char.recipes[profName] = { list = recipes, t = time(), rank = rank }
    markSeen(ns.char.recipes[profName], profName)
    ns:Debounce("learncolors:" .. profName, 1, function() PR.LearnColors(profName, recipes, rank) end)
    local known, total = 0, 0
    for _, r in pairs(recipes) do
        total = total + 1
        if r.learned ~= false then known = known + 1 end
    end
    -- Say so only when something's new: the first time, or after you learn recipes
    -- (not every time you open the window).
    ns.char.recipesAnnounced = ns.char.recipesAnnounced or {}
    local before = ns.char.recipesAnnounced[profName]
    if not announced[profName] and before ~= known then
        announced[profName] = true
        ns.char.recipesAnnounced[profName] = known
        if not before then
            ns:Recorded("recipes:" .. profName, string.format("your %s recipes (%d known, %d more in the game). The Professions page uses them for your path and shopping list.", profName, known, total - known))
        elseif known > before then
            ns:Recorded("recipes:" .. profName, string.format("%d new %s recipe%s.", known - before, profName, known - before > 1 and "s" or ""))
        end
    end
    PR.SnapshotSkills()
    if changed then ns:Fire("RECIPES_CHANGED", profName) end
end

local function addReagent(id) if id then ns.char.reagents[id] = true end end

-- What a recipe makes, needs and where it comes from never changes, so it's
-- looked up once per session; rescans (every craft, every skill-up) only
-- read what does change: learned, difficulty and how many you can make.
local staticInfo = {}
local function recipeStatic(T, id, info)
    local st = staticInfo[id]
    if st and (st.source ~= nil or info.learned) then return st end
    st = st or { reagents = {} }
    if not st.looked then
        st.looked = true
        if T.GetRecipeOutputItemData then
            local ok, o = pcall(T.GetRecipeOutputItemData, id)
            if ok and o then st.item = o.itemID or C.ItemID(o.hyperlink) end
        end
        if not st.item and T.GetRecipeItemLink then
            local ok, l = pcall(T.GetRecipeItemLink, id)
            if ok then st.item = C.ItemID(l) end
        end
        if T.GetRecipeSchematic then
            local ok, s = pcall(T.GetRecipeSchematic, id, false)
            if ok and s and s.reagentSlotSchematics then
                local mats = {}
                for _, slot in ipairs(s.reagentSlotSchematics) do
                    for _, r in ipairs(slot.reagents or {}) do
                        if r.itemID then st.reagents[#st.reagents + 1] = r.itemID end
                    end
                    local first = slot.reagents and slot.reagents[1]
                    if first and first.itemID and slot.required ~= false then
                        mats[#mats + 1] = { id = first.itemID, qty = slot.quantityRequired or 1 }
                    end
                end
                st.mats = PR.PackMats(mats)
            end
        end
    end
    -- Saved only when it holds something we can't look up elsewhere
    -- (Merchant's Favor costs); vendors and drops come from Questie/AtlasLoot.
    if not info.learned and st.source == nil then
        st.source = false
        if T.GetRecipeSourceText then
            local ok, txt = pcall(T.GetRecipeSourceText, id)
            if ok and txt then
                txt = PR.CleanText(txt)
                if txt:find("Favor") or txt:find("Cost") then st.source = txt end
            end
        end
    end
    staticInfo[id] = st
    return st
end

----------------------------------------------------------------------
-- Modern trade skill UI
----------------------------------------------------------------------
local namelessTries = 0
local function scanModern()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return false end
    if (T.IsTradeSkillLinked and T.IsTradeSkillLinked()) or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
        or (T.IsNPCCrafting and T.IsNPCCrafting()) then return true end
    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    -- The window sometimes reports an empty name just after it opens.
    local function named(s) return s ~= "" and s or nil end
    local profName = named(base and base.professionName)
    if not profName and T.GetTradeSkillLine then profName = named(select(2, T.GetTradeSkillLine())) end
    if not profName then
        -- Fall back to the profession whose window is open.
        local child = T.GetChildProfessionInfo and T.GetChildProfessionInfo()
        profName = child and (named(child.parentProfessionName) or named(child.professionName))
    end
    if not profName then
        -- Try again shortly (a few times), once the window has filled in.
        namelessTries = namelessTries + 1
        if namelessTries <= 4 then ns:Debounce("trade", 0.5, function() PR.Rescan() end) end
        return true
    end
    namelessTries = 0
    readLiveSkill(T, profName)
    local recipes, dupes = {}, {}
    for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
        local info = T.GetRecipeInfo(id)
        if info and info.name then
            local st = recipeStatic(T, id, info)
            -- Forever lists some recipes twice under one name (an old and a new
            -- version); the one you know wins.
            local have = recipes[info.name]
            if have then
                dupes[#dupes + 1] = string.format("%s: %s %d, %s %d", info.name,
                    have.learned ~= false and "known" or "unknown", have.spell or 0, info.learned and "known" or "unknown", id)
            end
            if not info.learned and have and have.learned ~= false then
                -- already known under this name
            elseif not info.learned then
                recipes[info.name] = { learned = false, item = st.item, source = st.source or nil, spell = id, mats = st.mats }
            else
                for _, rid in ipairs(st.reagents) do addReagent(rid) end
                recipes[info.name] = { diff = DIFF[info.relativeDifficulty] or "?", num = info.numAvailable or 0,
                                       item = st.item, spell = id, mats = st.mats }
            end
        end
    end
    -- Recipes sharing a name, for checking from the saved file (developer builds).
    if ns.dev then
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.recipeDupes = ns.db.diag.recipeDupes or {}
        local ex = {}
        for i = 1, math.min(10, #dupes) do ex[i] = dupes[i] end
        ns.db.diag.recipeDupes[profName] = { n = #dupes, examples = ex }
    end
    store(profName, recipes)
    return true
end

----------------------------------------------------------------------
-- Classic trade skill and craft (Enchanting) windows
----------------------------------------------------------------------
local function scanLegacyTrade()
    if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillLine) then return end
    local profName, rank, max = GetTradeSkillLine()
    if not profName or profName == "UNKNOWN" then return end
    if rank and rank > 0 then liveSkill[profName] = { rank = rank, max = max } end
    local recipes = {}
    for i = 1, GetNumTradeSkills() do
        local name, kind, num = GetTradeSkillInfo(i)
        if name and kind ~= "header" and kind ~= "subheader" then
            local mats = {}
            for j = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0) do
                local rid = C.ItemID(GetTradeSkillReagentItemLink(i, j))
                addReagent(rid)
                local _, _, count = GetTradeSkillReagentInfo(i, j)
                if rid then mats[#mats + 1] = { id = rid, qty = count or 1 } end
            end
            recipes[name] = { diff = kind, num = num or 0, item = GetTradeSkillItemLink and C.ItemID(GetTradeSkillItemLink(i)), mats = PR.PackMats(mats) }
        end
    end
    store(profName, recipes)
end

local function scanLegacyCraft()
    if not (GetNumCrafts and GetCraftInfo) then return end
    local profName = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()
    if not profName then return end
    local recipes = {}
    for i = 1, GetNumCrafts() do
        local name, _, kind, num = GetCraftInfo(i)
        if name and kind ~= "header" then
            local mats = {}
            for j = 1, (GetCraftNumReagents and GetCraftNumReagents(i) or 0) do
                local rid = C.ItemID(GetCraftReagentItemLink(i, j))
                addReagent(rid)
                local _, _, count = GetCraftReagentInfo(i, j)
                if rid then mats[#mats + 1] = { id = rid, qty = count or 1 } end
            end
            recipes[name] = { diff = kind, num = num or 0, mats = PR.PackMats(mats) }
        end
    end
    store(profName, recipes)
end

local function scanTrade()
    if not scanModern() then scanLegacyTrade() end
end
function PR.Rescan() scanTrade() end

ns:Listen("READY", function()
    for prof, rec in pairs(ns.char and ns.char.recipes or {}) do markSeen(rec, prof) end
    ns:Debounce("skills", 3, PR.SnapshotSkills)
end)
ns:On("SKILL_LINES_CHANGED", function() ns:Debounce("skills", 1, PR.SnapshotSkills) end)
-- "Your skill in Blacksmithing has increased to 125": refresh right away.
ns:On("CHAT_MSG_SKILL", function()
    ns:Debounce("skills", 0.5, PR.SnapshotSkills)
    ns:Debounce("trade", 0.8, scanTrade)
end)
ns:On("TRADE_SKILL_SHOW", function() ns:Debounce("trade", 1, scanTrade) end)
ns:On("TRADE_SKILL_LIST_UPDATE", function() ns:Debounce("trade", 1, scanTrade) end)
ns:On("TRADE_SKILL_DATA_SOURCE_CHANGED", function() ns:Debounce("trade", 1, scanTrade) end)
ns:On("TRADE_SKILL_UPDATE", function() ns:Debounce("trade", 1, scanTrade) end)
ns:On("CRAFT_SHOW", function() ns:Debounce("craft", 1, scanLegacyCraft) end)
ns:On("CRAFT_UPDATE", function() ns:Debounce("craft", 1, scanLegacyCraft) end)

----------------------------------------------------------------------
-- Advice
----------------------------------------------------------------------
-- Recipes that still give skill-ups, best first.
function PR.SkillUps(profName)
    local rec = ns.char.recipes[profName]
    if not rec then return {} end
    local order = { optimal = 1, medium = 2, easy = 3 }
    local out = {}
    local rank = PR.Rank(profName) or 0
    for name, r in pairs(rec.list) do
        if r.learned ~= false then
            -- Colors from your current skill, not from when the window was last opened.
            local _, color = PR.Chance(r, rank)
            if order[color] then out[#out + 1] = { name = name, diff = color, num = r.num or 0 } end
        end
    end
    table.sort(out, function(a, b)
        if order[a.diff] ~= order[b.diff] then return order[a.diff] < order[b.diff] end
        if (a.num > 0) ~= (b.num > 0) then return a.num > 0 end
        return a.name < b.name
    end)
    return out
end

-- Who teaches your next rank, nearest first. A trainer you've talked to is
-- the truth: one that taught the rank wins, and one that didn't is skipped
-- (the Undercity blacksmith stops at Journeyman). Otherwise DataTrainers.lua.
local SIDE = { Horde = "H", Alliance = "A" }
local function tierNeeds(profName, tier)
    local rule = D.ProfessionTierRules and D.ProfessionTierRules[profName]
    local level = rule and rule.level and rule.level[tier.rank]
    local skill = rule and rule.skill and rule.skill[tier.rank]
    return level or tier.level, skill or tier.skill
end
PR.TierNeeds = tierNeeds

local areaName = ns.C.AreaName
local function spotFor(e)
    if e.dungeon then
        local s = ns.Pins.ForDungeon(e.dungeon)
        if s then s.label = e[1] .. " (inside " .. e.dungeon .. ")" end
        return s
    end
    if e[3] then return { area = e[3], x = e[4], y = e[5], label = e[1] } end
end
local function placeText(e)
    if e.dungeon then return "inside " .. e.dungeon .. (e[6] and (" (" .. e[6]:gsub("^" .. e.dungeon .. ",%s*", "") .. ")") or "") end
    local zone = areaName(e[3])
    if zone and e[6] and e[6] ~= zone then return zone .. ", " .. e[6] end
    return zone or e[6]
end
-- World positions (continent and yards, for "nearest"): Pins' own.
local function worldPos(map, x, y) return ns.Pins.WorldPos(map, x, y) end
local function playerPos() return ns.Pins.PlayerWorldPos() end
local function nearest(list)
    local me = SIDE[UnitFactionGroup("player") or ""]
    local hc, hx, hy = playerPos()
    local best, bestScore
    for i, e in ipairs(list or {}) do
        if not me or (e[2] or ""):find(me, 1, true) then
            local score = 1e9 + i  -- no position: keep the list's order (capitals first)
            local s = hc and spotFor(e)
            local c, x, y
            if s then c, x, y = worldPos(ns.Pins.UiMap(s.area), s.x / 100, s.y / 100) end
            if c and c == hc then score = math.sqrt((x - hx) ^ 2 + (y - hy) ^ 2)
            elseif c then score = 1e8 + i end
            if not bestScore or score < bestScore then best, bestScore = e, score end
        end
    end
    return best
end

-- { text, spot } for your next rank of a profession, or nil when unknown.
function PR.NextTrainer(profName, tier)
    local data = D.RankTrainers and D.RankTrainers[profName]
    local byRank = data and (data.all or data[tier.rank])
    -- What the trainers you've talked to taught.
    local taught, seen = nil, {}
    for name, t in pairs(ns.db.trainer or {}) do
        if t.prof == profName and t.npc then
            seen[t.npc] = true
            if name:find(tier.rank, 1, true) and (t.skill or 0) > 0 then taught = t end
        end
    end
    local function find(npc)
        for _, list in pairs(data or {}) do
            for _, e in ipairs(list.from or list) do if e[1] == npc then return e end end
        end
    end
    if taught then
        local e = find(taught.npc)
        if e then return { text = e[1] .. " teaches it: " .. (placeText(e) or taught.zone or "?") .. ".", spot = spotFor(e) } end
        return { text = taught.npc .. " teaches it" .. (taught.zone and (": " .. taught.zone) or "") .. "." }
    end
    if not byRank then return end
    if byRank.book or byRank.quest then
        local e = nearest(byRank.from)
        if not e then return end
        local where = placeText(e)
        local text = byRank.book and string.format("Buy the book \"%s\" (1 gold) from %s", byRank.book, e[1])
                     or string.format("Do the %s quest from %s", byRank.quest, e[1])
        return { text = text .. (where and (": " .. where) or "") .. ".", spot = spotFor(e) }
    end
    local left = {}
    for _, e in ipairs(byRank) do
        if not seen[e[1]] then left[#left + 1] = e end
    end
    local e = nearest(left)
    if not e then return end
    local where = placeText(e)
    return { text = e[1] .. " teaches it" .. (where and (": " .. where) or "") .. ".", spot = spotFor(e) }
end

-- Trainer reminder when you are capped at a tier: { head, sub, spot, ready }.
function PR.TrainerAdvice(p)
    if not p.max or not p.rank then return end
    local level = UnitLevel("player")
    for _, tier in ipairs(D.ProfessionTiers) do
        if p.max == tier.max and p.rank >= p.max - 10 then
            local needLevel, needSkill = tierNeeds(p.name, tier)
            local who = PR.NextTrainer(p.name, tier)
            local out = { spot = who and who.spot, sub = who and who.text }
            if level < needLevel then
                out.head = tier.next .. " unlocks at level " .. needLevel .. "."
            elseif p.rank < needSkill then
                out.head = tier.next .. " needs " .. p.name .. " " .. needSkill .. "; you're " .. p.rank .. "."
            else
                out.ready = true
                out.head = "Ready for " .. tier.next .. (who and "." or ": a trainer raises your cap.")
            end
            return out
        end
    end
end

-- The same as one line (chat, the Overview).
function PR.TrainerHint(p)
    local a = PR.TrainerAdvice(p)
    if not a then return end
    return a.sub and (a.head .. " " .. a.sub) or a.head
end

----------------------------------------------------------------------
-- Craft plan: materials (needed / in bags / cost) and what to do with
-- the item once made.
----------------------------------------------------------------------
local function holdings()
    local have = {}
    for _, where in ipairs({ "bags", "bank" }) do
        for _, item in ipairs(ns.char and ns.char[where] or {}) do
            if item.id then have[item.id] = (have[item.id] or 0) + (item.count or 1) end
        end
    end
    return have
end

-- Returns { matsText, matsCost, costKnown, canMake, result (Disposition), value, profit, verdict }
function PR.Plan(r)
    local have = holdings()
    local parts, cost, known, canMake = {}, 0, true, true
    for _, m in ipairs(PR.Mats(r)) do
        local name = C.GetItemInfo(m.id) or ("item " .. m.id)
        if not C.GetItemInfo(m.id) then C.RequestLoad(m.id) end
        local h = have[m.id] or 0
        local price = ns.Prices.Market(m.id)
        if price then cost = cost + price * m.qty else known = false end
        if h < m.qty then canMake = false end
        parts[#parts + 1] = string.format("%dx %s %s", m.qty, name,
            h >= m.qty and ("|cff4cff4c(have " .. h .. ")|r") or ("|cff9a9a9a(need " .. m.qty .. ", have " .. h .. ")|r"))
    end
    local plan = { matsText = #parts > 0 and table.concat(parts, ", ") or "materials not recorded yet",
                   matsCost = cost, costKnown = known and #parts > 0, canMake = canMake and #parts > 0 }
    if r.item then
        local a = ns.Disposition.Evaluate({ id = r.item, count = 1 })
        plan.result = a
        if a then
            local DS = ns.Disposition
            -- (Something you'd make: worth chasing, as research says.)
            if ns.Gear.IsUpgrade(a.cmp, true) then
                plan.verdict = string.format("|cff4cff4cEquip it|r (%s for %s)", ns.Gear.UpText(a.cmp), ns:SpecLabel())
            else
                plan.value = (a.action == "AH" and a.ah) or (a.action == "DE" and a.de) or (a.action == "VENDOR" and a.vendor) or nil
                plan.verdict = DS.Labels[a.action] .. (plan.value and (" ~" .. ns.Money(plan.value)) or "")
                    .. (a.reason and ("|cff9a9a9a (" .. a.reason .. ")|r") or "")
                if plan.value and plan.costKnown then plan.profit = plan.value - cost end
            end
        end
    end
    return plan
end

-- Known recipes that make money, most profitable first.
-- Recipes to get and profitable crafts look at hundreds of recipes, so the
-- full answer is kept until something it depends on changes: your skill or
-- level, recipes learned, prices, gear, spec, training, your keep list or
-- settings, or where patterns come from. Crafting rescans the window after
-- every craft; that alone doesn't redo the work. (Your bags don't change
-- these lists: what you can make now is read fresh when a row is drawn.)
local listCache = {}
local building = {}   -- key -> { sig, co }
-- Where patterns come from just became known (Questie's index finished):
-- the lists that say "where to get it" are redone.
ns:Listen("PATTERN_SOURCES_READY", function() wipe(listCache) end)
-- One list as a string, to tell whether a rebuild changed what the page shows.
local function listSig(list)
    local parts = {}
    for i, e in ipairs(list or {}) do
        parts[i] = table.concat({ e.name or "", tostring(e.tier), tostring(e.profit), tostring(e.delta),
            tostring(e.where), tostring(e.cost), tostring(e.gap), tostring(e.plan and e.plan.profit) }, "~")
    end
    return table.concat(parts, "|")
end
local runner = CreateFrame("Frame")
runner:Hide()
PR.Runner = runner   -- (for checking the addon: the tests drive it)
runner:SetScript("OnUpdate", function(self)
    local stopAt = ns.Now() + 3
    local done = false
    for k, b in pairs(building) do
        while ns.Now() < stopAt do
            local ok, res, extra = coroutine.resume(b.co)
            if not ok then
                building[k] = nil
                ns:LogError("recipe lists", res)
                break
            end
            if coroutine.status(b.co) == "dead" and b.finish then
                -- (A leveling path: it keeps its own answer.)
                building[k] = nil
                if b.finish(res, extra) then done = true end
                break
            elseif coroutine.status(b.co) == "dead" then
                building[k] = nil
                local before = listCache[k]
                local list = res or {}
                local lsig = listSig(list)
                listCache[k] = { sig = b.sig, list = list, lsig = lsig }
                -- Redraw only when the page would show something different.
                if not before or before.lsig ~= lsig then done = true end
                break
            end
        end
        if ns.Now() >= stopAt then break end
    end
    if not next(building) then self:Hide() end
    if done and ns.RefreshUI then ns.RefreshUI("RECIPE_LISTS") end
end)
-- Inside the worker: hand the frame back every few recipes.
local function breathe(n)
    if n % 6 == 0 and coroutine.running() then coroutine.yield() end
end
local function cached(kind, profName, limit, build)
    local rec = ns.char.recipes[profName]
    local learned = 0
    for _, r in pairs(rec and rec.list or {}) do if r.learned ~= false then learned = learned + 1 end end
    local sig = table.concat({ tostring(PR.Rank(profName)), UnitLevel("player"), learned }, ":")
    local k = kind .. "|" .. tostring(profName)
    local hit = listCache[k]
    if not (hit and hit.sig == sig) and not building[k] then
        -- Worked out a few recipes per frame; until then the last answer
        -- (or nothing yet) is shown, and the page redraws when it's done.
        building[k] = { sig = sig, co = coroutine.create(function() return build(profName) end) }
        runner:Show()
    end
    local out = {}
    local list = hit and hit.list or {}
    for i = 1, math.min(limit, #list) do out[i] = list[i] end
    return out, (building[k] and not hit) and true or nil
end

-- Still working out a list for the first time?
function PR.ListPending(kind, profName) return building[kind .. "|" .. tostring(profName)] ~= nil and not listCache[kind .. "|" .. tostring(profName)] end
-- Something it depends on changed: redo it in the background, showing the
-- old answer until then.
for _, msg in ipairs({ "PRICES_CHANGED", "GEAR_CHANGED", "SPEC_CHANGED", "TRAINING_CHANGED", "KEEP_CHANGED",
                       "SETTINGS_CHANGED", "RECIPES_CHANGED", "PROFESSIONS_CHANGED" }) do
    ns:Listen(msg, function()
        for _, hit in pairs(listCache) do hit.sig = nil end
        -- A list being worked out right now is out of date too.
        for _, b in pairs(building) do b.sig = nil end
    end)
end

local toGet, profitable
function PR.ToGet(profName, limit) return cached("toget", profName, limit or 6, toGet) end
function PR.Profitable(profName, limit) return cached("profit", profName, limit or 5, profitable) end

-- One price seen once may be a single odd listing (as Money's craft ideas).
local function trustedPrice(itemID)
    -- Several auctions up and seen on two days or more (not one odd listing).
    local listings, days = ns.Prices.Demand(itemID)
    if days == nil then return ns.Prices.Market(itemID) ~= nil end   -- TSM/Auctionator price
    return (listings or 0) >= 3 and days >= 2
end
PR.TrustedPrice = trustedPrice

profitable = function(profName)
    local rec = ns.char.recipes[profName]
    local out = {}
    local n = 0
    for name, r in pairs(rec and rec.list or {}) do
        n = n + 1 breathe(n)
        if r.learned ~= false and r.item then
            local plan = PR.Plan(r)
            if plan.profit and plan.profit > 0 and trustedPrice(r.item) then out[#out + 1] = { name = name, r = r, plan = plan } end
        end
    end
    table.sort(out, function(a, b)
        if a.plan.profit ~= b.plan.profit then return a.plan.profit > b.plan.profit end
        return a.name < b.name
    end)
    return out
end

-- Short verdict for the right side: text, plus a longer explanation.
function PR.Verdict(plan)
    local a = plan.result
    if not a then return "|cff9a9a9a?|r", "Crafted item not recorded yet" end
    if ns.Gear.IsUpgrade(a.cmp, true) then
        local why = ns.Gear.Why(select(2, C.GetItemInfo(a.id)) or a.link, a.cmp)
        return "|cff4cff4cEquip " .. ns.Gear.UpText(a.cmp) .. "|r", "Upgrade for you" .. (why and (": " .. why) or "")
    end
    local label = ({ AH = "|cffffd700Auction|r", DE = "|cffb070ffDisenchant|r", VENDOR = "|cffc0c0c0Vendor|r", KEEP = "|cff40c0ffKeep|r" })[a.action] or a.action
    if a.mailTo then label = "|cffb070ffMail to enchanter|r" end
    local short = label .. (plan.value and (" " .. ns.Money(plan.value)) or "")
    local long = (a.reason and (a.reason:sub(1, 1):upper() .. a.reason:sub(2)) or "")
    if plan.profit then
        local p = plan.profit >= 0 and ("|cff4cff4cprofit " .. ns.Money(plan.profit) .. "|r") or ("|cffff6060loss " .. ns.Money(-plan.profit) .. "|r")
        long = (long ~= "" and (long .. ", ") or "") .. p .. " after materials (~" .. ns.Money(plan.matsCost) .. ")"
    elseif plan.costKnown then
        long = (long ~= "" and (long .. ", ") or "") .. "materials ~" .. ns.Money(plan.matsCost)
    end
    return short, long
end

-- Recipes you don't know yet that are worth getting, in this order:
--   1. gear that's an upgrade you can wear now (or within 2 levels), within reach of your skill
--   2. crafts that make money, within reach of your skill
--   3. upgrades a little further off (up to 5 levels, or more skill to go)
--   4. money makers that need more skill
-- Recipes far beyond your skill, and gear for much higher levels, are left out.
local NEAR_SKILL, FAR_SKILL = 25, 60
toGet = function(profName)
    local rec = ns.char.recipes[profName]
    local out = {}
    local level = UnitLevel("player")
    local have = PR.Rank(profName) or 0
    local n = 0
    for name, r in pairs(rec and rec.list or {}) do
        n = n + 1 breathe(n)
        if r.learned == false and r.item then
            local train = PR.TrainInfo(name, r.item, profName)
            local gap = train and train.gap
            local needSkill = train and train.skill
            if not gap then
                local th = PR.Thresholds(r)
                needSkill = th and th.learn and (th.learn + PR.ShiftFor(r)) or nil
                gap = needSkill and math.max(0, needSkill - have) or NEAR_SKILL
            end
            -- Too far above your skill to matter yet: skip the costly part.
            if gap <= FAR_SKILL then
            local plan = PR.Plan(r)
            local a = plan.result
            local reqLevel = select(5, C.GetItemInfo(r.item)) or 0
            local levelsAway = math.max(0, reqLevel - level)
            local upgrade = a and ns.Gear.IsUpgrade(a.cmp, true) and levelsAway <= 5
            local profit = plan.profit and plan.profit > 0 and plan.profit or nil
            local tier
            if upgrade and levelsAway <= 2 and gap <= NEAR_SKILL then tier = 1
            elseif profit and gap <= NEAR_SKILL then tier = 2
            elseif upgrade and gap <= FAR_SKILL then tier = 3
            elseif profit and gap <= FAR_SKILL then tier = 4 end
            if tier then
                -- Where to get it: Research's one answer (same order and faction rule everywhere).
                local where = ns.Research.PatternWays(name, train, r.source)
                local cost, costCopper = nil, nil
                local qdText = ns.QuestDB and ns.QuestDB.PatternSourceText(name)
                if train and (train.fromTrainer or not qdText) and train.cost and train.cost > 0 then
                    cost, costCopper = ns.Money(train.cost), train.cost
                end
                local favor = r.source and (tonumber(r.source:match("Cost:%s*(%d+)")))
                if favor and ns.Crates and r.source and (r.source:find("Favor") or r.source:find("Cost")) then cost = favor .. " Favor" end
                local _, patternPrice = ns.Prices.PatternFor(name)
                if patternPrice and not cost then cost, costCopper = "~" .. ns.Money(patternPrice), patternPrice end
                out[#out + 1] = { name = name, r = r, plan = plan, upgrade = upgrade and true or false, delta = upgrade and a.cmp.delta or 0,
                                  profit = profit, where = #where > 0 and table.concat(where, "; ") or "source unknown", wayList = where, cost = cost, costCopper = costCopper,
                                  gap = train and train.gap or gap, skill = needSkill, tier = tier, reqLevel = reqLevel, levelsAway = levelsAway }
            end
            end
        end
    end
    table.sort(out, function(x, y)
        if x.tier ~= y.tier then return x.tier < y.tier end
        if x.upgrade and y.upgrade and x.delta ~= y.delta then return x.delta > y.delta end
        if (x.profit or 0) ~= (y.profit or 0) then return (x.profit or 0) > (y.profit or 0) end
        if x.gap ~= y.gap then return x.gap < y.gap end
        return x.name < y.name
    end)
    return out
end

function PR.Recipe(profName, recipeName)
    local rec = ns.char.recipes[profName]
    return rec and rec.list[recipeName]
end

function PR.IsReagent(itemID) return ns.char and ns.char.reagents[itemID] or false end
-- Another of your characters whose recipes use it (for "mail it to them").
function PR.AltReagentOf(itemID)
    for key, char in pairs(ns.db.chars or {}) do
        if char ~= ns.char and char.reagents and char.reagents[itemID] then return ns.CharLabel(char, key) end
    end
end

ns:Command("prof", "show professions, skill-up recipes and trainer reminders", function()
    PR.SnapshotSkills()
    for _, p in ipairs(ns.char.professions) do
        print(string.format("  |cffffff00%s|r %d/%d", p.name, p.rank or 0, p.max or 0))
        local hint = PR.TrainerHint(p)
        if hint then print("    " .. hint) end
        local ups = PR.SkillUps(p.name)
        for i = 1, math.min(3, #ups) do
            print(string.format("    |cff%s%s|r%s", DIFF_COLOR[ups[i].diff], ups[i].name,
                ups[i].num > 0 and (" (can make " .. ups[i].num .. ")") or ""))
        end
        if not ns.char.recipes[p.name] then print("    Open this profession once to record its recipes.") end
    end
end)

----------------------------------------------------------------------
-- Cleanup: keep each character's recipe data consistent with its own
-- professions. Early versions could mix characters' data together.
----------------------------------------------------------------------
function PR.Cleanup(char)
    char = char or ns.char
    if not char then return end
    local have = {}
    for _, p in ipairs(char.professions or {}) do have[p.name] = true end
    -- Only prune once professions are known (they load a moment after login).
    if next(have) then
        for prof in pairs(char.recipes or {}) do
            if not have[prof] then
                char.recipes[prof] = nil
                ns:Debug("removed", prof, "recipes that belonged to another character")
                -- (Recipes are gone: what was worked out from them starts over.)
                ns:Debounce("recipes-removed", 0, function() ns:Fire("RECIPES_CHANGED") end)
            end
        end
    end
    -- Materials this character uses: rebuilt from its own learned recipes.
    local reagents = {}
    for _, rec in pairs(char.recipes or {}) do
        for _, r in pairs(rec.list or {}) do
            if r.learned ~= false then
                for _, m in ipairs(PR.Mats(r)) do reagents[m.id] = true end
            end
        end
    end
    char.reagents = reagents
end

ns:Listen("PROFESSIONS_CHANGED", function() PR.Cleanup() end)
ns:Listen("RECIPES_CHANGED", function() PR.Cleanup() end)

----------------------------------------------------------------------
-- Trainers: when you talk to a profession trainer, record every recipe it
-- teaches with its required skill, cost and level (shared by all your
-- characters). AtlasLoot's crafting data fills in the required skill for
-- recipes whose trainer you haven't visited.
----------------------------------------------------------------------
local function recordTrainer()
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
    ns.trainerReadAt = GetTime()
    local npc, zone = UnitName("npc"), GetZoneText and GetZoneText()
    ns.db.trainer = ns.db.trainer or {}
    local count, prof, changed = 0, nil, false
    -- (Every service shows while reading: see C.WithAllTrainerFilters.)
    ns.C.WithAllTrainerFilters(function()
        for i = 1, GetNumTrainerServices() do
            local name, _, category = GetTrainerServiceInfo(i)
            if name and category ~= "header" and ns.Gear and ns.Gear.RecordWeaponSkill then
                ns.Try("Gear.RecordWeaponSkill", ns.Gear.RecordWeaponSkill, npc, zone, name, GetTrainerServiceCost and GetTrainerServiceCost(i),
                      GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i))
            end
            if name and category ~= "header" and name:find("Riding") and ns.Gold and ns.Gold.RecordRiding then
                -- Riding skill (a riding trainer): its real Forever price, for the savings goal.
                ns.Try("Gold.RecordRiding", ns.Gold.RecordRiding, name, GetTrainerServiceCost and GetTrainerServiceCost(i),
                      GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i), npc, zone)
            end
            if name and category ~= "header" then
                local skillName, skillRank
                if GetTrainerServiceSkillReq then skillName, skillRank = GetTrainerServiceSkillReq(i) end
                if skillName and D.ProfessionNames[skillName] then
                    prof = skillName
                    local cost = GetTrainerServiceCost and GetTrainerServiceCost(i)
                    local level = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i)
                    local old = ns.db.trainer[name]
                    local entry = { prof = skillName, skill = tonumber(skillRank) or 0, cost = cost or 0,
                                    level = level or 0, npc = npc, zone = zone, t = time() }
                    if not old or old.prof ~= entry.prof or old.skill ~= entry.skill or old.cost ~= entry.cost
                        or old.level ~= entry.level or old.npc ~= entry.npc or old.zone ~= entry.zone then
                        changed = true
                    end
                    ns.db.trainer[name] = entry
                    count = count + 1
                end
            end
        end
    end)
    if count > 0 then
        ns:Debug(string.format("recorded %d %s recipes from %s.", count, prof or "trainer", npc or "this trainer"))
    end
    -- Something new from this trainer (a recipe, its cost or skill): what to
    -- learn and where is redone. (The gear research doesn't read trainers:
    -- how to learn a recipe is worked out when it's shown.)
    if changed then ns:Fire("TRAINING_CHANGED") end
end
ns:On("TRAINER_SHOW", function()
    C_Timer.After(0.5, function()
        local ok, err = pcall(recordTrainer)
        if not ok then ns:LogError("profession trainer", err) end
    end)
end)

-- Required skill for a recipe: from a trainer you've visited, else AtlasLoot.
local ensureCrafting
local function atlasSkill(itemID)
    if ensureCrafting then ensureCrafting() end
    local AL = _G.AtlasLoot
    local P = AL and AL.Data and AL.Data.Profession
    if not (P and itemID and P.GetCraftSpellForCreatedItem) then return end
    local ok, spell = pcall(P.GetCraftSpellForCreatedItem, itemID)
    if not ok or not spell then return end
    local d = P.GetProfessionData(spell)
    return d and d[3]
end

-- The skill a recipe's pattern says it needs ("Requires Blacksmithing
-- (135)" on Plans: Barbaric Iron Shoulders): Forever's own number, where
-- AtlasLoot's learn skill is Classic's (160). nil when the recipe has no
-- pattern, or the pattern isn't loaded yet. Remembered per recipe.
local patternSkillCache = {}
local function patternSkill(recipeName, prof)
    if not (recipeName and prof) then return end
    local hit = patternSkillCache[recipeName]
    if hit ~= nil then return hit or nil end
    local QDx = ns.QuestDB
    local okS, s = pcall(function() return QDx and QDx.PatternSources and QDx.PatternSources(recipeName) end)
    local id = okS and s and s.itemID
    if not id then
        if okS and s == nil and QDx and QDx.nameIndexReady then patternSkillCache[recipeName] = false end
        return
    end
    local _, link = ns.C.GetItemInfo(id)
    if not link then ns.C.RequestLoad(id) return end
    local n = ns.C.RecipeSkill(link, prof)
    patternSkillCache[recipeName] = n or false
    return n
end
PR.PatternSkill = patternSkill

-- How to learn a recipe from a trainer, if that's where it comes from.
-- Returns { skill, have, gap, cost, level, npc, zone, known = visited trainer } or nil.
-- The skill: the trainer's, else the pattern's (Forever's), else AtlasLoot's.
function PR.TrainInfo(recipeName, itemID, profName)
    local t = ns.db.trainer and ns.db.trainer[recipeName]
    local skill = t and t.skill or patternSkill(recipeName, profName) or atlasSkill(itemID)
    if not skill or skill == 0 then return end
    local prof = (t and t.prof) or profName
    local have = prof and PR.Rank(prof) or 0
    return { prof = prof, skill = skill, have = have, gap = math.max(0, skill - have), cost = t and t.cost,
             level = t and t.level, npc = t and t.npc, zone = t and t.zone, fromTrainer = t ~= nil }
end

-- One line: "Trainer (Name, Zone): Tailoring 190, you're 145 (45 to go), costs 1g 50s".
function PR.TrainText(info)
    if not info then return end
    local parts = {}
    local skill = string.format("%s %d", info.prof or "skill", info.skill)
    if info.gap > 0 then
        skill = skill .. string.format(", you're %d |cffff8040(%d to go)|r", info.have, info.gap)
    else
        skill = skill .. " |cff4cff4c(your skill is high enough)|r"
    end
    parts[#parts + 1] = skill
    if info.cost and info.cost > 0 then parts[#parts + 1] = "costs " .. ns.Money(info.cost) end
    if info.level and info.level > UnitLevel("player") then parts[#parts + 1] = "|cffff8040character level " .. info.level .. "|r" end
    local who = info.fromTrainer and ("Trainer" .. (info.npc and (" " .. info.npc) or "") .. (info.zone and (", " .. info.zone) or ""))
        or "Needs"
    return who .. ": " .. table.concat(parts, ", ")
end

----------------------------------------------------------------------
-- Live skill-up colors and chances. AtlasLoot stores, per recipe, the skill
-- where it turns yellow and gray; green starts halfway between. Colors
-- recorded when you opened the profession window go stale as you level,
-- so these are worked out from your current skill instead.
----------------------------------------------------------------------
local thresholdCache = {}
-- AtlasLoot Forever carries Forever's own skill-up ranges (from Wowhead's
-- Forever data) and applies them to its recipe table when its Crafting module
-- loads. Load it once, so paths use Forever's ranges, not Classic's.
local foreverRanges = false
local function checkForeverRanges()
    local P = _G.AtlasLoot and _G.AtlasLoot.Data and _G.AtlasLoot.Data.Profession
    local d = P and P.GetProfessionData and P.GetProfessionData(2668)   -- Rough Bronze Leggings: yellow 120 in Forever
    foreverRanges = d and d[4] == 120 or false
    return foreverRanges
end
function PR.ForeverRanges() return foreverRanges end
-- Forever's ranges are in place: shifts learned against Classic's ranges
-- don't apply any more (they're relearned from the colors the game shows).
local function useForeverRanges()
    wipe(thresholdCache)
    if ns.db.profShiftSource ~= "forever" then
        ns.db.profShift, ns.db.profShiftSource = {}, "forever"
    end
    -- (What your recipes give at each skill changed, not your ranks.)
    ns:Fire("RECIPES_CHANGED")
end
-- AtlasLoot's Crafting module is loaded the first time a recipe's skill
-- levels are needed (a profession page, the profession window), not at
-- every login. (Told a moment later: this can be in the middle of drawing.)
local craftingTried = false
ensureCrafting = function()
    if craftingTried or not _G.AtlasLoot then return end
    if InCombatLockdown() then return end   -- (tried again next time)
    craftingTried = true
    if checkForeverRanges() then
        -- Already loaded (by AtlasLoot or another addon): still switch over once.
        if ns.db.profShiftSource ~= "forever" then ns:Debounce("forever-ranges", 0, useForeverRanges) end
        return
    end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "AtlasLootClassic_Crafting") end
    if checkForeverRanges() then ns:Debounce("forever-ranges", 0, useForeverRanges) return end
    -- (Its ranges may be applied a moment after it loads.)
    C_Timer.After(1, function() if checkForeverRanges() then useForeverRanges() end end)
end
PR.EnsureCrafting = ensureCrafting
-- Loading it takes ~100 ms in one frame. Behind the loading screen nobody
-- sees that; on first use it landed in the middle of drawing a page (a
-- "craft it" find in What to chase, a profession's section, the money plan).
-- So it's loaded there, when any of your characters has a crafting profession.
local CRAFTS = { Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Leatherworking = true,
                 Tailoring = true, Cooking = true, ["First Aid"] = true, Jewelcrafting = true }
ns:On("PLAYER_ENTERING_WORLD", function(_, isLogin, isReload)
    if not (isLogin or isReload) or craftingTried then return end
    for _, ch in pairs(ns.db and ns.db.chars or {}) do
        for _, p in ipairs(type(ch) == "table" and ch.professions or {}) do
            if CRAFTS[p.name] then ensureCrafting() return end
        end
    end
end)
function PR.Thresholds(r)
    if not r then return end
    local key = r.spell or r.item
    if key and thresholdCache[key] ~= nil then return thresholdCache[key] or nil end
    ensureCrafting()
    local AL = _G.AtlasLoot
    local P = AL and AL.Data and AL.Data.Profession
    local d
    if P then
        local spell = r.spell
        if (not spell or not P.GetProfessionData(spell)) and r.item and P.GetCraftSpellForCreatedItem then
            local ok, s = pcall(P.GetCraftSpellForCreatedItem, r.item)
            if ok then spell = s end
        end
        d = spell and P.GetProfessionData(spell)
    end
    local t = false
    if d and d[4] and d[5] and d[5] > d[4] and d[4] > 0 then
        t = { learn = d[3] or 0, yellow = d[4], gray = d[5], green = math.floor((d[4] + d[5]) / 2),
              reagents = d[6], counts = d[7] }
    end
    if key then thresholdCache[key] = t end
    return t or nil
end

local STALE_CHANCE = { optimal = 1, medium = 0.75, easy = 0.25, trivial = 0 }
-- Colors from worst to best (for "the game's last color is a ceiling").
local COLOR_ORDER = { trivial = 0, easy = 1, medium = 2, optimal = 3 }

-- Forever changed some professions' recipe skill levels (Tailoring's sit
-- about 25 points below the recipe database's). The colors the game shows
-- are the truth: each is recorded once per recipe and skill, account-wide
-- and kept for good, and the shift that best fits them corrects the
-- database for that profession.
local CODE = { optimal = "o", medium = "m", easy = "e", trivial = "t" }
local NAME = { o = "optimal", m = "medium", e = "easy", t = "trivial" }
local function colorAt(t, rank, s, learned)
    s = s or 0
    if not learned and rank < t.learn + s then return "locked" end
    if rank < t.yellow + s then return "optimal" end
    if rank >= t.gray + s then return "trivial" end
    return rank < t.green + s and "medium" or "easy"
end

function PR.LearnColors(profName, recipes, rank)
    if not (profName and rank and recipes) then return end
    ns.db.recipeSeen = ns.db.recipeSeen or {}
    ns.db.profShift = ns.db.profShift or {}
    local seen = ns.db.recipeSeen
    local added = false
    for _, r in pairs(recipes) do
        local code = r.learned ~= false and r.spell and CODE[r.diff]
        if code then
            local o = seen[r.spell] or {}
            if o[rank] ~= code then
                added = true
                o[rank] = code
                -- A handful of skills per recipe is plenty.
                local n, low = 0, nil
                for k in pairs(o) do n = n + 1 if not low or k < low then low = k end end
                if n > 8 then o[low] = nil end
                seen[r.spell] = o
            end
        end
    end
    -- New colors seen: the leveling path reads them (see PR.Chance).
    if added and PR.ForgetPaths then PR.ForgetPaths() end
    if not added and ns.db.profShift[profName] then return end
    -- Every recorded color with the database's thresholds, then the shift
    -- that matches the most of them (the smallest, on a tie).
    local obs = {}
    for _, r in pairs(recipes) do
        local t = r.spell and seen[r.spell] and PR.Thresholds(r)
        if t then for k, code in pairs(seen[r.spell]) do obs[#obs + 1] = { t, k, NAME[code] } end end
    end
    if #obs == 0 then return end
    local best, bestAgree = 0, -1
    for sh = -60, 60 do
        local agree = 0
        for i = 1, #obs do
            local o = obs[i]
            if colorAt(o[1], o[2], sh, true) == o[3] then agree = agree + 1 end
        end
        if agree > bestAgree or (agree == bestAgree and math.abs(sh) < math.abs(best)) then best, bestAgree = sh, agree end
    end
    local before = ns.db.profShift[profName]
    ns.db.profShift[profName] = { s = best, agree = bestAgree, n = #obs }
    -- How well the shift fits, for checking from the saved file (developer builds).
    if ns.dev then
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.colorCheck = ns.db.diag.colorCheck or {}
        ns.db.diag.colorCheck[profName] = { t = date("%H:%M:%S"), rank = rank, shift = best, agree = bestAgree, n = #obs,
                                            unshifted = (function()
                                                local a = 0
                                                for i = 1, #obs do if colorAt(obs[i][1], obs[i][2], 0, true) == obs[i][3] then a = a + 1 end end
                                                return a
                                            end)() }
    end
    -- A different shift changes every recipe's color at each skill.
    if not before or before.s ~= best then ns:Fire("RECIPES_CHANGED") end
end

-- Chance of a skill point at `rank` (0 to 1), and the color name.
function PR.Chance(r, rank)
    local learned = r.learned ~= false
    -- Seen in the game at this very skill: exact.
    local o = r.spell and ns.db.recipeSeen and ns.db.recipeSeen[r.spell]
    if o and o[rank] then local c = NAME[o[rank]] return STALE_CHANCE[c], c end
    local t = PR.Thresholds(r)
    local sh = t and PR.ShiftFor(r) or 0
    -- A recipe whose colors the corrected database still gets wrong: don't use it.
    if t and o then
        for k, code in pairs(o) do
            if colorAt(t, k, sh, true) ~= NAME[code] then t = nil break end
        end
    end
    -- The game's last color for it is a ceiling: skill only goes up, so a
    -- recipe it showed gray is gray now, and one it showed green is no better.
    local ORDER = COLOR_ORDER
    local seen = r.diff and ORDER[r.diff]
    if t then
        local c = colorAt(t, rank, sh, learned)
        if c == "locked" then return 0, c end
        if seen and ORDER[c] and ORDER[c] > seen then
            return STALE_CHANCE[r.diff], r.diff
        end
        if c == "trivial" then return 0, c end
        if c == "optimal" then return 1, c end
        return (t.gray + sh - rank) / (t.gray - t.yellow), c
    end
    -- No database data: the color last seen in the profession window.
    return STALE_CHANCE[r.diff] or 0, r.diff or "trivial"
end

-- Materials are saved packed ("2589:2,2320:1") to keep saved data small,
-- and unpacked into a session cache when used.
function PR.PackMats(mats)
    if not mats or #mats == 0 then return nil end
    local parts = {}
    for _, m in ipairs(mats) do parts[#parts + 1] = m.id .. ":" .. (m.qty or 1) end
    return table.concat(parts, ",")
end
local matsCache = setmetatable({}, { __mode = "k" })
-- Materials for a recipe: as recorded, or from AtlasLoot when missing.
function PR.Mats(r)
    if not r then return {} end
    local cached = matsCache[r]
    if cached then return cached end
    local mats = {}
    if type(r.mats) == "string" then
        for id, qty in r.mats:gmatch("(%d+):(%d+)") do mats[#mats + 1] = { id = tonumber(id), qty = tonumber(qty) } end
    elseif type(r.mats) == "table" then
        mats = r.mats
    end
    if #mats == 0 then
        local t = PR.Thresholds(r)
        if t and t.reagents then
            for i, id in ipairs(t.reagents) do mats[#mats + 1] = { id = id, qty = t.counts and t.counts[i] or 1 } end
        end
    end
    if #mats > 0 then matsCache[r] = mats end  -- AtlasLoot may load later
    return mats
end

-- Older versions saved materials as tables and every recipe's source text.
-- Pack them once (this is most of the saved data).
function PR.Compact(char)
    for _, rec in pairs(char.recipes or {}) do
        for _, r in pairs(rec.list or {}) do
            if type(r.mats) == "table" then r.mats = PR.PackMats(r.mats) end
            if r.source and not (r.source:find("Favor") or r.source:find("Cost")) then r.source = nil end
        end
    end
end
ns:Listen("READY", function()
    if (ns.db.dbVersion or 0) < 2 then
        for _, char in pairs(ns.db.chars or {}) do PR.Compact(char) end
        ns.db.dbVersion = 2
    end
end)

----------------------------------------------------------------------
-- Saved compactly: a recipe's facts (item, spell, materials, source) never
-- change, so they're saved once for the account in ns.db.recipeBook; each
-- character saves only what's theirs:
--   char.recipes[prof] = { t, rank, k = { [name] = "diff:num" }  -- known
--                                   x = { [name] = true }         -- not in their window
--                                   f = { [name] = facts } }      -- their own facts, when
--                                       they differ from the book's (Forever lists some
--                                       recipes twice under one name)
-- At load the full per-character lists are rebuilt in memory, exactly as
-- before, so nothing else changes. (Most of the saved data was recipes.)
----------------------------------------------------------------------
local function facts(r)
    return { item = r.item, spell = r.spell, mats = r.mats, source = r.source }
end

function PR.UnpackAll()
    local book = ns.db.recipeBook or {}
    for _, char in pairs(ns.db.chars or {}) do
        for prof, rec in pairs(type(char) == "table" and char.recipes or {}) do
            if type(rec) == "table" and rec.k and not rec.list then
                -- No facts for this profession (a hand-edited or merged save):
                -- keep the packed lists to save again unchanged.
                if not book[prof] then rec.held = { k = rec.k, x = rec.x, f = rec.f } end
                local list = {}
                for name, bf in pairs(book[prof] or {}) do
                    local f = (rec.f and rec.f[name]) or bf
                    local known = rec.k[name]
                    if known then
                        local diff, num = known:match("^([^:]*):(%d*)$")
                        list[name] = { diff = (diff ~= "" and diff) or "?", num = tonumber(num) or 0,
                                       item = f.item, spell = f.spell, mats = f.mats }
                    elseif not (rec.x and rec.x[name]) then
                        list[name] = { learned = false, item = f.item, spell = f.spell, mats = f.mats, source = f.source }
                    end
                end
                -- Known recipes the book has no facts for (shouldn't happen).
                for name, known in pairs(rec.k) do
                    if not list[name] then
                        local diff, num = known:match("^([^:]*):(%d*)$")
                        list[name] = { diff = (diff ~= "" and diff) or "?", num = tonumber(num) or 0 }
                    end
                end
                rec.list, rec.k, rec.x, rec.f = list, nil, nil, nil
            end
        end
    end
end

function PR.PackAll()
    local book = {}
    -- 1. Every character's recipe facts into one book (newest scan wins).
    local order = {}
    for _, char in pairs(ns.db.chars or {}) do
        for prof, rec in pairs(type(char) == "table" and char.recipes or {}) do
            if type(rec) == "table" and rec.list then order[#order + 1] = { prof = prof, rec = rec } end
        end
    end
    table.sort(order, function(a, b) return (a.rec.t or 0) < (b.rec.t or 0) end)
    for _, o in ipairs(order) do
        book[o.prof] = book[o.prof] or {}
        for name, r in pairs(o.rec.list) do
            local had = book[o.prof][name]
            local f = facts(r)
            -- Keep a source or materials an older scan knew and this one didn't.
            if had then f.source = f.source or had.source; f.mats = f.mats or had.mats; f.item = f.item or had.item end
            book[o.prof][name] = f
        end
    end
    -- Recipes from earlier sessions that no character lists any more stay.
    for prof, names in pairs(ns.db.recipeBook or {}) do
        book[prof] = book[prof] or {}
        for name, f in pairs(names) do if not book[prof][name] then book[prof][name] = f end end
    end
    -- (Saved first, so the book is there even if a step below fails.)
    ns.db.recipeBook = book
    -- 2. Each character keeps only what's theirs, plus its own facts where
    -- they differ from the book's (another version of the same recipe).
    local function same(a, b) return a.spell == b.spell and a.item == b.item and a.mats == b.mats end
    for _, o in ipairs(order) do
        local held = o.rec.held
        local scanned = false
        for _, r in pairs(o.rec.list) do if r.spell or r.item or r.mats then scanned = true break end end
        if held and not scanned then
            -- Never rescanned since loading without facts: save it as it came.
            o.rec.list, o.rec.k, o.rec.x, o.rec.f = nil, held.k, held.x, held.f
        else
            local k, x, f = {}, {}, {}
            for name, r in pairs(o.rec.list) do
                if r.learned ~= false then k[name] = (r.diff or "?") .. ":" .. (r.num or 0) end
                local bf = book[o.prof][name]
                if bf and not same(facts(r), bf) then f[name] = facts(r) end
            end
            for name in pairs(book[o.prof]) do
                if not o.rec.list[name] then x[name] = true end
            end
            o.rec.list, o.rec.k, o.rec.x, o.rec.f = nil, k, next(x) and x or nil, next(f) and f or nil
        end
        o.rec.held = nil
    end
end

-- Unpack as soon as the saved data loads (before anything reads it), pack
-- as the game saves. If packing ever fails, the full lists are saved as
-- before and still load.
ns:On("ADDON_LOADED", function(_, name)
    if name ~= ADDON or not ns.db then return end
    local ok, err = pcall(PR.UnpackAll)
    if not ok then
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.unpackError = tostring(err)
        C_Timer.After(5, function() ns:LogError("loading saved recipes", err) end)
    end
end)
ns:On("PLAYER_LOGOUT", function()
    if not ns.db then return end
    local ok, err = pcall(PR.PackAll)
    if not ok then ns.db.diag = ns.db.diag or {}; ns.db.diag.packError = tostring(err) end
end)

----------------------------------------------------------------------
-- Leveling path: which recipes to make, how many, to reach a target skill,
-- plus one combined shopping list. Picks the best chance per gold spent at
-- every point, preferring recipes you have the materials for.
----------------------------------------------------------------------
-- Returns the cost, and false when a material's price isn't known and its
-- details haven't loaded yet (the cost is a guess that changes once they do).
local function craftCost(r)
    local cost, have, sure = 0, ns.Mats and ns.Mats.Holdings() or {}, true
    for _, m in ipairs(PR.Mats(r)) do
        local h = have[m.id] and have[m.id].total or 0
        local missing = math.max(0, m.qty - h)
        local price = ns.Prices.Market(m.id)
        if not price then
            local sell = select(11, C.GetItemInfo(m.id))
            if sell == nil then sure = false end
            price = (sell or 0) * 4
        end
        cost = cost + price * missing + price * (m.qty - missing) * 0.25  -- what you have counts a little
    end
    return cost, sure
end

-- The path is worked out once per profession and target, in the background
-- (a few recipes per frame, like the recipe lists), never while a page is
-- drawn; the page shows the last one and redraws when the new one is done.
-- It's kept until something it reads changes: your rank or cap, your recipes
-- or their colors (PROFESSIONS_CHANGED, RECIPES_CHANGED), prices, or what you
-- hold of one of its materials (BAGS_CHANGED says which items changed). A
-- path costed with materials still loading isn't kept.
local pathCache = {}
function PR.ForgetPaths() for _, hit in pairs(pathCache) do hit.stale = true end end
-- (GEAR_CHANGED: an upgrade you can craft goes first in the path, until you wear it.)
for _, msg in ipairs({ "PROFESSIONS_CHANGED", "RECIPES_CHANGED", "PRICES_CHANGED", "GEAR_CHANGED" }) do
    ns:Listen(msg, PR.ForgetPaths)
end
ns:Listen("BAGS_CHANGED", function(changed)
    for _, hit in pairs(pathCache) do
        if type(changed) ~= "table" then hit.stale = true
        else
            for id in pairs(changed) do
                if hit.uses and hit.uses[id] then hit.stale = true break end
            end
        end
    end
end)

local path
-- Returns { steps = { {name, r, from, to, crafts} }, mats = { [id] = qty }, reached, target, stuck },
-- or the last one while a new one is worked out (nil before the first: see PR.PathPending).
function PR.Path(profName, target)
    local rank, max = PR.Rank(profName)
    local key = tostring(profName)
    local hit = pathCache[key]
    if hit and hit.rank == rank and hit.max == max and hit.target == target and not hit.stale then return hit.path end
    local bk = "path|" .. key
    if not building[bk] then
        building[bk] = { co = coroutine.create(function() return path(profName, target) end),
                         finish = function(res, sure)
                             local before = pathCache[key]
                             -- (Costed with a material still loading: shown, but worked out again next time.)
                             local uses = {}
                             local rec = ns.char and ns.char.recipes[profName]
                             for _, r in pairs(rec and rec.list or {}) do
                                 if r.learned ~= false then for _, m in ipairs(PR.Mats(r)) do uses[m.id] = true end end
                             end
                             pathCache[key] = { rank = rank, max = max, target = target, path = res, uses = uses, stale = not sure or nil }
                             -- Redraw only when the path shown would be different.
                             local function sig(p)
                                 local parts = {}
                                 for i, st in ipairs(p and p.steps or {}) do parts[i] = st.name .. ":" .. st.crafts .. ":" .. st.to end
                                 return table.concat(parts, ",")
                             end
                             local changed = not (before and before.path) or sig(before.path) ~= sig(res)
                             -- (The panel beside WoW's profession window shows step 1 too.)
                             if changed then ns:Debounce("path-ready", 0, function() ns:Fire("PATH_READY") end) end
                             return changed
                         end }
        runner:Show()
    end
    -- Meanwhile: the last path for this profession (after a skill-up it's a
    -- point behind for a moment, rather than the page flickering), else nothing yet.
    return hit and hit.path or nil
end
-- Is a path being worked out?
function PR.PathPending(profName)
    return building["path|" .. tostring(profName)] ~= nil
end

path = function(profName, target)
    local rank, max = PR.Rank(profName)
    local rec = ns.char.recipes[profName]
    if not rank or not rec then return nil, true end
    target = math.min(target or max or rank, max or rank)
    local cands = {}
    local sure = true
    for name, r in pairs(rec.list or {}) do
        if r.learned ~= false and #PR.Mats(r) > 0 then
            local cost, known = craftCost(r)
            if not known then sure = false end
            cands[#cands + 1] = { name = name, r = r, cost = cost, uses = 0 }
        end
    end
    local steps, cur = {}, rank
    local last
    -- An upgrade you can make that gives a point now (orange): make one first.
    -- You get the skill point and something better to wear. (2026-12-06:
    -- "if Crimson Silk Pantaloons are upgrades I can make, why is that not
    -- what I should make now?")
    if cur < target and ns.Gear and ns.Gear.Compare then
        local level = UnitLevel("player")
        local upg, upgDelta
        for _, c in ipairs(cands) do
            local chance, colorNow = PR.Chance(c.r, cur)
            local id = c.r.item
            local count = (C_Item and C_Item.GetItemCount) or GetItemCount
            if chance >= 1 and id and not ((count and count(id, true) or 0) > 0) then
                local _, link, _, _, req = C.GetItemInfo(id)
                if link and (req or 0) <= level then
                    local okC, cmp = pcall(ns.Gear.Compare, link)
                    if okC and cmp and ns.Gear.IsUpgrade(cmp, true) and (not upg or (cmp.delta or 0) > upgDelta) then
                        upg, upgDelta = { c = c, color = colorNow }, cmp.delta or 0
                    end
                end
            end
        end
        if upg then
            steps[1] = { c = upg.c, name = upg.c.name, r = upg.c.r, from = cur, to = cur + 1, crafts = 1, color = upg.color, upgrade = true }
            upg.c.uses = upg.c.uses + 1
            cur = cur + 1
        end
    end
    local n = 0
    while cur < target do
        n = n + 1
        breathe(n)   -- (in the background worker: a few skill points per frame)
        local best, bestScore
        for _, c in ipairs(cands) do
            local chance = PR.Chance(c.r, cur)
            -- Recipes without AtlasLoot data only count for a few points (their color is a guess).
            if chance > 0 and (PR.Thresholds(c.r) or c.uses < 8) then
                local score = chance / (1 + c.cost / 5000)
                if not bestScore or score > bestScore then best, bestScore = c, score end
            end
        end
        if not best then break end
        local chance, colorNow = PR.Chance(best.r, cur)
        local crafts = 1 / chance
        -- A new step when the recipe changes color (orange -> yellow -> green),
        -- so each step's color and craft count are honest.
        if last and last.c == best and last.color == colorNow then
            last.crafts, last.to = last.crafts + crafts, cur + 1
        else
            last = { c = best, name = best.name, r = best.r, from = cur, to = cur + 1, crafts = crafts,
                     color = colorNow }
            steps[#steps + 1] = last
        end
        best.uses = best.uses + 1
        cur = cur + 1
    end
    local mats = {}
    for _, s in ipairs(steps) do
        s.crafts = math.ceil(s.crafts - 0.001)
        for _, m in ipairs(PR.Mats(s.r)) do mats[m.id] = (mats[m.id] or 0) + m.qty * s.crafts end
    end
    return { steps = steps, mats = mats, reached = cur, target = target, from = rank, stuck = cur < target }, sure
end

-- Where the leveling path aims: the next skill where your trainer has a
-- recipe for you that you don't know (they come every 5 or 10 points), if
-- that's within 25; else about 25 on at a multiple of 5, or your cap. (2026-12-06: "new
-- recipes are at 5/10s so the goal should be those or the increasing skill".)
-- Returns the target skill, and the recipe names that open there (or nil).
function PR.NextGoal(profName)
    local rank, max = PR.Rank(profName)
    if not rank then return end
    max = max or rank
    local list = ns.char and ns.char.recipes[profName] and ns.char.recipes[profName].list or {}
    local level = UnitLevel("player")
    local best, names = nil, {}
    for name, t in pairs(ns.db.trainer or {}) do
        local sk = tonumber(t.skill)
        local r = list[name]
        if t.prof == profName and sk and sk > rank and sk <= math.min(max, rank + 25) and (t.level or 0) <= level
            and not (r and r.learned ~= false) then
            if not best or sk < best then best, names = sk, { name }
            elseif sk == best then names[#names + 1] = name end
        end
    end
    if best then
        table.sort(names)
        return best, names
    end
    -- (About 25 on, at a multiple of 5: patterns and recipes open at 5s.
    -- "Then, to 186" from 161 was wrong; 185. 2026-12-06.)
    local goal = math.floor((rank + 25) / 5) * 5
    if goal <= rank then goal = rank + 25 end
    return math.min(max, goal)
end

-- Trainer tiers you've seen (Apprentice/Journeyman/Expert/Artisan), cheapest first.
function PR.TrainerTiers(profName)
    local out = {}
    for name, t in pairs(ns.db.trainer or {}) do
        if t.prof == profName and (name:find("Journeyman") or name:find("Expert") or name:find("Artisan") or name:find("Apprentice")) then
            out[#out + 1] = { name = name, skill = t.skill, cost = t.cost, level = t.level, npc = t.npc, zone = t.zone }
        end
    end
    table.sort(out, function(a, b) return (a.skill or 0) < (b.skill or 0) end)
    return out
end

-- Recipes a trainer you've visited teaches that you could learn right now.
function PR.TrainableNow(profName)
    local rank = PR.Rank(profName) or 0
    local list = (ns.char.recipes[profName] or {}).list or {}
    local out, total = {}, 0
    for name, t in pairs(ns.db.trainer or {}) do
        if t.prof == profName and (t.skill or 0) <= rank and (t.level or 0) <= UnitLevel("player") then
            local r = list[name]
            if r and r.learned == false then
                out[#out + 1] = { name = name, cost = t.cost or 0 }
                total = total + (t.cost or 0)
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out, total
end
