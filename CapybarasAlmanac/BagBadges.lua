-- BagBadges (experiment): a small corner badge on each item in WoW's bags
-- saying what Capybaras' Almanac suggests, so you see it at a glance; the
-- item's tooltip says why.
--   green arrow  an upgrade you can wear
--   coin         sell to a vendor
--   auctioneer   sell on the auction house
--   swirl        disenchant
--   lock         on your keep list
--   mailbox      an upgrade for another of your characters: mail it
--   book         a recipe you can learn now (gray: one for later skill)
local _, ns = ...
local BB = {}
local slotLines   -- defined below
-- With the modern tooltip system, add slot lines whenever WoW (re)builds an
-- item tooltip for one of our character slots.
local slotHookByData = TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and true
ns.BagBadges = BB

local ICON = {
    UPGRADE = "Interface\\Buttons\\Arrow-Up-Up",   -- fallback; WoW's own green bag arrow first
    VENDOR = "Interface\\MoneyFrame\\UI-GoldIcon",   -- WoW's own coin glyph (drawn centered)
    AH = "Interface\\Minimap\\Tracking\\Auctioneer",
    DE = "Interface\\Buttons\\UI-GroupLoot-DE-Up",   -- the group-loot Disenchant glyph
    KEPT = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK",
    MAIL = "Interface\\Minimap\\Tracking\\Mailbox",
    LEARN = "Interface\\GossipFrame\\TrainerGossipIcon",   -- WoW's trainer book glyph
    LEARN_LATER = "Interface\\GossipFrame\\TrainerGossipIcon",
}

-- The badge icon: WoW's green upgrade arrow (as its own bags show) for
-- upgrades, else a trimmed item icon.
local function paintGlyph(t, kind, r, g, b, a)
    t:SetVertexColor(r, g, b, a or 1)
    if kind == "UPGRADE" then
        if t.SetAtlas and pcall(t.SetAtlas, t, "bags-greenarrow") and t.GetAtlas and t:GetAtlas() then return end
        t:SetTexture(ICON.UPGRADE)
        t:SetTexCoord(0, 1, 0, 1)
        if r == 1 then t:SetVertexColor(0.35, 0.9, 0.35) end
        return
    end
    t:SetTexture(ICON[kind])
    t:SetTexCoord(0, 1, 0, 1)
    -- For later (your skill isn't there yet): the same book, grayed.
    if kind == "LEARN_LATER" and r == 1 then
        if t.SetDesaturated then t:SetDesaturated(true) end
        t:SetVertexColor(0.6, 0.6, 0.6, 0.85)
    elseif t.SetDesaturated then t:SetDesaturated(false) end
end
local function setIcon(t, kind)
    paintGlyph(t, kind, 1, 1, 1)
    -- The same glyph in black, a pixel down and right: a drop shadow.
    if t.shadow then paintGlyph(t.shadow, kind, 0, 0, 0, 0.75) end
end

local advice = {}      -- "bag:slot" -> badge kind
local function key(bag, slot) return bag .. ":" .. slot end
local paint, eachButton   -- defined below; the badge worker uses them

-- What each bag slot gets, from the same advice as the Bags page.
-- Works out each slot's badge a few items at a time (about 3 ms a frame),
-- painting as it goes, so opening a bag or the bank never freezes the game.
local function kindFor(item, level)
    local ok, a = ns.Try("Disposition.Evaluate", ns.Disposition.Evaluate, item)
    if not (ok and a) then return end
    local cmp = a.cmp
    if ns.Gear.IsUpgrade(cmp) then
        local req = item.link and select(5, ns.C.GetItemInfo(item.link)) or 0
        if req <= level then return "UPGRADE" end
    end
    if a.mailGear or a.altPattern then return "MAIL", a.reason:gsub("^%l", string.upper) .. "." end
    if a.kept then return "KEPT" end
    -- A recipe of yours you haven't learned (in game, 2026-12-05: "an icon
    -- for if you can learn a recipe would be good").
    if a.myPattern then return a.myPattern.now and "LEARN" or (a.myPattern.need and "LEARN_LATER") or nil end
    if a.action == "VENDOR" or a.action == "AH" or a.action == "DE" then return a.action end
end

BB.KindFor = kindFor   -- (for tests)

local worker = CreateFrame("Frame")
worker:Hide()
local queue, qi, fresh = {}, 0, {}
worker:SetScript("OnUpdate", function(self)
    local stopAt = ns.Now() + 3
    local level = UnitLevel("player")
    while qi < #queue and ns.Now() < stopAt do
        qi = qi + 1
        local item = queue[qi]
        -- Remember which item the badge is for, so a sorted or emptied slot
        -- never shows another item's badge.
        local kind, tip = kindFor(item, level)
        fresh[key(item.bag, item.slot)] = kind and { kind = kind, link = item.link, tip = tip } or nil
    end
    if qi >= #queue then
        advice = fresh
        self:Hide()
    end
    -- Paint what's known so far (new results, old ones for the rest).
    local show = setmetatable({}, { __index = advice })
    for k, v in pairs(fresh) do show[k] = v end
    local saved = advice
    advice = show
    eachButton(paint)
    advice = (qi >= #queue) and fresh or saved
end)

local function compute()
    queue, qi, fresh = {}, 0, {}
    for _, item in ipairs(ns.char and ns.char.bags or {}) do
        if item.bag and item.slot then queue[#queue + 1] = item end
    end
    -- Your bank too, while it's open (in game, 2026-12-05: no badges there).
    if BB.BankOpen() then
        for _, item in ipairs(ns.char and ns.char.bank or {}) do
            if item.bag and item.slot then queue[#queue + 1] = item end
        end
    end
    worker:Show()
end

-- A small glyph in the slot's top-right corner (WoW uses the top-left for its
-- own junk coin and upgrade arrow), on a frame just above the item button.
local function badge(button)
    if button.fcBadge then return button.fcBadge end
    -- A button: tap it for the full Bags page (hover for what it means).
    local f = CreateFrame("Button", nil, button)
    f:SetFrameLevel(button:GetFrameLevel() + 5)
    f:RegisterForClicks("LeftButtonUp")
    f:SetScript("OnClick", function(self)
        if ns.OpenFull then ns.OpenFull(self.page or "Bags", self.tab) end
    end)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Capybaras' Almanac", 1, 1, 1)
        if self.tip then GameTooltip:AddLine(self.tip, 0.85, 0.85, 0.85, true) end
        GameTooltip:AddLine("Tap for the full " .. (self.page or "Bags") .. " page", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    -- Just the glyph (see-through background), tucked inside the item's
    -- top-right corner, with a soft shadow so it reads on any item art.
    local touch = ns.db.settings.touch
    local size = touch and 18 or 14
    f:SetSize(size, size)
    f:SetPoint("TOPRIGHT", 2, -2)   -- the glyphs have see-through padding on their right
    local shadow = f:CreateTexture(nil, "BORDER")
    shadow:SetSize(size, size)
    shadow:SetPoint("CENTER", 1, -1)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetSize(size, size)
    t:SetPoint("CENTER")
    t.shadow = shadow
    f.icon = t
    button.fcBadge = f
    return f
end

local function linkAt(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then return C_Container.GetContainerItemLink(bag, slot) end
    if GetContainerItemLink then return GetContainerItemLink(bag, slot) end
end
paint = function(button, bag, slot)
    if not (button and bag and slot) then return end
    local entry = ns.db.settings.bagBadges ~= false and advice[key(bag, slot)] or nil
    -- Only if that slot still holds the same item (bags get sorted and emptied).
    local kind = entry and entry.link == linkAt(bag, slot) and entry.kind or nil
    local t = button.fcBadge
    if not kind then if t then t:Hide() end return end
    t = badge(button)
    setIcon(t.icon, kind)
    local TIP = { UPGRADE = "An upgrade for you: equip it.", VENDOR = "Sell this to a vendor.",
                  AH = "Sell this on the auction house.", DE = "Worth more disenchanted.", KEPT = "On your keep list.",
                  LEARN = "A recipe you can learn now: right-click it.", LEARN_LATER = "A recipe for later: your skill isn't there yet." }
    local TAB = { VENDOR = "VENDOR", AH = "AH", DE = "DE", KEPT = "KeepList" }
    t.tip, t.page, t.tab = entry.tip or TIP[kind], (kind == "UPGRADE") and "Gear" or ((kind == "LEARN" or kind == "LEARN_LATER") and "Professions") or "Bags", TAB[kind]
    t:Show()
end

-- Every visible bag button: the modern combined bag and separate bags, or
-- classic-style ContainerFrameN windows.
eachButton = function(fn)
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
    -- The bank: WoW's tabbed bank panel (each button knows its tab and slot),
    -- or the older bank window's own slots (bag -1).
    local bp = _G.BankPanel
    if bp and bp:IsVisible() and bp.EnumerateValidItems then
        pcall(function()
            for b in bp:EnumerateValidItems() do
                local bag = b.GetBankTabID and b:GetBankTabID()
                local slot = b.GetContainerSlotID and b:GetContainerSlotID()
                if bag and slot then fn(b, bag, slot) end
            end
        end)
    elseif _G.BankFrame and _G.BankFrame:IsVisible() then
        for j = 1, (NUM_BANKGENERIC_SLOTS or 28) do
            local b = _G["BankFrameItem" .. j]
            if b and b:IsShown() then fn(b, BANK_CONTAINER or -1, b:GetID()) end
        end
    end
end

function BB.BankOpen()
    return (_G.BankPanel and _G.BankPanel:IsVisible()) or (_G.BankFrame and _G.BankFrame:IsVisible()) or false
end

-- Only worth doing while a bag window is open.
local function bagsOpen()
    if _G.ContainerFrameCombinedBags and _G.ContainerFrameCombinedBags:IsShown() then return true end
    if BB.BankOpen() then return true end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then return true end
    end
    return false
end

function BB.Refresh()
    if not ns.char or not bagsOpen() then return end
    pcall(compute)
end

local function soon() ns:Debounce("bagbadges", 0.3, BB.Refresh) end
-- Any item moving (sorting, dragging): hide badges that no longer match at
-- once, then work the new ones out.
local function moved()
    if bagsOpen() then pcall(eachButton, paint) end
    soon()
end
ns:On("BAG_UPDATE", moved)
ns:On("ITEM_LOCK_CHANGED", moved)
ns:Listen("BAGS_CHANGED", soon)
ns:Listen("KEEP_CHANGED", soon)
ns:Listen("PRICES_CHANGED", soon)
ns:Listen("GEAR_CHANGED", soon)
-- (These used to arrive as GEAR_CHANGED after every talent point.)
ns:Listen("SPEC_CHANGED", soon)
ns:Listen("SETTINGS_CHANGED", soon)
ns:Listen("PROFESSIONS_CHANGED", soon)
ns:Listen("RECIPES_CHANGED", soon)
ns:On("BAG_UPDATE_DELAYED", soon)
ns:On("BAG_OPEN", soon)
ns:On("MERCHANT_SHOW", soon)
-- The bank: when it opens (its contents are read a moment later) and when
-- you switch its tab (WoW redraws the buttons).
ns:On("BANKFRAME_OPENED", function() C_Timer.After(0.8, soon) end)
ns:Listen("READY", function()
    C_Timer.After(1.5, function()
        local bp = _G.BankPanel
        if bp then
            for _, fn in ipairs({ "GenerateItemSlotsForSelectedTab", "RefreshBankPanel", "SelectTab" }) do
                if type(bp[fn]) == "function" then pcall(hooksecurefunc, bp, fn, soon) end
            end
            if bp.HookScript then bp:HookScript("OnShow", soon) end
        end
    end)
end)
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
local slotBest = {}      -- inventory slot -> best to chase (cached for tooltips)

local function paintSlots()
    if not (CharacterFrame and CharacterFrame:IsShown()) then return end
    wipe(slotUpgrade)
    wipe(slotBest)
    local ok, ups = ns.Try("Gear.BagUpgrades", ns.Gear.BagUpgrades)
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
                setIcon(t.icon, "UPGRADE")
                t.tip, t.page, t.tab = "An upgrade for this slot is in your bags.", "Gear", nil
                t:Show()
            elseif b.fcBadge then
                b.fcBadge:Hide()
            end
            if not b.fcHooked then
                b.fcHooked = true
                b.fcSlot = true
                -- WoW rebuilds this tooltip every moment while you hover; the
                -- item hook below adds our lines to every rebuild (no flicker).
                if not slotHookByData then b:HookScript("OnEnter", slotLines) end
            end
        end
    end
end
-- Our lines on a character slot's tooltip.
local function hasOurLine(tooltip)
    for i = 1, tooltip:NumLines() do
        local fs = _G[tooltip:GetName() .. "TextLeft" .. i]
        local text = fs and fs:GetText()
        if text and text:find("^Capybaras' Almanac:") then return true end
    end
end
slotLines = function(self)
    if not GameTooltip:IsOwned(self) or hasOurLine(GameTooltip) then return end
    local id = self:GetID()
    local up = slotUpgrade[id]
    if up then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Capybaras' Almanac: upgrade in your bags", 0.5, 0.83, 1)
        GameTooltip:AddDoubleLine(up.link, ns.Gear.UpText(up.cmp), 1, 1, 1, 0.5, 0.83, 0.35)
        GameTooltip:Show()
        return
    end
    -- WoW rebuilds this tooltip several times a second: look it up once
    -- per slot until the badges are repainted.
    local okB, best = true
    local c = slotBest[id]
    if c and (c.best or GetTime() - c.t < 2) then
        best = c.best
    else
        okB, best = ns.Try("Research.Best", ns.Research.Best, id)
        -- "Nothing yet" is only kept briefly: item info may still be loading.
        slotBest[id] = { best = okB and best or nil, t = GetTime() }
    end
    if okB and best then
        local main = ns.Research.Describe(best)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Capybaras' Almanac: best to chase", 0.5, 0.83, 1)
        GameTooltip:AddDoubleLine(best.link, ns.Gear.UpText(best.cmp), 1, 1, 1, 0.5, 0.83, 0.35)
        if main then GameTooltip:AddLine(main, 0.7, 0.7, 0.7, true) end
        GameTooltip:Show()
    end
end
BB.PaintSlots = paintSlots
local function slotsSoon() ns:Debounce("slotbadges", 0.3, paintSlots) end
ns:Listen("BAGS_CHANGED", slotsSoon)
ns:Listen("GEAR_CHANGED", slotsSoon)
ns:Listen("SPEC_CHANGED", slotsSoon)
ns:Listen("READY", function()
    C_Timer.After(1.5, function()
        if CharacterFrame and CharacterFrame.HookScript then CharacterFrame:HookScript("OnShow", slotsSoon) end
    end)
end)

if slotHookByData then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
        if tooltip ~= GameTooltip then return end
        local owner = tooltip.GetOwner and tooltip:GetOwner()
        if owner and owner.fcSlot then pcall(slotLines, owner) end
    end)
    -- Empty slots have no item tooltip: catch each rebuild as it's shown.
    hooksecurefunc(GameTooltip, "Show", function(self)
        local owner = self.GetOwner and self:GetOwner()
        if owner and owner.fcSlot and not GetInventoryItemLink("player", owner:GetID()) then pcall(slotLines, owner) end
    end)
end
