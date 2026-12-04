-- Tooltip: adds upgrade info, the best thing to do with the item, every
-- option's value, and disenchant odds to item tooltips.
local _, ns = ...
local C = ns.C

local GRAY = { 0.6, 0.6, 0.6 }
local PATTERN_NEW = { 0.3, 1, 0.3 }   -- a pattern one of your characters hasn't learned

local function bagItemFor(link)
    for _, item in ipairs(ns.char and ns.char.bags or {}) do
        if item.link == link then return item end
    end
end

local adviceCache = {}
for _, msg in ipairs({ "BAGS_CHANGED", "GEAR_CHANGED", "PRICES_CHANGED", "KEEP_CHANGED", "PROFESSIONS_CHANGED",
                       "RECIPES_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "SETTINGS_CHANGED", "SPELLBOOK_CHANGED" }) do
    ns:Listen(msg, function() wipe(adviceCache) end)
end
ns:On("QUEST_TURNED_IN", function() wipe(adviceCache) end)

local function money(v) return v and ns.Money(v) or "|cff808080-|r" end
local UP = "|TInterface\\Buttons\\Arrow-Up-Up:14:14:0:2:32:32:0:32:0:32:90:230:90|t"

-- Recipe items, by the first word of their name ("Pattern: Enchanter's Cowl").
local RECIPE_PREFIX = { Pattern = true, Plans = true, Recipe = true, Formula = true, Schematic = true, Manual = true, Design = true }

-- The recipe a tooltip is for, when WoW handed back the item it makes:
-- from the tooltip's own data (its item ID), the vendor's list (by name), or
-- the name itself (works once the game has the item cached).
local function recipeLinkFor(title, data, madeLink)
    local id = data and data.id
    if id and id ~= C.ItemID(madeLink) then
        local _, l, _, _, _, _, _, _, _, _, _, classID = C.GetItemInfo(id)
        if l and classID == 9 then return l end
    end
    if MerchantFrame and MerchantFrame:IsShown() and GetMerchantNumItems and GetMerchantItemLink then
        for i = 1, GetMerchantNumItems() do
            local l = GetMerchantItemLink(i)
            if l and l:find("[" .. title .. "]", 1, true) then return l end
        end
    end
    local _, l = C.GetItemInfo(title)
    return l
end

local function addLines(tooltip, data)
    if not (ns.db and ns.db.settings.tooltip and ns.char) then return end
    if InCombatLockdown() then return end  -- Forever restricts some data in combat
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local _, link = tooltip:GetItem()
    if not link or type(link) ~= "string" then return end
    -- A recipe's tooltip also shows the item it makes, and WoW hands back
    -- that item's link (its advice stays: how it compares with what you
    -- wear). The recipe itself is the tooltip's first line: add whether your
    -- other characters know it (patternLine, below).
    local patternLine, patternColor
    local first = tooltip.GetName and _G[(tooltip:GetName() or "") .. "TextLeft1"]
    local title = first and first.GetText and first:GetText()
    if ns.db.settings.altRecipes ~= false and type(title) == "string" and RECIPE_PREFIX[title:match("^(%a+): ") or ""] then
        local name = C.GetItemInfo(link)
        local recipeLink = name and name ~= title and recipeLinkFor(title, data, link)
        local recipeSub, recipeBind
        if recipeLink then recipeSub, recipeBind = select(13, C.GetItemInfo(recipeLink)) end
        if recipeLink then
            local ra = ns.Disposition.Evaluate({ id = C.ItemID(recipeLink), link = recipeLink, count = 1, notOwned = true,
                bound = recipeBind == 1 or nil, atVendor = (tooltip == GameTooltip and MerchantFrame and MerchantFrame:IsShown()) or nil })
            -- Green: someone of yours can learn it. Gray: they already know it.
            if ra and ra.altPattern then
                patternLine, patternColor = ra.reason:gsub("^%l", string.upper), PATTERN_NEW
            else
                local who = ns.Disposition.PatternKnownBy and ns.Disposition.PatternKnownBy(title, recipeSub)
                if who then patternLine, patternColor = who .. " already knows this recipe", GRAY end
            end
        end
        -- (Developer builds: what the last recipe tooltip saw, to check in game.)
        if ns.dev then
            ns.db.diag = ns.db.diag or {}
            ns.db.diag.recipeTip = { t = date("%H:%M:%S"), title = title, link = link, dataID = data and data.id or nil,
                                     recipe = recipeLink or nil, line = patternLine or nil }
        end
    end

    -- (Not in your bags: loot, vendor or auction. It may bind when you get it.)
    local item = bagItemFor(link) or { id = C.ItemID(link), link = link, count = 1, notOwned = true,
                                       atVendor = (tooltip == GameTooltip and MerchantFrame and MerchantFrame:IsShown()) or nil }
    -- Tooltips redraw many times a second while shown: reuse the advice
    -- until something it depends on changes.
    local key = link .. "#" .. (item.count or 1) .. (item.atVendor and "v" or "")
    local a = adviceCache[key]
    if a == nil then
        a = ns.Disposition.Evaluate(item) or false
        if a then adviceCache[key] = a end
    end
    if not a then return end
    local DS = ns.Disposition
    local detail = IsShiftKeyDown()
    local NAME = "|cff7fd4ffAlmanac:|r "

    -- Three short lines: what it is for you, the one thing to do with it,
    -- and how to see more. WoW's own comparison already lists the stat
    -- changes, so they're only shown (with prices and odds) while you hold Shift.
    tooltip:AddLine(" ")
    if patternLine then tooltip:AddLine(NAME .. patternLine, patternColor[1], patternColor[2], patternColor[3], true) end
    local cmp = a.cmp
    local level = UnitLevel("player")
    local req = select(5, C.GetItemInfo(link)) or 0
    local have = bagItemFor(link) ~= nil or (ns.Research.Owned and ns.Research.Owned(C.ItemID(link)))
    -- The one upgrade rule (Gear.IsUpgrade): an item you don't have is judged
    -- as worth chasing (not your armor type: never), like the Gear page.
    local isUpgrade = ns.Gear.IsUpgrade(cmp, not have)
    if cmp and cmp.unusable then
        tooltip:AddLine(NAME .. "you can't use it (" .. (cmp.note or "?") .. ")", 1, 0.45, 0.45, true)
    elseif cmp and cmp.slot and cmp.note ~= "equipped" then
        local d = cmp.delta
        local slot = (ns.Gear.SlotLabel(cmp.slot, link) or "gear"):lower()
        if isUpgrade then
            local size = ns.Gear.SizeWord(cmp)
            -- (WoW's own red "Requires Level" line already says when.)
            tooltip:AddLine(NAME .. UP .. " " .. (size and (size .. " upgrade") or "Upgrade") .. " for your " .. slot, 0.3, 1, 0.3)
        elseif cmp.offType and d > ns.Gear.UPGRADE_MIN then
            tooltip:AddLine(NAME .. "Not your armor type", 0.75, 0.75, 0.75)
        elseif d < -0.5 then
            tooltip:AddLine(NAME .. "Worse than your " .. slot, 1, 0.45, 0.45)
        else
            tooltip:AddLine(NAME .. "About the same as your " .. slot, 0.75, 0.75, 0.75)
        end
        if cmp.note and not cmp.note:find("^requires level") then tooltip:AddLine(cmp.note, GRAY[1], GRAY[2], GRAY[3], true) end
    end

    -- The one thing to do with it, and what it gets you.
    local first = not (cmp and cmp.slot and cmp.note ~= "equipped" and not cmp.unusable)
    local action
    if isUpgrade and not have then
        -- Where to get it: the Gear page's own pick for this item (read
        -- from the last research; a tooltip never starts it).
        local where = ns.Research.WhereFor and ns.Research.WhereFor(C.ItemID(link))
        action = "Get it" .. (where and (" from " .. where) or "")
    elseif isUpgrade then
        action = req > level and ("Keep it for level " .. req) or "Equip it"
    elseif a.action == "VENDOR" then action = "Sell to a vendor" .. (a.vendor > 0 and (" " .. ns.Money(a.vendor)) or "")
    elseif a.action == "AH" then action = "Sell on the auction house" .. (a.ah and (" ~" .. ns.Money(a.ah)) or "")
    elseif a.action == "DE" then action = "Disenchant" .. (a.de and (" (~" .. ns.Money(a.de) .. " in materials)") or "")
    elseif a.mailTo or a.mailGear or a.altPattern then action = (a.reason:gsub("^%l", string.upper))
    elseif a.reason and a.reason:find("bag") and a.reason:find("equip it") then
        action = "Equip it: " .. a.reason:gsub(": equip it.*$", "")   -- a bigger bag
    else action = a.kept and "Keep it (on your keep list)" or ("Keep it" .. ((a.reason and a.reason ~= "") and (", " .. a.reason) or "")) end
    if a.count > 1 and not isUpgrade then
        action = (a.action == "KEEP") and (action .. " (all " .. a.count .. ")") or (action .. " for the stack of " .. a.count)
    end
    tooltip:AddLine((first and NAME or "") .. "Best: " .. action, 1, 1, 1, true)

    local hasMore = a.vendor > 0 or a.market or a.de or isUpgrade
    if detail and hasMore then
        if cmp and cmp.slot and cmp.note ~= "equipped" and not cmp.unusable then
            local why = ns.Gear.Why(link, cmp, 5)
            if why then tooltip:AddLine("  Stat changes for your spec: " .. why, 0.85, 0.85, 0.85, true) end
        end
        if a.reason and a.reason ~= "" and a.action ~= "KEEP" then tooltip:AddLine("  Why: " .. a.reason, 0.85, 0.85, 0.85, true) end
        tooltip:AddDoubleLine("  Sell to vendor", money(a.vendor), 0.85, 0.85, 0.85, 1, 1, 1)
        local ahText = a.ah and ("~" .. ns.Money(a.ah) .. " after AH fee") or ((a.market or item.bound) and "soulbound" or "no price yet")
        tooltip:AddDoubleLine("  Auction house" .. (a.ahSource and (" (" .. a.ahSource .. ")") or ""), ahText, 0.85, 0.85, 0.85, 1, 1, 1)
        if a.de then
            local who = a.canDE and "" or ns.Disposition.NeedsText(a)
            tooltip:AddDoubleLine("  Disenchant" .. who, "~" .. ns.Money(a.de) .. (a.dePartial and " (partial)" or ""),
                0.85, 0.85, 0.85, 1, 1, 1)
        end
        local odds = DS.OddsLines(a)
        if #odds > 0 then
            tooltip:AddLine("  Disenchants into:", 0.85, 0.85, 0.85)
            for _, l in ipairs(odds) do tooltip:AddLine("    " .. l, 0.85, 0.85, 0.85) end
        end
    elseif hasMore then
        tooltip:AddLine("Hold Shift for the details", GRAY[1], GRAY[2], GRAY[3])
    end
    tooltip:Show()
end

-- Shift pressed or released over an item: redraw so the details appear.
ns:On("MODIFIER_STATE_CHANGED", function(_, key)
    if not (key == "LSHIFT" or key == "RSHIFT") then return end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tip and tip:IsShown() and tip.GetItem and tip:GetItem() and tip.RefreshData then pcall(tip.RefreshData, tip) end
    end
end)

ns:Listen("READY", function()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
            pcall(addLines, tooltip, data)
        end)
    else
        for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
            tip:HookScript("OnTooltipSetItem", function(self) pcall(addLines, self) end)
        end
    end
end)
