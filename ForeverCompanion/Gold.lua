-- Gold: a safety net so the addon never pushes you into being broke.
--   * upcoming class training (recorded when you visit your class trainer)
--   * repairs (recorded at vendors that repair; estimated until then)
--   * a savings goal (riding and a mount at 40 by default; /fc goal to change)
-- Your safety net is training for the next few levels plus repairs; gold
-- above that is spendable. Crafting and buying suggestions use it.
local _, ns = ...
local GO = {}
ns.Gold = GO

local function lookahead() return ns.db and ns.db.settings.reserveLevels or 4 end  -- levels of training to keep aside
local REPAIR_FACTOR = 1.5

----------------------------------------------------------------------
-- Recording
----------------------------------------------------------------------
-- Class trainer: every spell it lists (learned, available and future), with
-- level and cost. Saved three ways:
--   * per character: what this character still has to buy
--   * account-wide by class (ns.db.trainingDB): the full WoW: Forever price
--     list for that class, shared by all your characters of that class
--   * account-wide price per level (ns.db.trainingPrice): Forever prices are
--     standardized per level, so this lets other classes be estimated
local function recordClassTrainer()
    local diag = { t = date("%Y-%m-%d %H:%M"), api = {} }
    for _, fn in ipairs({ "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceCost",
                          "GetTrainerServiceLevelReq", "GetTrainerServiceSkillReq", "IsTradeskillTrainer",
                          "GetTrainerServiceTypeFilter", "SetTrainerServiceTypeFilter" }) do
        diag.api[fn] = _G[fn] ~= nil
    end
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.trainer = diag
    if not (GetNumTrainerServices and GetTrainerServiceInfo) then return end
    diag.tradeskill = IsTradeskillTrainer and IsTradeskillTrainer() or false
    if diag.tradeskill then return end
    local saved = {}
    if GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter then
        for _, f in ipairs({ "available", "unavailable", "used" }) do
            saved[f] = GetTrainerServiceTypeFilter(f)
            SetTrainerServiceTypeFilter(f, 1)
        end
    end
    local all, toBuy = {}, {}
    diag.services = GetNumTrainerServices()
    diag.sample = {}
    for i = 1, diag.services do
        local name, rank, category = GetTrainerServiceInfo(i)
        if name and category ~= "header" then
            local skillName = GetTrainerServiceSkillReq and GetTrainerServiceSkillReq(i)
            -- Profession recipes are handled elsewhere; keep class spells only.
            if not (skillName and ns.Data.ProfessionNames[skillName]) then
                local level = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(i) or 0
                local cost = GetTrainerServiceCost and GetTrainerServiceCost(i) or 0
                local s = { name = name, rank = rank, level = level, cost = cost }
                all[#all + 1] = s
                if category ~= "used" and cost > 0 then toBuy[#toBuy + 1] = s end
                if #diag.sample < 5 then
                    diag.sample[#diag.sample + 1] = string.format("%s %s | %s | lvl %s | %s", name, rank or "", tostring(category), tostring(level), tostring(cost))
                end
            end
        end
    end
    for f, v in pairs(saved) do SetTrainerServiceTypeFilter(f, v and 1 or 0) end
    diag.recorded = #all
    if #all == 0 or not ns.char then return end

    ns.char.training = toBuy
    ns.char.trainingTime = time()
    local class = ns.char.class
    ns.db.trainingDB = ns.db.trainingDB or {}
    ns.db.trainingDB[class] = { t = time(), spells = all }
    ns.db.trainingPrice = ns.db.trainingPrice or {}
    local byLevel = {}
    for _, s in ipairs(all) do
        if s.cost > 0 and s.level > 0 then
            local b = byLevel[s.level] or { total = 0, n = 0 }
            b.total, b.n = b.total + s.cost, b.n + 1
            byLevel[s.level] = b
        end
    end
    for level, b in pairs(byLevel) do
        ns.db.trainingPrice[level] = { each = math.floor(b.total / b.n), spells = b.n, class = class }
    end
    ns:Debug(string.format("recorded %d class spells (%d still to buy).", #all, #toBuy))
end
ns:On("TRAINER_SHOW", function()
    C_Timer.After(0.6, function()
        local ok, err = pcall(recordClassTrainer)
        if not ok then ns:LogError("class trainer", err) end
    end)
end)


-- Repairs: the bill at a vendor that repairs.
ns:On("MERCHANT_SHOW", function()
    if not (ns.char and CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost) then return end
    local cost = GetRepairAllCost()
    if cost and cost > 0 then
        ns.char.lastRepair = math.max(cost, ns.char.lastRepair or 0)
    end
end)

----------------------------------------------------------------------
-- Session gold rate
----------------------------------------------------------------------
local session = {}
ns:Listen("READY", function() session.start, session.money = GetTime(), GetMoney() end)

function GO.Rate()
    if not session.start then return end
    local elapsed = GetTime() - session.start
    if elapsed < 600 then return end           -- needs 10 minutes to mean anything
    return (GetMoney() - session.money) / elapsed * 3600
end

----------------------------------------------------------------------
-- Safety net, goal, spendable
----------------------------------------------------------------------
-- Upcoming class training, from the best WoW: Forever data available:
--   1. this character's own trainer visit
--   2. another character of the same class (account-wide database)
--   3. prices built into the addon (Data.lua ForeverTraining)
--   4. an estimate from Forever's standardized per-level prices seen at any trainer
-- Returns total, items, known (real prices for this class), source text.
function GO.Training(upTo)
    local level = UnitLevel("player")
    upTo = upTo or (level + lookahead())
    local class = ns.char and ns.char.class
    local D = ns.Data
    local function sum(list, futureOnly)
        local total, items = 0, {}
        for _, s in ipairs(list) do
            if s.level <= upTo and (s.cost or 0) > 0 and (not futureOnly or s.level > level) then
                total = total + s.cost
                items[#items + 1] = s
            end
        end
        table.sort(items, function(a, b) return a.level < b.level end)
        return total, items
    end
    if ns.char and ns.char.training then
        local total, items = sum(ns.char.training)
        return total, items, true, "from your class trainer"
    end
    local classDB = ns.db.trainingDB and ns.db.trainingDB[class]
    if classDB then
        local total, items = sum(classDB.spells, true)
        return total, items, true, "from another of your " .. (class and (class:sub(1, 1) .. class:sub(2):lower()) or "") .. "s' trainer visit"
    end
    local built = D.ForeverTraining and D.ForeverTraining[class]
    if built and #built > 0 then
        local total, items = sum(built, true)
        return total, items, true, "Forever trainer prices"
    end
    -- Estimate: Forever prices are standard per level, so another class's prices
    -- (times a typical number of spells) give a rough figure.
    local prices = {}
    for l, p in pairs(D.ForeverTrainingPrice or {}) do prices[l] = p end
    for l, p in pairs(ns.db.trainingPrice or {}) do prices[l] = p end
    if next(prices) then
        local total, items = 0, {}
        for l = level + 1, upTo do
            if l % 2 == 0 then
                local p = prices[l]
                if not p then
                    -- nearest level with a known price
                    for d = 2, 20, 2 do
                        p = prices[l - d] or prices[l + d]
                        if p then break end
                    end
                end
                if p then
                    local cost = p.each * math.max(1, p.spells or 1)
                    total = total + cost
                    items[#items + 1] = { name = string.format("About %d new spell rank%s", p.spells or 1, (p.spells or 1) > 1 and "s" or ""),
                                          level = l, cost = cost, estimate = true }
                end
            end
        end
        if total > 0 then return total, items, false, "estimated from Forever prices at another class's trainer" end
    end
    return 0, {}, false, nil
end


function GO.RepairBuffer()
    local last = ns.char and ns.char.lastRepair
    if last then return math.floor(last * REPAIR_FACTOR), true end
    return UnitLevel("player") * 300, false   -- rough guess until a repair is seen
end

-- "Class training at levels 34 and 36": the even levels the safety net covers.
function GO.TrainingLabel()
    local level = UnitLevel("player")
    local levels = {}
    for l = level + 1, level + lookahead() do
        if l % 2 == 0 then levels[#levels + 1] = tostring(l) end
    end
    if #levels == 0 then return "Class training" end
    if #levels == 1 then return "Class training at level " .. levels[1] end
    return "Class training at levels " .. table.concat(levels, ", ", 1, #levels - 1) .. " and " .. levels[#levels]
end

-- Returns reserve and its parts { { label, amount, known } }.
function GO.Reserve()
    local train, _, known, source = GO.Training()
    local repair, repairKnown = GO.RepairBuffer()
    local parts = {
        { label = GO.TrainingLabel(), amount = train, known = known, source = source,
          note = source and ("(" .. source .. ")") or "(visit your class trainer once to see Forever's real costs)" },
        { label = "Repairs", amount = repair, known = repairKnown },
    }
    return train + repair, parts
end

function GO.Spendable()
    return math.max(0, GetMoney() - (GO.Reserve()))
end

-- The savings goal: yours if set, else riding and a mount at 40 (Classic price).
function GO.Goal()
    local g = ns.char and ns.char.goal
    if g == false then return end
    if g then return g end
    if UnitLevel("player") < 40 then
        return { name = "Riding and a mount at level 40", amount = 90 * 10000, default = true }
    end
end

-- Would spending this much be comfortable? Returns ok, reason.
function GO.Affordable(amount)
    if not amount or amount <= 0 then return true end
    local spendable = GO.Spendable()
    if amount <= spendable then return true end
    if amount <= GetMoney() then return false, "would dip into your safety net" end
    return false, "more gold than you have"
end

-- Time to reach an amount at this session's rate.
function GO.TimeTo(amount)
    local rate = GO.Rate()
    local need = amount - GetMoney()
    if need <= 0 then return 0 end
    if not rate or rate <= 0 then return end
    return need / rate * 3600
end

----------------------------------------------------------------------
-- Goal reached card
----------------------------------------------------------------------
ns:On("PLAYER_MONEY", function()
    local g = GO.Goal()
    if not (g and ns.char) then return end
    local have = GetMoney()
    if have >= g.amount and not ns.char.goalCelebrated then
        ns.char.goalCelebrated = true
        if ns.Celebrate then
            ns.Celebrate.Push({ icon = "Interface\\Icons\\INV_Misc_Coin_02", title = "Goal reached!",
                                line1 = "You can afford: " .. g.name,
                                line2 = "You have " .. ns.Money(have) .. ". Nice saving!", sound = "upgrade", duration = 15 })
        end
    elseif have < g.amount * 0.9 then
        ns.char.goalCelebrated = nil   -- celebrate again if you dip and come back
    end
end)

ns:Command("goal", "<gold> <name> set a savings goal (e.g. /fc goal 90 Mount), 'none' to turn off, empty for default", function(arg)
    arg = strtrim(arg or "")
    if arg == "" then ns.char.goal = nil ns:Print("savings goal back to the default.") return end
    if arg:lower() == "none" then ns.char.goal = false ns:Print("savings goal turned off.") return end
    local gold, name = arg:match("^(%d+%.?%d*)%s*(.*)$")
    if not gold then ns:Print("usage: /fc goal 90 Riding and mount") return end
    ns.char.goal = { name = (name ~= "" and name or "Savings goal"), amount = math.floor(tonumber(gold) * 10000) }
    ns.char.goalCelebrated = nil
    ns:Print("savings goal: " .. ns.char.goal.name .. ", " .. ns.Money(ns.char.goal.amount) .. ".")
end)
