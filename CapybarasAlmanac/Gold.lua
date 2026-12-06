-- Gold: a safety net so the addon never pushes you into being broke.
--   * upcoming class training (recorded when you visit your class trainer)
--   * repairs (recorded at vendors that repair; estimated until then)
--   * a savings goal (riding and a mount at 40 by default; /ca goal to change)
-- Your safety net is training for the next few levels plus repairs; gold
-- above that is spendable. Crafting and buying suggestions use it.
local _, ns = ...
local GO = {}
ns.Gold = GO

local function lookahead() return ns:ReserveLevels() end  -- levels of training to keep aside (per character)
-- The old default (4 levels) set aside more than a new character has; 2 is
-- the next training visit or two. Move anyone still on the old default.
ns:Listen("READY", function()
    if not ns.db.reserveDefault2 then
        if ns.db.settings.reserveLevels == 4 then ns.db.settings.reserveLevels = 2 end
        if ns.char and ns.char.reserveLevels == 4 then ns.char.reserveLevels = 2 end
        ns.db.reserveDefault2 = true
    end
end)
local REPAIR_FACTOR = 1.5

----------------------------------------------------------------------
-- Recording (class training is recorded in Training.lua)
----------------------------------------------------------------------
-- Repairs: the bill at a vendor that repairs.
ns:On("MERCHANT_SHOW", function()
    if not (ns.char and CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost) then return end
    local cost = GetRepairAllCost()
    if cost and cost > 0 then
        ns.char.lastRepair = math.max(cost, ns.char.lastRepair or 0)
    end
end)

-- Riding and mount prices, as Forever charges them (account-wide, kept).
-- The first riding skill a riding trainer teaches, and the cheapest mount a
-- mount vendor sells.
function GO.RecordRiding(name, cost, level, npc, zone)
    if not cost or cost <= 0 then return end
    -- Every riding skill too, by name (the one at 60 for the level 60 milestone).
    ns.db.ridingRanks = ns.db.ridingRanks or {}
    ns.db.ridingRanks[name] = { cost = cost, level = level, t = time() }
    local cur = ns.db.ridingPrice
    -- Keep the first (cheapest) riding skill.
    if cur and cur.cost and cur.cost < cost and cur.name ~= name then return end
    ns.db.ridingPrice = { name = name, cost = cost, level = level, npc = npc, zone = zone, t = time() }
end
ns:On("MERCHANT_SHOW", function()
    if not (GetMerchantNumItems and GetMerchantItemLink) then return end
    C_Timer.After(0.3, function()
        local ok, err = pcall(function()
            local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
            for i = 1, GetMerchantNumItems() do
                local link = GetMerchantItemLink(i)
                local classID, subID = link and instant and select(6, instant(link)), link and instant and select(7, instant(link))
                if classID == 15 and subID == 5 then
                    local name, price
                    if GetMerchantItemInfo then
                        local n, _, p = GetMerchantItemInfo(i)
                        name, price = n, p
                    elseif C_MerchantFrame and C_MerchantFrame.GetItemInfo then
                        local info = C_MerchantFrame.GetItemInfo(i)
                        name, price = info and info.name, info and info.price
                    end
                    -- A mount for level 60 (the fast one) is kept apart: the
                    -- level 60 milestone.
                    local req = link and select(5, ns.C.GetItemInfo(link)) or 0
                    local field = (req or 0) >= 60 and "epicMountPrice" or "mountPrice"
                    local cur = ns.db[field]
                    if price and price > 0 and (not cur or price <= cur.cost) then
                        ns.db[field] = { name = name, cost = price, npc = UnitName("npc"),
                                         zone = GetZoneText and GetZoneText(), t = time() }
                    end
                end
            end
        end)
        if not ok then ns:LogError("mount vendor", err) end
    end)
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
-- Upcoming class training, from the WoW: Forever price book (Training.lua).
-- Returns total, items, known (real prices for this class), source text.
function GO.Training(upTo)
    return ns.Training.Upcoming(upTo or (UnitLevel("player") + lookahead()))
end


function GO.RepairBuffer()
    local last = ns.char and ns.char.lastRepair
    if last then return math.floor(last * REPAIR_FACTOR), true end
    return UnitLevel("player") * 300, false   -- rough guess until a repair is seen
end

-- "Class training, now to level 37": what the safety net covers (spells you
-- can learn now count too, not only the next even levels).
function GO.TrainingLabel()
    return "Class training, now to level " .. (UnitLevel("player") + lookahead())
end

-- Returns reserve and its parts { { label, amount, known } }.
function GO.Reserve()
    local train, _, known, source = GO.Training()
    local repair, repairKnown = GO.RepairBuffer()
    local parts = {
        { label = GO.TrainingLabel(), amount = train, known = known, source = source,
          note = source and ("(" .. source .. (known and "" or "; visit your class trainer once for exact costs") .. ")")
              or "(visit your class trainer once to see Forever's real costs)" },
        { label = "Repairs", amount = repair, known = repairKnown },
    }
    -- Remembered per character, so advice to mail gold from an alt leaves
    -- that alt its own safety net.
    if ns.char then ns.char.reserveNeed = train + repair end
    return train + repair, parts
end

-- What an alt can spare: its gold minus its own safety net (as of its last login).
-- Nil until that alt has logged in with this version (its training costs unknown).
function GO.AltSpare(ch)
    if not ch.reserveNeed then return nil end
    return math.max(0, (ch.money or 0) - ch.reserveNeed)
end

function GO.Spendable()
    return math.max(0, GetMoney() - (GO.Reserve()))
end

-- The savings goal: yours if set, else riding and a mount. Uses the prices
-- Forever charged when you visited a riding trainer and a mount vendor;
-- until both are known, no amount (it says how to learn them).
function GO.Goal()
    local g = ns.char and ns.char.goal
    if g == false then return end
    if g then return g end
    local riding, mount = ns.db.ridingPrice, ns.db.mountPrice
    local level = (riding and riding.level and riding.level > 0) and riding.level or 40
    -- Already riding: nothing to save for by default.
    if IsPlayerSpell and (IsPlayerSpell(33388) or IsPlayerSpell(33391)) then return end
    if riding and riding.spell and IsPlayerSpell and IsPlayerSpell(riding.spell) then return end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local skill = GetSkillLineInfo(i)
            if skill and skill:find("Riding") then return end
        end
    end
    if UnitLevel("player") >= level + 10 then return end
    if riding and mount then
        return { name = "Riding and a mount at level " .. level, amount = riding.cost + mount.cost, default = true,
                 forever = true, riding = riding.cost, mount = mount.cost }
    end
    -- Forever's prices aren't known yet: no made-up amount, just say how to learn them.
    return { name = "Riding and a mount", unknown = true, default = true,
             haveRiding = riding ~= nil, haveMount = mount ~= nil }
end

-- What to save for, apart from your safety net (it never counts in it, and
-- only gold above it counts toward these): the big milestones at even levels
-- and your own goal (2026-12-06: "cost of training + the riding training +
-- mount + dual spec if you want it").
--   Level 40: class training at 40, riding and a mount.
--   Dual spec ("Secondary Talents", Forever's 50g at 40 from your class
--   trainer, Wowhead 2026-11-11): its own goal, shown unless you turn it off
--   in Settings (per character; 2026-12-06: "dual spec should be its own
--   thing on saving for and it should be an option if you want it shown").
--   Level 60: class training at 60, riding at 60 and the fast mount.
-- Training already in your safety net (or past) isn't counted again. Riding:
-- Forever's prices as you saw them at a riding trainer and mount vendor;
-- until then about what Forever's guides say (Nov 2026: ~100g at 40, ~1000g
-- at 60), marked "about". A milestone goes once you have its riding (and
-- dual spec, for 40).
-- Returns a list of { key, name, level, amount, about, parts, own }, by
-- level. parts: { label, amount, note, counted, short }.
local GUIDE = { riding40 = 1000000, riding60 = 10000000 }
local DUAL_SPEC = { cost = 500000, level = 40 }
local function ridingRank()
    if IsPlayerSpell and IsPlayerSpell(33391) then return 150 end
    if IsPlayerSpell and IsPlayerSpell(33388) then return 75 end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local skill, _, _, rank = GetSkillLineInfo(i)
            if skill and skill:find("Riding") then return tonumber(rank) or 75 end
        end
    end
    return 0
end
local function rankAt(level)
    local best
    for name, r in pairs(ns.db.ridingRanks or {}) do
        if r.level == level and (not best or r.cost < best.cost) then best = { name = name, cost = r.cost, level = r.level } end
    end
    -- (Saved before ranks were kept by name: the cheapest one.)
    local old = ns.db.ridingPrice
    if not best and old and old.level == level then best = old end
    return best
end
local function trainingAt(level, out)
    local mine = UnitLevel("player")
    if mine >= level then return end   -- learned already (or in "now")
    local total, _, known = ns.Training.Upcoming(level, level)
    if not total or total <= 0 then return end
    local covered = level <= mine + lookahead()
    out.parts[#out.parts + 1] = { label = "Class training at level " .. level, amount = total,
                                  note = covered and "in your safety net" or (known and "" or "estimate"), counted = not covered, short = "training" }
    if not covered then out.amount = out.amount + total end
end
function GO.Milestones()
    local out = {}
    local riding = ridingRank()
    local groups = (GetNumTalentGroups and GetNumTalentGroups()) or (GetNumSpecGroups and GetNumSpecGroups()) or 1
    local wantDual = (groups or 1) < 2 and GO.WantDualSpec()
    if riding < 75 then
        local m = { key = "lvl40", name = "Level 40", level = 40, amount = 0, parts = {} }
        trainingAt(40, m)
        if riding < 75 then
            local train, mount = rankAt(40), ns.db.mountPrice
            if train and mount then
                m.parts[#m.parts + 1] = { label = "Riding (" .. train.name .. ")", amount = train.cost, note = "", counted = true, short = "riding" }
                m.parts[#m.parts + 1] = { label = "A mount (" .. (mount.name or "cheapest") .. ")", amount = mount.cost, note = "", counted = true, short = "a mount" }
                m.amount = m.amount + train.cost + mount.cost
            else
                m.parts[#m.parts + 1] = { label = "Riding and a mount", amount = GUIDE.riding40, note = "guide price", counted = true, short = "riding and a mount" }
                m.amount = m.amount + GUIDE.riding40
                m.about = true
            end
        end
        out[#out + 1] = m
    end
    if wantDual then
        out[#out + 1] = { key = "dualSpec", name = "Dual spec", level = DUAL_SPEC.level, amount = DUAL_SPEC.cost, order = 1 }
    end
    if riding < 150 then
        local m = { key = "lvl60", name = "Level 60", level = 60, amount = 0, parts = {} }
        trainingAt(60, m)
        local train, mount = rankAt(60), ns.db.epicMountPrice
        if train then
            m.parts[#m.parts + 1] = { label = "Riding (" .. train.name .. ")", amount = train.cost, note = "", counted = true, short = "riding" }
            m.amount = m.amount + train.cost
            if mount then
                m.parts[#m.parts + 1] = { label = "A fast mount (" .. (mount.name or "cheapest") .. ")", amount = mount.cost, note = "", counted = true, short = "a fast mount" }
                m.amount = m.amount + mount.cost
            end
        else
            m.parts[#m.parts + 1] = { label = "Riding and a fast mount", amount = GUIDE.riding60, note = "guide price", counted = true, short = "riding and a fast mount" }
            m.amount = m.amount + GUIDE.riding60
            m.about = true
        end
        out[#out + 1] = m
    end
    local g = ns.char and ns.char.goal
    if type(g) == "table" and g.amount then
        out[#out + 1] = { key = "own", name = g.name or "Your goal", amount = g.amount, own = true }
    end
    table.sort(out, function(a, b)
        if (a.level or 99) ~= (b.level or 99) then return (a.level or 99) < (b.level or 99) end
        return (a.order or 0) < (b.order or 0)
    end)
    return out
end
-- Save for dual spec? Per character; yes unless you turned it off.
function GO.WantDualSpec() return not (ns.char and ns.char.dualSpecGoal == false) end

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
    if not (g and g.amount and ns.char) then return end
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

ns:Command("goal", "<gold> <name> set a savings goal (e.g. /ca goal 90 Mount), 'none' to turn off, empty for default", function(arg)
    arg = strtrim(arg or "")
    if arg == "" then ns.char.goal = nil ns:Print("savings goal back to the default.") return end
    if arg:lower() == "none" then ns.char.goal = false ns:Print("savings goal turned off.") return end
    local gold, name = arg:match("^(%d+%.?%d*)%s*(.*)$")
    if not gold then ns:Print("usage: /ca goal 90 Riding and mount") return end
    ns.char.goal = { name = (name ~= "" and name or "Savings goal"), amount = math.floor(tonumber(gold) * 10000) }
    ns.char.goalCelebrated = nil
    ns:Print("savings goal: " .. ns.char.goal.name .. ", " .. ns.Money(ns.char.goal.amount) .. ".")
end)
