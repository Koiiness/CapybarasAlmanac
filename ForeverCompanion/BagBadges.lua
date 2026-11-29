-- BagBadges (experiment): a small corner badge on each item in WoW's bags
-- saying what Forever Companion suggests, so you see it at a glance; the
-- item's tooltip says why.
--   green arrow  an upgrade you can wear
--   coin         sell to a vendor
--   auctioneer   sell on the auction house
--   swirl        disenchant
--   lock         on your keep list
local _, ns = ...
local BB = {}
ns.BagBadges = BB

local ICON = {
    UPGRADE = "Interface\\Buttons\\UI-MicroStream-Green",
    VENDOR = "Interface\\Icons\\INV_Misc_Coin_01",
    AH = "Interface\\Minimap\\Tracking\\Auctioneer",
    DE = "Interface\\Icons\\INV_Enchant_Disenchant",
    KEPT = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK",
}

local advice = {}      -- "bag:slot" -> badge kind
local function key(bag, slot) return bag .. ":" .. slot end

-- What each bag slot gets, from the same advice as the Bags page.
local function compute()
    wipe(advice)
    local upgrades = {}
    for _, u in ipairs(ns.Gear.BagUpgrades()) do
        local req = select(5, ns.C.GetItemInfo(u.link)) or 0
        if req <= UnitLevel("player") then upgrades[u.link] = true end
    end
    for _, item in ipairs(ns.char and ns.char.bags or {}) do
        if item.bag and item.slot then
            local kind
            if item.link and upgrades[item.link] then
                kind = "UPGRADE"
            else
                local ok, a = pcall(ns.Disposition.Evaluate, item)
                if ok and a then
                    if a.kept then kind = "KEPT"
                    elseif a.action == "VENDOR" or a.action == "AH" or a.action == "DE" then kind = a.action end
                end
            end
            if kind then advice[key(item.bag, item.slot)] = kind end
        end
    end
end

local function badge(button)
    if button.fcBadge then return button.fcBadge end
    local t = button:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetSize(14, 14)
    t:SetPoint("TOPLEFT", 2, -2)
    button.fcBadge = t
    return t
end

local function paint(button, bag, slot)
    if not (button and bag and slot) then return end
    local kind = ns.db.settings.bagBadges ~= false and advice[key(bag, slot)] or nil
    local t = button.fcBadge
    if not kind then if t then t:Hide() end return end
    t = badge(button)
    t:SetTexture(ICON[kind])
    -- Item icons have a border to trim; the other badges don't.
    local trim = (kind == "VENDOR" or kind == "DE") and 0.08 or 0
    t:SetTexCoord(trim, 1 - trim, trim, 1 - trim)
    t:Show()
end

-- Every visible bag button: the modern combined bag and separate bags, or
-- classic-style ContainerFrameN windows.
local function eachButton(fn)
    local function fromFrame(cf)
        if not (cf and cf:IsShown()) then return end
        if cf.EnumerateValidItems then
            for _, b in cf:EnumerateValidItems() do
                local bag = b.GetBagID and b:GetBagID() or (b:GetParent() and b:GetParent():GetID())
                fn(b, bag, b:GetID())
            end
        elseif cf.GetName and cf:GetName() then
            local bag = cf:GetID()
            for j = 1, 40 do
                local b = _G[cf:GetName() .. "Item" .. j]
                if b and b:IsShown() then fn(b, bag, b:GetID()) end
            end
        end
    end
    fromFrame(_G.ContainerFrameCombinedBags)
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do fromFrame(_G["ContainerFrame" .. i]) end
end

-- Only worth doing while a bag window is open.
local function bagsOpen()
    if _G.ContainerFrameCombinedBags and _G.ContainerFrameCombinedBags:IsShown() then return true end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then return true end
    end
    return false
end

function BB.Refresh()
    if not ns.char or not bagsOpen() then return end
    local ok = pcall(compute)
    if not ok then return end
    eachButton(paint)
end

local function soon() ns:Debounce("bagbadges", 0.3, BB.Refresh) end
ns:Listen("BAGS_CHANGED", soon)
ns:Listen("KEEP_CHANGED", soon)
ns:Listen("PRICES_CHANGED", soon)
ns:Listen("GEAR_CHANGED", soon)
ns:On("BAG_UPDATE_DELAYED", soon)
ns:On("BAG_OPEN", soon)
ns:On("MERCHANT_SHOW", soon)
-- Re-paint whenever a bag window opens.
ns:Listen("READY", function()
    C_Timer.After(1.5, function()
        local frames = { _G.ContainerFrameCombinedBags }
        for i = 1, (NUM_CONTAINER_FRAMES or 13) do frames[#frames + 1] = _G["ContainerFrame" .. i] end
        for _, f in ipairs(frames) do
            if f and f.HookScript then f:HookScript("OnShow", soon) end
        end
    end)
end)

----------------------------------------------------------------------
-- Character window: a green arrow on gear slots with an upgrade waiting in
-- your bags, and the slot's tooltip says what it is (or the best thing to
-- chase for that slot).
----------------------------------------------------------------------
local SLOT_BUTTONS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet",
                       "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged" }
local slotUpgrade = {}   -- inventory slot -> bag upgrade

local function paintSlots()
    if not (CharacterFrame and CharacterFrame:IsShown()) then return end
    wipe(slotUpgrade)
    local ok, ups = pcall(ns.Gear.BagUpgrades)
    for _, u in ipairs(ok and ups or {}) do
        local req = select(5, ns.C.GetItemInfo(u.link)) or 0
        if u.cmp and u.cmp.slot and req <= UnitLevel("player") and not slotUpgrade[u.cmp.slot] then slotUpgrade[u.cmp.slot] = u end
    end
    for _, n in ipairs(SLOT_BUTTONS) do
        local b = _G["Character" .. n .. "Slot"]
        if b then
            local u = ns.db.settings.bagBadges ~= false and slotUpgrade[b:GetID()]
            if u then
                local t = badge(b)
                t:SetTexture(ICON.UPGRADE)
                t:SetTexCoord(0, 1, 0, 1)
                t:Show()
            elseif b.fcBadge then
                b.fcBadge:Hide()
            end
            if not b.fcHooked then
                b.fcHooked = true
                b:HookScript("OnEnter", function(self)
                    if not GameTooltip:IsOwned(self) then return end
                    local id = self:GetID()
                    local up = slotUpgrade[id]
                    if up then
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("Forever Companion: upgrade in your bags", 0.5, 0.83, 1)
                        GameTooltip:AddDoubleLine(up.link, ns.Gear.UpText(up.cmp), 1, 1, 1, 0.5, 0.83, 0.35)
                        GameTooltip:Show()
                        return
                    end
                    local okB, best = pcall(ns.Research.Best, id)
                    if okB and best then
                        local main = ns.Research.Describe(best)
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("Forever Companion: best to chase", 0.5, 0.83, 1)
                        GameTooltip:AddDoubleLine(best.link, ns.Gear.UpText(best.cmp), 1, 1, 1, 0.5, 0.83, 0.35)
                        if main then GameTooltip:AddLine(main, 0.7, 0.7, 0.7, true) end
                        GameTooltip:Show()
                    end
                end)
            end
        end
    end
end
BB.PaintSlots = paintSlots
local function slotsSoon() ns:Debounce("slotbadges", 0.3, paintSlots) end
ns:Listen("BAGS_CHANGED", slotsSoon)
ns:Listen("GEAR_CHANGED", slotsSoon)
ns:Listen("READY", function()
    C_Timer.After(1.5, function()
        if CharacterFrame and CharacterFrame.HookScript then CharacterFrame:HookScript("OnShow", slotsSoon) end
    end)
end)
