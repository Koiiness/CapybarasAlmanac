-- Prices: market value per item.
--   1. TradeSkillMaster or Auctionator, when loaded.
--   2. Otherwise this addon's own data: a full AH scan runs automatically each
--      time you open the auction house (the server allows one per 15 minutes),
--      and anything you browse is recorded too. Each item keeps one price per
--      day for 14 days; the market value is the median of those days, so one
--      odd listing doesn't swing it. A big move in the newest day's price
--      (under half or over double the median) is the market moving: that
--      price is used instead.
local ADDON, ns = ...
local C = ns.C
local P = {}
ns.Prices = P

local DAY = 86400
local KEEP_DAYS = 14
local SCAN_COOLDOWN = 15 * 60 + 5
local AUTO_SCAN_EVERY = 12 * 3600
local STALE = 3 * DAY

local function today() return math.floor(time() / DAY) end

local function median(t)
    local v = {}
    for _, p in pairs(t) do v[#v + 1] = p end
    if #v == 0 then return end
    table.sort(v)
    local mid = math.floor((#v + 1) / 2)
    if #v % 2 == 1 then return v[mid] end
    return (v[mid] + v[mid + 1]) / 2
end

-- The median of each item's daily prices, worked out once and kept until a
-- price is recorded for that item (false: no price to take a median of).
local medianCache = {}

-- The market value from the daily prices: their median, unless the newest
-- day's price is under half or over double it. The auction house is a live
-- market, and a crash or spike you just scanned is news, not noise (in game,
-- 2026-12-05: Pattern: Green Silk Armor fell from ~63s to ~8s in a day and
-- the Almanac still said 63s). Only a full scan's price counts as the
-- market moving (fd: the day of the last full scan, fs: its price): browsing
-- keeps the lowest listing seen, and one misprice isn't the market.
local function marketOf(h, fd, fs)
    local value = median(h)
    if not value then return end
    local newest
    for day in pairs(h) do if not newest or day > newest then newest = day end end
    local last = newest and fd == newest and fs
    if last and (last < value / 2 or last > value * 2) then return last end
    return value
end
P.MarketOf = marketOf   -- (for tests)

-- Returns copper per unit, source name, age in seconds (own data only).
function P.Market(itemID)
    if not itemID then return end
    if TSM_API and TSM_API.GetCustomPriceValue then
        local ok, v = pcall(TSM_API.GetCustomPriceValue, "dbmarket", "i:" .. itemID)
        if ok and v and v > 0 then return v, "TSM" end
    end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, v = pcall(api.GetAuctionPriceByItemID, ADDON, itemID)
        if ok and v and v > 0 then return v, "Auctionator" end
    end
    local rec = ns.db and ns.db.prices[itemID]
    if rec then
        local age = time() - (rec.t or 0)
        local value = medianCache[itemID]
        if value == nil then
            value = (rec.h and marketOf(rec.h, rec.fd, rec.fs)) or rec.p
            medianCache[itemID] = value or false
        end
        if value == false then value = nil end
        return value, (age > STALE) and "old scan" or "scan", age
    end
end

-- What you'd likely get selling one: the market value, but with only a few
-- days or listings seen, the lowest day's price (one high listing on a quiet
-- day shouldn't promise a profit).
function P.SellPrice(itemID)
    local value, src, age = P.Market(itemID)
    if not value then return end
    local rec = ns.db and ns.db.prices[itemID]
    if rec and rec.h and (src == "scan" or src == "old scan") then
        local days, low = 0, nil
        for _, p in pairs(rec.h) do days = days + 1 if not low or p < low then low = p end end
        if (days < 3 or (rec.n or 0) < 3) and low then value = math.min(value, low, rec.p or low) end
    end
    return value, src, age
end

-- How sure we are something sells on the auction house: auctions up in the
-- last full scan and how many days we've seen it listed. Nil when prices
-- come from TSM or Auctionator (they don't say).
function P.Demand(itemID)
    local rec = ns.db and ns.db.prices[itemID]
    if not rec then return end
    local days = 0
    for _ in pairs(rec.h or {}) do days = days + 1 end
    return rec.n, days
end

function P.Vendor(itemID)
    return select(11, C.GetItemInfo(itemID)) or 0
end

----------------------------------------------------------------------
-- Recipe items (patterns, plans, formulas...) by name, so a craftable
-- upgrade can show what its pattern costs on the AH.
----------------------------------------------------------------------
local RECIPE_PREFIXES = { "Pattern: ", "Plans: ", "Formula: ", "Recipe: ", "Schematic: ", "Manual: ", "Design: ", "Technique: " }

function P.NoteRecipeItem(name, itemID)
    for _, pre in ipairs(RECIPE_PREFIXES) do
        if name:sub(1, #pre) == pre then
            ns.db.recipeItems = ns.db.recipeItems or {}
            ns.db.recipeItems[name:sub(#pre + 1):lower()] = itemID
            return
        end
    end
end

-- Priced items whose name has been looked at for a recipe pattern. Each is
-- looked at once per session (only recipe items, known at once by their item
-- class, need their name); a pattern whose name hadn't loaded is tried again.
local swept = {}
local function sweepNames()
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for itemID in pairs(ns.db.prices) do
        if not swept[itemID] then
            local classID = instant and select(6, instant(itemID))
            if classID ~= nil and classID ~= 9 then
                swept[itemID] = true
            else
                local n = C.GetItemInfo(itemID)
                if n then swept[itemID] = true P.NoteRecipeItem(n, itemID) end
            end
        end
    end
end
-- Returns the pattern's itemID and market price (either may be nil).
function P.PatternFor(recipeName)
    if not recipeName then return end
    local map = ns.db.recipeItems or {}
    local id = map[recipeName:lower()]
    if not id and GetTime() - (P.lastNameSweep or -999) > 60 then
        -- Fall back to names of priced items already loaded (at most once a
        -- minute, and only items not looked at yet).
        P.lastNameSweep = GetTime()
        sweepNames()
        id = (ns.db.recipeItems or {})[recipeName:lower()]
    end
    if not id then return end
    return id, P.Market(id)
end

function P.SourceName()
    if TSM_API then return "TradeSkillMaster" end
    if Auctionator and Auctionator.API then return "Auctionator" end
    return "Capybaras' Almanac scans"
end

----------------------------------------------------------------------
-- Recording
----------------------------------------------------------------------
-- How many prices changed since PRICES_CHANGED last fired. Closing the
-- auction house without anything new recorded tells nobody.
local changedSince = 0
local function pricesChanged()
    if changedSince == 0 then return end
    changedSince = 0
    ns:Fire("PRICES_CHANGED")
end

-- Sets today's price for an item. `replace` is used by full scans (the
-- whole market at once); browsing only ever lowers today's price.
local function record(itemID, unitPrice, replace, listings)
    if not itemID or not unitPrice or unitPrice <= 0 then return end
    local prices = ns.db.prices
    local rec = prices[itemID]
    -- (A price seen again unchanged still counts when the old one had gone
    -- stale: its "old scan" becomes a fresh one.)
    local changed = not rec or rec.p ~= nil or time() - (rec.t or 0) > STALE
    if not rec then rec = {} prices[itemID] = rec end
    rec.h = rec.h or {}
    local d = today()
    if replace or not rec.h[d] or unitPrice < rec.h[d] then
        if rec.h[d] ~= unitPrice then changed = true end
        rec.h[d] = unitPrice
    end
    rec.p, rec.t = nil, time()
    -- (A full scan's price for today: the one a big move is judged by.)
    if replace then rec.fd, rec.fs = d, unitPrice end
    -- How many auctions were up in the last full scan: a sign of whether it sells.
    if listings then
        if rec.n ~= listings then changed = true end
        rec.n = listings
    end
    for day in pairs(rec.h) do
        if day < d - KEEP_DAYS then rec.h[day] = nil changed = true end
    end
    medianCache[itemID] = nil
    if changed then changedSince = changedSince + 1 end
end

-- Browsing shows many items at once: keep only the ones that matter to you
-- (the same rule as full scans). Searching one item keeps it: you asked.
ns:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", function()
    if not (C_AuctionHouse and C_AuctionHouse.GetBrowseResults) then return end
    for _, r in ipairs(C_AuctionHouse.GetBrowseResults() or {}) do
        if r.itemKey and r.minPrice and P.WorthKeeping(r.itemKey.itemID) then record(r.itemKey.itemID, r.minPrice) end
    end
end)

ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(_, itemID)
    local info = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, 1)
    if info and info.unitPrice then record(itemID, info.unitPrice) end
end)

ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(_, itemKey)
    if not itemKey then return end
    local info = C_AuctionHouse.GetItemSearchResultInfo(itemKey, 1)
    if info and info.buyoutAmount then record(itemKey.itemID, info.buyoutAmount) end
end)

-- Old-style AH list (fallback for clients without C_AuctionHouse).
ns:On("AUCTION_ITEM_LIST_UPDATE", function()
    if not (GetNumAuctionItems and GetAuctionItemInfo) then return end
    for i = 1, GetNumAuctionItems("list") do
        local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = GetAuctionItemInfo("list", i)
        if itemID and buyout and buyout > 0 and count and count > 0 then record(itemID, buyout / count) end
    end
end)

----------------------------------------------------------------------
-- Full scan
----------------------------------------------------------------------
local scanning = false
local ahVisit = 0   -- counts auction house closes (a scan stops if it closes)
local scanButton

function P.ScanCooldown()
    local last = ns.db.lastFullScan or 0
    return math.max(0, SCAN_COOLDOWN - (time() - last))
end

local function updateButton()
    if not scanButton then return end
    local cd = P.ScanCooldown()
    if scanning then
        scanButton:SetText("Scanning...") scanButton:Disable()
    elseif cd > 0 then
        scanButton:SetText(string.format("Next scan %d:%02d", math.floor(cd / 60), cd % 60)) scanButton:Disable()
    else
        scanButton:SetText("Scan prices now") scanButton:Enable()
    end
end

function P.StartScan(auto)
    if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
        if not auto then ns:Print("full scans aren't available on this client. Browsing the AH still records prices.") end
        return
    end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        if not auto then ns:Print("open the auction house first.") end
        return
    end
    if scanning then return end
    local cd = P.ScanCooldown()
    if cd > 0 then
        if not auto then ns:Print(string.format("the server allows one full scan every 15 minutes. Try again in %d:%02d.", math.floor(cd / 60), cd % 60)) end
        return
    end
    local ok = pcall(C_AuctionHouse.ReplicateItems)
    if not ok then
        if auto then ns:Print("couldn't start the automatic scan. Click 'Scan prices now' on the auction house window.") end
        return
    end
    scanning = true
    ns.db.lastFullScan = time()
    updateButton()
    if not auto then ns:Print("scanning auction prices. This takes a few seconds; keep the auction house open.") end
    -- Give up if the server never answers.
    C_Timer.After(60, function() if scanning then scanning = false updateButton() end end)
end

----------------------------------------------------------------------
-- Which auctions are worth keeping. The server sends every auction in a
-- full scan; only items that matter to you are stored.
----------------------------------------------------------------------
-- Recipe item subclass -> profession.
local RECIPE_PROF = ns.Data.RecipeProf

local function instant(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f then return end
    local _, _, _, equipLoc, _, classID, subclassID = f(itemID)
    return equipLoc, classID, subclassID
end

-- Items you own, craft or use, on any of your characters.
function P.RelevantSet()
    local set, names = {}, {}
    for _, char in pairs(ns.db.chars) do
        for _, where in ipairs({ "bags", "bank" }) do
            for _, it in ipairs(char[where] or {}) do if it.id then set[it.id] = true end end
        end
        for id in pairs(char.reagents or {}) do set[id] = true end
        for _, rec in pairs(char.recipes or {}) do
            for name, r in pairs(rec.list or {}) do
                if r.item then set[r.item] = true end
                for _, m in ipairs(ns.Professions and ns.Professions.Mats(r) or r.mats or {}) do set[m.id] = true end
                if r.learned == false then names[name:lower()] = true end
            end
        end
    end
    for _, row in ipairs(ns.Data.Disenchant) do
        set[row[4][1]], set[row[5][1]] = true, true
        if row[6] then set[row[6]] = true end
    end
    set[ns.Data.NexusCrystal] = true
    -- Gathered materials, for the money plan.
    for _, list in pairs(ns.Data.Gathering or {}) do
        for _, g in ipairs(list) do set[g[1]] = true end
    end
    local fills = {}
    for _, tier in pairs(ns.Crates and ns.Crates.Fills or {}) do
        for _, list in pairs(tier) do for _, f in ipairs(list) do fills[f[1]] = true end end
    end
    return set, names, fills
end

-- itemID, auction name, usable-by-you flag, required level.
local function relevant(ctx, itemID, name, usable, reqLevel, quality)
    if ctx.set[itemID] then return true end
    if name then
        if ctx.fills[name] or name:find("^Waylaid Crate") then return true end
    end
    local equipLoc, classID, subclassID = instant(itemID)
    if (classID == 2 or classID == 4) and equipLoc and ns.Data.EquipSlots[equipLoc] then
        -- Gear you can wear, near your level, green or better.
        local lvl = ctx.level
        return usable and (quality or 0) >= 2 and (reqLevel or 0) <= lvl + 5 and (reqLevel or 0) >= lvl - 12
    end
    if classID == 9 then
        local prof = RECIPE_PROF[subclassID]
        if prof and ctx.profs[prof] then
            -- Patterns for recipes you haven't learned.
            local short = name and name:match("^[^:]+: (.+)$")
            return short == nil or ctx.names[short:lower()] == true
        end
    end
    return false
end

local function scanContext()
    local set, names, fills = P.RelevantSet()
    local profs = {}
    for _, char in pairs(ns.db.chars) do
        for _, p in ipairs(char.professions or {}) do profs[p.name] = true end
    end
    return { set = set, names = names, fills = fills, profs = profs, level = UnitLevel("player") }
end

-- For browsing: worth keeping a price for? (Built once per AH visit.)
local browseCtx
ns:On("AUCTION_HOUSE_SHOW", function() browseCtx = nil end)
function P.WorthKeeping(itemID)
    if not itemID then return false end
    if ns.db.prices[itemID] then return true end   -- already tracked
    browseCtx = browseCtx or scanContext()
    local name, _, quality, _, reqLevel = C.GetItemInfo(itemID)
    if not name then return browseCtx.set[itemID] == true end
    return relevant(browseCtx, itemID, name, true, reqLevel, quality)
end

-- The scan's results are read a slice at a time (a few thousand auctions
-- per frame), so the game doesn't freeze.
local SLICE = 2000
local function finishScan(byItem, n)
    local items = 0
    for itemID, list in pairs(byItem) do
        table.sort(list, function(a, b) return a[1] < b[1] end)
        local total = 0
        for _, e in ipairs(list) do total = total + e[2] end
        local target, seen, price = math.max(1, total * 0.15), 0, list[1][1]
        for _, e in ipairs(list) do
            seen = seen + e[2]
            price = e[1]
            if seen >= target then break end
        end
        record(itemID, price, true, #list)
        items = items + 1
    end
    ns:Print(string.format("price scan done: read %d auctions, kept prices for %d items that matter to you.", n, items))
    updateButton()
    pricesChanged()
end
ns:On("REPLICATE_ITEM_LIST_UPDATE", function()
    if not scanning then return end
    scanning = false
    local ctx = scanContext()
    -- Per item, take a low-but-not-lowest price: the price at the cheapest
    -- 15% of listed units. This ignores a single underpriced auction.
    local byItem = {}
    local n = C_AuctionHouse.GetNumReplicateItems()
    local i = 0
    local visit = ahVisit
    local function slice()
        -- The auction house closed partway: don't save half a market.
        if visit ~= ahVisit then
            ns.db.lastFullScan = nil
            updateButton()
            return
        end
        local stop = math.min(n, i + SLICE)
        while i < stop do
            local name, _, count, quality, usable, level, _, _, _, buyout, _, _, _, _, _, _, itemID = C_AuctionHouse.GetReplicateItemInfo(i)
            local keep = itemID and (byItem[itemID] or relevant(ctx, itemID, name, usable, level, quality))
            if keep and name then P.NoteRecipeItem(name, itemID) end
            if keep and buyout and buyout > 0 and count and count > 0 then
                local list = byItem[itemID]
                if not list then list = {} byItem[itemID] = list end
                list[#list + 1] = { buyout / count, count }
            end
            i = i + 1
        end
        if i < n then C_Timer.After(0, slice) else finishScan(byItem, n) end
    end
    slice()
end)

local function ensureButton()
    if scanButton or not AuctionHouseFrame then return end
    scanButton = CreateFrame("Button", nil, AuctionHouseFrame, "UIPanelButtonTemplate")
    scanButton:SetSize(150, 22)
    scanButton:SetPoint("TOPRIGHT", AuctionHouseFrame, "TOPRIGHT", -30, -1)
    scanButton:SetScript("OnClick", function() P.StartScan(false) end)
    scanButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Capybaras' Almanac price scan")
        GameTooltip:AddLine("Reads every auction so bag advice knows what items sell for. The server allows one scan every 15 minutes.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    scanButton:SetScript("OnLeave", GameTooltip_Hide)
    -- Keep the countdown current while the AH is open.
    local elapsed = 0
    scanButton:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 1 then elapsed = 0 updateButton() end
    end)
end

-- Version 2 stores only relevant items; drop the old full-market data once.
ns:Listen("READY", function()
    if (ns.db.pricesVersion or 1) < 2 then
        wipe(medianCache)
        ns.db.prices = {}
        ns.db.recipeItems = {}
        ns.db.lastFullScan = nil
        ns.db.pricesVersion = 2
    end
end)

ns:On("AUCTION_HOUSE_SHOW", function()
    C_Timer.After(0.5, function()
        ensureButton()
        updateButton()
        -- TSM and Auctionator keep their own prices; one scan per 15 min is all the server allows.
        local auctionator = Auctionator and Auctionator.API and Auctionator.API.v1
        -- Automatic scans at most twice a day: prices are for patterns, and
        -- a day-old price is fine.
        local recent = (time() - (ns.db.lastFullScan or 0)) < AUTO_SCAN_EVERY
        if ns.db.settings.autoScan and not TSM_API and not auctionator and not recent then P.StartScan(true) end
    end)
end)
ns:On("AUCTION_HOUSE_CLOSED", function()
    scanning = false
    ahVisit = ahVisit + 1
    pricesChanged()   -- (what you browsed, if anything new)
end)

ns:Command("scan", "full AH price scan now (stand at the auctioneer)", function() P.StartScan(false) end)

ns:Command("autoscan", "toggle the automatic price scan when you open the AH", function()
    ns.db.settings.autoScan = not ns.db.settings.autoScan
    ns:Print("automatic AH scan " .. (ns.db.settings.autoScan and "on" or "off"))
end)

ns:Command("price", "<item link or ID> show vendor, AH and disenchant value", function(arg)
    local id = C.ItemID(arg) or tonumber(arg)
    if not id then ns:Print("shift-click an item into the command, e.g. /ca price [item]") return end
    local adv = ns.Disposition and ns.Disposition.Evaluate({ id = id, link = select(2, C.GetItemInfo(id)), count = 1 })
    if not adv then ns:Print("item info not loaded yet; try again in a second.") return end
    ns:Print(ns.Disposition.Describe(adv))
    for _, line in ipairs(ns.Disposition.OddsLines(adv)) do print("    " .. line) end
end)

-- Prices for items not seen on the AH for 30 days are dropped at login.
-- And at most MAX_PRICES items are kept: what matters stays (anything in
-- your characters' bags and banks, reagents, recipes and their patterns,
-- gear near your characters' levels); beyond the limit, the prices seen
-- longest ago go first.
P.MAX_PRICES = 1500
function P.Prune(max)
    max = max or P.MAX_PRICES
    local prices = ns.db.prices or {}
    local n = 0
    for id, rec in pairs(prices) do
        if type(id) ~= "number" or type(rec) ~= "table" then prices[id] = nil else n = n + 1 end
    end
    if n <= max then return 0 end
    local set = P.RelevantSet()
    for _, id in pairs(ns.db.recipeItems or {}) do if type(id) == "number" then set[id] = true end end
    -- Your characters' levels: gear for them stays.
    local lo, hi = UnitLevel("player"), UnitLevel("player")
    for _, c in pairs(ns.db.chars or {}) do
        if type(c) == "table" and tonumber(c.level) then lo, hi = math.min(lo, c.level), math.max(hi, c.level) end
    end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local drop = {}
    for id, rec in pairs(prices) do
        local keep = set[id]
        if not keep and instant then
            local classID = select(6, instant(id))
            if classID == 9 then keep = true
            elseif classID == 2 or classID == 4 then
                local req = ns.Research and ns.Research.ReqLevel and ns.Research.ReqLevel(id)
                keep = req ~= nil and req >= lo - 10 and req <= hi + 8
            end
        end
        if not keep then drop[#drop + 1] = { id = id, t = tonumber(rec.t) or 0 } end
    end
    table.sort(drop, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.id < b.id end)
    local removed = 0
    for _, d in ipairs(drop) do
        if n <= max then break end
        prices[d.id] = nil
        medianCache[d.id] = nil
        n, removed = n - 1, removed + 1
    end
    return removed
end
ns:Listen("READY", function()
    wipe(medianCache)
    local cutoff = time() - 30 * 86400
    for id, rec in pairs(ns.db.prices or {}) do
        if type(rec) ~= "table" or (rec.t or 0) < cutoff then ns.db.prices[id] = nil
        elseif rec.h and next(rec.h) then rec.p = nil end
    end
    pcall(P.Prune)
end)
