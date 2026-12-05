-- Money: a gold plan across all your characters, from what the addon has
-- saved for each of them (bags, bank, gold, professions, recipes) and
-- auction prices.
--   * cash in: what each character holds that sells (grays, AH items)
--   * mail to your enchanter: unbound greens worth more disenchanted
--   * craft and sell: the most profitable recipes any character knows
--   * gather and sell: best-paying herbs, ore and leather each gatherer can get
local _, ns = ...
local C, D = ns.C, ns.Data
local MO = {}
ns.MoneyPlan = MO

local function rank(char, prof)
    for _, p in ipairs(char.professions or {}) do
        if p.name == prof then return p.rank or 0, p.max end
    end
end

local function cut() return 1 - (ns.db.settings.ahCutPct or 5) / 100 end

-- Set while working out the plan when an item's details hadn't loaded yet:
-- that plan isn't kept (it's worked out again next time).
local loading = false

-- What to do with an item on any of your characters: the Bags page's own
-- advice (Disposition.Evaluate), judged for the character holding it and
-- without the upgrade check (that only makes sense for the character you're
-- on). So Cash in never counts an auction sale the Bags page says to vendor.
-- char, key: the character holding it (nil: the one you're on).
function MO.ItemValue(item, char, key)
    local id = item.id
    local probe = { id = id, link = item.link, count = item.count or 1, quality = item.quality, bound = item.bound,
                    noValue = item.noValue }
    if char and char ~= ns.char then probe.owner, probe.ownerKey = char, key or tostring(char.guid or char.name) end
    local a = ns.Disposition.Evaluate(probe)
    if not a then loading = true return end
    local name = C.GetItemInfo(item.link or id)
    local v = { id = id, link = item.link or a.link, name = name, quality = a.quality, count = a.count,
                vendor = a.vendor, bound = item.bound, ah = a.ah, de = a.de, deSkill = a.deSkill,
                action = a.action, mailTo = a.mailTo, reason = a.reason }
    -- Kept (the Bags page says keep it), unless it's "mail it to your enchanter".
    v.keep = a.action == "KEEP" and not a.mailTo
    return v
end

-- Buy cost of one material: AH price, else about 4x its vendor sell price
-- (what vendors charge for thread, vials and the like).
local function matCost(id)
    local p = ns.Prices.Market(id)
    if p then return p, true end
    local sell = select(11, C.GetItemInfo(id))
    if sell == nil then loading = true end
    if sell and sell > 0 then return sell * 4, false end
end

-- A craft idea's rank: profit, less for effort, and less when buying its
-- materials would dip into your safety net ("pricey": that depends on your
-- gold, so it's looked at again when your gold changes, see MO.Plan).
local function scoreCraft(cr)
    local mp = cr.mp
    if mp and (mp.spend or 0) > 0 then
        local ok, why = true, nil
        if ns.Gold then ok, why = ns.Gold.Affordable(mp.spend) end
        mp.expensive = (not ok or mp.spend > (cr.value or 0)) or nil
        mp.expensiveWhy = mp.expensive and (why or "costs more than it sells for") or nil
    end
    cr.score = cr.profit * (cr.factor or 1) * ((mp and mp.expensive) and 0.7 or 1)
end

local build
-- The plan reads every character's bags and bank, recipes and ranks, prices,
-- your keep list and settings, and (through the recipe plan) your gear and
-- spec. It's worked out once and kept until one of those changes. Gold isn't
-- part of what's kept: it's read fresh each time, and when it changed the
-- crafts' "pricey" flags are looked at again.
local planCache
-- Pages that can wait a moment (Overview's "In town" rows) get the plan
-- worked out in the background, a few ms a frame: the first one after login
-- reads every character's bags and bank, up to ~130 ms in one go.
local bg, bgGen, stale, retryAt   -- the background build, the version it started at; its last answer; when to try again
local gen = 0              -- bumped when the plan goes out of date
local function forgetPlan() planCache = nil gen = gen + 1 end
for _, msg in ipairs({ "BAGS_CHANGED", "PRICES_CHANGED", "RECIPES_CHANGED", "PROFESSIONS_CHANGED", "KEEP_CHANGED",
                       "SETTINGS_CHANGED", "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "PATTERN_SOURCES_READY" }) do
    ns:Listen(msg, forgetPlan)
end
local sliceEnd = math.huge
-- Inside the background build: hand the frame back when the slice is used up.
local function breathe()
    if ns.Now() > sliceEnd and coroutine.running() then coroutine.yield() end
end
-- Gold isn't part of what's kept: totals and "pricey" flags follow it.
local function withGold(plan)
    if plan.money ~= GetMoney() then
        -- Gold changed: whether materials are pricey for you may have too.
        plan.money = GetMoney()
        for _, cr in ipairs(plan.crafts) do scoreCraft(cr) end
        table.sort(plan.crafts, function(a, b) return (a.score or a.profit) > (b.score or b.profit) end)
    end
    plan.totalGold = 0
    for _, row in ipairs(plan.chars) do
        row.gold = row.char.money or 0
        plan.totalGold = plan.totalGold + row.gold
    end
    return plan
end
function MO.Plan()
    local plan = planCache
    if not plan then
        bg = nil   -- (worked out here and now: the background one isn't needed)
        loading = false
        plan = build()
        plan.money = GetMoney()
        if not loading then planCache = plan end
        stale = plan
    end
    return withGold(plan)
end
local worker = CreateFrame("Frame")
worker:Hide()
MO.Worker = worker   -- (for checking the addon: the tests drive it)
worker:SetScript("OnUpdate", function(self)
    local co = bg
    if not co then self:Hide() return end
    local started = ns.Now()
    sliceEnd = started + 3
    local ok, plan, wasLoading = coroutine.resume(co)
    sliceEnd = math.huge
    if ns.dev then ns.Measure("job money-plan", started) end
    if not ok then
        bg = nil self:Hide()
        retryAt = GetTime() + 60
        ns:LogError("money plan", plan)
        return
    end
    if coroutine.status(co) ~= "dead" then return end
    bg = nil self:Hide()
    plan.money = GetMoney()
    local before = stale
    stale = plan
    -- (Items still loading: shown, but worked out again in a few seconds.)
    if wasLoading then retryAt = GetTime() + 5
    elseif bgGen == gen and not planCache then planCache = plan end
    -- Redrawn only when what Overview shows from it changed.
    local function sig(p)
        local c = p and p.crafts and p.crafts[1]
        return p and ((c and (c.recipe .. ":" .. math.floor(c.profit)) or "") .. "|" .. #p.mail) or ""
    end
    if sig(before) ~= sig(plan) and ns.RefreshUI then ns.RefreshUI("MONEY_PLAN") end
end)
-- The plan if it's ready (or the last one, while a fresh one is worked out
-- in the background); nil the first time.
function MO.Peek()
    if planCache then return withGold(planCache) end
    if not bg and not (retryAt and GetTime() < retryAt) then
        retryAt, bgGen = nil, gen
        bg = coroutine.create(function()
            loading = false
            local plan = build()
            return plan, loading
        end)
        worker:Show()
    end
    return stale and withGold(stale) or nil
end

build = function()
    local plan = { chars = {}, mail = {}, crafts = {}, gather = {}, totalGold = 0, totalCash = 0 }
    local list = {}
    for key, char in pairs(ns.db.chars) do
        if type(char) == "table" and char.name then list[#list + 1] = { key = key, char = char } end
    end

    -- Your best enchanter.
    local ench
    for _, e in ipairs(list) do
        local r = rank(e.char, "Enchanting")
        if r and (not ench or r > ench.rank) then ench = { key = e.key, char = e.char, rank = r } end
    end
    plan.enchanter = ench

    for _, e in ipairs(list) do
        local c = e.char
        local row = { key = e.key, char = c, label = ns.CharLabel(c, e.key), gold = c.money or 0,
                      junk = 0, ah = 0, ahItems = 0, mailDE = 0, mailItems = {} }
        plan.totalGold = plan.totalGold + row.gold
        for _, where in ipairs({ "bags", "bank" }) do
            for _, item in ipairs(c[where] or {}) do
                breathe()
                local v = item.id and MO.ItemValue(item, c, e.key)
                -- The Bags page's decision for each item (see MO.ItemValue).
                if v and v.mailTo then
                    -- (Materials sell on the AH too: counted after its cut, like Bags.)
                    row.mailDE = row.mailDE + (v.de or 0) * cut()
                    row.mailItems[#row.mailItems + 1] = v
                elseif v and not v.keep then
                    if v.quality == 0 and v.action == "VENDOR" then
                        row.junk = row.junk + v.vendor
                    elseif v.action == "AH" and v.ah then
                        row.ah = row.ah + v.ah
                        row.ahItems = row.ahItems + 1
                    end
                end
            end
        end
        row.total = row.junk + row.ah + row.mailDE
        plan.totalCash = plan.totalCash + row.total
        plan.chars[#plan.chars + 1] = row
        if #row.mailItems > 0 then plan.mail[#plan.mail + 1] = row end

        -- Crafts: learned recipes whose product sells for more than its materials.
        for prof, rec in pairs(c.recipes or {}) do
            for name, r in pairs(rec.list or {}) do
                breathe()
                if r.learned ~= false and r.item and #ns.Professions.Mats(r) > 0 then
                    local market = ns.Prices.SellPrice(r.item)
                    -- One price seen once may be a single odd listing: wait for more
                    -- (the Professions page's rule).
                    if market and ns.Professions.TrustedPrice(r.item) then
                        local cost, estimated = 0, false
                        for _, m in ipairs(ns.Professions.Mats(r)) do
                            local p, exact = matCost(m.id)
                            if not p then cost = nil break end
                            cost = cost + p * m.qty
                            if not exact then estimated = true end
                        end
                        local value = market * cut()
                        -- Where each material comes from (QuestieDB): read a piece per
                        -- frame here, so Mats.Plan below finds it ready. (A common
                        -- material drops from hundreds of NPCs: up to 50 ms in one go.)
                        if ns.Mats and ns.Mats.WarmSources and coroutine.running() then
                            for _, m in ipairs(ns.Professions.Mats(r)) do
                                while not ns.Mats.WarmSources(m.id, sliceEnd) do coroutine.yield() end
                            end
                        end
                        -- The Professions page must agree it's a money maker (same recipe plan).
                        local okPlan, pp = ns.Try("Professions.Plan", ns.Professions.Plan, r)
                        local agrees = not okPlan or not pp or (pp.profit and pp.profit > 0)
                        if cost and value - cost > 0 and agrees then
                            -- How you'd get the materials, and what that costs in gold and time.
                            local mp = ns.Mats and ns.Mats.Plan(r, value)
                            local factor = 1
                            if mp then
                                factor = ({ [0] = 1.1, [1] = 1, [2] = 1, [3] = 0.95, [4] = 0.85, [5] = 0.6, [6] = 0.35 })[mp.effort] or 1
                            end
                            local cr = { who = row.label, mine = row.char == ns.char, prof = prof, recipe = name, item = r.item,
                                         value = value, cost = cost, profit = value - cost, estimated = estimated,
                                         mp = mp, factor = factor }
                            scoreCraft(cr)
                            plan.crafts[#plan.crafts + 1] = cr
                        end
                    end
                end
            end
        end

        -- Gathering: best-paying things this character can gather.
        for prof, items in pairs(D.Gathering) do
            local r = rank(c, prof)
            if r then
                local can, nextUp = {}, nil
                for _, g in ipairs(items) do
                    local price = ns.Prices.Market(g[1])
                    if g[4] then
                        -- a by-product (stone from ore): not something to gather for
                    elseif g[3] <= r then
                        if price then can[#can + 1] = { id = g[1], name = g[2], price = price } end
                    elseif not nextUp then
                        nextUp = { id = g[1], name = g[2], skill = g[3], price = price }
                    end
                end
                table.sort(can, function(a, b) return a.price > b.price end)
                plan.gather[#plan.gather + 1] = { who = row.label, mine = row.char == ns.char, prof = prof, rank = r, best = can, nextUp = nextUp }
            end
        end
    end

    table.sort(plan.chars, function(a, b) return a.total > b.total end)
    table.sort(plan.mail, function(a, b) return a.mailDE > b.mailDE end)
    -- Keep the best version of each recipe (several characters may know it).
    -- Best first, counting effort: grinding or pricey materials push a recipe down.
    table.sort(plan.crafts, function(a, b) return (a.score or a.profit) > (b.score or b.profit) end)
    local seen, crafts = {}, {}
    plan.hiddenGrind = 0
    for _, cr in ipairs(plan.crafts) do
        if not seen[cr.recipe] then
            seen[cr.recipe] = true
            -- Skip grinding: hide recipes whose materials mean farming mobs far below you.
            if ns.db.settings.noGrind and cr.mp and cr.mp.effort >= (ns.Mats.Effort.grind or 6) then
                plan.hiddenGrind = plan.hiddenGrind + 1
            else
                crafts[#crafts + 1] = cr
            end
        end
    end
    plan.crafts = crafts
    table.sort(plan.gather, function(a, b)
        local ap, bp = a.best[1] and a.best[1].price or 0, b.best[1] and b.best[1].price or 0
        return ap > bp
    end)
    return plan
end
