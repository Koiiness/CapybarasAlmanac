-- Dungeon: when you enter a dungeon, a small "Wanted here" panel lists what
-- you'd want from it (upgrades for your spec, recipe patterns you haven't
-- learned) with the boss and the drop chance, and boss tooltips say what
-- they drop for you. Works alongside dungeon map and journal addons.
local _, ns = ...
local DG = {}
ns.Dungeon = DG

local TH = ns.Theme
local panel, rows = nil, {}
local wantedByBoss = {}
local current
-- Arrived before the gear research had run: say what's wanted once it has
-- (never "nothing here" from half an answer).
local announcePending

local function rgb(t) return t[1], t[2], t[3], t[4] or 1 end
local function gray(s) return "|cff9a9ca3" .. s .. "|r" end
local function rateText(r) return r and (ns.Research.FormatRate(r) .. " drop") or "drop chance unknown" end

local function build()
    if panel then return panel end
    local f = CreateFrame("Frame", "CapybarasAlmanacWantedHere", UIParent, "BackdropTemplate")
    f:SetSize(250, 60)
    f:SetFrameStrata("MEDIUM")
    -- WoW's rounded tooltip border; slightly smaller than the rest of the UI.
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetScale(0.88)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, rel, x, y = self:GetPoint()
        ns.db.ui = ns.db.ui or {}
        ns.db.ui.wantedPos = { point, rel, x, y }
    end)
    f.edge = f:CreateTexture(nil, "ARTWORK")
    f.edge:SetPoint("TOPLEFT", 4, -8) f.edge:SetPoint("BOTTOMLEFT", 4, 8) f.edge:SetWidth(2)
    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetFontObject(TH.Font("heading"))
    f.title:SetPoint("TOPLEFT", 12, -9)
    f.title:SetPoint("RIGHT", -28, 0)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -3, -3)
    close.text = close:CreateFontString(nil, "OVERLAY")
    close.text:SetFontObject(TH.Font("body"))
    close.text:SetPoint("CENTER")
    close.text:SetText("×")
    close.text:SetTextColor(0.62, 0.63, 0.66)
    close:SetScript("OnClick", function() f:Hide() end)
    f.empty = f:CreateFontString(nil, "OVERLAY")
    f.empty:SetFontObject(TH.Font("small"))
    f.empty:SetPoint("TOPLEFT", 12, -32)
    f.empty:SetPoint("RIGHT", -12, 0)
    f.empty:SetJustifyH("LEFT")
    f:Hide()
    panel = f
    return f
end

local function row(i)
    if rows[i] then return rows[i] end
    local f = CreateFrame("Button", nil, panel)
    f:SetHeight(30)
    f.iconFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.iconFrame:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.iconFrame:SetSize(22, 22)
    f.iconFrame:SetPoint("LEFT", 10, 0)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", f.iconFrame, 1, -1)
    f.icon:SetPoint("BOTTOMRIGHT", f.iconFrame, -1, 1)
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.name = f:CreateFontString(nil, "OVERLAY")
    f.name:SetFontObject(TH.Font("small"))
    f.name:SetPoint("TOPLEFT", f.iconFrame, "TOPRIGHT", 8, 0)
    f.name:SetPoint("RIGHT", -50, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.sub = f:CreateFontString(nil, "OVERLAY")
    f.sub:SetFontObject(TH.Font("small"))
    f.sub:SetPoint("BOTTOMLEFT", f.iconFrame, "BOTTOMRIGHT", 8, 0)
    f.sub:SetPoint("RIGHT", -10, 0)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(false)
    f.right = f:CreateFontString(nil, "OVERLAY")
    f.right:SetFontObject(TH.Font("small"))
    f.right:SetPoint("TOPRIGHT", -10, -3)
    f:SetScript("OnEnter", function(self)
        if self.link then GameTooltip:SetOwner(self, "ANCHOR_LEFT") GameTooltip:SetHyperlink(self.link) GameTooltip:Show() end
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = f
    return f
end

-- Fills and shows the panel for the dungeon you're in.
function DG.Refresh(announce)
    local inInstance, kind = IsInInstance()
    if not inInstance or (kind ~= "party" and kind ~= "raid") or not ns.char then
        if panel then panel:Hide() end
        current, wantedByBoss = nil, {}
        return
    end
    local name = GetInstanceInfo()
    local ok, list, full = pcall(ns.Research.WantedHere, name)
    if not ok then ns:LogError("wanted here", list) list, full = {}, false end
    if name ~= current then announcePending = nil end
    current = name
    wantedByBoss = {}
    for _, w in ipairs(list) do
        if w.boss then
            wantedByBoss[w.boss] = wantedByBoss[w.boss] or {}
            table.insert(wantedByBoss[w.boss], w)
        end
    end
    -- One chat line on arrival, so it's there even with the panel closed.
    -- Before the research has run (it runs while the window is open), only
    -- what's known is said; "nothing here" waits for the full answer.
    if announce or (announcePending == name and full) then
        announcePending = (not full) and #list == 0 and name or nil
        if #list == 0 and not full then
            -- (Nothing known yet: said once the research has run.)
        elseif #list == 0 then
            print("|cff7fd4ffCapybaras' Almanac|r " .. gray("Nothing in " .. name .. " is an upgrade for you right now. Have a good run!"))
        else
            local parts = {}
            for i = 1, math.min(3, #list) do
                local w = list[i]
                parts[#parts + 1] = (w.link or "?") .. gray(" (" .. (w.boss or "?") .. ", " .. rateText(w.rate) .. ")")
            end
            print("|cff7fd4ffCapybaras' Almanac|r wanted in " .. name .. ": " .. table.concat(parts, ", ")
                .. (#list > 3 and gray(" and " .. (#list - 3) .. " more") or ""))
        end
    end
    if ns.db.settings.wantedPanel == false or #list == 0 then
        if panel then panel:Hide() end
        return
    end
    local f = build()
    local t = TH.Get()
    -- Light and see-through, so it doesn't cover the fight.
    TH.SkinTooltip(f, 0.82)
    f.edge:Hide()
    f.title:SetText("Wanted in " .. name)
    local shown = math.min(6, #list)
    for i = 1, shown do
        local w, r = list[i], row(i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -28 - (i - 1) * 32)
        r:SetPoint("RIGHT", 0, 0)
        r.link = w.link
        r.icon:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(w.id)) or (GetItemIcon and GetItemIcon(w.id)))
        local q = w.link and select(3, ns.C.GetItemInfo(w.link))
        local qr, qg, qb = 0.3, 0.31, 0.34
        if q and q >= 2 and GetItemQualityColor then qr, qg, qb = GetItemQualityColor(q) end
        r.iconFrame:SetBackdropBorderColor(qr, qg, qb, 1)
        r.name:SetText(w.link or ("item " .. w.id))
        -- Where it drops, in the research's own wording (boss and drop chance here).
        local where = w.source and ns.Research.Describe({ id = w.id, source = w.source }, "short", { here = true, plain = true })
            or ((w.boss or "?") .. "  ·  " .. rateText(w.rate))
        r.sub:SetText(gray(where .. (w.pattern and ("  ·  " .. w.prof .. " recipe") or "")))
        r.right:SetText(w.cmp and ("|cff7fd35a" .. ns.Gear.UpText(w.cmp) .. "|r") or "")
        r:Show()
    end
    for i = shown + 1, #rows do rows[i]:Hide() end
    f.empty:SetText(#list > shown and gray("and " .. (#list - shown) .. " more; see Gear, What to chase") or "")
    f:SetHeight(28 + shown * 32 + (#list > shown and 22 or 6))
    if #list > shown then
        f.empty:ClearAllPoints()
        f.empty:SetPoint("BOTTOMLEFT", 12, 8)
    end
    DG.Place()
    f:Show()
end

-- Where you left it, unless an open bag window would cover it: then just
-- above the bags, back again when they close.
local BAGS = { "ContainerFrameCombinedBags", "ContainerFrame1" }
function DG.Place()
    local f = panel
    if not f then return end
    f:ClearAllPoints()
    local pos = ns.db.ui and ns.db.ui.wantedPos
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end
    -- Bags, and the Companion page when it's open beside them: step above
    -- whatever would cover it.
    local covers = {}
    for _, n in ipairs(BAGS) do covers[#covers + 1] = _G[n] end
    covers[#covers + 1] = _G.CapybarasAlmanacFrame
    local function overlaps(b)
        if not (b and b:IsShown() and b:GetLeft() and f:GetLeft()) then return false end
        local s = f:GetEffectiveScale() / b:GetEffectiveScale()
        local fl, fr, ft, fb = f:GetLeft() * s, f:GetRight() * s, f:GetTop() * s, f:GetBottom() * s
        return fr > b:GetLeft() and fl < b:GetRight() and ft > b:GetBottom() and fb < b:GetTop()
    end
    for _ = 1, 3 do
        local hit
        for _, b in ipairs(covers) do if overlaps(b) then hit = b break end end
        if not hit then return end
        f:ClearAllPoints()
        -- Above it: beside it, low bags would push it behind the action bars.
        f:SetPoint("BOTTOMRIGHT", hit, "TOPRIGHT", 0, 36)   -- clear of the Companion tab on top
    end
end
-- The Almanac window opening or closing (it's built the first time it opens).
ns:Listen("UI_SHOWN", function() C_Timer.After(0, DG.Place) end)
ns:Listen("UI_HIDDEN", function() C_Timer.After(0, DG.Place) end)
-- The research finished: the panel shows its answer (and the arrival line,
-- if it was waiting for it).
ns:Listen("RESEARCH_READY", function() if current then ns:Debounce("wanted", 0.5, function() DG.Refresh(false) end) end end)
ns:Listen("READY", function()
    C_Timer.After(1.5, function()
        local watch = {}
        for _, n in ipairs(BAGS) do watch[#watch + 1] = _G[n] end
        for _, b in ipairs(watch) do
            if b and b.HookScript then
                b:HookScript("OnShow", function() C_Timer.After(0, DG.Place) end)
                b:HookScript("OnHide", function() C_Timer.After(0, DG.Place) end)
            end
        end
    end)
end)

local lastInstance
local function onZone()
    local name = select(1, GetInstanceInfo())
    local inInstance = IsInInstance()
    local entered = inInstance and name ~= lastInstance
    lastInstance = inInstance and name or nil
    -- Wait a moment for loot data and bags to settle.
    C_Timer.After(3, function() DG.Refresh(entered) end)
end
ns:On("PLAYER_ENTERING_WORLD", onZone)
ns:On("ZONE_CHANGED_NEW_AREA", onZone)
-- Equipping something can change what counts as an upgrade.
ns:Listen("GEAR_CHANGED", function() if current then ns:Debounce("wanted", 2, function() DG.Refresh(false) end) end end)
ns:Listen("SPEC_CHANGED", function() if current then ns:Debounce("wanted", 2, function() DG.Refresh(false) end) end end)

-- Right after a reload the items aren't loaded yet (no icon, no stats):
-- refresh once they arrive.
ns:On("GET_ITEM_INFO_RECEIVED", function()
    if panel and panel:IsShown() then ns:Debounce("wanted-items", 1, function() DG.Refresh(false) end) end
end)

ns:Command("wanted", "show or hide what you want from the dungeon you're in", function()
    if panel and panel:IsShown() then panel:Hide() else DG.Refresh(true) end
end)

-- Boss tooltips: what this boss drops that you want.
local function addBossLines(tooltip)
    if not current or tooltip ~= GameTooltip then return end
    local _, unit = tooltip:GetUnit()
    local name = unit and ns.Readable(UnitName(unit))
    local list = name and wantedByBoss[name]
    if not list then return end
    tooltip:AddLine(" ")
    tooltip:AddLine("Capybaras' Almanac: drops for you", 0.5, 0.83, 1)
    for i = 1, math.min(4, #list) do
        local w = list[i]
        tooltip:AddDoubleLine(w.link or "?", (w.cmp and ns.Gear.UpText(w.cmp) .. ", " or "") .. rateText(w.rate),
            1, 1, 1, 0.6, 0.6, 0.62)
    end
    tooltip:Show()
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip) pcall(addBossLines, tooltip) end)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(self) pcall(addBossLines, self) end)
end
