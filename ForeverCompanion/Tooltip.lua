-- Tooltip: adds upgrade info, the best thing to do with the item, every
-- option's value, and disenchant odds to item tooltips.
local _, ns = ...
local C = ns.C

local ACCENT = { 0.5, 0.83, 1 }
local GRAY = { 0.6, 0.6, 0.6 }

local function bagItemFor(link)
    for _, item in ipairs(ns.char and ns.char.bags or {}) do
        if item.link == link then return item end
    end
end

local adviceCache = {}
for _, msg in ipairs({ "BAGS_CHANGED", "GEAR_CHANGED", "PRICES_CHANGED", "KEEP_CHANGED", "PROFESSIONS_CHANGED" }) do
    ns:Listen(msg, function() wipe(adviceCache) end)
end

local function money(v) return v and ns.Money(v) or "|cff808080-|r" end

local function addLines(tooltip)
    if not (ns.db and ns.db.settings.tooltip and ns.char) then return end
    if InCombatLockdown() then return end  -- Forever restricts some data in combat
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    local _, link = tooltip:GetItem()
    if not link or type(link) ~= "string" then return end

    local item = bagItemFor(link) or { id = C.ItemID(link), link = link, count = 1 }
    -- Tooltips redraw many times a second while shown: reuse the advice
    -- until something it depends on changes.
    local key = link .. "#" .. (item.count or 1)
    local a = adviceCache[key]
    if a == nil then
        a = ns.Disposition.Evaluate(item) or false
        if a then adviceCache[key] = a end
    end
    if not a then return end
    local DS = ns.Disposition
    local detail = IsShiftKeyDown()
    local NAME = "|cff7fd4ffCompanion:|r "

    -- Three lines: what it is for you, the best thing to do with it, and
    -- how to see more. Prices and disenchant odds while you hold Shift.
    tooltip:AddLine(" ")
    local cmp = a.cmp
    if cmp and cmp.unusable then
        tooltip:AddLine(NAME .. "you can't use it (" .. (cmp.note or "?") .. ")", 1, 0.45, 0.45, true)
    elseif cmp and cmp.slot and cmp.note ~= "equipped" then
        local d = cmp.delta
        local slot = (ns.Data.SlotNames[cmp.slot] or "gear"):lower()
        local text, r, g, b
        if d > 0.5 then
            local size = ns.Gear.SizeWord(cmp)
            text, r, g, b = (size and (size .. " upgrade") or "Upgrade") .. " for your " .. slot, 0.3, 1, 0.3
        elseif d < -0.5 then
            text, r, g, b = "Worse than your " .. slot, 1, 0.45, 0.45
        else
            text, r, g, b = "About the same as your " .. slot, 0.75, 0.75, 0.75
        end
        local why = ns.Gear.Why(link, cmp, 3)
        tooltip:AddLine(NAME .. text .. (why and (": " .. why) or ""), r, g, b, true)
        if cmp.note then tooltip:AddLine(cmp.note, GRAY[1], GRAY[2], GRAY[3], true) end
    end

    -- Best use, with what it gets you and why.
    local value = (a.action == "VENDOR" and a.vendor > 0 and ns.Money(a.vendor))
        or (a.action == "AH" and a.ah and ("~" .. ns.Money(a.ah)))
        or (a.action == "DE" and a.de and ("~" .. ns.Money(a.de) .. " in materials")) or nil
    local count = a.count > 1 and (" (stack of " .. a.count .. ")") or ""
    local reason = a.kept and "on your keep list" or a.reason
    local line = (cmp and cmp.slot and cmp.note ~= "equipped" and "" or NAME) .. "Best use: " .. DS.Labels[a.action]
        .. (value and (" " .. value) or "") .. count .. (reason and reason ~= "" and ("  |cff9a9a9a" .. reason .. "|r") or "")
    tooltip:AddLine(line, 1, 1, 1, true)

    local hasMore = a.vendor > 0 or a.market or a.de
    if detail and hasMore then
        tooltip:AddDoubleLine("  Sell to vendor", money(a.vendor), 0.85, 0.85, 0.85, 1, 1, 1)
        local ahText = a.ah and ("~" .. ns.Money(a.ah) .. " after AH fee") or (a.market and "soulbound" or "no price yet")
        tooltip:AddDoubleLine("  Auction house" .. (a.ahSource and (" (" .. a.ahSource .. ")") or ""), ahText, 0.85, 0.85, 0.85, 1, 1, 1)
        if a.de then
            local who = a.canDE and "" or (" (needs " .. a.deSkill .. " Enchanting)")
            tooltip:AddDoubleLine("  Disenchant" .. who, "~" .. ns.Money(a.de) .. (a.dePartial and " (partial)" or ""),
                0.85, 0.85, 0.85, 1, 1, 1)
        end
        local odds = DS.OddsLines(a)
        if #odds > 0 then
            tooltip:AddLine("  Disenchants into:", 0.7, 0.45, 1)
            for _, l in ipairs(odds) do tooltip:AddLine("    " .. l, 0.85, 0.85, 0.85) end
        end
    elseif hasMore then
        tooltip:AddLine("Hold Shift for prices and disenchant odds", GRAY[1], GRAY[2], GRAY[3])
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
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
            pcall(addLines, tooltip)
        end)
    else
        for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
            tip:HookScript("OnTooltipSetItem", function(self) pcall(addLines, self) end)
        end
    end
end)
