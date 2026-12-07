-- ProfessionPanel (experiment): a slim Capybaras' Almanac panel docked beside
-- the game's profession window, so the advice is where you craft:
--   * Next for skill-ups: the first step of your leveling path
--   * The selected recipe: skill-up chance, what to do with what you make
--     (keep, sell, disenchant; profit after materials), and where to get the
--     materials you're missing
local _, ns = ...
local PP = {}
ns.ProfessionPanel = PP

local TH = ns.Theme
local panel
local lastKey

local CHANCE_TEXT = { optimal = "every craft gives a skill point", medium = "usually gives a skill point",
                      easy = "sometimes gives a skill point", trivial = "no more skill points", locked = "you can't make it yet" }
local CHANCE_COLOR = { optimal = "ff8040", medium = "ffff00", easy = "40c040", trivial = "9a9ca3", locked = "9a9ca3" }

local function rgb(t) return t[1], t[2], t[3], t[4] or 1 end
local function gray(s) return "|cff9a9ca3" .. s .. "|r" end

-- The game's profession window: modern (ProfessionsFrame) or classic (TradeSkillFrame).
local function host()
    if ProfessionsFrame and ProfessionsFrame:IsShown() then return ProfessionsFrame end
    if TradeSkillFrame and TradeSkillFrame:IsShown() then return TradeSkillFrame end
end

-- The profession the window shows, and the recipe selected in it.
local function selection()
    local T = C_TradeSkillUI
    local profName
    if T and T.GetBaseProfessionInfo then
        local ok, base = pcall(T.GetBaseProfessionInfo)
        profName = ok and base and base.professionName or nil
    end
    if profName == "" then profName = nil end
    if not profName and T and T.GetChildProfessionInfo then
        local ok, child = pcall(T.GetChildProfessionInfo)
        local n = ok and child and (child.parentProfessionName ~= "" and child.parentProfessionName or child.professionName)
        if n and n ~= "" then profName = n end
    end
    if not profName and GetTradeSkillLine then profName = GetTradeSkillLine() end
    local recipeName
    local form = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.SchematicForm
    if form and form.GetRecipeInfo then
        local ok, info = pcall(form.GetRecipeInfo, form)
        if ok and info then recipeName = info.name end
    end
    if not recipeName and GetTradeSkillSelectionIndex and GetTradeSkillInfo then
        local idx = GetTradeSkillSelectionIndex()
        recipeName = idx and GetTradeSkillInfo(idx)
    end
    return profName, recipeName
end

local function build()
    if panel then return panel end
    local f = CreateFrame("Frame", "CapybarasAlmanacProfessionPanel", UIParent, "BackdropTemplate")
    f:SetWidth(250)
    f:SetFrameStrata("HIGH")
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.edge = f:CreateTexture(nil, "ARTWORK")
    f.edge:SetPoint("TOPLEFT") f.edge:SetPoint("TOPRIGHT") f.edge:SetHeight(3)
    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetFontObject(TH.Font("heading"))
    f.title:SetPoint("TOPLEFT", 12, -12)
    f.title:SetText("Capybaras' Almanac")
    f.body = f:CreateFontString(nil, "OVERLAY")
    f.body:SetFontObject(TH.Font("small"))
    f.body:SetPoint("TOPLEFT", 12, -34)
    f.body:SetWidth(226)
    f.body:SetJustifyH("LEFT")
    f.body:SetJustifyV("TOP")
    f.body:SetSpacing(3)
    f.open = CreateFrame("Button", nil, f, "BackdropTemplate")
    f.open:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f.open:SetHeight(24)
    f.open:SetPoint("BOTTOMLEFT", 12, 10)
    f.open:SetPoint("BOTTOMRIGHT", -12, 10)
    f.open.text = f.open:CreateFontString(nil, "OVERLAY")
    f.open.text:SetFontObject(TH.Font("small"))
    f.open.text:SetPoint("CENTER")
    f.open.text:SetText("Full plan in Capybaras' Almanac")
    f.open:SetScript("OnClick", function() if ns.OpenPage then ns:OpenPage("Professions") end end)
    f:Hide()
    panel = f
    return f
end

-- Builds the panel's text for the current profession and recipe.
local function content(profName, recipeName)
    local PR = ns.Professions
    local lines = {}
    local rank, max = PR.Rank(profName)
    local rec = ns.char and ns.char.recipes and ns.char.recipes[profName]
    if not (rank and rec) then
        return gray("Scroll through your recipes once so they're recorded; the advice appears here.")
    end
    -- Next for skill-ups.
    lines[#lines + 1] = "|cffffffffNext for skill-ups|r"
    if rank >= (max or rank) then
        lines[#lines + 1] = gray("At your limit (" .. rank .. "). Visit your trainer to raise it.")
    else
        local goal = PR.NextGoal and PR.NextGoal(profName) or math.min(max or rank, rank + 25)
        local path = PR.Path(profName, goal)
        local s1 = path and path.steps and path.steps[1]
        if s1 then
            lines[#lines + 1] = string.format("Make %d x |cff%s%s|r", s1.crafts, CHANCE_COLOR[s1.color] or "ffffff", s1.name)
            lines[#lines + 1] = gray(string.format("skill %d to %d", s1.from, s1.to)) .. (s1.upgrade and "  |cff4cff4can upgrade for you: equip it|r" or "")
        elseif PR.PathPending and PR.PathPending(profName, goal) then
            lines[#lines + 1] = gray("Working it out...")   -- (redrawn when it's ready: PATH_READY)
        else
            lines[#lines + 1] = gray("Nothing you know gives skill points. Learn new recipes.")
        end
    end
    -- The selected recipe.
    local r = recipeName and rec.list and rec.list[recipeName]
    if r then
        lines[#lines + 1] = " "
        lines[#lines + 1] = "|cffffffff" .. recipeName .. "|r"
        local _, color = PR.Chance(r, rank)
        lines[#lines + 1] = string.format("|cff%s%s|r", CHANCE_COLOR[color] or "ffffff", CHANCE_TEXT[color] or color)
        local plan = PR.Plan(r)
        local short, long = PR.Verdict(plan)
        if short and short ~= "" then lines[#lines + 1] = "Then: " .. short .. (long and long ~= "" and ("\n" .. gray(long)) or "") end
        -- Missing materials and where to get them.
        local missing = {}
        for _, m in ipairs(PR.Mats(r)) do
            local src = ns.Mats.Source(m.id, m.qty)
            if src.missing and src.missing > 0 then missing[#missing + 1] = ns.Mats.Text(src) end
        end
        if #missing > 0 then
            lines[#lines + 1] = " "
            lines[#lines + 1] = "|cffffffffYou're missing|r"
            for _, l in ipairs(missing) do lines[#lines + 1] = l end
        end
    elseif recipeName then
        lines[#lines + 1] = " "
        lines[#lines + 1] = gray(recipeName .. ": not recorded yet.")
    end
    return table.concat(lines, "\n")
end

-- The selected recipe's advice, for the docked Professions page.
function PP.SelectedText(profName)
    if not host() then return end
    local pn, recipeName = selection()
    if not recipeName or (pn and profName and pn ~= profName) then return end
    local PR = ns.Professions
    local rec = ns.char and ns.char.recipes and ns.char.recipes[profName]
    local r = rec and rec.list and rec.list[recipeName]
    if not r then return end
    local rank = PR.Rank(profName) or 0
    -- At a glance (it was a paragraph beside the AH, 2026-12-05): the
    -- recipe and its skill chance on one line, what to do with what it
    -- makes, and the missing materials as icons with counts.
    local _, color = PR.Chance(r, rank)
    local lines = { "|cffffffff" .. recipeName .. "|r  " .. string.format("|cff%s%s|r", CHANCE_COLOR[color] or "ffffff", CHANCE_TEXT[color] or color) }
    local short = PR.Verdict(PR.Plan(r))
    if short and short ~= "" then lines[#lines + 1] = gray("Then: ") .. short end
    local need = {}
    for _, m in ipairs(PR.Mats(r)) do
        local src = ns.Mats.Source(m.id, m.qty)
        if src.missing and src.missing > 0 then need[#need + 1] = ns.Mats.Short(src) end
    end
    if #need > 0 then lines[#lines + 1] = gray("Need: ") .. table.concat(need, "   ") end
    return table.concat(lines, "\n")
end

local lastSel
local function update(force)
    local h = host()
    -- When Capybaras' Almanac docks beside the window, the page shows this instead.
    if h and ns.db.settings.dock ~= false then
        if panel then panel:Hide() end
        local profName, recipeName = selection()
        local sel = tostring(profName) .. "|" .. tostring(recipeName)
        if sel ~= lastSel or force then
            -- (Bags and recipe rescans redraw the page through their own
            -- messages; here only a different selection does.)
            local selChanged = sel ~= lastSel
            lastSel = sel
            if ns.dev then   -- (for checking from the saved file)
                ns.db.diag = ns.db.diag or {}
                ns.db.diag.profSelection = { prof = profName, recipe = recipeName, t = date("%H:%M:%S") }
            end
            -- Switched profession in WoW's window: follow it.
            if profName and ns.SetPageSection then ns.SetPageSection("Professions", profName) end
            if selChanged and ns.RefreshUI then ns.RefreshUI("PROF_SELECTED") end
        end
        return
    end
    if not h or ns.db.settings.professionPanel == false then
        if panel then panel:Hide() end
        lastKey = nil
        return
    end
    local profName, recipeName = selection()
    local key = tostring(profName) .. "|" .. tostring(recipeName)
    if key == lastKey and not force and panel and panel:IsShown() then return end
    lastKey = key
    local f = build()
    local t = TH.Get()
    f:SetBackdropColor(rgb(t.window))
    f:SetBackdropBorderColor(rgb(t.border))
    f.edge:SetColorTexture(rgb(t.class))
    f.title:SetTextColor(1, 1, 1)
    f.open:SetBackdropColor(0, 0, 0, 0)
    f.open:SetBackdropBorderColor(1, 1, 1, 0.22)
    local ok, text = pcall(content, profName or "", recipeName)
    if not ok then ns:LogError("profession panel", text) text = gray("Couldn't build advice for this recipe.") end
    f.body:SetText(text)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", h, "TOPRIGHT", 4, 0)
    f:SetHeight(math.max(140, 34 + f.body:GetStringHeight() + 48))
    f:Show()
end

-- Runs update, logging any failure instead of hiding it.
function PP.SafeUpdate(force)
    local ok, err = pcall(update, force)
    if not ok then ns:LogError("profession panel", err) end
end

-- Follow the window and its selection (cheap: only while the window is open).
local ticker
local function watch()
    if ticker then return end
    ticker = C_Timer.NewTicker(0.4, function()
        if not host() then
            if panel then panel:Hide() end
            lastKey = nil
            ticker:Cancel()
            ticker = nil
            return
        end
        PP.SafeUpdate()
    end)
end
ns:On("TRADE_SKILL_SHOW", function() C_Timer.After(0.3, function() PP.SafeUpdate(true) watch() end) end)
ns:On("TRADE_SKILL_LIST_UPDATE", function() if host() then PP.SafeUpdate(true) end end)
ns:On("TRADE_SKILL_DATA_SOURCE_CHANGED", function() C_Timer.After(0.3, function() if host() then PP.SafeUpdate(true) watch() end end) end)
ns:Listen("BAGS_CHANGED", function() if host() then PP.SafeUpdate(true) end end)
ns:Listen("PATH_READY", function() if host() then PP.SafeUpdate(true) end end)
