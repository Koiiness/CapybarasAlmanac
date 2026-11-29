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

function BB.Refresh()
    if not ns.char then return end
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
