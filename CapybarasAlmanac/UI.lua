-- UI: a window with a sidebar of pages. Each page is built from a few
-- widgets: summary tiles, section headers, item rows (icon, name, detail
-- line, value on the right), progress bars and notes.
local _, ns = ...
local C, D = ns.C, ns.Data
local M = ns.Money

-- Two window sizes: full, and compact (about the character panel's width,
-- with an icon-only sidebar). Settings > Look and alerts, or the button in
-- the title bar, switches between them.
-- Pages are icon tabs outside the right edge (like WoW's spellbook), so
-- there's no sidebar inside the window.
local SIZES = { full = { 680, 560, 0 }, compact = { 440, 560, 0 }, docked = { 340, 440, 0 },
                -- Beside your bags: narrow, just the things to do.
                dockedBags = { 270, 360, 0 } }
-- WoW's own rounded tooltip border, for the light panels beside WoW's windows.
local ROUNDED = { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                  edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local WIDTH, HEIGHT, SIDEBAR = 780, 560, 160
local CONTENT_W = WIDTH - SIDEBAR - 38
local docked   -- the WoW window Capybaras' Almanac is attached to, if any
-- Beside the windowed world map, with the map's side tabs as its tabs
-- (no tab bar of its own).
local mapDock = false
local MAKE_ROOM_AT = 3   -- free bag slots or fewer: the Bags page shows what to drop
local function sizeMode()
    if docked then return "docked" end
    return (ns.db and ns.db.settings.windowSize == "compact") and "compact" or "full"
end
local function applySizeVars()
    local mode = sizeMode()
    if mode == "docked" and docked and (docked:GetName() or ""):find("^ContainerFrame") then mode = "dockedBags" end
    local sz = SIZES[mode]
    WIDTH, HEIGHT, SIDEBAR = sz[1], sz[2], sz[3]
    CONTENT_W = WIDTH - SIDEBAR - 38   -- (16 each side: the scrollbar is hidden, no gutter for it)
end
local TH = ns.Theme

local frame, scroll, content, subtitle, footerText, footerButtons, navButtons
local current = "Overview"

-- Drag to scroll: works with a finger on a touch screen and with a mouse.
-- A press that moves more than a few pixels scrolls instead of clicking.
local drag = { active = false, moved = false }
local function dragStart()
    if not scroll then return end
    local _, y = GetCursorPosition()
    drag.active, drag.moved = true, false
    drag.y0, drag.s0 = y, scroll:GetVerticalScroll()
end
local function dragUpdate()
    if not drag.active then return end
    if not IsMouseButtonDown("LeftButton") then drag.active = false return end
    local _, y = GetCursorPosition()
    local dy = (y - drag.y0) / frame:GetEffectiveScale()
    if math.abs(dy) > 6 then drag.moved = true end
    if drag.moved then
        local range = scroll:GetVerticalScrollRange()
        scroll:SetVerticalScroll(math.max(0, math.min(range, drag.s0 + dy)))
    end
end
-- True (once) if the last press was a drag, so it shouldn't count as a click.
local function wasDrag()
    if drag.moved then drag.moved = false return true end
    return false
end

----------------------------------------------------------------------
-- Small helpers
----------------------------------------------------------------------
local function color(hex, s) return "|cff" .. hex .. tostring(s) .. "|r" end
-- Text colors by meaning. GOLD is the "highlight" color for names in text:
-- plain bright white, since gold is kept for money (ns.Money colors it).
local GREEN, RED, GOLD, GRAY, PURPLE, BLUE = "7fd35a", "ff8a7a", "ffffff", "9a9ca3", "b9a3ff", "c9d6ee"
local WARN = "f0a040"   -- one muted orange for "can't afford" and other cautions
-- "Bring a group" as a small icon after a title: the orange words were the
-- loudest thing on every dungeon row (audit, 2026-12-06).
local GROUP_ICON = "|TInterface\\Icons\\INV_Misc_GroupNeedMore:14:14:0:0:64:64:5:59:5:59|t"
ns.GROUP_ICON = GROUP_ICON

local function rgb(t) return t[1], t[2], t[3], t[4] or 1 end
local function fontOf(kind) return TH.Font(kind) end

-- WoW's own red panel buttons. Kinds: primary, secondary and danger all use
-- WoW's button (that's how WoW does it); plain is text only.
local function flatButton(parent)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b.text = b:GetFontString() or b.Text
    if not b.text then
        b:SetText(" ")
        b.text = b:GetFontString()
    end
    function b:SetLabel(text) self:SetText(text) end
    function b:SetKind(kind)
        local plain = kind == "plain"
        for _, key in ipairs({ "Left", "Middle", "Right" }) do
            local tex = self[key] or (self:GetName() and _G[self:GetName() .. key])
            if tex then
                tex:SetShown(not plain)
                -- WoW's button, toned from red to a muted gold: red stays for
                -- removing things.
                if tex.SetDesaturated then tex:SetDesaturated(kind ~= "danger") end
                if kind == "danger" then tex:SetVertexColor(1, 1, 1) else tex:SetVertexColor(0.95, 0.78, 0.42) end
            end
        end
        if plain then
            self:SetNormalFontObject(GameFontHighlightSmall)
            self:SetHighlightFontObject(GameFontNormalSmall)
        else
            self:SetNormalFontObject(GameFontNormal)
            self:SetHighlightFontObject(GameFontHighlight)
        end
        if self.text then self.text = self:GetFontString() or self.text end
    end
    function b:FitWidth(min) self:SetWidth(math.max(min or 64, (self:GetFontString() and self:GetFontString():GetStringWidth() or 40) + 28)) end
    b:SetKind("secondary")
    return b
end

local function itemIcon(linkOrID)
    if not linkOrID then return end
    local id = C.ItemID(linkOrID)
    if C_Item and C_Item.GetItemIconByID and id then return C_Item.GetItemIconByID(id) end
    if GetItemIcon and id then return GetItemIcon(id) end
    return select(10, C.GetItemInfo(linkOrID))
end

local ICONS = {
    Overview = "Interface\\AddOns\\CapybarasAlmanac\\icon",
    Gear = "Interface\\Icons\\INV_Chest_Chain",
    Bags = "Interface\\Icons\\INV_Misc_Bag_08",
    Professions = "Interface\\Icons\\Trade_BlackSmithing",
    Talents = "Interface\\Icons\\Ability_Marksmanship",
    Quests = "Interface\\Icons\\INV_Misc_Note_01",
    Money = "Interface\\Icons\\INV_Misc_Coin_01",
    Settings = "Interface\\Icons\\Trade_Engineering",
    Repair = "Interface\\Icons\\Trade_BlackSmithing",
    Coin = "Interface\\Icons\\INV_Misc_Coin_02",
    Quest = "Interface\\Icons\\INV_Misc_Note_06",  -- a full-size icon (the gossip "?" blurs when scaled)
    Zone = "Interface\\Icons\\INV_Misc_Map_01",
    Dungeon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    Mining = "Interface\\Icons\\Trade_Mining", Herbalism = "Interface\\Icons\\Trade_Herbalism",
    Skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01", Fishing = "Interface\\Icons\\Trade_Fishing",
    Clock = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    Trainer = "Interface\\Icons\\INV_Misc_Book_11",
}
local PAGE_ORDER = { "Overview", "Gear", "Bags", "Money", "Professions", "Talents", "Quests", "Settings" }
local PAGE_HINTS = {
    Overview = "Tap a row to open its page.",
    Gear = "Tap an item row for why it's better and where to get it.",
    Bags = "Tap an item to keep it for good or see its details.",
    Professions = "Tap a recipe for its materials and where to get them.",
    Talents = "Hover a talent in WoW's talent window to see this advice there too.",
    Quests = "Quest colors match the game: yellow and orange give the most XP for the effort.",
    Money = "The safety net is this character's; gold ideas cover all your characters. Prices come from your AH scans.",
    Settings = "Changes save right away.",
    -- Sub-tabs whose rows work differently from the page's.
    ["Gear/Spec"] = "Your spec's stat weights decide what counts as an upgrade.",
    ["Professions/Alts"] = "Your other characters' professions, as of their last login.",
    ["Professions/Mining"] = "Mine veins that show orange or yellow for skill points.",
    ["Professions/Herbalism"] = "Pick herbs that show orange or yellow for skill points.",
    ["Professions/Skinning"] = "Skin beasts at or above your level for skill points.",
}

-- WoW's "Currently equipped" comparisons go on the far side of the tooltip,
-- away from the window (not over the row you're reading). Moved in the same
-- frame WoW places them, and again whenever WoW re-places them (item data
-- arriving, Shift), so they never jump or flicker.
local besideSide, besideOwner   -- set while one of our row tooltips is showing
local function placeComparisons()
    if not besideSide or not GameTooltip:IsShown() then return end
    -- Only our rows' tooltips (another addon or WoW may own it now).
    if GameTooltip.GetOwner and GameTooltip:GetOwner() ~= besideOwner then return end
    local shown = {}
    for _, name in ipairs({ "ShoppingTooltip1", "ShoppingTooltip2" }) do
        local t = _G[name]
        if t and t:IsShown() then shown[#shown + 1] = t end
    end
    if #shown == 0 or not (GameTooltip:GetRight() and GameTooltip:GetLeft()) then return end
    -- Room beside the tooltip (away from the window)? Measured in screen
    -- pixels, since tooltips and the screen can have different scales.
    local us = UIParent:GetEffectiveScale()
    local gs = GameTooltip:GetEffectiveScale()
    local need = 0
    for _, t in ipairs(shown) do need = need + (t:GetWidth() + 2) * t:GetEffectiveScale() end
    local fits
    if besideSide == "right" then
        fits = (GameTooltip:GetRight() or 0) * gs + need <= (UIParent:GetRight() or 0) * us
    else
        fits = (GameTooltip:GetLeft() or 0) * gs - need >= 0
    end
    local prev = GameTooltip
    if fits then
        for _, t in ipairs(shown) do
            t:ClearAllPoints()
            if besideSide == "right" then t:SetPoint("TOPLEFT", prev, "TOPRIGHT", 2, 0)
            else t:SetPoint("TOPRIGHT", prev, "TOPLEFT", -2, 0) end
            prev = t
        end
        return
    end
    -- No room beside it: stack them under the tooltip (or above it, if
    -- they'd run off the bottom of the screen), never over it.
    local height = 0
    for _, t in ipairs(shown) do height = height + (t:GetHeight() + 18) * t:GetEffectiveScale() end
    local below = (GameTooltip:GetBottom() or 0) * gs - height >= 0
    for _, t in ipairs(shown) do
        t:ClearAllPoints()
        local edge = besideSide == "right" and "LEFT" or "RIGHT"
        -- Leave room for the "Equipped" label WoW draws above each one.
        if below then t:SetPoint("TOP" .. edge, prev, "BOTTOM" .. edge, 0, -18)
        else t:SetPoint("BOTTOM" .. edge, prev, "TOP" .. edge, 0, 18) end
        prev = t
    end
end
local comparisonHooked
local function hookComparisons()
    if comparisonHooked then return end
    comparisonHooked = true
    GameTooltip:HookScript("OnHide", function() besideSide = nil end)
    -- Our lines (and Shift details) widen the tooltip after WoW placed the
    -- comparisons: check the fit again, or the screen edge pushes them over it.
    GameTooltip:HookScript("OnSizeChanged", function() if besideSide then placeComparisons() end end)
    if TooltipComparisonManager and TooltipComparisonManager.AnchorShoppingTooltips then
        hooksecurefunc(TooltipComparisonManager, "AnchorShoppingTooltips", placeComparisons)
    end
    if GameTooltip_AnchorComparisonTooltips then
        hooksecurefunc("GameTooltip_AnchorComparisonTooltips", placeComparisons)
    end
    if GameTooltip_ShowCompareItem then
        hooksecurefunc("GameTooltip_ShowCompareItem", placeComparisons)
    end
end

-- Row tooltips sit beside the window, level with the row, so they never
-- cover the window's close button or the rows you're reading.
local function tipBeside(row)
    local owner = frame or row
    GameTooltip:SetOwner(row, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local right = owner:GetRight() or 0
    local screen = UIParent:GetRight() or 1920
    -- Level with the row (row and window share a scale).
    local dy = math.min(0, ((row:GetTop() or 0) - (owner:GetTop() or 0)))
    local onRight = right * owner:GetEffectiveScale() + 320 * UIParent:GetEffectiveScale() < screen * UIParent:GetEffectiveScale()
    if onRight then
        GameTooltip:SetPoint("TOPLEFT", owner, "TOPRIGHT", 6, dy)
    else
        GameTooltip:SetPoint("TOPRIGHT", owner, "TOPLEFT", -6, dy)
    end
    hookComparisons()
    besideSide, besideOwner = onRight and "right" or "left", row
    -- In case this client places comparisons some other way: once more
    -- next frame (a no-op when they're already in place).
    C_Timer.After(0, placeComparisons)
end

----------------------------------------------------------------------
-- Widget pools
----------------------------------------------------------------------
local pools = {}
local y = 0

local function acquire(kind, create)
    local pool = pools[kind]
    if not pool then pool = { used = 0 } pools[kind] = pool end
    pool.used = pool.used + 1
    local w = pool[pool.used]
    if not w then w = create() pool[pool.used] = w end
    w:ClearAllPoints()
    w:Show()
    return w
end

local function resetPools()
    for _, pool in pairs(pools) do
        for i = 1, #pool do pool[i]:Hide() end
        pool.used = 0
    end
    y = 0
end

local function place(w, h, indent)
    w:SetPoint("TOPLEFT", content, "TOPLEFT", indent or 0, -y)
    w:SetWidth(CONTENT_W - (indent or 0))
    w:SetHeight(h)
    y = y + h
end

local function newBackdrop(parent, r, g, b, a)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(r, g, b, a)
    f:SetBackdropBorderColor(1, 1, 1, 0.08)
    return f
end

----------------------------------------------------------------------
-- Page builder
----------------------------------------------------------------------
local P = {}
ns.PageKit = P   -- (for checking the addon: the tests read what pages draw)

----------------------------------------------------------------------
-- Sections: each page splits into tabs (P.Section). Only the selected
-- section is drawn, so pages stay short. The tab bar is drawn where the
-- first section starts, after the page has listed all its sections.
----------------------------------------------------------------------
local sectionState = {}   -- page name -> selected section name
local tabRows = {}        -- page name -> how many rows its tab bar used
local sec = {}
local function resetSections() sec = { list = {}, skipping = false, found = false, tabsY = nil } end
resetSections()

-- name: section key; label: tab text (defaults to name); order: tab position (lower first).
-- Sections left out of a page opened from a WoW window, because that window
-- already shows them (the Character window shows your gear and stats).
-- Beside a WoW window, only what you can act on there: beside your bags,
-- the sell/auction/disenchant lists (the keep lists are on the full Bags page).
local DOCK_HIDE = { Gear = { Equipped = true, Spec = true }, Bags = { KEEP = true } }
-- Tabs that only repeat a WoW window (the Character window, the talent tree).
local ALWAYS_HIDE = { Gear = { Equipped = true }, Talents = { Taken = true } }

function P.Section(name, label, order)
    -- Developer builds: time each section of a page ("render Gear > Chase"),
    -- to find which part of a slow draw costs the most.
    local st = ns.sectionTimer
    if st then
        ns.Measure("render " .. tostring(current) .. " > " .. st.name, st.t)
        st.name, st.section, st.t = name, name, ns.Now()
    end
    if (docked and DOCK_HIDE[current] and DOCK_HIDE[current][name]) or (ALWAYS_HIDE[current] and ALWAYS_HIDE[current][name]) then
        sec.skipping = true
        return false
    end
    if not sec.tabsY then
        sec.tabsY = y
        ns.tabsY = y
        -- Room for the tab bar: one row, or as many as this page needed last time.
        local rowsLast = tabRows[current] or 1
        if rowsLast > 0 then y = y + 52 + 46 * (rowsLast - 1) end
    end
    local seen = false
    for _, s in ipairs(sec.list) do if s.name == name then seen = true break end end
    if not seen then sec.list[#sec.list + 1] = { name = name, label = label or name, order = order or (#sec.list + 1) } end
    sec.skipping = sectionState[current] ~= name
    if not sec.skipping then sec.found = true end
    -- True when this tab is the one showing: a page can skip working out
    -- the others' contents ("if P.Section(...) then ... end").
    return not sec.skipping
end

function P.Header(text, right)
    if sec.skipping then return end
    local w = acquire("header", function()
        local f = CreateFrame("Frame", nil, content)
        f.text = f:CreateFontString(nil, "OVERLAY")
        f.text:SetFontObject(fontOf("title"))
        f.text:SetPoint("TOPLEFT", 2, -6)
        f.text:SetJustifyH("LEFT")
        f.right = f:CreateFontString(nil, "OVERLAY")
        f.right:SetFontObject(fontOf("small"))
        f.line = f:CreateTexture(nil, "ARTWORK")
        f.line:SetColorTexture(1, 1, 1, 0.08)
        f.line:SetHeight(1)
        f.line:SetPoint("BOTTOMLEFT", 0, 2)
        f.line:SetPoint("BOTTOMRIGHT", 0, 2)
        return f
    end)
    if y > 0 then y = y + 10 end
    w.text:SetText(text)
    w.right:SetText(right or "")
    w.right:SetTextColor(0.62, 0.63, 0.66)
    w.right:ClearAllPoints()
    local h = 30
    -- If the title and the right-hand text would collide, put the right text underneath.
    if right and right ~= "" and w.text:GetStringWidth() + w.right:GetStringWidth() + 24 > CONTENT_W then
        w.right:SetPoint("TOPLEFT", w.text, "BOTTOMLEFT", 0, -3)
        h = 46
    else
        w.right:SetPoint("TOPRIGHT", -4, -9)
    end
    place(w, h)
    y = y + 4
end

-- A smaller heading inside a section.
function P.SubHeader(text)
    if sec.skipping then return end
    local w = acquire("subheader", function()
        local f = CreateFrame("Frame", nil, content)
        f.text = f:CreateFontString(nil, "OVERLAY")
        f.text:SetFontObject(fontOf("heading"))
        f.text:SetPoint("BOTTOMLEFT", 2, 3)
        return f
    end)
    w.text:SetText(text)
    if y > 0 then y = y + 6 end
    place(w, 24)
end

-- tiles: { { value, label, hex color } ... }
function P.Tiles(tiles)
    if sec.skipping then return end
    local n = #tiles
    local gap = 8
    local tw = (CONTENT_W - gap * (n - 1)) / n
    for i, t in ipairs(tiles) do
        local w = acquire("tile", function()
            local f = newBackdrop(content, 0.12, 0.13, 0.16, 0.95)
            f.value = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
            f.value:SetPoint("TOPLEFT", 10, -10)
            f.value:SetPoint("RIGHT", -8, 0)
            f.value:SetJustifyH("LEFT")
            f.value:SetWordWrap(false)
            f.label = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            f.label:SetWordWrap(false)
            f.label:SetPoint("BOTTOMLEFT", 10, 9)
            f.label:SetPoint("RIGHT", -8, 0)
            f.label:SetJustifyH("LEFT")
            return f
        end)
        TH.SkinTooltip(w, 0.7)
        w.value:SetFontObject("GameFontHighlightLarge")
        w.value:SetText(t[3] and color(t[3], t[1]) or t[1])
        -- Long values (e.g. a spec name) drop to a smaller font instead of being cut off.
        if w.value:GetStringWidth() > tw - 18 then w.value:SetFontObject("GameFontHighlight") end
        w.label:SetText(t[2])
        w:SetPoint("TOPLEFT", content, "TOPLEFT", (i - 1) * (tw + gap), -y)
        w:SetSize(tw, 54)
    end
    y = y + 54 + 6
end

-- opts: { icon, link, title, sub, right, onClick, tip }
-- Rows that open in place: give them a `key` plus `more` (extra lines, a
-- string or a list) and/or `actions` (buttons, as for P.Choices) and/or
-- `children` (rows, or a function returning them, drawn indented: a zone
-- opening into its quests). Tapping the row shows them underneath;
-- tapping again closes it.
-- The map pin WoW uses for your own waypoint (modern clients); else a map icon.
local PIN_ATLAS = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Waypoint-MapPin-ChatIcon") and "Waypoint-MapPin-ChatIcon" or nil
local rowIndex = 0
local openRows = {}
local noteLink   -- (defined below, before any page is drawn)
function P.Row(opts)
    if sec.skipping then return end
    if noteLink then noteLink(opts.link) noteLink(opts.title) noteLink(opts.sub) end

    local expandable = opts.key and (opts.more or opts.actions or opts.moreTable or opts.children) and true or false
    if expandable then
        local key = current .. ":" .. opts.key
        opts.onClick = function()
            openRows[key] = not openRows[key] or nil
            ns.rowOpening = openRows[key] and key or nil
            ns.RenderUI()
            -- Opened near the bottom: scroll so its details and buttons show
            -- (not hidden under the footer).
            C_Timer.After(0, function()
                local ry = ns.rowY
                ns.rowY, ns.rowOpening = nil, nil
                if not (ry and scroll) then return end
                local top, h = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
                local want = ry + 190
                if want > top + h then
                    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, math.max(0, want - h, 0)))
                end
            end)
        end
        opts.open = openRows[key] and true or false
        if ns.rowOpening == key then ns.rowY = y end
    end
    local w = acquire("row", function()
        local f = CreateFrame("Button", nil, content)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints()
        f.div = f:CreateTexture(nil, "BORDER")
        f.div:SetPoint("BOTTOMLEFT", 0, 0)
        f.div:SetPoint("BOTTOMRIGHT", 0, 0)
        f.div:SetHeight(1)
        f.hl = f:CreateTexture(nil, "HIGHLIGHT")
        f.hl:SetAllPoints()
        f.hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        f.hl:SetBlendMode("ADD")
        f.hl:SetAlpha(0.45)
        -- WoW icons in a thin frame (item quality color for items).
        f.iconFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
        f.iconFrame:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f.iconFrame:SetSize(30, 30)
        f.iconFrame:SetPoint("LEFT", 6, 0)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetPoint("TOPLEFT", f.iconFrame, "TOPLEFT", 1, -1)
        f.icon:SetPoint("BOTTOMRIGHT", f.iconFrame, "BOTTOMRIGHT", -1, 1)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.title:SetFontObject(fontOf("body"))
        f.title:SetJustifyH("LEFT")
        f.title:SetWordWrap(true)
        if f.title.SetMaxLines then f.title:SetMaxLines(2) end
        f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.sub:SetFontObject(fontOf("small"))
        f.sub:SetTextColor(0.62, 0.63, 0.66)
        f.sub:SetJustifyH("LEFT")
        f.sub:SetWordWrap(true)
        if f.sub.SetMaxLines then f.sub:SetMaxLines(4) end
        f.sub2 = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.sub2:SetFontObject(fontOf("small"))
        f.sub2:SetTextColor(0.62, 0.63, 0.66)
        f.sub2:SetJustifyH("LEFT")
        f.sub2:SetWordWrap(true)
        if f.sub2.SetMaxLines then f.sub2:SetMaxLines(3) end
        f.sub3 = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.sub3:SetFontObject(fontOf("small"))
        f.sub3:SetTextColor(0.62, 0.63, 0.66)
        f.sub3:SetJustifyH("LEFT")
        f.sub3:SetWordWrap(true)
        if f.sub3.SetMaxLines then f.sub3:SetMaxLines(3) end
        f.right = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.right:SetFontObject(fontOf("body"))
        f.right:SetJustifyH("RIGHT")
        f.right:SetWordWrap(false)
        f.arrow = f:CreateTexture(nil, "ARTWORK")
        f.arrow:SetSize(12, 12)
        f.arrow:SetPoint("RIGHT", -6, 0)
        f.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
        f.arrow:SetVertexColor(0.55, 0.56, 0.6)
        -- A row with details and a place: a map pin button at its top right
        -- (the row itself still opens the details).
        f.pinBtn = CreateFrame("Button", nil, f)
        f.pinBtn:SetSize(22, 22)
        f.pinBtn:SetPoint("TOPRIGHT", -22, -2)
        f.pinBtn.icon = f.pinBtn:CreateTexture(nil, "ARTWORK")
        f.pinBtn.icon:SetSize(14, 14)
        f.pinBtn.icon:SetPoint("CENTER")
        if PIN_ATLAS then f.pinBtn.icon:SetAtlas(PIN_ATLAS) else f.pinBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01") end
        f.pinBtn.hl = f.pinBtn:CreateTexture(nil, "HIGHLIGHT")
        f.pinBtn.hl:SetAllPoints()
        f.pinBtn.hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        f.pinBtn.hl:SetBlendMode("ADD")
        f.pinBtn.tip = "Show it on the map"
        f.pinBtn:SetScript("OnEnter", function(self)
            tipBeside(self)
            GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        f.pinBtn:SetScript("OnLeave", GameTooltip_Hide)
        f.pinBtn:SetScript("OnClick", function(self)
            GameTooltip:Hide()
            if self.spot then ns.Pins.Show(self.spot) end
        end)
        f:RegisterForClicks("LeftButtonUp")
        f:SetScript("OnEnter", function(self)
            if self.link then
                tipBeside(self)
                GameTooltip:SetHyperlink(self.link)
                if self.tip then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(self.tip, 1, 1, 1, true)
                end
                GameTooltip:Show()
                placeComparisons()
            elseif self.tip then
                tipBeside(self)
                GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        f:SetScript("OnLeave", GameTooltip_Hide)
        f:SetScript("OnMouseDown", dragStart)
        f:SetScript("OnClick", function(self)
            if wasDrag() then return end
            GameTooltip:Hide()   -- on a touch screen there's no "mouse left" to hide it
            if self.link and IsModifiedClick() and HandleModifiedItemClick then
                HandleModifiedItemClick(self.link)
            elseif self.onClick then
                self.onClick()
            elseif self.link and ItemRefTooltip then
                -- Tap: pin the full item tooltip (works without hover on touch screens).
                pcall(function()
                    if not ItemRefTooltip:IsShown() then ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
                    ItemRefTooltip:SetHyperlink(self.link)
                    ItemRefTooltip:Show()
                end)
            end
        end)
        return f
    end)
    rowIndex = rowIndex + 1
    w.bg:SetColorTexture(0, 0, 0, 0)
    w.div:SetColorTexture(1, 1, 1, 0.04)
    w.link, w.tip, w.onClick = opts.link, opts.tip, opts.onClick
    local icon = opts.icon or (opts.link and itemIcon(opts.link))
    local x = 10
    if icon then
        w.icon:SetTexture(icon) w.icon:Show() w.iconFrame:Show() x = 46
        local q = opts.link and select(3, C.GetItemInfo(opts.link))
        local qr, qg, qb = 0.30, 0.31, 0.34
        if q and q >= 2 and GetItemQualityColor then qr, qg, qb = GetItemQualityColor(q) end
        w.iconFrame:SetBackdropBorderColor(qr, qg, qb, 1)
    else
        w.icon:Hide() w.iconFrame:Hide()
    end
    -- Text wraps instead of trailing off; the row grows to fit.
    local indent = opts.indent or 0
    local rowW = CONTENT_W - indent
    -- Two columns at the right, the same on every row: the map pin, then the
    -- arrow (pin then >). Pins line up with pins, arrows with arrows, and
    -- the labels beside them end at the same spot. (2026-12-06: pins
    -- zigzagged; labels out of line; then the pin sat on top of the >.)
    local hasSide = opts.onClick ~= nil or opts.pinAt ~= nil
    local rightPad = hasSide and 44 or 10
    -- (Every row's label ends at the same edge, arrow or not: Money's
    -- "19g 72s" and "4g 95s" didn't line up. Audit, 2026-12-06.)
    -- (Beside a WoW window (narrow) a row with no pin or arrow doesn't keep
    -- their space: titles wrapped a word per line. Review, 2026-12-06.)
    local labelPad = (docked and not hasSide and not opts.rightCol) and 10 or 44
    w.right:ClearAllPoints()
    w.right:SetText(opts.right or "")
    local rightW = opts.right and math.min(200, w.right:GetStringWidth() + 4) or 0
    -- A column (rightCol: its width): left-aligned at the same spot on every
    -- row, so the Big / Good / Small arrows line up down a list (they were
    -- right-aligned, each arrow at a different spot; 2026-12-06).
    if opts.rightCol and opts.right then rightW = math.max(rightW, opts.rightCol) end
    w.right:SetJustifyH(opts.rightCol and "LEFT" or "RIGHT")
    w.right:SetWidth(math.max(rightW, 1))
    -- Centered vertically, in line with the arrow.
    w.right:SetPoint("TOPRIGHT", -labelPad, -7)   -- beside the title, so lines below can use the full width
    local textW = rowW - x - rightPad - 6
    local titleW = rowW - x - (opts.right and labelPad or rightPad) - 6 - (rightW > 0 and (rightW + 10) or 0)

    w.title:ClearAllPoints()
    w.title:SetPoint("TOPLEFT", x, -7)
    w.title:SetWidth(titleW)
    w.title:SetText(opts.title or (opts.link or ""))
    local h = 7 + w.title:GetStringHeight()
    local prev = w.title
    for _, key in ipairs({ "sub", "sub2", "sub3" }) do
        local fs, text = w[key], opts[key]
        fs:ClearAllPoints()
        if text and text ~= "" then
            fs:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -3)
            fs:SetWidth(textW)
            fs:SetText(text)
            fs:Show()
            h = h + 3 + fs:GetStringHeight()
            prev = fs
        else
            fs:Hide()
        end
    end
    h = math.max(h + 8, icon and 42 or 40)
    -- Anything still cut off: show the full text on hover or tap.
    if not opts.link and not opts.tip and w.title.IsTruncated then
        local cut = w.title:IsTruncated()
        for _, k in ipairs({ "sub", "sub2", "sub3" }) do
            if w[k]:IsShown() and w[k]:IsTruncated() then cut = true end
        end
        if cut then
            local full = {}
            for _, k in ipairs({ "title", "sub", "sub2", "sub3" }) do
                if opts[k] and opts[k] ~= "" then full[#full + 1] = opts[k] end
            end
            w.tip = table.concat(full, "\n")
        end
    end
    -- A row whose tap shows it on the map (a quest): a map pin, not the
    -- arrow that opens or expands (2026-12-06: the arrow no longer said
    -- what a tap does). Rows are reused: set it back each time.
    w.pin = opts.pin and opts.onClick ~= nil or nil
    if w.pin then
        if PIN_ATLAS then w.arrow:SetAtlas(PIN_ATLAS) else w.arrow:SetTexture("Interface\\Icons\\INV_Misc_Map_01") end
        w.arrow:SetSize(14, 14)
        w.arrow:SetVertexColor(1, 1, 1)
        if w.arrow.SetRotation then w.arrow:SetRotation(0) end
        -- In the pin column, on the title line with the label (the arrow
        -- column stays empty: a tap shows the map).
        w.arrow:ClearAllPoints()
        w.arrow:SetPoint("TOPRIGHT", -23, -7)
    else
        w.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
        w.arrow:SetSize(12, 12)
        w.arrow:ClearAllPoints()
        -- (On the title line, level with the label and the pin: centered on
        -- a two-line row, they sat between the lines. Tour, 2026-12-06.)
        w.arrow:SetPoint("TOPRIGHT", -6, -8)
        w.arrow:SetVertexColor(0.55, 0.56, 0.6)
        if w.arrow.SetRotation then w.arrow:SetRotation(opts.open and -math.pi / 2 or 0) end
    end
    w.arrow:SetShown(opts.onClick ~= nil)
    w.pinBtn.spot = opts.pinAt
    w.pinBtn:SetShown(opts.pinAt ~= nil)
    if opts.pinAt then
        -- (The pin column, left of the arrow's.)
        w.pinBtn:ClearAllPoints()
        w.pinBtn:SetPoint("TOPRIGHT", -19, -3)
    end
    place(w, h, indent)
    y = y + 2
    if opts.open then
        local lines = opts.more
        if type(lines) == "function" then lines = lines() end
        if type(lines) == "table" then
            local kept = {}
            for _, l in ipairs(lines) do if l and l ~= "" then kept[#kept + 1] = l end end
            lines = table.concat(kept, "\n")
        end
        if lines and lines ~= "" then P.Detail(lines, (opts.indent or 0) + 46) end
        if opts.moreTable then P.DetailTable(opts.moreTable, (opts.indent or 0) + 46) end
        local acts = opts.actions
        if type(acts) == "function" then acts = acts() end
        if acts and #acts > 0 then P.Choices(nil, acts, (opts.indent or 0) + 46, true) end
        local kids = opts.children
        if type(kids) == "function" then kids = kids() end
        for _, k in ipairs(kids or {}) do
            k.indent = (opts.indent or 0) + 28
            P.Row(k)
        end
        y = y + 4
    end
    return w
end
-- Open (or close) a row from elsewhere: "See the quests" opening a zone.
function P.SetRowOpen(page, key, open) openRows[page .. ":" .. key] = open and true or nil end
function P.IsRowOpen(page, key) return openRows[page .. ":" .. key] and true or false end

-- A small table under an opened row: { header = { "Spell", "Level", "Cost" },
-- rows = { { "Smite", "34", "1g 8s" }, ... }, note = "..." }. The first column is
-- left-aligned, the middle one centered, the last right-aligned.
function P.DetailTable(tbl, indent)
    if sec.skipping then return end
    indent = indent or 0
    local width = CONTENT_W - indent - 24
    local function line(cells, isHeader)
        local w = acquire("dtrow", function()
            local f = CreateFrame("Frame", nil, content)
            f.c1 = f:CreateFontString(nil, "OVERLAY")
            f.c2 = f:CreateFontString(nil, "OVERLAY")
            f.c3 = f:CreateFontString(nil, "OVERLAY")
            for _, fs in ipairs({ f.c1, f.c2, f.c3 }) do fs:SetFontObject(fontOf("small")) fs:SetWordWrap(false) end
            f.c1:SetJustifyH("LEFT")
            f.c2:SetJustifyH("CENTER")
            f.c3:SetJustifyH("RIGHT")
            f.line = f:CreateTexture(nil, "BORDER")
            f.line:SetPoint("BOTTOMLEFT") f.line:SetPoint("BOTTOMRIGHT") f.line:SetHeight(1)
            return f
        end)
        w.c1:ClearAllPoints() w.c2:ClearAllPoints() w.c3:ClearAllPoints()
        w.c1:SetPoint("LEFT", 0, 0)   w.c1:SetWidth(width * 0.58)
        w.c2:SetPoint("LEFT", width * 0.58, 0) w.c2:SetWidth(width * 0.18)
        w.c3:SetPoint("RIGHT", 0, 0)  w.c3:SetWidth(width * 0.24)
        w.c1:SetText(cells[1] or "") w.c2:SetText(cells[2] or "") w.c3:SetText(cells[3] or "")
        local r, g, b = 0.86, 0.86, 0.88
        if isHeader then r, g, b = 0.55, 0.56, 0.6 end
        for _, fs in ipairs({ w.c1, w.c2, w.c3 }) do fs:SetTextColor(r, g, b) end
        w.line:SetColorTexture(1, 1, 1, isHeader and 0.10 or 0.04)
        place(w, 20, indent)
        w:SetWidth(width)
    end
    if tbl.header then line(tbl.header, true) end
    for _, cells in ipairs(tbl.rows or {}) do line(cells) end
    if tbl.note then P.Detail(color(GRAY, tbl.note), indent) end
    y = y + 4
end

-- Extra lines under an opened row.
function P.Detail(text, indent)
    if sec.skipping then return end
    local w = acquire("detail", function()
        local f = CreateFrame("Frame", nil, content)
        f.text = f:CreateFontString(nil, "OVERLAY")
        f.text:SetFontObject(fontOf("small"))
        f.text:SetPoint("TOPLEFT", 0, -2)
        f.text:SetJustifyH("LEFT")
        f.text:SetJustifyV("TOP")
        f.text:SetSpacing(3)
        return f
    end)
    w.text:SetWidth(CONTENT_W - (indent or 0) - 8)
    w.text:SetText(text)
    w.text:SetTextColor(0.80, 0.80, 0.82)
    place(w, w.text:GetStringHeight() + 8, indent)
end


-- A label followed by toggle buttons: { { label, active, onClick } ... }
function P.Choices(label, choices, indent, compact)
    if sec.skipping then return end
    -- The label sits on its own line so long labels never run into the options.
    if label and label ~= "" then
        local holder = acquire("choiceLabel", function()
            local f = CreateFrame("Frame", nil, content)
            f.text = f:CreateFontString(nil, "OVERLAY")
            f.text:SetFontObject(GameFontNormal)
            f.text:SetPoint("BOTTOMLEFT", 2, 3)
            f.text:SetJustifyH("LEFT")
            return f
        end)
        holder.text:SetText((label:gsub(":$", "")))
        -- (Wraps rather than running off the page's edge: in game,
        -- 2026-12-05, three Settings labels were cut off mid-word.)
        holder.text:SetWidth(CONTENT_W - 4)
        holder.text:SetWordWrap(true)
        local h = math.max(20, math.ceil(holder.text:GetStringHeight() or 0) + 4)
        holder:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        holder:SetSize(CONTENT_W, h)
        y = y + h + 2
    end
    indent = indent or 0
    -- Picking one of several (every choice has active = true/false, no kind):
    -- radio buttons. Anything else is a row of slim action buttons.
    local isRadio = #choices >= 2
    for _, ch in ipairs(choices) do
        if ch.kind or ch.active == nil then isRadio = false end
    end
    local x, rowY = indent, y
    if isRadio then
        for _, ch in ipairs(choices) do
            local r = acquire("radio", function()
                local f = CreateFrame("Button", nil, content)
                f.ring = f:CreateTexture(nil, "ARTWORK")
                f.ring:SetSize(20, 20)
                f.ring:SetPoint("LEFT", 4, 0)
                f.ring:SetTexture("Interface\\Buttons\\UI-RadioButton")
                f.text = f:CreateFontString(nil, "OVERLAY")
                f.text:SetFontObject(fontOf("body"))
                f.text:SetPoint("LEFT", f.ring, "RIGHT", 6, 0)
                local hl = f:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 1, 1, 0.05)
                f.hl = hl
                -- The chosen option gets a soft gold backing, so it reads as "on" at a glance.
                f.sel = f:CreateTexture(nil, "BACKGROUND")
                f.sel:SetAllPoints()
                f.sel:SetColorTexture(1, 0.82, 0, 0.12)
                f:SetScript("OnMouseDown", dragStart)
                f:SetScript("OnClick", function(self) if not wasDrag() and self.fn then self.fn() end end)
                return f
            end)
            r.sel:SetShown(ch.active and true or false)
            -- On a touch screen the pointer stays where you tapped, so a hover
            -- glow would look like a second choice: no hover glow there.
            r.hl:SetShown(not ns.db.settings.touch)
            r.text:SetText(ch.label)
            -- UI-RadioButton holds four 16px states: off, on, highlight, disabled.
            if ch.active then r.ring:SetTexCoord(0.25, 0.5, 0, 1) else r.ring:SetTexCoord(0, 0.25, 0, 1) end
            -- Chosen in gold, the others in white (readable); the whole label is the tap target.
            if ch.active then r.text:SetFontObject(GameFontNormal) else r.text:SetFontObject(GameFontHighlight) end
            local w = r.text:GetStringWidth() + 44
            if x + w > CONTENT_W and x > indent then x, rowY = indent, rowY + 36 end
            r:SetPoint("TOPLEFT", content, "TOPLEFT", x, -rowY)
            r:SetSize(w, 34)
            r.fn = ch.onClick
            x = x + w + 10
        end
        y = rowY + 40
        return
    end
    for _, ch in ipairs(choices) do
        local b = acquire("choice", function()
            local f = flatButton(content)
            f:SetScript("OnMouseDown", dragStart)
            f:SetScript("OnClick", function(self) if not wasDrag() and self.fn then self.fn() end end)
            return f
        end)
        -- Slim buttons everywhere.
        b:SetLabel(ch.label)
        local w = math.max(48, b.text:GetStringWidth() + 18)
        local bh = 24
        if x + w > CONTENT_W and x > indent then x, rowY = indent, rowY + bh + 8 end
        b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -rowY)
        b:SetSize(w, bh)
        -- kind: "primary", "danger", "plain"; "secondary" otherwise.
        b:SetKind(ch.kind or (ch.active and "selected" or "secondary"))
        b.fn = ch.onClick
        x = x + w + 6
    end
    y = rowY + (compact and 30 or 34)
end

-- The "Next up" card: one highlighted suggestion with one main button and
-- "Not now". opts: { icon, title, sub, button, action, onSkip }
-- Who you're playing: portrait, "Welcome back", race, class (in its color),
-- spec, zone, progress to the next level, and gold with the safety net.
local headerWidget, fillHeader
function P.CharacterHeader()
    if sec.skipping then return end
    local w = acquire("charheader", function()
        local f = CreateFrame("Frame", nil, content)
        f.portrait = f:CreateTexture(nil, "ARTWORK")
        f.portrait:SetSize(54, 54)
        f.portrait:SetPoint("TOPLEFT", 2, -2)
        f.badge = CreateFrame("Frame", nil, f, "BackdropTemplate")
        f.badge:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f.badge:SetSize(26, 16)
        f.badge:SetPoint("BOTTOMRIGHT", f.portrait, "BOTTOMRIGHT", 6, -2)
        f.level = f.badge:CreateFontString(nil, "OVERLAY")
        f.level:SetFontObject(fontOf("small"))
        f.level:SetPoint("CENTER", 0, 0)
        f.title = f:CreateFontString(nil, "OVERLAY")
        f.title:SetFontObject(fontOf("title"))
        f.title:SetPoint("TOPLEFT", 68, -4)
        f.title:SetJustifyH("LEFT")
        f.line = f:CreateFontString(nil, "OVERLAY")
        f.line:SetFontObject(fontOf("small"))
        f.line:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
        f.line:SetJustifyH("LEFT")
        f.xpbg = f:CreateTexture(nil, "BACKGROUND")
        f.xpbg:SetPoint("TOPLEFT", f.line, "BOTTOMLEFT", 0, -7)
        f.xpbg:SetHeight(4)
        f.xp = f:CreateTexture(nil, "ARTWORK")
        f.xp:SetPoint("TOPLEFT", f.xpbg, "TOPLEFT")
        f.xp:SetHeight(4)
        f.rested = f:CreateTexture(nil, "ARTWORK", nil, -1)
        f.rested:SetPoint("TOPLEFT", f.xp, "TOPRIGHT")
        f.rested:SetHeight(4)
        f.money = f:CreateFontString(nil, "OVERLAY")
        f.money:SetFontObject(fontOf("heading"))
        f.money:SetPoint("TOPRIGHT", -2, -6)
        f.money:SetJustifyH("RIGHT")
        f.net = f:CreateFontString(nil, "OVERLAY")
        f.net:SetFontObject(fontOf("small"))
        f.net:SetPoint("TOPRIGHT", f.money, "BOTTOMRIGHT", 0, -4)
        f.net:SetJustifyH("RIGHT")
        return f
    end)
    headerWidget = w
    fillHeader(w)
    place(w, math.max(62, 4 + w.title:GetStringHeight() + 4 + w.line:GetStringHeight() + 7 + 4 + 6))
    y = y + 10
end
-- The header's words and bars: your level, progress to the next one and
-- gold. On XP and gold changes only this is redone (ns.UpdateHeader), not
-- the whole Overview.
fillHeader = function(w)
    local t = TH.Get()
    SetPortraitTexture(w.portrait, "player")
    local level = UnitLevel("player")
    w.badge:SetBackdropColor(rgb(t.window))
    w.badge:SetBackdropBorderColor(rgb(t.border))
    w.level:SetText(level)
    local first = UnitName("player") or (ns.char and ns.char.name) or ""
    w.title:SetText("Welcome back, " .. color(t.classHex, first))
    w.title:SetTextColor(1, 1, 1)
    local race = UnitRace("player") or ""
    local className = UnitClass("player") or ""
    local spec = ns.GetSpec and ns:GetSpec()
    local bits = { race .. " " .. color(t.classHex, className) }
    if spec and spec.name and spec.name ~= "Unknown" then bits[#bits + 1] = spec.name end
    local zone = GetZoneText and GetZoneText()
    if zone and zone ~= "" then bits[#bits + 1] = "in " .. zone end
    local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    local s = ns.Quests.XPStats()
    local pct = (s.max and s.max > 0) and (s.xp / s.max) or 0
    if level < maxLevel then
        bits[#bits + 1] = string.format("%d%% to level %d", math.floor(pct * 100), level + 1)
            .. ((s.perHour and s.eta) and (", about " .. ns.Duration(s.eta)) or "")
    end
    w.title:SetWidth(CONTENT_W - 68 - 110)
    w.line:SetWidth(CONTENT_W - 68 - 110)
    w.line:SetWordWrap(true)
    w.line:SetText(table.concat(bits, color(GRAY, "  ·  ")))
    w.line:SetTextColor(0.62, 0.63, 0.66)
    -- Money and the safety net on the right.
    local money = GetMoney()
    local reserve = ns.Gold.Reserve()
    w.money:SetText(M(money))
    w.net:SetText(money >= reserve and color(GREEN, "safety net covered")
        or color(GRAY, string.format("safety net %d%%", math.floor(money / math.max(reserve, 1) * 100))))
    local barW = CONTENT_W - 68 - 110
    w.xpbg:SetWidth(barW)
    w.xpbg:SetColorTexture(1, 1, 1, 0.08)
    local shown = level < maxLevel
    w.xpbg:SetShown(shown) w.xp:SetShown(shown) w.rested:SetShown(shown)
    w.xp:SetWidth(math.max(1, barW * pct))
    w.xp:SetColorTexture(0.73, 0.64, 1, 1)
    local rested = math.min((s.rested or 0) / math.max(s.max or 1, 1), 1 - pct)
    w.rested:SetWidth(math.max(0.01, barW * rested))
    w.rested:SetColorTexture(0.35, 0.55, 1, 0.6)
end
-- XP or gold changed while the Overview shows: refresh its header in place.
function ns.UpdateHeader()
    if headerWidget and headerWidget:IsShown() then fillHeader(headerWidget) return true end
end

function P.Hero(opts)
    if sec.skipping then return end
    local w = acquire("hero", function()
        local f = newBackdrop(content, 0.12, 0.13, 0.15, 1)
        f.edge = f:CreateTexture(nil, "ARTWORK")
        f.edge:SetPoint("TOPLEFT", 0, 0)
        f.edge:SetPoint("BOTTOMLEFT", 0, 0)
        f.edge:SetWidth(3)
        f.iconFrame = CreateFrame("Frame", nil, f, "BackdropTemplate")
        f.iconFrame:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        f.iconFrame:SetSize(30, 30)
        f.iconFrame:SetPoint("LEFT", 12, 0)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetPoint("TOPLEFT", f.iconFrame, "TOPLEFT", 1, -1)
        f.icon:SetPoint("BOTTOMRIGHT", f.iconFrame, "BOTTOMRIGHT", -1, 1)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.kicker = f:CreateFontString(nil, "OVERLAY")
        f.kicker:SetFontObject(fontOf("small"))
        f.kicker:SetText("Next up")
        f.title = f:CreateFontString(nil, "OVERLAY")
        f.title:SetFontObject(GameFontHighlight)
        f.title:SetJustifyH("LEFT")
        f.sub = f:CreateFontString(nil, "OVERLAY")
        f.sub:SetFontObject(fontOf("small"))
        f.sub:SetJustifyH("LEFT")
        f.sub:SetTextColor(0.62, 0.63, 0.66)
        f.sub:SetWordWrap(true)
        if f.sub.SetMaxLines then f.sub:SetMaxLines(3) end   -- three lines, so narrow (docked) cards say it all
        f.main = flatButton(f)
        f.main:SetHeight(24)

        f.main:SetKind("primary")
        f.main:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
        f.main:HookScript("OnEnter", function(self)
            if not self.tip then return end
            tipBeside(self)
            GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        f.main:HookScript("OnLeave", GameTooltip_Hide)
        f.skip = flatButton(f)
        f.skip:SetHeight(24)

        f.skip:SetKind("plain")
        f.skip:SetLabel("Not now")
        f.skip:FitWidth(60)
        f.skip:SetScript("OnClick", function(self) if self.fn then self.fn() end end)
        -- An item card: hover its icon and text for the item's tooltip (with
        -- the game's compare to what you wear) and its details; tap to pin it
        -- (touch screens). (Character tab, 2026-12-06: the top upgrade had no
        -- hover to compare, and no way to see more.)
        f.hit = CreateFrame("Button", nil, f)
        f.hit:SetPoint("TOPLEFT", 0, 0)
        f.hit:SetPoint("BOTTOMLEFT", 0, 0)
        f.hit:RegisterForClicks("LeftButtonUp")
        f.hit:SetScript("OnEnter", function(self)
            if not self.link then return end
            tipBeside(self)
            GameTooltip:SetHyperlink(self.link)
            if self.tip then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(self.tip, 1, 1, 1, true)
            end
            GameTooltip:Show()
            -- The compare with what you wear, without holding Shift: the card
            -- is about whether it's better (2026-12-06: "hover on next up
            -- should show the compare").
            if GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, GameTooltip) end
            placeComparisons()
        end)
        f.hit:SetScript("OnLeave", GameTooltip_Hide)
        f.hit:SetScript("OnClick", function(self)
            GameTooltip:Hide()
            if not self.link then return end
            if IsModifiedClick() and HandleModifiedItemClick then HandleModifiedItemClick(self.link) return end
            pcall(function()
                if not ItemRefTooltip:IsShown() then ItemRefTooltip:SetOwner(UIParent, "ANCHOR_PRESERVE") end
                ItemRefTooltip:SetHyperlink(self.link)
                if self.tip then ItemRefTooltip:AddLine(" ") ItemRefTooltip:AddLine(self.tip, 1, 1, 1, true) end
                ItemRefTooltip:Show()
            end)
        end)
        return f
    end)
    TH.SkinTooltip(w, 0.75)
    w:SetBackdropBorderColor(1, 0.82, 0, 1)   -- gold edge: the one thing to do next
    w.edge:Hide()
    w.iconFrame:SetBackdropBorderColor(1, 0.82, 0, 1)
    w.kicker:SetFontObject(GameFontNormalSmall)
    w.icon:SetTexture(opts.icon or "Interface\\Icons\\INV_Misc_Book_09")
    -- Buttons on the right; text fills the rest.
    local buttonsW = 0
    w.main:ClearAllPoints()
    w.skip:ClearAllPoints()
    -- A card about a place: its button is the map pin (2026-12-06: no
    -- "Show on map" buttons; the pin says it).
    local action, label = opts.action, opts.button or "Show me"
    w.main.isPin, w.main.tip = nil, nil
    w.main:SetKind("primary")
    if opts.pinAt then
        local spot = opts.pinAt
        action = function() ns.Pins.Show(spot) end
        label = PIN_ATLAS and ("|A:" .. PIN_ATLAS .. ":20:20|a") or "|TInterface\\Icons\\INV_Misc_Map_01:20|t"
        w.main.isPin, w.main.tip = true, "Show it on the map"
        -- (Just the pin, like the rows' pin: not a big dark button around it.)
        w.main:SetKind("plain")
    end
    w.main:SetShown(action ~= nil)
    w.skip:SetShown(opts.onSkip ~= nil)
    w.main.fn, w.skip.fn = action, opts.onSkip
    local anchor
    if opts.onSkip then
        w.skip:SetPoint("RIGHT", -8, 0)
        buttonsW = buttonsW + w.skip:GetWidth() + 4
        anchor = w.skip
    end
    if action then
        w.main:SetLabel(label)
        w.main:FitWidth(w.main.isPin and 40 or 80)
        if anchor then w.main:SetPoint("RIGHT", anchor, "LEFT", -4, 0) else w.main:SetPoint("RIGHT", -10, 0) end
        buttonsW = buttonsW + w.main:GetWidth() + 8
    end
    local textX = 52
    local textW = CONTENT_W - textX - buttonsW - 12
    w.kicker:ClearAllPoints()
    w.title:ClearAllPoints()
    w.sub:ClearAllPoints()
    w.title:SetWidth(textW)
    w.title:SetText(opts.title)
    w.sub:SetWidth(textW)
    w.sub:SetText(opts.sub or "")
    local textH = 13 + 2 + w.title:GetStringHeight() + ((opts.sub and opts.sub ~= "") and (2 + w.sub:GetStringHeight()) or 0)
    local h = math.max(48, textH + 16)
    w.kicker:SetPoint("TOPLEFT", textX, -(h - textH) / 2)
    w.title:SetPoint("TOPLEFT", w.kicker, "BOTTOMLEFT", 0, -2)
    w.sub:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -2)
    w.sub:SetShown(opts.sub ~= nil and opts.sub ~= "")
    -- (The item's hover area: icon and text, not the buttons.)
    w.hit.link, w.hit.tip = opts.link, opts.tip
    w.hit:SetShown(opts.link ~= nil)
    w.hit:SetWidth(textX + textW)
    place(w, h)
    y = y + 10
    return w
end

-- A section you can fold away: a row like the others (its title, a count on
-- the right, and the arrow that turns when it's open), not a "+"/"-" bar
-- (the owner disliked those, 2026-12-04). Returns true when it's open (draw
-- its contents after it). Remembered per page.
function P.Fold(key, title, right, defaultOpen)
    if sec.skipping then return false end
    -- (Developer builds: each fold of a section is timed on its own too,
    -- "render Professions > Tailoring / Make money".)
    local st = ns.sectionTimer
    if st and st.section then
        ns.Measure("render " .. tostring(current) .. " > " .. st.name, st.t)
        st.name, st.t = st.section .. " / " .. tostring(title), ns.Now()
    end
    ns.db.ui = ns.db.ui or {}
    ns.db.ui.fold = ns.db.ui.fold or {}
    local id = current .. ":" .. key
    local open = ns.db.ui.fold[id]
    if open == nil then open = defaultOpen and true or false end
    local w = acquire("fold", function()
        local f = CreateFrame("Button", nil, content)
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.text:SetFontObject(fontOf("body"))
        f.text:SetPoint("LEFT", 12, 0)
        f.arrow = f:CreateTexture(nil, "ARTWORK")
        f.arrow:SetSize(12, 12)
        f.arrow:SetPoint("RIGHT", -6, 0)
        f.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
        f.arrow:SetVertexColor(0.55, 0.56, 0.6)
        f.right = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.right:SetFontObject(fontOf("small"))
        f.right:SetTextColor(0.62, 0.63, 0.66)
        f.right:SetPoint("RIGHT", f.arrow, "LEFT", -8, 0)
        f.div = f:CreateTexture(nil, "BORDER")
        f.div:SetPoint("BOTTOMLEFT", 0, 0)
        f.div:SetPoint("BOTTOMRIGHT", 0, 0)
        f.div:SetHeight(1)
        f.div:SetColorTexture(1, 1, 1, 0.04)
        local hl = f:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        hl:SetBlendMode("ADD")
        hl:SetAlpha(0.45)
        f:SetScript("OnMouseDown", dragStart)
        f:SetScript("OnClick", function(self)
            if wasDrag() then return end
            ns.db.ui.fold[self.id] = not self.open
            ns.foldOpening = (not self.open) and self.id or nil
            ns.RenderUI()
            -- Opened a section below the fold: scroll so its first rows show.
            C_Timer.After(0, function()
                local fy = ns.foldY
                ns.foldY, ns.foldOpening = nil, nil
                if not (fy and scroll) then return end
                local top, h = scroll:GetVerticalScroll() or 0, scroll:GetHeight() or 0
                if fy + 160 > top + h then
                    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, math.max(0, fy - 8)))
                end
            end)
        end)
        return f
    end)
    if ns.foldOpening == id then ns.foldY = y end
    w.id, w.open = id, open
    w.text:SetText(title)
    w.right:SetText(right or "")
    if w.arrow.SetRotation then w.arrow:SetRotation(open and -math.pi / 2 or 0) end
    place(w, 40)
    y = y + 2
    return open
end

-- A teaching tip shown just in time, once. "Got it" hides it for good;
-- the "I know WoW" setting hides all tips.
function P.Tip(key, text)
    if sec.skipping then return end
    if ns.db.settings.knowWoW then return end
    ns.db.tipsSeen = ns.db.tipsSeen or {}
    if ns.db.tipsSeen[key] then return end
    local w = acquire("tip", function()
        local f = newBackdrop(content, 0.10, 0.16, 0.22, 0.95)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetSize(16, 16)
        f.icon:SetPoint("TOPLEFT", 8, -7)
        f.icon:SetTexture("Interface\\Icons\\INV_Misc_Book_11")
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.text:SetFontObject(fontOf("body"))
        f.text:SetPoint("TOPLEFT", 30, -7)
        f.text:SetFontObject(fontOf("small"))
        f.text:SetJustifyH("LEFT")
        f.text:SetJustifyV("TOP")
        f.text:SetSpacing(2)
        -- A small plain "Got it", not a big red button competing with Next up.
        f.button = flatButton(f)
        f.button:SetKind("plain")
        f.button:SetSize(52, 18)
        f.button:SetPoint("TOPRIGHT", -6, -4)
        f.button:SetLabel("Got it")
        f.button:SetScript("OnClick", function(self)
            ns.db.tipsSeen[self.key] = true
            ns.RenderUI()
        end)
        return f
    end)
    w.button.key = key
    TH.SkinTooltip(w, 0.8)
    w:SetBackdropBorderColor(0.4, 0.75, 1, 1)
    -- Text across the full width, the button under it (a narrow column next
    -- to the button made tall cards).
    -- A slim banner: the text, and "Got it" at its right.
    w.text:SetWidth(CONTENT_W - 30 - 64)
    w.text:SetText(text)
    local h = math.max(30, w.text:GetStringHeight() + 14)
    if y > 0 then y = y + 6 end
    place(w, h)
    y = y + 8
end

function P.Note(text, hex)
    if sec.skipping then return end
    local w = acquire("note", function()
        local f = CreateFrame("Frame", nil, content)
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.text:SetFontObject(fontOf("small"))
        f.text:SetPoint("TOPLEFT", 4, 0)
        f.text:SetJustifyH("LEFT")
        f.text:SetJustifyV("TOP")
        f.text:SetSpacing(2)
        return f
    end)
    w.text:SetWidth(CONTENT_W - 8)
    w.text:SetText(hex and color(hex, text) or text)
    place(w, w.text:GetStringHeight() + 6)
end

-- A big "how close am I" meter: "5g 72s / 9g 10s", a thick bar, and how much
-- is left (or that you're covered). opts: { label, value, max, money, note }
function P.Meter(opts)
    if sec.skipping then return end
    local w = acquire("meter", function()
        local f = CreateFrame("Frame", nil, content)
        f.label = f:CreateFontString(nil, "OVERLAY")
        f.label:SetFontObject(fontOf("small"))
        f.label:SetPoint("TOPLEFT", 0, 0)
        f.value = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        f.value:SetPoint("TOPLEFT", f.label, "BOTTOMLEFT", 0, -3)
        f.pct = f:CreateFontString(nil, "OVERLAY")
        f.pct:SetFontObject(fontOf("heading"))
        f.pct:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, -38)
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetPoint("TOPLEFT", 0, -44)
        f.bg:SetPoint("TOPRIGHT", 0, -44)
        f.bg:SetHeight(12)
        f.fill = f:CreateTexture(nil, "ARTWORK")
        f.fill:SetPoint("TOPLEFT", f.bg, "TOPLEFT")
        f.fill:SetHeight(12)
        f.note = f:CreateFontString(nil, "OVERLAY")
        f.note:SetFontObject(fontOf("small"))
        f.note:SetPoint("TOPLEFT", f.bg, "BOTTOMLEFT", 0, -5)
        f.note:SetJustifyH("LEFT")
        return f
    end)
    local pct = (opts.max and opts.max > 0) and math.min(1, opts.value / opts.max) or 1
    local done = pct >= 1
    w.label:SetText(opts.label or "")
    w.label:SetTextColor(0.62, 0.63, 0.66)
    local fmt = opts.money and M or tostring
    w.value:SetText(fmt(opts.value) .. color(GRAY, "  /  ") .. fmt(opts.max))
    w.pct:SetText(done and color(GREEN, opts.doneText or "Covered") or color("ffffff", string.format("%d%%", math.floor(pct * 100))))
    w.bg:SetColorTexture(0, 0, 0, 0.5)
    w.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    if done then w.fill:SetVertexColor(0.1, 0.85, 0.1) else w.fill:SetVertexColor(1, 0.82, 0) end
    w.fill:SetWidth(math.max(2, CONTENT_W * pct))
    w.note:SetWidth(CONTENT_W)
    w.note:SetText(opts.note or "")
    w.note:SetTextColor(0.62, 0.63, 0.66)
    place(w, 44 + 12 + ((opts.note and opts.note ~= "") and (5 + w.note:GetStringHeight()) or 0) + 4)
    y = y + 6
end

----------------------------------------------------------------------
-- Pages
----------------------------------------------------------------------
local pages = {}
-- Opens a page, and the tab on it that the row is about.
local function go(page, tab) return function()
    current = page
    if tab then sectionState[page] = tab end
    ns.RenderUI()
end end

-- First run: a few visits that make the advice work. Each step ticks itself
-- when you do it; the list goes away once everything's done (or you hide it).
local CHECK_DONE, CHECK_TODO = "Interface\\RaidFrame\\ReadyCheck-Ready", "Interface\\RaidFrame\\ReadyCheck-Waiting"
local NO_WINDOW = { Herbalism = true, Skinning = true, Fishing = true }   -- no recipe window to open
function P.SetupChecklist()
    local c = ns.char
    if not c or c.setupHidden then return end
    local missingProf = {}
    for _, p in ipairs(ns.C.GetProfessions() or {}) do
        if not NO_WINDOW[p.name] and not (c.recipes and c.recipes[p.name]) then missingProf[#missingProf + 1] = p.name end
    end
    -- The two add-ons it reads its dungeon and quest knowledge from: say
    -- which is missing and what it adds, so people know what they need.
    local okM, missing = ns.Try("Research.MissingSources", ns.Research.MissingSources)
    missing = okM and missing or {}
    local fixes, whats = {}, {}
    for _, m in ipairs(missing) do fixes[#fixes + 1] = m.fix whats[#whats + 1] = m.what end
    local steps = {
        { done = #missing == 0,
          title = #missing > 0 and (fixes[1]:gsub("^%l", string.upper) .. (fixes[2] and (" and " .. fixes[2]:gsub("^install ", "")) or ""))
              or "Install AtlasLoot Classic Forever and Questie",
          sub = "For " .. table.concat(whats, " and ") .. ". Free on CurseForge; then /reload." },
        { done = (ns.db.lastFullScan ~= nil) or next(ns.db.prices or {}) ~= nil,
          title = "Open the auction house once",
          sub = "It scans prices for you (all your characters share them)." },
        { done = #missingProf == 0,
          title = "Open each profession's window",
          sub = #missingProf > 0 and ("So it knows your recipes. Still to open: " .. table.concat(missingProf, ", ") .. ".") or "So it knows your recipes.",
          onClick = go("Professions") },
        { done = c.learned ~= nil,
          title = "Visit your class trainer",
          sub = "So your safety net knows what you've bought and what's next." },
        { done = c.bankTime ~= nil,
          title = "Open your bank",
          sub = "So upgrades and materials in your bank count too." },
        { done = ns.char.playStyleChosen == true or ns:PlayStyle() ~= "both",
          title = "Tell it how you play",
          sub = "Solo, groups or both: it shapes which dungeons and gear it suggests.",
          onClick = go("Settings", "Play") },
    }
    local left = 0
    for _, st in ipairs(steps) do if not st.done then left = left + 1 end end
    if left == 0 then return end
    -- Started already: one compact line with the next step, so the page below stays in view.
    if left < #steps then
        local nxt
        for _, st in ipairs(steps) do if not st.done then nxt = st break end end
        P.Row({ key = "setup-next", icon = CHECK_TODO,
                title = string.format("%d setup step%s left: %s", left, left > 1 and "s" or "", nxt.title),
                sub = nxt.sub,
                actions = function()
                    local a = {}
                    if nxt.onClick then a[#a + 1] = { label = "Go there", kind = "secondary", onClick = nxt.onClick } end
                    a[#a + 1] = { label = "Hide setup steps", kind = "plain", onClick = function() c.setupHidden = true ns.RenderUI() end }
                    return a
                end })
        return
    end
    if P.Fold("setup", "Get set up", string.format("%d of %d done", #steps - left, #steps), true) then
        for i, st in ipairs(steps) do
            P.Row({ key = "setup" .. i, icon = st.done and CHECK_DONE or CHECK_TODO,
                    title = st.done and color(GRAY, st.title) or st.title,
                    sub = (not st.done) and st.sub or nil, onClick = (not st.done) and st.onClick or nil })
        end
        P.Choices(nil, { { label = "Hide this list", kind = "plain", onClick = function() c.setupHidden = true ns.RenderUI() end } })
    end
end

-- A quest chain, live (QuestDB.Chain): its track (a check per step done),
-- how far along, what to do now, and its steps for the details. nil when
-- the quest has no earlier steps. pending: a step before it isn't done.
local function chainView(qid)
    local QDx = ns.QuestDB
    if not (QDx and QDx.Chain and qid) then return end
    local ok, chain = ns.Try("QuestDB.Chain", QDx.Chain, qid)
    if not (ok and chain) then return end
    local pending = false
    for _, st in ipairs(chain.steps) do if st.id ~= qid and st.state ~= "done" then pending = true end end
    local nextText = QDx.ChainNext(chain)
    local stepName, stepState
    for _, st in ipairs(chain.steps) do if st.state ~= "done" then stepName, stepState = st.name, st.state break end end
    if nextText then nextText = nextText:gsub("^%l", string.upper) end
    return { track = QDx.ChainTrack(chain), step = QDx.ChainStepText(chain), nextText = nextText, stepName = stepName, stepState = stepState,
             pending = pending, lines = QDx.ChainLines(chain) }
end
-- "Step 4 of 5: Hand in Blood in the Streets to ..." (orange: what's next).
local function chainNextLine(cv)
    if not (cv and cv.pending and cv.nextText) then return end
    -- Short: "Next: hand in Test of Lore to Braug Dimspirit in Stonetalon
    -- (79, 46)". The track already shows which step; what comes after is in
    -- the details. (Audit, 2026-12-06: it wrapped onto three lines.)
    -- (Only the "who then gives you X" part: a second action after it stays.)
    local text = cv.nextText:gsub(" %(in your quest log%)", "")
    text = text:gsub(", who then gives you [^;]-; ", "; "):gsub(", who then gives you .- and ", " and "):gsub(", who then gives you [^;]*$", "")
    return color("f0a040", "Next: " .. text)
end

-- A quest (QuestDB.Info) as a row: what to do and where to start (the
-- chain's first step when an earlier quest is missing), with a map pin.
-- o: key, title, sub, right, link, why (first details line), lead (a line
-- above the rest: what it's worth), chainOf (show the chain up to this later
-- quest: the row stands for rewards further along it). A chain's next step
-- replaces sub and the "where" line (it says where to go), so the track
-- shows once.
local questStartRow
-- A zone's quests as rows, each with its own pin. A chain shows once: a
-- quest that's an earlier step of another one listed goes (that one's track
-- and "Step 3 of 8: ..." say what to do now). Thousand Needles files four
-- of the eight Test of Lore steps under itself: one row, not four.
local function zoneQuestRows(z)
    local infos, ids = {}, {}
    for _, q in ipairs(z.qz.quests) do
        local ok, info = ns.Try("QuestDB.Info", ns.QuestDB.Info, q)
        if ok and info then infos[#infos + 1] = info ids[info.id] = info end
    end
    local covered = {}
    for _, info in ipairs(infos) do
        local ok, chain = ns.Try("QuestDB.Chain", ns.QuestDB.Chain, info.id)
        for id in pairs(ok and chain and chain.byId or {}) do
            if id ~= info.id and ids[id] then covered[id] = true end
        end
    end
    local kept, seenName = {}, {}
    for _, info in ipairs(infos) do
        if not covered[info.id] and not seenName[info.name] then
            seenName[info.name] = true
            kept[#kept + 1] = info
        end
    end
    table.sort(kept, function(a, b)
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.name < b.name
    end)
    local rows = {}
    for j, info in ipairs(kept) do
        if j > 12 then
            rows[#rows + 1] = { title = color(GRAY, "and " .. (#kept - 12) .. " more in " .. z.name) }
            break
        end
        rows[#rows + 1] = questStartRow(info, { key = "zq:" .. info.id })
    end
    return rows
end

questStartRow = function(info, o)
    o = o or {}
    local cv = (o.chainOf and chainView(o.chainOf)) or (not info.inLog and chainView(info.id)) or nil
    local nextLine = chainNextLine(cv)
    -- The next step is this quest, already in your log: the title says it
    -- and the track shows how far along ("Finish On Iron Pauldrons" was
    -- said twice, 2026-12-04).
    -- (One to hand in keeps it: it says who to, and where.)
    if nextLine and info.inLog and cv.stepName == info.name and cv.stepState == "active" then nextLine = nil end
    -- (The chain's next step says where to go; no second "where".)
    -- (In your log: the title says "Finish"; no "in your quest log" under it.)
    local where = (not nextLine and not info.inLog) and ns.Quests.WhereToStart(info) or nil
    local spot = function() return not info.inLog and ns.Pins.ForQuest(info.id) or nil end
    local level = UnitLevel("player")
    -- One you can't take yet (it, or the start of its chain, needs a higher
    -- level): no "Pick up", and the level it needs on the right.
    local need = ns.QuestDB.LevelNeeded and ns.QuestDB.LevelNeeded(info) or (info.req or 0)
    local later = not info.inLog and need > level
    -- A gray (low-level) quest: WoW and Questie hide its "!" unless low-level
    -- quests are turned on, so its giver looks like they have nothing.
    local low = not info.inLog and not info.needs and info.level and ns.Quests.Difficulty(info.level) == "gray"
    local lowNote = low and ("\n" .. color(WARN, "Low level for you: its ! only shows with low-level quests turned on (minimap tracking, and Questie's options).")) or ""
    local sub = nextLine or o.sub or (where and color(GRAY, where)) or nil
    if o.lead then sub = o.lead .. (sub and ("\n" .. sub) or "") end
    return { key = o.key or ("qs:" .. info.id), icon = (not o.link) and ICONS.Quest or nil, link = o.link,
             -- (No "Pick up" while an earlier step of its chain is still open.)
             title = o.title or ((info.inLog and "Finish " or ((later or (cv and cv.pending)) and "" or "Pick up ")) .. info.name
                 .. ((cv and ("  " .. cv.track))
                     or (info.needs and color("f0a040", "  (" .. (info.nextStep or ("do " .. info.needs .. " first")) .. ")")) or "")),
             sub = sub and (sub .. lowNote) or (low and lowNote:sub(2)) or nil,
             right = o.right or (later and color(WARN, "at level " .. need))
                 or (info.level and color(GRAY, "level " .. info.level)) or nil,
             -- Every quest row: a tap shows it on the map, with the map pin,
             -- like WoW's quest log (2026-12-06: "should do that across the
             -- board for quests"). The track and next step stay on the row;
             -- a reward's details are in its tooltip (the row's link).
             pin = true,
             tip = "Show it on the map" .. (o.rewardsAlong and ("\n" .. color("ffd100", "Rewards along it: ") .. o.rewardsAlong) or ""),
             onClick = function()
                 local sp = spot()
                 if sp then ns.Pins.Show(sp) else ns.Pins.TrackQuest(info.id) end
             end }
end
-- A quest worth doing for its reward (Quests.WorthDoing) as a row.
local function worthRow(w)
    -- Rewards further along the same chain: one row, not one each.
    local more
    if w.then_ and #w.then_ > 0 then
        -- (Short: the track already shows it's a chain; the details name them.)
        local n = #w.then_
        more = color(GRAY, "+" .. n .. " reward" .. (n > 1 and "s" or ""))   -- (brief: the tooltip names them)
    end
    return questStartRow(w.quest, { key = "worth:" .. w.item .. ":" .. w.quest.id, link = w.link,
        -- (The track runs to the chain's last reward: it's one chain.)
        chainOf = w.then_ and #w.then_ > 0 and w.then_[#w.then_].quest.id or nil,
        rewardsAlong = more and (function()
            local list = { w.quest.name .. color(GRAY, " (" .. w.why .. ")") }
            for _, f in ipairs(w.then_) do list[#list + 1] = f.quest.name .. color(GRAY, " (" .. f.why .. ")") end
            return table.concat(list, ", ")
        end)() or nil,
        -- (One line: "Blacksmithing 155 recipe · +2 rewards". Audit, 2026-12-06.)
        lead = color(GREEN, w.why) .. (more and (color(GRAY, "  ·  ") .. more) or ""),
        why = (w.link or "") .. color(GRAY, "  (the reward)") })
end
-- A section that uses AtlasLoot or Questie says when it can't (Research.
-- MissingSources). sentence: the first sentence, with %s for what it can't
-- see ("dungeon drops or quest rewards"); the fix follows: "To fix it:
-- install AtlasLoot Classic Forever (free on CurseForge). Then /reload."
-- only: the sources this section uses ({ ["quest rewards"] = true }), or
-- nil for both. joiner: " or " (default) or " and ". A note, never a tip:
-- "I know WoW" mustn't hide it. Returns true when it said something.
local function missingNote(sentence, only, joiner)
    local ok, missing = ns.Try("Research.MissingSources", ns.Research.MissingSources)
    local whats, fixes = {}, {}
    for _, m in ipairs(ok and missing or {}) do
        if not only or only[m.what] then whats[#whats + 1] = m.what fixes[#fixes + 1] = m.fix end
    end
    if #whats == 0 then return false end
    P.Note(string.format(sentence, table.concat(whats, joiner or " or ")) .. " To fix it: " .. table.concat(fixes, "; ")
        .. " (free on CurseForge). Then /reload.", WARN)
    return true
end

-- Gear page, Upgrades, without AtlasLoot or Questie: what the list can know,
-- in a line, and how to get the rest. Returns true when it said so.
local function limitedNote()
    local ok, missing = ns.Try("Research.MissingSources", ns.Research.MissingSources)
    local atlas, quests, fixes = false, false, {}
    for _, m in ipairs(ok and missing or {}) do
        -- (Installed but its dungeon module off: "AtlasLoot's dungeon loot".)
        if m.what == "dungeon drops" then atlas = m.fix:find("^install") and "AtlasLoot" or "AtlasLoot's dungeon loot"
        elseif m.what == "quest rewards" then quests = true end
        fixes[#fixes + 1] = m.fix
    end
    if not (atlas or quests) then return false end
    local text
    if atlas then
        text = "Without " .. atlas .. ", this only knows gear you've come across (what you and your alts can craft, the auction house, drops you've seen), so it's mostly your weakest gear. AtlasLoot knows every item in the game"
            .. (quests and " and Questie every quest reward" or "") .. ", for real upgrades."
    else
        text = "Without Questie, quest rewards aren't included."
    end
    P.Note(text .. " To fix it: " .. table.concat(fixes, "; ") .. " (free on CurseForge). Then /reload.", WARN)
    return true
end

-- The next librarian reward you haven't reached: { books, quest, name, reward }.
local function libraryNext(handed)
    for _, st in ipairs(ns.QuestDB.LIBRARY_STEPS or {}) do if handed < st[1] then return st end end
end
-- How far, as the crow flies: "~600 yd away" (to the nearest 50; 100 past
-- 1000), "right here", "other continent", or nil when unknown.
local function awayText(e)
    if e.dist then
        local step = e.dist >= 1000 and 100 or 50
        return e.dist < 60 and "right here" or string.format("~%d yd away", math.floor(e.dist / step + 0.5) * step)
    end
    if e.otherContinent then return "other continent" end
end

-- A flight master you haven't flown from yet (Pins.FlightPaths) as a row.
local function flightRow(f, title)
    local icon = UnitFactionGroup("player") == "Alliance" and "Interface\\Icons\\Ability_Mount_Gryphon_01"
        or "Interface\\Icons\\Ability_Mount_Wyvern_01"
    local away = awayText(f)
    -- (On the Flights tab just its name: the tab says what it is.)
    return { key = "fp:" .. f.name, icon = icon, title = title or f.name,
             -- (How far, or "other continent", on a line of its own: 2026-12-06.)
             sub = color(GRAY, (f.zone or "?") .. string.format(" (%.0f, %.0f)", f.spot.x, f.spot.y)),
             sub2 = away and color(GRAY, away) or nil,
             right = (f.rank == 2 and color(GREEN, "in this zone")) or (f.lo and color(f.rank == 4 and WARN or GRAY, (f.hi and f.hi ~= f.lo) and string.format("%d–%d", f.lo, f.hi) or tostring(f.lo))) or nil,
             -- A tap pins it (2026-12-06: "flight paths should also use the pin thing").
             pin = true,
             tip = "Show it on the map\nTalk to the flight master to learn the path: it's free, and you can fly there from then on.",
             onClick = function() ns.Pins.Show(f.spot) end }
end

-- A library book (QuestDB.LibraryBooks) as a row: one to hand in, or where
-- one lies, with a map pin.
local BOOK_ICON = "Interface\\Icons\\INV_Misc_Book_09"
local function bookRow(b, lib, short)
    local who = lib.librarian
    local whoText = who and who.name or "your librarian"
    local city = who and who.spot and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(who.spot.area)
    local bring = whoText .. (city and (" in " .. city) or "")
    if b.have or b.inLog then
        return { key = "book:" .. b.id, icon = BOOK_ICON, title = "Hand in " .. b.name,
                 sub = color(GRAY, "Library book in your bags: bring it to " .. bring),
                 pin = true, tip = "Show " .. whoText .. " on the map",
                 onClick = who and who.spot and function() ns.Pins.Show(who.spot) end or nil }
    end
    local where = (b.zone or "?") .. string.format(" (%.0f, %.0f)", b.spot.x, b.spot.y)
        .. ((b.hint and b.hint ~= "") and (": " .. b.hint) or "")
    local away = awayText(b)
    -- (On the Library tab just its name: the tab says what it is.)
    return { key = "book:" .. b.id, icon = BOOK_ICON, title = short and b.name or ("Library book: " .. b.name),
             -- (How far, or "other continent", on a line of its own: 2026-12-06.)
             sub = color(GRAY, where),
             sub2 = (away or b.enemy) and color(GRAY, (away or "") .. ((away and b.enemy) and "  ·  " or "") .. (b.enemy and "enemy territory" or "")) or nil,
             right = b.here and color(GREEN, "in this zone") or (b.lo and color(GRAY, (b.hi and b.hi ~= b.lo) and string.format("%d–%d", b.lo, b.hi) or tostring(b.lo))) or nil,
             pin = true, tip = "Show it on the map. Click the book to pick it up: that starts a quest to bring it to " .. bring .. ".",
             onClick = function() ns.Pins.Show(b.spot) end }
end

-- A dungeon's quests you can still do, one line each, for its row's details.
-- Dungeon names compared loosely: "The Deadmines" / "Deadmines", and a
-- wing ("Scarlet Monastery - Library") / the whole dungeon.
-- Quests at a place as WoW's quest icons with counts (! to pick up, ? in
-- your log, a check done), and the same in words for hover. One look for
-- dungeons and zones everywhere (audit, 2026-12-06).
local function questMarks(pick, have, done)
    local QI = ns.QuestDB.ChainIcons or {}
    local function ic(state) return QI[state] and ("|T" .. QI[state] .. ":14:14|t") or "" end
    local marks, words = {}, {}
    if (pick or 0) > 0 then marks[#marks + 1] = ic("next") .. color("ffd100", pick) words[#words + 1] = pick .. " to pick up" end
    if (have or 0) > 0 then marks[#marks + 1] = ic("active") .. color("ffd100", have) words[#words + 1] = have .. " in your log" end
    if (done or 0) > 0 then marks[#marks + 1] = ic("done") .. color(GREEN, done) words[#words + 1] = done .. " done" end
    return table.concat(marks, "    "), table.concat(words, ", ")
end
-- A level range for the right-hand column: "29–38".
local function rangeText(lo, hi)
    if not lo then return nil end
    return color(GRAY, (hi and hi ~= lo) and string.format("%d–%d", lo, hi) or tostring(lo))
end

-- Dungeons for your level (and up to 8 levels ahead) for your faction, as
-- places: a dungeon's wings ("Scarlet Monastery - Library") are one, by the
-- dungeon's name, with their levels together. In the game's order.
local function dungeonPlaces(level)
    local faction = UnitFactionGroup("player")
    local byName, out = {}, {}
    for _, d in ipairs(ns.Research.Dungeons()) do
        if not d.raid and d.lo and (not d.faction or d.faction == faction)
            and (ns.Research.DungeonNow(d.lo, d.hi, false, level) or (d.lo > level and d.lo - level <= 8)) then
            local name = d.name:match("^(.-)%s+%-%s+.+$") or d.name
            local pl = byName[name]
            if not pl then
                pl = { name = name, lo = d.lo, hi = d.hi or d.lo }
                byName[name] = pl
                out[#out + 1] = pl
            else
                pl.lo, pl.hi = math.min(pl.lo, d.lo), math.max(pl.hi, d.hi or d.lo)
            end
        end
    end
    return out
end
local function normDungeon(n) return (n or ""):lower():gsub("^the ", ""):gsub("[^%a]", "") end
local function sameDungeon(a, b)
    return a ~= "" and b ~= "" and (a == b or (#b > 4 and a:find(b, 1, true) == 1) or (#a > 4 and b:find(a, 1, true) == 1))
end
local function dungeonQuestLines(name, max)
    local QDx = ns.QuestDB
    local list = (QDx and QDx.DungeonQuests) and QDx.DungeonQuests(name) or {}
    local lines = {}
    max = max or 6
    for i = 1, math.min(max, #list) do
        local q = list[i]
        -- (Low level for you: its "!" is hidden unless low-level quests are on.)
        local low = not q.inLog and not q.needs and q.level and ns.Quests.Difficulty(q.level) == "gray"
        lines[#lines + 1] = color("ffd100", q.name) .. color(GRAY, " [" .. (q.level or "?") .. "]"
            .. (((q.req or 0) > UnitLevel("player")) and (" at level " .. q.req) or "") .. ": " .. (ns.Quests.WhereToStart(q) or ""))
            .. (low and color(WARN, "  (low level: its ! is hidden unless low-level quests are on)") or "")
    end
    if #list > max then lines[#lines + 1] = color(GRAY, "and " .. (#list - max) .. " more on the Quests page, Dungeons") end
    return lines, list
end

pages.Overview = function()
    local c = ns.char
    local s = ns.Quests.XPStats()
    local maxLevel = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    local level = UnitLevel("player")
    local _, totals = ns.Disposition.EvaluateBags()
    P.CharacterHeader()
    pcall(P.SetupChecklist)
    -- Next up: the single best thing to do right now (Not now skips it for this session).
    do
        local skipped = ns.skippedNext or {}
        ns.skippedNext = skipped
        local function skip(key) return function() skipped[key] = true ns.RenderUI() end end
        local hero
        local xpLeftNow = level < maxLevel and (s.max - s.xp) or nil
        -- 1. An upgrade in your bags you can wear now.
        for _, u in ipairs(ns.Gear.BagUpgrades()) do
            local req = select(5, ns.C.GetItemInfo(u.link)) or 0
            if req <= level and not skipped["up:" .. u.link] then
                hero = { key = "up:" .. u.link, icon = itemIcon(u.link), link = u.link, tip = ns.Gear.Why(u.link, u.cmp, 5), title = "Upgrade in your bags: " .. u.link,
                         sub = (ns.Gear.SlotLabel(u.cmp.slot, u.link) or "") .. ": " .. (ns.Gear.Why(u.link, u.cmp, 3) or ns.Gear.UpPhrase(u.cmp)),
                         button = "Equip", onSkip = skip("up:" .. u.link),
                         action = function()
                             if InCombatLockdown() then ns:Print("you can equip it after combat.") return end
                             local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
                             if equip then equip(u.link, u.cmp.slot) end
                         end }
                break
            end
        end
        -- 2. A talent point.
        local r = ns.Spec.Report()
        if not hero and r.unspent and r.unspent > 0 and not skipped.talent then
            local pick = ns.Spec.NextPick(r)
            hero = { key = "talent", icon = ICONS.Talents, title = string.format("%d talent point%s ready", r.unspent, r.unspent > 1 and "s" or ""),
                     sub = pick and ("Suggested: " .. pick.name .. (pick.note and (". " .. pick.note) or "")) or "Open your talents to spend it.",
                     button = "Talents", action = go("Talents"), onSkip = skip("talent") }
        end
        -- 3. Finished quests that would level you up.
        local tri = ns.Quests.Triage()
        -- Only quests you hand in out in the world (not inside a dungeon).
        local open, openXP = {}, 0
        for _, q in ipairs(tri.complete) do
            if not q.turnInDungeon then open[#open + 1] = q openXP = openXP + (q.xp or 0) end
        end
        if not hero and #open > 0 and not skipped.turnin then
            local levels = xpLeftNow and openXP >= xpLeftNow
            hero = { key = "turnin", icon = ICONS.Quest, title = string.format("Turn in %d finished quest%s", #open, #open > 1 and "s" or ""),
                     sub = (openXP > 0 and (ns.Num(openXP) .. " XP") or "Free rewards") .. (levels and ": enough to level up" or ""),
                     onSkip = skip("turnin"),
                     pinAt = open[1].questID and ns.Pins.ForQuest(open[1].questID, true) or nil,
                     button = "Quests", action = go("Quests", "Turn in") }
        end
        -- 4. Where to quest: the first of the zones Adventure and the Quests
        -- page list (zones you have quests in, then the best fit for you).
        if not hero and not skipped.zone then
            local z
            for _, x in ipairs(ns.Quests.ZoneList()) do if x.count > 0 and x.qz then z = x break end end
            if z then
                hero = { key = "zone", zone = z.name, icon = ICONS.Zone, title = "Good place to quest: " .. z.name,
                         sub = string.format("%d quests at your level", z.count),
                         -- Its quests open right under it, in Adventure (each with its
                         -- own pin): which quest, and where, in one tap.
                         button = "See the quests", onSkip = skip("zone"),
                         action = function() P.SetRowOpen("Overview", "z:" .. z.name, true) go("Overview", "Adventure")() end }
            end
        end
        if hero then P.Hero(hero) end
        -- (Developer builds: Next up changing goes in the trace.)
        if ns.dev and (hero and hero.key) ~= ns.heroKey then ns.Trace("next up", tostring(ns.heroKey), "->", tostring(hero and hero.key)) end
        ns.heroKey = hero and hero.key or nil
        ns.heroZone = hero and hero.zone or nil
        -- The minimap button's tooltip shows the same Next up.
        ns.lastHero = hero and { title = hero.title, sub = hero.sub } or nil
    end


    -- Three tabs, each a short list, best first:
    --   Adventure  things to do out in the world (quests, zones, dungeons)
    --   In town    errands (sell, train, repair, crates, crafting gold); its tab shows a count
    --   Coming up  what the next level brings, and what opens up soon
    -- Upgrade-based ideas wait until the gear check has settled (no flicker).
    local settled = not ns.Research.Settled or ns.Research.Settled()
    -- Opened first after login: ask for the gear research (it only runs
    -- when something asks), so the dungeon and quest ideas fill in.
    if not settled and ns.Research.BuildIndex then ns.Research.BuildIndex() end
    local plan = settled and ns.Research.Plan() or { dungeons = {}, quests = {} }
    local tri = ns.Quests.Triage()
    local xpLeft = level < maxLevel and (s.max - s.xp) or nil
    local style = ns:PlayStyle()
    local adv, town, soon = {}, {}, {}

    local function upgradeList(items, n)
        -- One entry per slot: the best item for it.
        local parts, bySlot, order = {}, {}, {}
        for _, it in ipairs(items) do
            local e = bySlot[it.slot]
            if not e then e = { it = it } bySlot[it.slot] = e order[#order + 1] = e
            elseif it.f.cmp.delta > e.it.f.cmp.delta then e.it = it end
        end
        for j = 1, math.min(n, #order) do
            local it = order[j].it
            -- (How many choices, the level and the drop rate are in its details.)
            parts[#parts + 1] = (ns.Gear.SlotLabel(it.slot, it.f and it.f.link) or "?") .. color(GREEN, " " .. ns.Gear.UpText(it.f.cmp))
        end
        return table.concat(parts, ", ")
    end
    -- One details line per item: how much better and why, for your slot.
    -- e.g. "[Battle Shoulders] Good upgrade for your shoulder: +8 Strength, +5 Stamina"
    local function itemLines(items, max)
        local lines = {}
        for j = 1, math.min(max or 3, #(items or {})) do
            local f = items[j].f
            if f and f.link and f.cmp then
                local why = ns.Gear.Why(f.link, f.cmp, 4)
                lines[#lines + 1] = f.link .. " " .. color(GREEN, ns.Gear.UpPhrase(f.cmp)) .. color(GRAY, " for your "
                    .. ((ns.Gear.SlotLabel(items[j].slot, f.link) or "gear"):lower())) .. (why and (color(GRAY, ": ") .. why) or "")
                    -- (Its drop rate and the level it needs: off the row, here.)
                    .. ((f.source and f.source.rate and f.source.kind == "dungeon") and color(GRAY, "  ·  " .. ns.Research.FormatRate(f.source.rate) .. " drop") or "")
                    .. (((f.reqLevel or 0) > UnitLevel("player")) and color(GRAY, "  ·  at level " .. f.reqLevel) or "")
            end
        end
        return lines
    end
    local function questRow(q)
        -- (One for later, under Coming up: no "Pick up" yet.)
        local verb = (q.pickup and q.when == "soon") and "" or (q.pickup and "Pick up " or (q.complete and "Turn in " or "Finish "))
        local parts = {}
        for j = 1, math.min(2, #q.items) do
            local it = q.items[j]
            parts[#parts + 1] = ((it.f.link or "?"):gsub("%[(.-)%]", "%1")) .. color(GREEN, " " .. ns.Gear.UpText(it.f.cmp)) .. (it.choice and color(GRAY, " (choose it)") or "")
        end
        local where = q.pickup and ((q.starter and ("from " .. q.starter) or "") .. (q.zone and (" in " .. q.zone) or "")) or nil
        -- Can't pick it up yet: the chain's track and its next step (live),
        -- not where it's handed out.
        local cv = q.pickup and q.questID and chainView(q.questID) or nil
        local nextLine = chainNextLine(cv)
        if nextLine then where = nil
        elseif q.pickup and q.needs then
            where = q.chain or (q.firstHow and ("start " .. q.needs .. ": " .. q.firstHow)) or nil
        end
        local spot = function() return q.questID and ns.Pins.ForQuest(q.questID) end
        -- Same wording as the Quests page.
        local group = (q.raid or q.dungeon or (q.group or 0) > 1) and ns.Quests.GroupLabel(q) or nil
        if q.dungeon and q.pickup then where = (where and (where .. ", ") or "") .. "done in " .. q.dungeon end
        return { key = "q:" .. q.name, icon = ICONS.Quest, title = verb .. q.name
                     .. ((cv and ("  " .. cv.track)) or (q.needs and color("f0a040", "  (" .. (q.nextStep or ("do " .. q.needs .. " first")) .. ")")) or "")
                     .. (group and ("  " .. GROUP_ICON) or ""),
                 -- (The best reward; where it starts is a tap away: the map.)
                 sub = nextLine or ((parts[1] or "") .. ((q.pickup and q.needs and where) and color(GRAY, "  ·  " .. where) or "")),
                 -- A tap shows it on the map (as every quest row); the reward's
                 -- icon and tooltip are the row's own.
                 link = q.items[1] and q.items[1].f and q.items[1].f.link or nil,
                 pin = true, tip = "Show it on the map",
                 onClick = function()
                     local sp = spot()
                     if sp then ns.Pins.Show(sp) elseif q.questID then ns.Pins.TrackQuest(q.questID) end
                 end,
                 right = q.when == "soon" and color(GRAY, "at level " .. (q.req or "?")) or (q.complete and color(GREEN, "ready") or nil) }
    end
    local function dungeonRow(d, sub)
        -- As on the Dungeons tab: what's in it for you, then its quests as
        -- icons with counts; the level range (or how far off) on the right.
        local qLines, qList = dungeonQuestLines(d.name)
        -- (To pick up and in your log apart, as on the Dungeons tab: it said
        -- "! 8" where the tab said "! 6 ? 2". Review, 2026-12-06.)
        local pick, have = 0, 0
        for _, q in ipairs(qList) do if q.inLog then have = have + 1 else pick = pick + 1 end end
        local marks, words = questMarks(pick, have, 0)
        local first = sub or upgradeList(d.items, 2)
        if d.below then first = first .. color(GRAY, "  ·  quick run, no XP") end
        return { key = "d:" .. d.name, icon = ICONS.Dungeon, title = "Run " .. d.name,
                 sub = first .. (marks ~= "" and ("    " .. marks) or ""),
                 tip = words ~= "" and (d.name .. ": " .. words) or nil,
                 right = d.when == "soon" and color(GRAY, "in " .. d.inLevels .. " level" .. (d.inLevels > 1 and "s" or "")) or rangeText(d.lo, d.hi),
                 more = function()
                     local sp = ns.Pins.ForDungeon(d.name)
                     local lines = itemLines(d.items, 3)
                     lines[#lines + 1] = sp and ns.Pins.Directions(sp) or "Entrance location not known yet."
                     for _, l in ipairs(qLines) do lines[#lines + 1] = l end
                     return lines
                 end,
                 pinAt = ns.Pins.ForDungeon(d.name),
                 -- Its upgrades (Gear page) and its quests (Quests page, the
                 -- dungeon's row opened): "it says show gear, but doesn't say
                 -- show quests", 2026-12-06.
                 actions = (d.items or #qList > 0) and function()
                     local a = {}
                     if d.items then a[#a + 1] = { label = "Gear", kind = "secondary", onClick = go("Gear", "Chase") } end
                     if #qList > 0 then
                         a[#a + 1] = { label = "Quests (" .. #qList .. ")", kind = "secondary", onClick = function()
                             P.SetRowOpen("Quests", "wd:" .. (d.name:match("^(.-)%s+%-%s+.+$") or d.name), true)
                             go("Quests", "Dungeons")()
                         end }
                     end
                     return a
                 end or nil }
    end

    -- Adventure -------------------------------------------------------
    if #tri.complete > 0 and ns.heroKey ~= "turnin" then
        local names = {}
        for i = 1, math.min(3, #tri.complete) do names[#names + 1] = tri.complete[i].title end
        adv[#adv + 1] = { icon = ICONS.Quest, title = string.format("Turn in %d finished quest%s", #tri.complete, #tri.complete > 1 and "s" or ""),
                          sub = table.concat(names, ", ") .. (#tri.complete > 3 and ", ..." or ""),
                          right = tri.completeXP > 0 and color(GREEN, ns.Num(tri.completeXP) .. " XP") or nil, onClick = go("Quests", "Turn in") }
    end
    -- Spells you can train now and haven't: for your spec (or brand new)
    -- they come early; ranks only for your other specs never nag.
    do
        local okT, tn = ns.Try("Training.TrainNow", ns.Training.TrainNow)
        if okT and tn and tn.forSpec > 0 then
            local names = {}
            for _, e in ipairs(tn.list) do
                if e.forSpec and #names < 2 then names[#names + 1] = e.name .. (e.new and " (new)" or "") end
            end
            local more = tn.forSpec - #names
            adv[#adv + 1] = { key = "trainnow", icon = "Interface\\Icons\\INV_Misc_Book_11", title = "Train at your class trainer",
                sub = color(GRAY, table.concat(names, ", ") .. (more > 0 and (" and " .. more .. " more") or "")),
                right = color(GOLD, M(tn.specCost or tn.cost)),
                more = function()
                    local lines = {}
                    for _, e in ipairs(tn.list) do
                        lines[#lines + 1] = (e.forSpec and color(GREEN, e.name) or color(GRAY, e.name))
                            .. (e.rank and e.rank ~= "" and (" " .. e.rank) or "") .. color(GRAY, "  ·  level " .. e.level
                            .. (e.tab and ("  ·  " .. e.tab) or "  ·  new") .. "  ·  " .. M(e.cost))
                    end
                    return lines
                end,
                actions = { { label = "Training costs", kind = "secondary", onClick = go("Money", "Safety") } } }
        end
    end
    -- A library book: one in your bags goes right after the turn-ins (once its
    -- quest is in your log, "Turn in" above covers it); one in this zone
    -- comes after the quest-worthy rewards below.
    local okLib, lib = ns.Try("QuestDB.LibraryBooks", ns.QuestDB.LibraryBooks)
    local book = okLib and lib and lib.books[1]
    if book and book.have and not book.inLog then adv[#adv + 1] = bookRow(book, lib) end
    local zones = ns.Quests.ZoneList()
    -- (Not the zone Next up already shows, unless its "See the quests"
    -- opened it here: then that one, wherever it is in the list.)
    local heroOpen = ns.heroZone and P.IsRowOpen("Overview", "z:" .. ns.heroZone)
    for _, z in ipairs(zones) do
        if z.count > 0 and ((heroOpen and z.name == ns.heroZone) or (not heroOpen and z.name ~= ns.heroZone)) then
            -- Tapping it opens its quests right here, each with its own pin
            -- (as on the Zones tab): one tap, not a trip to another page.
            local zr = { key = "z:" .. z.name, icon = ICONS.Zone, title = "Quest in " .. z.name,
                         sub = (questMarks(z.count, 0, 0)), right = rangeText(z.lo, z.hi),
                         children = z.qz and function() return zoneQuestRows(z) end or nil }
            -- (Opened from Next up: first, so it's never past the five shown.)
            if z.name == ns.heroZone then table.insert(adv, 1, zr) else adv[#adv + 1] = zr end
            break
        end
    end
    if #zones == 0 and #tri.active > 0 then
        local good = 0
        for _, q in ipairs(tri.active) do if q.diff == "yellow" or q.diff == "orange" or q.diff == "green" then good = good + 1 end end
        if good > 0 then
            adv[#adv + 1] = { icon = ICONS.Quest, title = string.format("Work on the %d quest%s in your log", good, good > 1 and "s" or ""),
                              sub = "Yellow and orange give the most XP", onClick = go("Quests", "Active") }
        end
    end
    local shownQ = 0
    for _, q in ipairs(plan.quests) do
        if q.when == "soon" then soon[#soon + 1] = questRow(q)
        elseif shownQ < 2 then adv[#adv + 1] = questRow(q) shownQ = shownQ + 1 end
    end
    local maxD = style == "solo" and 1 or (style == "group" and 3 or 2)
    local shownD, shownNames = 0, {}
    -- Dungeons with upgrades, the ones at your level first; quick runs far below
    -- your level wait until after the level-right dungeons further down.
    local belowRows = {}
    for _, d in ipairs(plan.dungeons) do
        shownNames[d.name] = true
        if d.when == "soon" then soon[#soon + 1] = dungeonRow(d)
        elseif d.below then belowRows[#belowRows + 1] = d
        elseif shownD < maxD then adv[#adv + 1] = dungeonRow(d) shownD = shownD + 1 end
    end
    -- Dungeons for your level even without known upgrades (most of Forever's
    -- new dungeons have no loot list yet).
    local faction = UnitFactionGroup("player")
    -- One more slot for these: a dungeon right for your level beats a quick
    -- run far below it.
    local extra = 0
    for _, d in ipairs(ns.Research.Dungeons()) do
        if shownD >= maxD and extra >= 1 then break end
        if not d.raid and not shownNames[d.name] and (not d.faction or d.faction == faction)
            and d.lo and ns.Research.DungeonNow(d.lo, d.hi, false, level) then
            local bits = {}
            if d.source == "forever" then bits[#bits + 1] = "new in Forever" end
            -- (Its loot is known but nothing in it beats what you wear: say
            -- that. Shadowfang Keep at level 32.)
            if settled and ns.Research.HasLoot and ns.Research.HasLoot(d.name) then bits[#bits + 1] = "no upgrades for you" end
            adv[#adv + 1] = dungeonRow(d, color(GRAY, table.concat(bits, "  ·  ")))
            if shownD >= maxD then extra = extra + 1 else shownD = shownD + 1 end
        end
    end
    for _, d in ipairs(belowRows) do
        if shownD >= maxD then break end
        adv[#adv + 1] = dungeonRow(d) shownD = shownD + 1
    end
    -- A quest worth doing for a bag, a recipe or a handy item (the best one;
    -- the rest are on the Quests page). One you can take soon goes under Coming up.
    do
        local worth = ns.Quests.WorthDoing()
        for _, w in ipairs(worth) do
            if not w.soon then adv[#adv + 1] = worthRow(w) break end
        end
        for _, w in ipairs(worth) do
            if w.soon then soon[#soon + 1] = worthRow(w) break end
        end
    end
    if book and book.rank == 2 then adv[#adv + 1] = bookRow(book, lib) end
    -- A flight path in this zone you haven't learned (once the addon knows
    -- which you have: a flight map opened on this character).
    do
        local okF, fp = ns.Try("Pins.FlightPaths", ns.Pins.FlightPaths)
        local f = okF and fp and fp.seen and fp.list[1]
        if f and f.rank == 2 then adv[#adv + 1] = flightRow(f, "New flight path nearby: " .. f.name) end
    end
    -- A dungeon coming up whose quest is a chain: start it now, well before
    -- you go (its first step may be far from the dungeon).
    do
        local started, n = {}, 0
        for _, d in ipairs(ns.Research.Dungeons()) do
            if n >= 2 then break end
            local ahead = d.lo and (d.lo - level) or nil
            if not d.raid and ahead and ahead >= 1 and ahead <= 8 and (not d.faction or d.faction == faction) then
                local _, list = dungeonQuestLines(d.name)
                for _, q in ipairs(list) do
                    local f = q.first
                    local ok, fi = false, nil
                    if f then ok, fi = ns.Try("QuestDB.Info", ns.QuestDB.Info, f.id) end
                    if f and not q.inLog and not started[f.id] and ok and fi and (fi.req or 0) <= level and n < 2 then
                        started[f.id], n = true, n + 1
                        -- The dungeon quest with its chain's track; the next step
                        -- (orange) says what to do now. Named for the dungeon
                        -- QuestieDB files it under: Hearts of Zeal is any
                        -- Scarlet Monastery wing, not just the Cathedral.
                        local dname = (q.area and #q.area < #d.name and d.name:lower():find(q.area:lower(), 1, true) == 1) and q.area or d.name
                        soon[#soon + 1] = questStartRow(q, { key = "early:" .. q.id,
                            lead = color(GRAY, "For " .. dname) })
                    end
                end
            end
        end
    end

    -- In town ---------------------------------------------------------
    do
        local reserve = ns.Gold.Reserve()
        local cash = totals.AH + totals.DE + totals.VENDOR
        -- Only when selling would actually help (the header already shows how full it is).
        if GetMoney() < reserve and cash > 0 then
            town[#town + 1] = { icon = ICONS.Coin, title = "Fill your safety net by selling",
                                sub = "Your bag items (~" .. M(cash) .. ") " .. (cash >= reserve - GetMoney() and "would cover it" or "get you closer")
                                    .. color(GRAY, (totals.AH > 0 and "; some sell best at the auction house" or "")),
                                right = M(GetMoney()) .. color(GRAY, " / ") .. M(reserve), onClick = go("Bags") }
        end
    end
    local r = ns.Spec.Report()
    if r.unspent and r.unspent > 0 and ns.heroKey ~= "talent" then
        local pick = ns.Spec.NextPick(r)
        town[#town + 1] = { icon = ICONS.Talents, title = string.format("%d talent point%s ready", r.unspent, r.unspent > 1 and "s" or ""),
                            sub = pick and ("Suggested: " .. pick.name) or nil, onClick = go("Talents") }
    end
    local shownUps = 0
    for _, u in ipairs(ns.Gear.BagUpgrades()) do
        local req = select(5, ns.C.GetItemInfo(u.link)) or 0
        if shownUps < 2 and req <= level and ns.heroKey ~= "up:" .. u.link then
            shownUps = shownUps + 1
            town[#town + 1] = { link = u.link, title = "Equip " .. u.link, sub = (ns.Gear.SlotLabel(u.cmp.slot, u.link) or "") .. ": " .. (ns.Gear.Why(u.link, u.cmp, 3) or "better for your spec"),
                                right = color(GREEN, ns.Gear.UpText(u.cmp)), onClick = go("Gear", "Chase") }
        end
    end
    for _, p in ipairs(c.professions or {}) do
        local hint = ns.Professions.TrainerHint(p)
        if hint and hint:find("^Ready") then
            town[#town + 1] = { icon = ICONS.Trainer, title = p.name .. ": visit your trainer", sub = hint, onClick = go("Professions", p.name) }
        end
    end
    local worst
    for slot, g in pairs(c.gear or {}) do
        if g.dura and (not worst or g.dura < worst.dura) then worst = { slot = slot, dura = g.dura } end
    end
    if worst and worst.dura < 0.25 then
        town[#town + 1] = { icon = ICONS.Repair, title = "Repair your gear",
                            sub = string.format("%s at %d%%", D.SlotNames[worst.slot] or "An item", worst.dura * 100),
                            onClick = go("Gear", "Equipped") }
    end
    local sealed, fillable = ns.Crates.Todo()
    if sealed > 0 then
        town[#town + 1] = { icon = ICONS.Bags, title = string.format("Turn in %d sealed crate%s", sealed, sealed > 1 and "s" or ""),
                            sub = ns.Crates.TurnIn[UnitFactionGroup("player")] or "", onClick = go("Professions", "Favor") }
    end
    for _, f in ipairs(fillable) do
        town[#town + 1] = { icon = ICONS.Bags, title = "Fill " .. f.crate, sub = string.format("You have %d %s (needs %d)", f.with.have, f.with.name, f.with.qty),
                            onClick = go("Professions", "Favor") }
    end
    do
        -- (Worked out in the background the first time: these rows can wait a moment.)
        local ok, mp = ns.Try("MoneyPlan.Peek", ns.MoneyPlan.Peek)
        if ok and mp and mp.crafts and mp.crafts[1] then
            town[#town + 1] = { icon = ICONS.Money, title = "Craft " .. mp.crafts[1].recipe .. " to sell",
                                -- (Its profit on the right, as on Make money.)
                                right = color(GREEN, "+" .. M(mp.crafts[1].profit)), onClick = go("Money", "Craft") }
        end
        if ok and mp and mp.mail and #mp.mail > 0 then
            town[#town + 1] = { icon = ICONS.Money, title = "Mail green gear to your enchanter",
                                sub = "Worth more disenchanted", onClick = go("Money", "Craft") }
        end
    end
    -- Weapon training: a weapon upgrade worth chasing needs a skill you
    -- haven't trained yet (e.g. Two-Handed Axes).
    do
        local need, why = {}, {}
        for _, slot in ipairs(settled and { 16, 17, 18 } or {}) do
            local finds = ns.Research.ForSlot(slot, 3)
            for _, kind in ipairs({ "quest", "dungeon", "ah", "craft" }) do
                for _, f in ipairs(finds[kind] or {}) do
                    local skill = f.link and ns.Gear.NeedsWeaponTraining and ns.Gear.NeedsWeaponTraining(f.link)
                    if skill and not need[skill] then
                        need[skill] = true
                        local sub = select(13, ns.C.GetItemInfo(f.link))
                        local where, cost = nil, nil
                        if sub then where, cost = ns.Gear.WeaponWhere(sub) end
                        why[#why + 1] = { skill = skill, link = f.link, where = where, cost = cost }
                    end
                end
            end
        end
        if #why > 0 then
            local names = {}
            for _, w in ipairs(why) do names[#names + 1] = w.skill end
            town[#town + 1] = { icon = ICONS.Trainer, title = "Learn " .. table.concat(names, " and ") .. " at a weapon master",
                                sub = "For " .. ((why[1].link or ""):gsub("%[(.-)%]", "%1")) .. (#why > 1 and " and more" or "")
                                    .. (why[1].where and color(GRAY, "  ·  " .. why[1].where) or ""),
                                right = why[1].cost and why[1].cost > 0 and M(why[1].cost) or nil,
                                onClick = go("Gear", "Spec") }
        end
    end
    -- (Skipped when the safety-net row above already says to sell them.)
    if totals.AH + totals.DE + totals.VENDOR > 0 and not (GetMoney() < ns.Gold.Reserve()) then
        -- (The amount once, on the right; underneath, where it goes. It
        -- said "~6s" and "vendor 6s". Audit, 2026-12-06.)
        local parts = {}
        if totals.AH > 0 then parts[#parts + 1] = "auction house" end
        if totals.DE > 0 then parts[#parts + 1] = "disenchant" end
        if totals.VENDOR > 0 then parts[#parts + 1] = "vendor" end
        town[#town + 1] = { icon = ICONS.Bags, title = "Sell what's in your bags", sub = color(GRAY, table.concat(parts, "  ·  ")),
                            right = "~" .. M(totals.AH + totals.DE + totals.VENDOR), onClick = go("Bags") }
    end

    -- Coming up: the next level first ---------------------------------
    if level < maxLevel then
        local nl = ns.Research.NextLevel()
        local bits = {}
        if nl.talent then bits[#bits + 1] = "a talent point" end
        if nl.spells then bits[#bits + 1] = #nl.spells == 1 and nl.spells[1] or (#nl.spells .. " new spells at your trainer")
        elseif nl.trainingLevel == nl.level then bits[#bits + 1] = "new spells at your class trainer" end
        for i = 1, (settled and math.min(2, #nl.items) or 0) do bits[#bits + 1] = nl.items[i] end
        if #bits > 0 then
            table.insert(soon, 1, { icon = "Interface\\Icons\\Spell_Holy_SurgeOfLight", title = "Level " .. nl.level .. " brings",
                                    sub = table.concat(bits, ", "), right = color(PURPLE, ns.Num(xpLeft) .. " XP to go"), onClick = go("Gear", "Soon") })
        end
    end

    -- Draw ------------------------------------------------------------
    P.Section("Adventure", "Adventure", 1)
    P.Tip("plan", "This list updates as you play: quests, zones and dungeons that fit your level and your gear. Tap a row for details; nothing here is required.")
    -- Missing AtlasLoot or Questie: the setup steps say it first; for those
    -- who hid them, a note (never a tip: "I know WoW" mustn't hide it).
    if c.setupHidden then missingNote("This plan doesn't include %s: the addon can't see them.", nil, " and ") end
    -- (Developer builds: each change to an Adventure row's words between
    -- redraws goes in the trace, to find rows that flicker.)
    if ns.dev then
        local function plain(x)
            x = type(x) == "function" and "" or tostring(x or "")
            return (x:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("\n", " / "))
        end
        ns.advShown = ns.advShown or {}
        for i = 1, math.min(5, #adv) do
            local text = plain(adv[i].title) .. " :: " .. plain(adv[i].sub)
            if ns.advShown[i] and ns.advShown[i] ~= text then
                ns.Trace("adv row " .. i, ns.advShown[i]:sub(1, 150), "->", text:sub(1, 150))
            end
            ns.advShown[i] = text
        end
    end
    for i = 1, math.min(5, #adv) do P.Row(adv[i]) end
    if #adv == 0 then
        P.Note("Nothing specific yet. Keep questing; this fills in as data loads.", GRAY)
    else
        P.Row({ title = color(GRAY, "See all quests for you"), onClick = go("Quests", "Zones") })   -- (by zone: the Zones tab)
    end

    P.Section("Town", #town > 0 and ("In town (" .. #town .. ")") or "In town", 2)
    for _, row in ipairs(town) do P.Row(row) end
    if #town == 0 then P.Note("Nothing to do in town. Go adventure!", GRAY) end

    if #soon > 0 then
        P.Section("Coming", "Coming up", 3)
        for i = 1, math.min(5, #soon) do P.Row(soon[i]) end
    end
end

local gearShowAll = false

pages.Gear = function()
    local c = ns.char
    local weights = ns.Gear.Weights()
    local ups = ns.Gear.BagUpgrades()
    local spec, manual, how, guess = ns:GetSpec()
    local R = ns.Research
    local slotName = function(slot) return color(GRAY, (D.SlotNames[slot] or "?") .. "  ·  ") end
    local level = UnitLevel("player")
    -- Item names as in WoW's own lists: no chat-link brackets.
    local function plain(link) return ((link or ""):gsub("%[(.-)%]", "%1")) end
    -- How big an upgrade is, in a word (the exact stats are in the row's details).
    -- WoW's up arrow, tinted green (the earlier green stream icon pointed down).
    local UP_ICON = "|TInterface\\Buttons\\Arrow-Up-Up:14:14:0:2:32:32:0:32:0:32:90:230:90|t"
    local UP_COL = 76   -- (the widest: "▲ Upgrade")
    local function upWord(cmp)
        if not cmp then return "" end
        return UP_ICON .. " " .. color(GREEN, ns.Gear.UpText(cmp))
    end
    -- An upgrade row: Big / Good / Small in the label column; beside a WoW
    -- window (narrow) at the start of the second line instead, so the item's
    -- name isn't squeezed into a word per line (tour, 2026-12-06).
    local function upRow(o, cmp)
        if docked then
            o.sub = upWord(cmp) .. color(GRAY, "  ·  ") .. (o.sub or "")
        else
            o.right, o.rightCol = upWord(cmp), UP_COL
        end
        return P.Row(o)
    end
    -- Where to get it, as one plain line: "Uldaman · Ironaya · 38% · Lvl 41-51"
    -- (Research.Describe's short form, the wording every page uses).
    -- (Brief on the rows: the place, or the craft and its skill; the boss,
    -- drop chance, levels and where a pattern drops are in the details.)
    local function where(f) return R.Describe(f, "short", { noBoss = docked ~= nil, brief = true }) end

    -- Upgrades in your bags -------------------------------------------
    local function upgradeRows()
    for _, u in ipairs(ups) do
        local req = select(5, ns.C.GetItemInfo(u.link)) or 0
        local canNow = req <= UnitLevel("player")
        local actions = {}
        if canNow then
            actions[#actions + 1] = { label = "Equip", kind = "primary", onClick = function()
                if InCombatLockdown() then ns:Print("you can equip it after combat.") return end
                local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
                if equip then equip(u.link, u.cmp.slot) end
            end }
        end
        -- (No "Item details" button: hovering the row shows the item and the
        -- compare, its details say why, and Shift-click links it. 2026-12-06.)
        upRow({ key = "up:" .. u.link, link = u.link, title = plain(u.link),
                sub = color(GRAY, (ns.Gear.SlotLabel(u.cmp.slot, u.link) or "") .. "  ·  ") .. (canNow and color(GRAY, "replaces " .. (u.cmp.current and plain(u.cmp.current) or "an empty slot"))
                    or color("f0a040", "wear it at level " .. req)),
                -- Worked out when opened: reading an item's stats can mean a
                -- tooltip read, too slow to do for every row in one draw.
                more = function() return { ns.Gear.Why(u.link, u.cmp, 5), u.cmp.note and color(GRAY, u.cmp.note) or nil } end, actions = actions }, u.cmp)
    end
    end
    -- Upgrades: any in your bags first (equip now), then every slot's best
    -- find, biggest upgrade first. One tab: both mean "better gear for you"
    -- (2026-12-06: "In your bags" was a tab of its own; tab names too long).
    -- (Its key stays "Chase": links and saved tabs use it.)
    P.Section("Chase", "Upgrades", 1.2)
    if #ups > 0 then
        P.Tip("upgrades", "The green arrow says how big an upgrade is for your spec: Big, Good or Small. Tap a row for the exact stats; the Stats tab shows which stats help you most.")
        P.Header("In your bags now")
        upgradeRows()
        P.Header("Worth chasing")
    end
    local KIND_SHORT = { quest = "quest", dungeon = "dungeon", ah = "auction house", craft = "craft" }
    -- The other ways for a slot: the best of each (Research.OptionsFor, with
    -- the auction house only as the fallback rule).
    local function alsoLine(finds, best, slot)
        local parts = {}
        local opts = R.OptionsFor(slot, finds)
        for _, kind in ipairs({ "quest", "dungeon", "craft", "ah" }) do
            local f = opts[kind]
            if f and f ~= best then
                local src = f.source
                local extra = ""
                if kind == "dungeon" then extra = " " .. (src.instance or "") .. (src.rate and (", " .. R.FormatRate(src.rate)) or "")
                elseif kind == "ah" then local p = ns.Prices.Market(f.id) extra = p and (" ~" .. M(p)) or ""
                elseif kind == "quest" then extra = " " .. (src.quest or "")
                elseif kind == "craft" then extra = " " .. (src.prof or "") end
                parts[#parts + 1] = KIND_SHORT[kind] .. extra .. " (" .. ns.Gear.UpText(f.cmp) .. ")"
            end
        end
        return #parts > 0 and color(GRAY, "Also: " .. table.concat(parts, "  ·  ")) or nil
    end
    -- What to chase is what you can wear now, from somewhere you can go now;
    -- later gear is under Coming soon.
    -- The same pick as the slot hover in the Character window (Research.BestNow).
    local function bestNow(finds, slot) return R.BestNow(finds, slot) end
    local entries, seen = {}, {}
    -- Still working out the first research after login: say so, rather than
    -- "nothing found".
    local ready = not R.Settled or R.Settled()
    for _, w in ipairs(ready and ns.Gear.WeakSlots() or {}) do
        local finds = R.ForSlot(w.slot, 3)
        entries[#entries + 1] = { slot = w.slot, best = bestNow(finds, w.slot), finds = finds, w = w }
        seen[w.slot] = true
    end
    for _, slot in ipairs(ready and D.SlotOrder or {}) do
        if not seen[slot] then
            local finds = R.ForSlot(slot, 3)
            local f = bestNow(finds, slot)
            if f then entries[#entries + 1] = { slot = slot, best = f, finds = finds } end
        end
    end
    -- Biggest upgrade first, by the same measure as the Big / Good / Small word.
    -- Gear whose gain can't be measured (just "Upgrade") goes after the rest.
    local function size(e)
        if not e.best then return -1 end
        -- Auction house gear you can't pay for yet goes last.
        local src = e.best.source or {}
        if src.kind == "ah" then
            local price = ns.Prices.Market(e.best.id)
            if price and price > GetMoney() then return -0.5 end
            -- Dips into your safety net: only worth leading with when it's a Big upgrade.
            if price and not ns.Gold.Affordable(price) and (e.best.cmp.size or 0) < 60 then
                return (e.best.cmp.size or 0) * 0.3
            end
        end
        -- A recipe you'd still have to find the pattern for comes after gear you can get now.
        -- (Your own profession's recipe, within reach, is a real plan: it ranks
        -- almost like the gear itself.)
        if src.kind == "craft" and not src.learned then
            if src.mine then return (e.best.cmp.size or 0) * 0.9 end
            return -0.25 + (e.best.cmp.size or 0) / 10000
        end
        -- Playing mostly solo: dungeon drops after things you can do alone.
        if src.kind == "dungeon" and (ns:PlayStyle() == "solo") then return (e.best.cmp.size or 0) * 0.4 end
        return e.best.cmp.size or 0
    end
    -- (Worked out once per slot: a sort asks for it hundreds of times.)
    for _, e in ipairs(entries) do e.rank = size(e) end
    table.sort(entries, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.slot < b.slot
    end)
    -- The same find for both rings or both trinkets: list it once.
    do
        local used, kept = {}, {}
        for _, e in ipairs(entries) do
            local id = e.best and e.best.id
            if not (id and used[id]) then kept[#kept + 1] = e end
            if id then used[id] = true end
        end
        entries = kept
    end
    local saidMissing   -- (the empty list already named the missing add-ons)
    if not ready then
        -- Item details still loading: one calm card, no half-finished list.
        local n = (R.WaitingShown and R.WaitingShown()) or (R.Waiting and R.Waiting()) or 0
        P.Hero({ icon = ICONS.Gear, title = "Checking your options...",
                 sub = n > 0 and string.format("Looking through %d items; your upgrades show here in a moment.", n)
                     or "Your upgrades show here in a moment." })
    elseif #entries == 0 then
        -- Never "good shape" when whole sources are missing: say what the
        -- addon can't see (not a tip: tips can be dismissed or hidden).
        saidMissing = limitedNote()
        if not saidMissing then
            P.Note("Nothing better for your level from dungeons, quests, crafting or the auction house right now.", GRAY)
        end
    end
    -- Without AtlasLoot or Questie the list is mostly what you wear now (your
    -- weakest gear): say what it knows first, so those rows don't read as
    -- things to go get (a guildmate's Azure Silk Hood, "6 levels behind", 2026-12-06).
    if ready and not saidMissing then saidMissing = limitedNote() end
    -- Next up: the single best thing to chase, with a map pin when there's a place.
    local start = 1
    local top = entries[1] and entries[1].best
    -- Still loading item details: the best pick can change, so don't name one
    -- yet. But only for a short while: some items never finish loading, and
    -- after ~12 seconds the best pick so far is shown.
    if top then
        local src = top.source or {}
        local sp = (src.kind == "dungeon" and ns.Pins.ForDungeon(src.instance)) or (src.kind == "quest" and src.questID and ns.Pins.ForQuest(src.questID)) or nil
        local _, topDetail = R.Describe(top)
        local why = ns.Gear.Why(top.link, top.cmp, 5)
        P.Hero({ icon = itemIcon(top.link), link = top.link,
                 tip = (why and topDetail) and (why .. "\n" .. topDetail) or why or topDetail,
                 title = plain(top.link) .. color(GRAY, "  for your " .. (ns.Gear.SlotLabel(entries[1].slot, top.link) or "gear"):lower()),
                 -- Size word first so a narrow (docked) card never cuts it off.
                 sub = upWord(top.cmp) .. "  ·  " .. where(top),
                 -- Beside a window the card is narrow: no button (the full window has it).
                 pinAt = (not docked) and sp or nil })
        start = 2
    end
    -- Beside the Character window the page is as tall as it, so show more.
    local first = docked and 5 or 3
    local limit = gearShowAll and #entries or math.min(first + start - 1, #entries)
    local saidWeak = false
    for i = start, limit do
        local e = entries[i]
        local cur = c.gear and c.gear[e.slot]
        local now = cur and (color(GRAY, "You wear: ") .. cur.link .. color(GRAY, ", item level " .. (cur.ilvl or "?"))) or color(GRAY, "Nothing equipped there.")
        if e.best then
            local _, detail = R.Describe(e.best)
            local link = e.best.link
            local src = e.best.source or {}
            local function spot()
                if src.kind == "dungeon" then return ns.Pins.ForDungeon(src.instance) end
                if src.kind == "quest" and src.questID then return ns.Pins.ForQuest(src.questID) end
            end
            upRow({ key = "chase:" .. e.slot, link = link, title = plain(link),
                    sub = color(GRAY, (ns.Gear.SlotLabel(e.slot, e.best and e.best.link) or "") .. "  ·  " .. where(e.best)),
                    more = function()
                        local sp = spot()
                        return { ns.Gear.Why(link, e.best.cmp, 5), detail, sp and ns.Pins.Directions(sp) or nil, alsoLine(e.finds, e.best, e.slot), now }
                    end,
                    pinAt = spot() }, e.best.cmp)
        else
            -- (Your own gear: its own heading, so it's not read as a find.)
            if not saidWeak then saidWeak = true P.SubHeader("Your weakest gear") end
            P.Row({ icon = (not e.w.link) and "Interface\\PaperDoll\\UI-Backpack-EmptySlot" or nil, link = e.w.link,
                    title = e.w.link and plain(e.w.link) or "Empty slot",
                    sub = color(GRAY, (D.SlotNames[e.slot] or "") .. "  ·  " .. (saidMissing and "replace it when you find better"
                        or "nothing better found yet")),
                    right = e.w.link and color(GRAY, e.w.gap .. " levels behind") or nil })
        end
    end
    if #entries > first + start - 1 then
        P.Row({ title = color(GRAY, gearShowAll and "Show fewer" or ("Show " .. (#entries - first - start + 1) .. " more slots")),
                onClick = function() gearShowAll = not gearShowAll ns.RenderUI() end })
    end
    -- (Still checking, or a list without them: what it leaves out.)
    if not saidMissing then saidMissing = missingNote("This list doesn't include %s yet: the addon can't see them.", nil, " and ") end
    for _, hint in ipairs(ready and R.MissingData() or {}) do
        -- Items still loading is a passing state, not advice to dismiss.
        -- A missing add-on (no dungeon drops or quests at all) always shows:
        -- it's what the list can't see, not a tutorial tip.
        if hint:find("install ") or hint:find("^AtlasLoot:") or hint:find("^Questie: couldn't") then
            if not saidMissing then P.Note(hint, GRAY) end
        elseif hint:find("^Checking") or hint:find("^Questie: reading") then P.Note(hint, GRAY)
        else P.Tip("gear-" .. hint:sub(1, 24), hint) end
    end

    -- Coming soon -------------------------------------------------------
    P.Section("Soon", "Soon", 1.5)
    -- (The list saved last session has only each slot's best find: Coming
    -- soon waits for the research to run.)
    local fromSaved = R.FromSaved and R.FromSaved()
    local soon = (ready and not fromSaved) and R.ComingSoon() or {}   -- (the candidates' own horizon)
    local soonMissing = #soon == 0 and missingNote("Nothing listed for the next few levels, because the addon can't see %s.")
        or missingNote("This list doesn't include %s yet: the addon can't see them.", nil, " and ")
    if #soon == 0 and (not ready or fromSaved) then
        P.Note("Working it out...", GRAY)
    elseif #soon == 0 and not soonMissing then
        P.Note("Nothing new unlocks in the next few levels yet. Quest rewards and dungeon drops show up here as the addon finds them.", GRAY)
    end
    -- Grouped by the level you can wear them, so each row is just the item.
    local lastLvl
    for i = 1, math.min(10, #soon) do
        local f = soon[i]
        if f.when ~= lastLvl then
            lastLvl = f.when
            local n = 0
            for _, g in ipairs(soon) do if g.when == lastLvl then n = n + 1 end end
            P.Header("Level " .. lastLvl .. (lastLvl == level + 1 and color(GRAY, "  ·  next level") or ""), color(GRAY, n .. (n == 1 and " upgrade" or " upgrades")))
        end
        local _, detail = R.Describe(f)
        upRow({ key = "soon:" .. tostring(f.id or f.link), link = f.link, title = plain(f.link),
                sub = color(GRAY, (ns.Gear.SlotLabel(f.slot, f.link) or "") .. "  ·  " .. where(f)),
                more = function() return { ns.Gear.Why(f.link, f.cmp), detail } end }, f.cmp)
    end

    -- Equipped ------------------------------------------------------------
    P.Section("Equipped", "Equipped", 2)
    for _, slot in ipairs(D.SlotOrder) do
        local g = c.gear[slot]
        if g then
            local low = g.dura and g.dura < 0.5
            P.Row({ link = g.link, title = slotName(slot) .. g.link,
                    sub = "Item level " .. (g.ilvl or "?") .. (low and ("  ·  " .. color("f0a040", string.format("%d%% durability, repair soon", g.dura * 100))) or ""),
                    tip = string.format("Score for your spec: %.0f", g.score or 0) })
        end
    end

    -- Spec and stats --------------------------------------------------------
    P.Section("Spec", "Stats", 3)
    -- (SPEC_CHANGED, when the spec really changed, refreshes everything that
    -- depends on it; the page is drawn now so the choice shows.)
    local choices = { { label = "Auto", active = not manual, onClick = function() ns:SetSpec("auto") ns.RenderUI() end } }
    for _, sp in ipairs(D.Specs[c.class] or {}) do
        choices[#choices + 1] = { label = sp.name .. "  " .. color(GRAY, sp.role), active = manual and sp.name == spec.name,
            onClick = function() ns.char.specOverride = sp.name ns:CheckSpec() ns.RenderUI() end }
    end
    P.Choices("Score gear for", choices)
    if guess then
        P.Note(UnitLevel("player") < 10 and "Talents start at level 10. Until then, pick the role you play above so gear advice fits." or "Your spec couldn't be detected from your talents. Pick the one you play above so gear advice fits.", GRAY)
    elseif not manual then
        P.Note("Detected " .. how .. ".", GRAY)
    end
    local wl = {}
    -- Percent stats (crit, hit) are weighted per 1%, not per point: leave them
    -- out of the ranking so it isn't misleading.
    for k, v in pairs(weights) do if not D.PercentStats[k] then wl[#wl + 1] = { k, v } end end
    table.sort(wl, function(a, b) return a[2] > b[2] end)
    local ws = {}
    for i = 1, math.min(5, #wl) do ws[#ws + 1] = D.StatNames[wl[i][1]] or wl[i][1] end
    -- Percent stats (hit, expertise, crit) count per 1%, so they're listed apart.
    local pl = {}
    for k, v in pairs(weights) do if D.PercentStats[k] and v > 0 then pl[#pl + 1] = { k, v } end end
    table.sort(pl, function(a, b) return a[2] > b[2] end)
    local ps = {}
    for _, p in ipairs(pl) do ps[#ps + 1] = D.StatNames[p[1]] or p[1] end
    P.Row({ icon = ICONS.Talents, title = "What matters most for " .. spec.name, sub = table.concat(ws, "  >  "),
            sub2 = #ps > 0 and color(GRAY, "Every % of " .. table.concat(ps, ", ") .. " is worth a lot too") or nil })

    -- Weapon skills your class can learn: trained or where to learn them.
    P.SubHeader("Weapon skills")
    local usable = D.WeaponSkills[c.class] or {}
    local names = ns.Gear.WeaponTypes()
    local list = {}
    for sub in pairs(usable) do if names[sub] then list[#list + 1] = sub end end
    table.sort(list, function(a, b)
        local ka, kb = ns.Gear.KnowsWeapon(a), ns.Gear.KnowsWeapon(b)
        if ka ~= kb then return not ka end
        return names[a] < names[b]
    end)
    local trained = {}
    for _, sub in ipairs(list) do if ns.Gear.KnowsWeapon(sub) then trained[#trained + 1] = names[sub] end end
    if #trained > 0 then P.Note(color(GRAY, "Already trained: " .. table.concat(trained, ", ") .. ".")) end
    for _, sub in ipairs(list) do
        if ns.Gear.KnowsWeapon(sub) then
            -- (listed in the line above)
        else
            local where, cost, lvl = ns.Gear.WeaponWhere(sub)
            P.Row({ icon = ICONS.Trainer, title = names[sub],
                    sub = where and ("Learn from " .. where .. ((lvl or 0) > 1 and (", from level " .. lvl) or ""))
                        or "Weapon masters in your capital cities teach it (the list of them is still loading).",
                    right = cost and (cost > 0 and M(cost) or "free") or nil })
        end
    end
end

-- Bags: tapping an item opens it in place (other options, disenchant odds)
-- with buttons: keep it for good (or remove it from the keep list) and details.
local function keepActions(id, link, reason)
    local onList = ns.Disposition.IsKept(id)
    local acts = {
        { label = onList and "Remove from keep list" or "Always keep", kind = onList and "danger" or "primary",
          onClick = function() ns.Disposition.SetKept(id, not onList) end },
    }
    return acts
end

-- A row's reason, at a glance: "material for your Blacksmithing" (eight
-- times down the Keep list) becomes the profession's icon and name.
local PROF_ICON = { Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing", Tailoring = "Interface\\Icons\\Trade_Tailoring",
    Leatherworking = "Interface\\Icons\\Trade_LeatherWorking", Alchemy = "Interface\\Icons\\Trade_Alchemy",
    Enchanting = "Interface\\Icons\\Trade_Engraving", Engineering = "Interface\\Icons\\Trade_Engineering",
    Cooking = "Interface\\Icons\\INV_Misc_Food_15", ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    Mining = "Interface\\Icons\\Trade_Mining", Jewelcrafting = "Interface\\Icons\\INV_Misc_Gem_01" }
local function reasonText(r)
    if not r then return nil end
    local prof = r:match("^material for your (.+)$")
    if prof and PROF_ICON[prof] then return "|T" .. PROF_ICON[prof] .. ":14:14|t " .. prof .. " material" end
    return r:sub(1, 1):upper() .. r:sub(2)
end
pages.Bags = function()
    local list, totals = ns.Disposition.EvaluateBags()
    local counts = { AH = 0, DE = 0, VENDOR = 0, KEEP = 0 }
    for _, a in ipairs(list) do counts[a.action] = counts[a.action] + 1 end
    -- Below your safety net: lead with how selling closes the gap.
    do
        local reserve = ns.Gold.Reserve()
        local money = GetMoney()
        if money < reserve and (totals.VENDOR > 0 or totals.AH > 0) then
            local gap = reserve - money
            local atVendor = ns.Bags.MerchantOpen()
            local covers = totals.VENDOR >= gap
            local n = counts.VENDOR
            -- Selling won't cover it but an alt can spare the gold: say that first.
            local alt
            if not covers then
                for key, ch in pairs(ns.db.chars or {}) do
                    local spare = ns.Gold.AltSpare(ch)
                    if ch ~= ns.char and spare and spare >= gap and (not alt or spare > alt.spare) then alt = { label = ns.CharLabel(ch, key), spare = spare } end
                end
            end
            if alt then
                P.Hero({ icon = ICONS.Money, title = "Mail " .. M(gap) .. " from " .. alt.label,
                         sub = "That fills your safety net today (it can spare " .. M(alt.spare) .. "). Selling the items below adds ~" .. M(totals.VENDOR) .. "." })
            else
            P.Hero({ icon = ICONS.Coin,
                     -- Vendor prices are exact: no "~".
                     title = covers and ("Selling your vendor items (" .. M(totals.VENDOR) .. ") fills your safety net")
                         or ("Sell " .. n .. (n == 1 and " item" or " items") .. " for " .. M(totals.VENDOR)),
                     -- No button here: "Sell vendor items" sits at the bottom of the page.
                     sub = (atVendor and "Tap Sell vendor items below." or "Talk to any vendor, then sell from here.")
                         .. (covers and "" or ("  Your safety net still needs " .. M(gap) .. " more.")) })
            end
        end
    end

    -- Bags nearly full: a card at the top that opens into what to drop
    -- (out in a dungeon, no vendor near), cheapest per bag slot first, each
    -- with Pick up to delete. It was a tab ("Make room (2 free)"): a warning,
    -- not a list to browse (2026-12-06: tab names too long).
    do
        local free = ns.C.FreeSlots and ns.C.FreeSlots()
        local drop = (free and free <= MAKE_ROOM_AT) and ns.Disposition.MakeRoom() or {}
        if #drop > 0 then
            P.Row({ key = "room", icon = ICONS.Bags, title = color(WARN, string.format("Bags almost full: %d free slot%s", free, free == 1 and "" or "s")),
                    sub = color(GRAY, "What to drop, cheapest first"),
                    children = function()
                        local rows = {}
                        rows[1] = { title = color(GRAY, "Everything you'd keep is left out, except low-level food and potions. Pick one up, then click outside your bags: WoW asks before destroying it.") }
                        for i, d in ipairs(drop) do
                            if i > 15 then break end
                            local a = d.a
                            local how = (a.action == "AH" and "auction") or (a.action == "DE" and "disenchant") or "vendor"
                            rows[#rows + 1] = { key = "room:" .. tostring(a.link or d.id), link = a.link,
                                title = (a.link or ns.C.GetItemInfo(d.id) or ("item " .. tostring(d.id))) .. (a.count > 1 and (" x" .. a.count) or ""),
                                sub = color(GRAY, (d.worth > 0 and ("worth " .. M(d.worth) .. " (" .. how .. ")") or "worth nothing")
                                    .. (#d.spots > 1 and ("  ·  " .. #d.spots .. " bag slots") or "")
                                    .. (a.spare and "  ·  low level: use it up, or drop it" or "")),
                                right = color(GRAY, M(d.perSlot) .. " a slot"),
                                -- WoW only lets you destroy items yourself: this picks one
                                -- stack up; drop it outside your bags and WoW asks first.
                                actions = { { label = "Pick up to delete", kind = "secondary", onClick = function()
                                    for _, sp in ipairs(d.spots) do
                                        if ns.C.PickUpSlot(sp.bag, sp.slot, d.id) then
                                            ns:Print("picked up " .. tostring(a.link) .. ". Click outside your bags (on the game world) and confirm to destroy it.")
                                            return
                                        end
                                    end
                                    ns:Print("it's moved since the list was drawn; nothing picked up.")
                                end } } }
                        end
                        return rows
                    end })
        end
    end

    -- Nothing to sell: say so plainly (the Keep list follows).
    if counts.AH + counts.DE + counts.VENDOR == 0 then
        if docked then
            P.Note(color(GREEN, "Nothing to sell right now.") .. color(GRAY, " Everything in your bags is worth keeping."))
            P.Choices(nil, { { label = "See what's kept and why", kind = "secondary", onClick = function()
                sectionState.Bags = "KEEP"
                if ns.Undock then ns.Undock() end
                ns:OpenPage("Bags") end } })
        else
            P.Note(color(GREEN, "Nothing worth selling right now.") .. color(GRAY, " Everything in your bags is worth keeping; the list is below."))
        end
    end
    local ench = ns.Professions.Rank("Enchanting")
    -- Each tab: label, one line on why, and where prices come from when it matters.
    local sections = {
        { "AH", "Auction", "Worth more on the auction house, even after its 5% fee." },
        { "DE", "Disenchant", "The enchanting materials are worth more than the item." },
        { "VENDOR", "Vendor", "Selling these to a vendor pays best for you." },
        { "KEEP", "Keep", "Upgrades, quest items, materials your recipes use, and your keep list." },
    }
    local bagTips = {
        AH = "The auction house sells to other players. It keeps 5% of the sale, and listing costs a small deposit you get back if it sells.",
        DE = "Disenchanting (part of Enchanting) breaks gear into enchanting materials. Tap an item to see what it can turn into.",
        VENDOR = "Gray items are junk: any merchant buys them. The Sell gray junk button below does it in one tap at a vendor.",
        KEEP = "Kept items are things you'll use: upgrades, potions and food, profession tools, and crafting materials.",
    }
    -- Your keep list (every item on it, in your bags or not): part of the
    -- Keep tab, not a tab of its own (2026-12-06: tab names too long).
    local kept = {}
    for id, name in pairs(ns.db.keep or {}) do kept[#kept + 1] = { id = id, name = type(name) == "string" and name or nil } end
    table.sort(kept, function(x, y) return (x.name or "") < (y.name or "") end)
    for i, sd in ipairs(sections) do
        local action, label, why = sd[1], sd[2], sd[3]
        if counts[action] > 0 or (action == "KEEP" and #kept > 0) then
            local total = action == "AH" and totals.AH or action == "DE" and totals.DE or action == "VENDOR" and totals.VENDOR or nil
            P.Section(action, label .. (counts[action] > 0 and (" (" .. counts[action] .. ")") or ""), i)
            P.Tip("bags-" .. action, bagTips[action])
            local line
            if total then line = M(total) .. color(GRAY, " in all.  ") .. color(GRAY, why) else line = color(GRAY, why) end
            if action == "AH" and not TSM_API and not (Auctionator and Auctionator.API) and not ns.db.lastFullScan then
                line = line .. color(GRAY, "  Open the auction house once for prices.")
            end
            if action == "VENDOR" and not ench and counts.DE == 0 and not ns.Disposition.AltEnchanter() then
                line = line .. color(GRAY, "  (Without Enchanting, gear goes to the vendor or auction house.)")
            end
            P.Note(line)
            for _, a in ipairs(list) do
                if a.action == action then
                    local alt = {}
                    if action ~= "VENDOR" and a.vendor > 0 then alt[#alt + 1] = "vendor " .. M(a.vendor) end
                    if action ~= "AH" and a.ah then alt[#alt + 1] = "auction ~" .. M(a.ah) end
                    if action ~= "DE" and a.de and a.de > 0 then alt[#alt + 1] = "disenchant ~" .. M(a.de) .. (a.canDE and "" or ns.Disposition.NeedsText(a)) end
                    local more = {}
                    if #alt > 0 then more[#more + 1] = color(GRAY, "Other options: ") .. table.concat(alt, ", ") end
                    local odds = ns.Disposition.OddsLines(a)
                    if #odds > 0 then more[#more + 1] = color(GRAY, "Disenchants into: ") .. table.concat(odds, ", ") end
                    if not a.kept and action == "KEEP" and a.reason then
                        more[#more + 1] = color(GRAY, "Already kept (" .. a.reason .. "). Always keep adds it to your keep list for every character.")
                    end
                    local value = (action == "AH" and a.ah) or (action == "DE" and a.de) or (action == "VENDOR" and a.vendor) or nil
                    P.Row({ key = "bag:" .. a.id, link = a.link, title = ((a.link or ""):gsub("%[(.-)%]", "%1")) .. (a.count > 1 and color(GRAY, "  x" .. a.count) or ""),
                            sub = reasonText(a.reason), right = value and M(value) or nil,
                            more = more, actions = keepActions(a.id, a.link) })
                end
            end
            if action == "KEEP" and #kept > 0 then
                P.SubHeader("Your keep list (" .. #kept .. ")")
                P.Note(color(GRAY, "Never suggested for selling, on any of your characters. Tap one to remove it."))
                for _, k in ipairs(kept) do
                    local link = select(2, C.GetItemInfo(k.id))
                    P.Row({ key = "keep:" .. k.id, link = link, title = link or k.name or ("Item " .. k.id),
                            actions = keepActions(k.id, link) })
                end
            end
        end
    end
    if #list == 0 then P.Note("Your bags are empty.", GRAY) end
end

pages.Professions = function()
    local c = ns.char
    local PR = ns.Professions
    local CR = ns.Crates
    local profs = c.professions or {}
    if #profs == 0 then
        P.Note("No professions yet. A gathering pair is the easiest start: Herbalism or Mining earns gold from level 5 while you quest, and Skinning goes with either. Profession trainers are in every capital city.", GRAY)
        return
    end

    local favor = CR.Favor()

    local function recipeRow(name, r, chance)
        if not r then return end
        local plan = PR.Plan(r)
        local short, long = PR.Verdict(plan)
        local mp = ns.Mats.Plan(r, plan.value)
        local link = r.item and select(2, ns.C.GetItemInfo(r.item))
        P.Row({ key = "recipe:" .. name, link = link, icon = (not link) and ICONS.Professions or nil,
                title = color(PR.DiffColor[r.diff] or "ffffff", name) .. (chance and color(GRAY, "  ·  " .. chance) or ""),
                sub = plan.canMake and color(GREEN, "You can make it now") or color(GRAY, "Needs materials"), right = short,
                more = { ns.Mats.Line(mp), ns.Mats.Summary(mp), long ~= "" and (color(GRAY, "Then: ") .. long) or nil } })
    end

    -- Beside the game's profession window: only the profession you opened.
    local shownProfs = profs
    if docked and sectionState.Professions then
        shownProfs = {}
        for _, p in ipairs(profs) do if p.name == sectionState.Professions then shownProfs[#shownProfs + 1] = p end end
        if #shownProfs == 0 then shownProfs = profs end
    end
    -- One profession's tab, worked out only while it's the one showing.
    local function professionTab(p)
        local rank, max = p.rank or 0, p.max or 0
        P.Tip("professions", "You can learn two main professions, plus Cooking, First Aid and Fishing. Recipe colors show skill points: orange always gives one, yellow usually, green sometimes, gray never.")
        P.Meter({ label = p.name .. " skill", value = rank, max = max, doneText = "At the limit",
                  note = rank >= max and "At the limit for your rank: a trainer raises it." or nil })
        -- Docked beside the game's profession window: advice for the recipe you've selected there.
        if docked and ns.ProfessionPanel and ns.ProfessionPanel.SelectedText then
            local ok, txt = ns.Try("ProfessionPanel.SelectedText", ns.ProfessionPanel.SelectedText, p.name)
            if ok and txt then P.Detail(txt, 0) y = y + 6 end
        end
        local rec = c.recipes[p.name]
        local gathering = p.name == "Herbalism" or p.name == "Mining" or p.name == "Skinning" or p.name == "Fishing"
        local advice = PR.TrainerAdvice(p)
        local hint = advice and advice.head
        -- Your next rank: who teaches it and where, with a map pin.
        local function trainerRow()
            if not advice then return end
            P.Row({ key = "rank:" .. p.name, icon = ICONS.Trainer, title = advice.head, sub = advice.sub,
                    -- A tap pins the trainer: the map was all it opened to.
                    pin = advice.spot and true or nil,
                    tip = advice.spot and ("Show it on the map\n" .. ns.Pins.Directions(advice.spot)) or nil,
                    onClick = advice.spot and function() ns.Pins.Show(advice.spot) end or nil })
        end

        if rec then
            -- The path: what to make, how many, to reach the next milestone.
            -- (The next new recipe at your trainer, else 25 points on.)
            local target, opens = math.min(max, math.floor((rank + 25) / 5) * 5), nil
            if PR.NextGoal then target, opens = PR.NextGoal(p.name) target = target or math.min(max, rank + 25) end
            local path = rank < max and PR.Path(p.name, target) or nil
            local steps = path and path.steps or {}

            -- Next up for this profession: one clear thing to do.
            local GATHER_VERB = { Mining = "Mine ore veins", Herbalism = "Pick herbs", Skinning = "Skin beasts", Fishing = "Fish" }
            if gathering and rank < max then
                P.Hero({ icon = ICONS[p.name] or ICONS.Professions, title = (GATHER_VERB[p.name] or "Gather") .. " to level " .. p.name,
                         sub = "Orange nodes always give a point, yellow usually, green sometimes, gray never." .. (#steps > 0 and " Crafting below is a bonus." or "") })
            elseif rank >= max and hint then
                P.Hero({ icon = ICONS.Trainer, title = hint, sub = "You're at the cap for your current rank. Training raises it so you can keep leveling." })
            elseif steps[1] then
                local s1 = steps[1]
                local link = s1.r.item and select(2, ns.C.GetItemInfo(s1.r.item))
                P.Hero({ icon = link and itemIcon(link) or ICONS.Professions, link = link,
                         title = string.format("Make %d x %s", s1.crafts, s1.name),
                         sub = s1.upgrade and string.format("Skill %d to %d, and it's an upgrade for you: equip it.", s1.from, s1.to)
                             or string.format("Skill %d to %d. %s", s1.from, s1.to,
                             s1.color == "optimal" and "Orange: every craft gives a point." or
                             (s1.color == "medium" and "Yellow: most crafts give a point." or "Green: some crafts give a point.")) })
            elseif rank < max and not path and PR.PathPending and PR.PathPending(p.name, target) then
                -- (Worked out in the background; the page redraws when it's ready.)
                P.Hero({ icon = ICONS.Professions, title = "Working out what to make next...",
                         sub = "Your leveling path shows here in a moment." })
            elseif rank < max then
                P.Hero({ icon = ICONS.Trainer, title = "Learn new recipes to keep leveling",
                         sub = "None of your recipes give skill points at " .. rank .. ". See Recipes to get and Trainer below." })
            end

            -- Step 1 is the Next up card; the path lists what comes after it.
            -- (Gathering's card is about gathering, so its crafting steps all show here.)
            local first = gathering and 1 or 2
            if #steps >= first then
                -- (To the next new recipe at your trainer: it says which.)
                P.SubHeader(gathering and string.format("Bonus: crafting to %d", path.reached)
                    or (opens and path.reached >= target and string.format("Then, to %d: learn %s", path.reached, opens[1] .. (#opens > 1 and (" and " .. (#opens - 1) .. " more") or "")))
                    or string.format("Then, to %d", path.reached))
                for i = first, math.min(first + 2, #steps) do
                    local s = steps[i]
                    local link = s.r.item and select(2, ns.C.GetItemInfo(s.r.item))
                    P.Row({ link = link, icon = (not link) and ICONS.Professions or nil,
                            title = string.format("%d.  Make %d x %s", i, s.crafts, color(PR.DiffColor[s.color] or "ffffff", s.name)),
                            -- (Its name is already in its color: no "yellow" after it.)
                            sub = string.format("Skill %d to %d", s.from, s.to),
                            right = color(GRAY, "+" .. (s.to - s.from)) })
                end
                if #steps > first + 2 then
                    local rest = {}
                    for i = first + 3, #steps do
                        local st = steps[i]
                        rest[#rest + 1] = string.format("%d.  Make %d x %s", i, st.crafts, color(PR.DiffColor[st.color] or "ffffff", st.name))
                            .. color(GRAY, string.format("  ·  skill %d to %d", st.from, st.to))
                    end
                    P.Row({ key = "path-rest:" .. p.name, title = color(GRAY, string.format("%d more step%s", #steps - first - 2, (#steps - first - 2) > 1 and "s" or "")), more = rest })
                end
            end
            if #steps > 0 then
                if path.stuck then
                    P.Note(gathering and string.format("After %d, gathering is how this skill grows.", path.reached)
                        or string.format("After %d none of your recipes give points: learn new ones (see Trainer and Recipes to get).", path.reached), GRAY)
                end

                -- One combined shopping list for the whole path, in a row that opens.
                local list, spend = {}, 0
                for id, qty in pairs(path.mats) do
                    local s = ns.Mats.Source(id, qty)
                    list[#list + 1] = s
                    spend = spend + (s.cost or 0)
                end
                table.sort(list, function(a, b)
                    if a.effort ~= b.effort then return a.effort > b.effort end
                    return (a.name or "") < (b.name or "")
                end)
                local lines = {}
                for _, it in ipairs(list) do
                    lines[#lines + 1] = ns.Mats.Text(it) .. "  " .. ((it.cost or 0) > 0 and M(it.cost) or color(GREEN, "covered"))
                end
                local ok = ns.Gold.Affordable(spend)
                -- Free isn't the same as owned: materials you'd gather or farm still need doing.
                local toGather, toMake = {}, {}
                for _, it in ipairs(list) do
                    if it.how == "make" and (it.missing or 0) > 0 then
                        toMake[#toMake + 1] = it.missing .. " " .. (it.name or "?")
                    elseif it.how ~= "have" and (it.cost or 0) == 0 and (it.missing or 0) > 0 then
                        toGather[#toGather + 1] = it.missing .. " " .. (it.name or "?")
                    end
                end
                local bits = {}
                if #toMake > 0 then bits[#bits + 1] = "Make " .. table.concat(toMake, ", ") .. " from what you have" end
                if #toGather > 0 then bits[#bits + 1] = "Gather " .. table.concat(toGather, ", ") .. " yourself" end
                local gatherText = #bits > 0 and table.concat(bits, "; ") or nil
                P.Row({ key = "shop:" .. p.name, icon = ICONS.Coin, title = "Shopping list for the path",
                        sub = spend > 0 and (#list .. (#list == 1 and " material" or " materials")
                            .. ((spend > GetMoney() and color(WARN, "  ·  can't afford yet (you have " .. M(GetMoney()) .. ")")) or (ok and "") or color(WARN, "  ·  dips into your safety net")))
                            or (gatherText and color(GRAY, gatherText)) or color(GREEN, "You have everything for this path"),
                        right = spend > 0 and M(spend) or nil, more = lines })
            elseif rank < max then
                P.Note(gathering and "No crafting recipe you know gives points right now; gathering does." or "Nothing you know gives skill points right now.", GRAY)
            end

            -- Folded away until you want them.
            local money = PR.Profitable(p.name, 3)
            local function count(n, word, kind)
                if n > 0 then return n .. word end
                return PR.ListPending and PR.ListPending(kind, p.name) and "checking..." or "none yet"
            end
            -- Empty sections are left out (no "none yet" bars to tap for nothing).
            local moneyPending = PR.ListPending and PR.ListPending("profit", p.name)
            if (#money > 0 or moneyPending) and P.Fold(p.name .. "-money", "Make money", count(#money, " recipes", "profit")) then
                if #money == 0 and PR.ListPending and PR.ListPending("profit", p.name) then P.Note("Working it out...", GRAY)
                elseif #money == 0 then P.Note("No recipe you know sells for more than its materials yet (with the prices known so far).", GRAY) end
                for _, m in ipairs(money) do recipeRow(m.name, m.r) end
            end
            local toGet = PR.ToGet(p.name, 5)
            local togetPending = PR.ListPending and PR.ListPending("toget", p.name)
            if (#toGet > 0 or togetPending) and P.Fold(p.name .. "-toget", "Recipes to get", count(#toGet, " worth learning", "toget")) then
                P.Note(color(GRAY, "Upgrades you can wear soon first, then money makers. Tap one to see where to get it."))
                if #toGet == 0 and PR.ListPending and PR.ListPending("toget", p.name) then
                    P.Note("Working it out...", GRAY)
                elseif #toGet == 0 then
                    P.Note("No recipe within reach of your skill makes an upgrade for you or a profit right now (with the prices known so far).", GRAY)
                end
                for _, g in ipairs(toGet) do
                    -- One short line: what it's for, the skill (green when you
                    -- have it, red when you need more), and where to get the
                    -- pattern. Stat details are in the row's details.
                    local head, statLine
                    if g.upgrade then
                        head = color(GREEN, (ns.Gear.UpPhrase(g.plan.result and g.plan.result.cmp):gsub("^%l", string.upper)))
                        statLine = ns.Gear.Why(select(2, ns.C.GetItemInfo(g.r.item)) or "", g.plan.result.cmp)
                    else
                        head = color(GREEN, "Profit ~" .. M(g.profit) .. " each")
                        statLine = color(GRAY, "Sells for more than its materials.")
                    end
                    local bits = { head }
                    if g.upgrade and (g.levelsAway or 0) > 0 then bits[#bits + 1] = color(WARN, "level " .. g.reqLevel) end
                    if g.skill and g.skill > 0 then
                        bits[#bits + 1] = color((g.gap or 0) > 0 and RED or GREEN, p.name .. " " .. g.skill)
                    end
                    -- Where to get it: the first way, kept short (all of them in the details).
                    local ways = g.wayList or {}
                    -- (The skill is shown already: skip a "Needs: ..." line, and keep
                    -- only the trainer's name and place from a trainer line.)
                    local first
                    for _, wy in ipairs(ways) do
                        if not wy:find("^Needs:") then
                            first = wy:match("^(Trainer[^:]*):") or wy:match("^([^;]+)") or wy
                            break
                        end
                    end
                    if first and #first > 48 then first = first:sub(1, 45):gsub("%s+%S*$", "") .. "..." end
                    -- Two lines: what it's for and the skill, then where to get it.
                    local QDx = ns.QuestDB
                    local stillLooking = QDx and QDx.Has and QDx.Has() and not QDx.nameIndexReady
                        and not (QDx.PatternKnown and QDx.PatternKnown(g.name))
                    local whereLine = first and color(GRAY, first)
                        or color(GRAY, stillLooking and "finding where to get it..." or "where to get it isn't known yet")
                    local why = table.concat(bits, color(GRAY, "  ·  ")) .. "\n" .. whereLine
                    local link = select(2, ns.C.GetItemInfo(g.r.item))
                    local wayLines = {}
                    if statLine then wayLines[#wayLines + 1] = statLine end
                    if g.skill and (g.gap or 0) > 0 then
                        wayLines[#wayLines + 1] = color(GRAY, string.format("Needs %s %d; you're %d.", p.name, g.skill, g.skill - g.gap))
                    end
                    for _, wy in ipairs(ways) do wayLines[#wayLines + 1] = color(GRAY, "Get it: ") .. wy end
                    -- The first seller who'll sell to you (the same faction rule as
                    -- the "where" lines), for directions and a map pin.
                    local function vendorSpot()
                        local srcs = ns.QuestDB and ns.QuestDB.PatternSources(g.name)
                        for _, sv in ipairs(srcs and srcs.vendors or {}) do
                            if sv.npc and sv.friendly then return ns.Pins.ForNpc(sv.npc) end
                        end
                    end
                    P.Row({ key = "toget:" .. g.name, link = link, title = g.name, sub = why,
                            -- Just the price (orange when it dips into your safety
                            -- net; that's said in the details): a long note here
                            -- ran over the recipe's name.
                            right = g.cost and (ns.Gold.Affordable(g.costCopper) and g.cost or color(WARN, g.cost)) or nil,
                            more = function()
                                local lines = { unpack(wayLines) }
                                if g.cost and g.costCopper and not ns.Gold.Affordable(g.costCopper) then
                                    lines[#lines + 1] = color(WARN, g.cost .. " would dip into your safety net.")
                                end
                                if #ways == 0 then lines[#lines + 1] = color(GRAY, "Where to get it isn't known yet.") end
                                local sp = vendorSpot()
                                if sp then lines[#lines + 1] = (sp.label or "Seller") .. ": " .. ns.Pins.Directions(sp) end
                                return lines
                            end,
                            pinAt = vendorSpot() })
                end
            end
            local tiers = PR.TrainerTiers(p.name)
            local now, nowCost = PR.TrainableNow(p.name)
            local trainerNote = (#now > 0 and (#now .. " to learn now")) or (hint and "rank up") or nil
            if P.Fold(p.name .. "-trainer", "Trainer", trainerNote) then
                trainerRow()
                for _, t in ipairs(tiers) do
                    local done = (t.skill or 0) <= max - 75 and max > 75
                    P.Row({ icon = ICONS.Trainer, title = t.name, sub = string.format("Needs %s %d%s", p.name, t.skill or 0,
                                (t.level or 0) > 0 and (", character level " .. t.level) or ""),
                            right = done and color(GRAY, "done") or M(t.cost or 0) })
                end
                if #now > 0 then
                    local names = {}
                    for i = 1, math.min(5, #now) do names[#names + 1] = now[i].name end
                    P.Row({ icon = ICONS.Trainer, title = string.format("%d recipe%s you can learn now", #now, #now > 1 and "s" or ""),
                            sub = table.concat(names, ", ") .. (#now > 5 and ", ..." or ""), right = M(nowCost) })
                end
                if #tiers == 0 and #now == 0 then
                    P.Note("Talk to your " .. p.name .. " trainer once and the addon records what it teaches and what it costs.", GRAY)
                end
            end
        elseif not gathering then
            trainerRow()
            P.Tip("open-" .. p.name, "Open your " .. p.name .. " window once so its recipes are recorded; then this tab shows your path and shopping list.")
        else
            trainerRow()
            P.Note(p.name .. " levels as you gather. The Money page shows what's most valuable to gather at your skill.", GRAY)
        end
    end
    for pi, p in ipairs(shownProfs) do
        if P.Section(p.name, p.name .. " " .. (p.rank or 0), pi) then professionTab(p) end
    end

    -- Merchant's Favor: crates and the recipes Favor can buy.
    local wanted = CR.WantedRecipes()
    local sealed, fillable = CR.Todo()
    if sealed > 0 or #fillable > 0 or #wanted > 0 then
        if docked then return end
        P.Section("Favor", "Favor" .. (favor and (" (" .. favor .. ")") or ""), 90)
        P.Tip("favor", "Merchant's Favor is earned by turning in filled Waylaid Crates. Spend it on special recipes from the crate merchants.")
        if sealed > 0 then
            P.Row({ icon = ICONS.Bags, title = string.format("Turn in %d sealed crate%s", sealed, sealed > 1 and "s" or ""),
                    sub = CR.TurnIn[UnitFactionGroup("player")] or "" })
        end
        for _, f in ipairs(fillable) do
            P.Row({ icon = ICONS.Bags, title = "Fill " .. f.crate, sub = string.format("You have %d %s (needs %d)", f.with.have, f.with.name, f.with.qty) })
        end
        for i = 1, math.min(5, #wanted) do
            local w = wanted[i]
            -- What it needs, at a glance: skill (red until you have it) and level.
            local needs = {}
            if w.train then needs[#needs + 1] = color(w.train.gap > 0 and WARN or GRAY, w.prof .. " " .. w.train.skill) end
            if w.reqLevel and w.reqLevel > 1 then needs[#needs + 1] = color(w.reqLevel > UnitLevel("player") and WARN or GRAY, "level " .. w.reqLevel) end
            -- (Big / Good / Small in the label column, as on Gear; the cost
            -- on the second line. Audit, 2026-12-06.)
            if w.cost then needs[#needs + 1] = color(GRAY, w.cost .. " Favor") end
            if not w.upgrade then needs[#needs + 1] = w.far and color(GRAY, "for later") or color(GRAY, "not an upgrade for you") end
            P.Row({ link = w.link, icon = (not w.link) and ICONS.Trainer or nil, title = w.name,
                    sub = table.concat(needs, color(GRAY, "  ·  ")),
                    right = w.upgrade and ("|TInterface\\Buttons\\Arrow-Up-Up:14:14:0:2:32:32:0:32:0:32:90:230:90|t " .. color(GREEN, ns.Gear.UpText(w.cmp))) or nil,
                    rightCol = w.upgrade and 76 or nil })
        end
    end

    local others = {}
    for key, other in pairs(ns.db.chars) do
        if other ~= c and other.professions and #other.professions > 0 then
            local parts = {}
            for _, p in ipairs(other.professions) do parts[#parts + 1] = p.name .. " " .. (p.rank or 0) end
            others[#others + 1] = { ns.CharLabel(other, key), table.concat(parts, ", "),
                                    other.class and ("Interface\\Icons\\ClassIcon_" .. other.class:sub(1, 1) .. other.class:sub(2):lower()) or nil }
        end
    end
    if #others > 0 then
        if docked then return end
        P.Section("Alts", "Alts", 95)
        for _, o in ipairs(others) do P.Row({ icon = o[3], title = o[1], sub = o[2] }) end
    end
end

pages.Money = function()
    local plan = ns.MoneyPlan.Plan()
    if not next(ns.db.prices) and not TSM_API and not (Auctionator and Auctionator.API) then
        P.Tip("money-prices", "No auction prices yet. Open the auction house once and a price scan runs by itself; this page fills in after that.")
    end

    -- Safety net: gold to keep for training and repairs, and your savings goal.
    do
        local GO = ns.Gold
        local money = GetMoney()
        local reserve, parts = GO.Reserve()
        local spendable = GO.Spendable()
        P.Section("Safety", "Gold", 0)
        P.Tip("safety", "Your safety net keeps gold for what every character needs: new spells from your class trainer, and repairs. Gold above it is yours to spend on fun.")
        do
            local note
            if money >= reserve then
                note = "Training and repairs are covered. Everything above it is yours to spend."
            else
                local _, bt = ns.Disposition.EvaluateBags()
                local cash = bt.AH + bt.DE + bt.VENDOR
                local gap = reserve - money
                -- Another of your characters with gold to spare: the quickest fix.
                local rich
                for key, ch in pairs(ns.db.chars or {}) do
                    local spare = ns.Gold.AltSpare(ch)
                    if ch ~= ns.char and spare and spare >= gap and (not rich or spare > rich.spare) then rich = { label = ns.CharLabel(ch, key), money = ch.money, spare = spare } end
                end
                note = M(gap) .. " to go. " .. (rich and ("Your alt " .. rich.label .. " can spare " .. M(rich.spare) .. " (after its own safety net): mail " .. M(gap) .. " to close it today. ") or "") .. (cash >= gap and ("Selling your bag items (~" .. M(cash) .. ") would cover it; the Bags page shows what to sell where.")
                    or (cash > 0 and ("Selling your bag items (~" .. M(cash) .. ") gets you closer; quest rewards and loot cover the rest.")
                    or "Quest rewards and vendoring loot will close the gap as you play."))
            end
            P.Meter({ label = "Safety net on this character", value = money, max = math.max(reserve, 1), money = true, note = note })
        end
        P.Row({ icon = ICONS.Coin, title = "Yours to spend", sub = "On crafting and the auction house, without touching your safety net",
                right = spendable > 0 and color(GREEN, M(spendable)) or color(GRAY, "none yet") })
        for _, p in ipairs(parts) do
            local note = p.note or (not p.known and "estimate until your next repair") or nil
            if p.label == "Repairs" then
                P.Row({ icon = ICONS.Repair, title = "Repairs", sub = note and note:gsub("^%((.*)%)$", "%1") or nil, right = M(p.amount) })
            else
                -- Class training: one row; tap to see each spell.
                local _, upcoming, known, _, skippedTalents = GO.Training()
                local rows = {}
                for _, sp in ipairs(upcoming or {}) do
                    rows[#rows + 1] = { sp.name .. ((sp.rank and sp.rank ~= "" and not sp.talent) and color(GRAY, "  " .. sp.rank) or ""),
                                        sp.level <= UnitLevel("player") and color(GREEN, "now") or tostring(sp.level), M(sp.cost) }
                end
                local tbl = #rows > 0 and { header = { "Spell", "Level", "Cost" }, rows = rows,
                    note = (skippedTalents and #skippedTalents > 0) and ("Not counted (need a talent you don't have): " .. table.concat(skippedTalents, ", ")) or nil } or nil
                P.Row({ key = "training", icon = ICONS.Trainer, title = p.label,
                        sub = (known and #upcoming > 0) and (#upcoming .. " spell rank" .. (#upcoming > 1 and "s" or "") .. ", tap to see them")
                            or (note and note:gsub("^%((.*)%)$", "%1")) or nil,
                        right = M(p.amount), moreTable = tbl })
            end
        end
    end

    -- Saving for: what it costs, where you're at, and what you'll need at
    -- that level in all (2026-12-06). "Where you're at" is your gold on
    -- this character: the safety net covers training now, and the training
    -- at that level is in the "in all".
    do
        local GO = ns.Gold
        local money = GetMoney()
        local level = UnitLevel("player")
        local ICON = { lvl40 = "Interface\\Icons\\Ability_Mount_RidingHorse", lvl60 = "Interface\\Icons\\Ability_Mount_NightmareHorse",
                       dualSpec = ICONS.Talents, own = ICONS.Money }
        P.SubHeader("Saving for")
        for _, g in ipairs(GO.Milestones()) do
            local when
            if g.key == "dualSpec" then
                when = level >= g.level and "From your class trainer" or ("At level " .. g.level .. ", from your class trainer")
            elseif g.level and level < g.level then
                -- (Short: "At level 40: ~116g in all"; the breakdown, class
                -- training included, is a tap away. Audit, 2026-12-06.)
                when = "At level " .. g.level .. (g.training and (": " .. (g.about and "~" or "") .. M(g.total) .. " in all") or "")
            elseif g.level then
                when = "Ready to learn now"
            end
            local have = money >= g.total and color(GREEN, "You have enough")
                or ("You have " .. M(money) .. ": " .. M(g.total - money) .. " to go")
            local tbl
            if g.parts and #g.parts > 1 then
                local rows = {}
                for _, p in ipairs(g.parts) do rows[#rows + 1] = { p.label, color(GRAY, p.note or ""), M(p.amount) } end
                rows[#rows + 1] = { "In all", "", M(g.total) }
                tbl = { header = { g.name, "", "Cost" }, rows = rows,
                        note = g.about and "Riding prices are the guides' until you see them at a riding trainer and mount vendor." or nil }
            end
            P.Row({ key = tbl and ("ms:" .. g.key) or nil, icon = ICON[g.key] or ICONS.Money, title = g.name,
                    sub = when and color(GRAY, when) or nil, sub2 = have,
                    right = (g.about and color(GRAY, "~") or "") .. M(g.cost),
                    moreTable = tbl,
                    onClick = g.own and function() StaticPopup_Show("CAPYBARASALMANAC_GOAL") end or nil })
        end
        if not (ns.char and type(ns.char.goal) == "table") then
            P.Row({ icon = ICONS.Money, title = color(GRAY, "Add your own goal..."), onClick = function() StaticPopup_Show("CAPYBARASALMANAC_GOAL") end })
        end
    end

    -- Make money: every way to more gold in one tab (it was three: "Cash in,
    -- all characters (~123g)", "Mail to enchanter" and "Make money";
    -- 2026-12-06: tab names too long). Selling what you have, mailing greens
    -- to your enchanter, then crafting and gathering to sell.
    -- (Its key stays "Craft": links and saved tabs use it.)
    P.Section("Craft", "Make money", 1)
    P.SubHeader("Sell what you have" .. (plan.totalCash > 0 and color(GRAY, "  ·  ~" .. M(plan.totalCash) .. ", all characters") or ""))
    P.Tip("money-alts", "Other characters' numbers are from the last time you logged in on them. Log in on each once, and open their bank and profession windows, to include them.")
    local any = false
    for _, row in ipairs(plan.chars) do
        if row.total > 0 then
            any = true
            local parts = {}
            -- (The amount once, on the right; underneath, how. Tour, 2026-12-06.)
            if row.ah > 0 then parts[#parts + 1] = string.format("auction %d item%s", row.ahItems, row.ahItems > 1 and "s" or "") end
            if row.mailDE > 0 then parts[#parts + 1] = "mail to enchanter" end
            if row.junk > 0 then parts[#parts + 1] = "gray junk" end
            local me = row.char == ns.char
            P.Row({ icon = ICONS.Coin, title = row.label .. (me and color(GRAY, "  (you)") or ""),
                    -- (What it could sell; gold on hand is the last row's job. Audit.)
                    sub = table.concat(parts, ", "),
                    right = color(GREEN, M(row.total)), onClick = me and go("Bags") or nil })
        end
    end
    if not any then P.Note("Nothing to sell right now on any character (as of their last login).", GRAY) end
    P.Row({ title = color(GRAY, "All characters' gold"), right = M(plan.totalGold) })

    if plan.enchanter and #plan.mail > 0 then
        P.SubHeader("Mail to your enchanter")
        P.Note(color(GRAY, "Worth more as enchanting materials than sold. Mail them to " .. ns.CharLabel(plan.enchanter.char) .. " to disenchant."))
        for _, row in ipairs(plan.mail) do
            local links = {}
            for i = 1, #row.mailItems do links[#links + 1] = row.mailItems[i].link or row.mailItems[i].name end
            P.Row({ key = "mail:" .. row.label, icon = ICONS.Bags, title = "From " .. row.label,
                    sub = #links .. " item" .. (#links > 1 and "s" or "") .. ", tap to see them",
                    right = color(PURPLE, "~" .. M(row.mailDE)), more = table.concat(links, ", ") })
        end
    end

    P.SubHeader("Craft and sell")
    if (plan.hiddenGrind or 0) > 0 then
        P.Note(color(GRAY, string.format("%d recipe%s hidden because the materials mean slow farming far below your level (Settings changes this).",
            plan.hiddenGrind, plan.hiddenGrind > 1 and "s" or "")))
    end
    if #plan.crafts == 0 then
        P.Note("None of the recipes your characters know makes a worthwhile profit right now (with prices seen on at least two days). New recipes or price scans can change that.", GRAY)
    end
    for i = 1, math.min(6, #plan.crafts) do
        local cr = plan.crafts[i]
        local link = select(2, ns.C.GetItemInfo(cr.item))
        -- (Only another character's name: yours was on every row.)
        P.Row({ key = "craft:" .. cr.recipe .. cr.who, link = link, title = cr.recipe,
                sub = string.format("Sells ~%s, materials ~%s", M(cr.value), M(cr.cost))
                    .. (cr.mine and "" or color(GRAY, "  ·  " .. cr.who:gsub(" %(.-%)$", ""))),
                right = color(GREEN, "+" .. M(cr.profit)),
                more = { cr.mp and ns.Mats.Line(cr.mp) or nil, cr.mp and ns.Mats.Summary(cr.mp) or nil, color(GRAY, cr.prof .. ", after the auction house's 5% fee") } })
    end

    if #plan.gather > 0 then
        P.SubHeader("Gather and sell")
        for _, g in ipairs(plan.gather) do
            local parts = {}
            for i = 1, math.min(3, #g.best) do parts[#parts + 1] = g.best[i].name .. " ~" .. M(g.best[i].price) end
            local nextLine
            if g.nextUp then
                nextLine = color(GRAY, string.format("At %d skill: %s%s", g.nextUp.skill, g.nextUp.name,
                    g.nextUp.price and (" ~" .. M(g.nextUp.price) .. " each") or ""))
            end
            P.Row({ icon = ICONS[g.prof] or ICONS.Zone, title = g.mine and string.format("%s %d", g.prof, g.rank) or (g.who .. color(GRAY, string.format("  ·  %s %d", g.prof, g.rank))),
                    sub = #parts > 0 and ("Sells best: " .. table.concat(parts, ", ") .. " each") or color(GRAY, "No prices yet for what they can gather"),
                    sub2 = nextLine })
        end
    end
end

pages.Settings = function()
    local s = ns.db.settings
    local function set(key, value) return function() s[key] = value ns:Fire("SETTINGS_CHANGED", key) ns.RenderUI() end end
    local function onOff(key, default)
        local v = s[key]
        if v == nil then v = default end
        return v
    end

    P.Section("Play", "Play", 1)
    local style = ns:PlayStyle()   -- per character
    P.Choices("Leveling:", {
        { label = "Mostly solo", active = style == "solo", onClick = function() ns:SetPlayStyle("solo") ns.RenderUI() end },
        { label = "Mostly in groups", active = style == "group", onClick = function() ns:SetPlayStyle("group") ns.RenderUI() end },
        { label = "Both", active = style == "both", onClick = function() ns:SetPlayStyle("both") ns.RenderUI() end },
    })
    -- One line for the choice you made (all three at once is hard to scan).
    local who = ns.char.fullName or ns.char.name or "this character"
    local STYLE_TEXT = {
        solo = "One dungeon in your plan, solo-friendly gear first, and the solo talent build.",
        group = "More dungeons in your plan, and the group talent build.",
        both = "Two dungeons in your plan, and a talent build that works either way.",
    }
    P.Note(STYLE_TEXT[style] .. " Just for " .. who .. ".", GRAY)
    local _, manual = ns:GetSpec()
    P.Row({ icon = ICONS.Talents, title = "Spec for gear: " .. ns:SpecLabel(),
            sub = (manual and "Chosen by you" or "Detected from your talents") .. ", just for this character",
            right = color(GRAY, "Change"), onClick = go("Gear") })
    P.Choices("Slow farming of low-level mobs:", {
        { label = "Skip it", active = onOff("noGrind", true), onClick = set("noGrind", true) },
        { label = "Show everything", active = not onOff("noGrind", true), onClick = set("noGrind", false) },
    })

    P.Choices("Tips for newer players:", {
        { label = "Show tips", active = not s.knowWoW, onClick = set("knowWoW", false) },
        { label = "I know WoW (hide tips)", active = s.knowWoW == true, onClick = set("knowWoW", true) },
    })
    if next(ns.db.tipsSeen or {}) then
        P.Choices(nil, { { label = "Show tips I've dismissed again", kind = "secondary",
                           onClick = function() ns.db.tipsSeen = {} s.knowWoW = false ns.RenderUI() end } })
    end

    P.Section("Gold", "Gold", 2)
    local levels = ns:ReserveLevels()   -- per character
    local function reserve(n) return function() ns.char.reserveLevels = n ns:Fire("SETTINGS_CHANGED", "reserveLevels") ns.RenderUI() end end
    P.Choices("Keep gold for training:", {
        { label = "Next 2 levels", active = levels == 2, onClick = reserve(2) },
        { label = "Next 4", active = levels == 4, onClick = reserve(4) },
        { label = "Next 6", active = levels == 6, onClick = reserve(6) },
    })
    local dual = ns.Gold.WantDualSpec()
    local function setDual(v) return function() ns.char.dualSpecGoal = v ns.RenderUI() end end
    P.Choices("Dual spec (50g at level 40):", {
        { label = "Save for it", active = dual, onClick = setDual(nil) },
        { label = "Don't show it", active = not dual, onClick = setDual(false) },
    })
    P.Note("Training gold and what you save for are just for " .. (ns.char.fullName or ns.char.name or "this character") .. ".", GRAY)
    P.Section("Selling", "Selling", 2.5)
    P.Choices("Sell gray items at vendors:", {
        { label = "Automatically", active = onOff("autoSellJunk", false), onClick = set("autoSellJunk", true) },
        { label = "I'll press the button", active = not onOff("autoSellJunk", false), onClick = set("autoSellJunk", false) },
    })
    P.Choices("Scan auction house prices:", {
        { label = "When I open the auction house", active = onOff("autoScan", true), onClick = set("autoScan", true) },
        { label = "Only when I ask", active = not onOff("autoScan", true), onClick = set("autoScan", false) },
    })

    P.Section("Alerts", "Display", 3)
    do
        local style = (s.celebrate == false) and "off" or (s.celebrateStyle or "chat")
        local function setStyle(v) return function()
            if v == "off" then s.celebrate = false else s.celebrate = true s.celebrateStyle = v end
            ns.RenderUI()
        end end
        P.Choices("Upgrades and level-ups:", {
            { label = "A line in chat", active = style == "chat", onClick = setStyle("chat") },
            { label = "A card", active = style == "card", onClick = setStyle("card") },
            { label = "Off", active = style == "off", onClick = setStyle("off") },
        })
        P.Choices(nil, { { label = "Preview", kind = "secondary", onClick = function() SlashCmdList.CAPYBARASALMANAC("testcard") end } })
    end
    -- The tab on WoW's windows, and whether the page beside them opens by
    -- itself (where you left it open last time) or only when you tap the tab.
    local dockOn, autoOpen = onOff("dock", true), s.dockAutoOpen ~= false
    local function setDock(on, auto)
        return function() s.dock, s.dockAutoOpen = on, auto ns:Fire("SETTINGS_CHANGED", "dock") ns.RenderUI() end
    end
    P.Choices("The Almanac beside WoW's windows (bags, map, professions...):", {
        { label = "Opens where I left it open", active = dockOn and autoOpen, onClick = setDock(true, true) },
        { label = "Tab only: opens when I tap it", active = dockOn and not autoOpen, onClick = setDock(true, false) },
        { label = "Hide", active = not dockOn, onClick = setDock(false, s.dockAutoOpen) },
    })
    -- A key to open the window: WoW's own Key Bindings has it (Bindings.xml);
    -- no key by default, so it never clashes with yours.
    do
        local key = GetBindingKey and GetBindingKey("CAPYBARASALMANAC_TOGGLE")
        P.Row({ icon = "Interface\\Icons\\INV_Misc_Key_03", title = "Keyboard shortcut",
                sub = color(GRAY, key and ("Opens or closes this window: " .. key .. ". Change it in WoW's Key Bindings, under AddOns.")
                    or "None yet. Set one for \"Toggle window\" in WoW's Key Bindings, under AddOns, Capybaras' Almanac."),
                right = key and color(GREEN, key) or nil,
                actions = { { label = "Open Key Bindings", kind = "secondary", onClick = function()
                    if InCombatLockdown() then ns:Print("Key Bindings can't open during combat.") return end
                    local ok = false
                    if Settings and Settings.OpenToCategory and Settings.KEYBINDINGS_CATEGORY_ID then
                        ok = pcall(Settings.OpenToCategory, Settings.KEYBINDINGS_CATEGORY_ID)
                    elseif KeyBindingFrame_LoadUI then
                        ok = pcall(function() KeyBindingFrame_LoadUI() ShowUIPanel(KeyBindingFrame) end)
                    end
                    if not ok then ns:Print("open the Game Menu, then Options, Keybindings, AddOns: Capybaras' Almanac.") end
                end } } })
    end
    P.Choices("On recipe patterns, which of your characters can learn them:", {
        { label = "Show", active = onOff("altRecipes", true), onClick = set("altRecipes", true) },
        { label = "Hide", active = not onOff("altRecipes", true), onClick = set("altRecipes", false) },
    })
    P.Choices("Badges on your bag items (sell, auction, learn, upgrade...):", {
        { label = "Show", active = onOff("bagBadges", true), onClick = function() s.bagBadges = true ns.BagBadges.Refresh() ns.RenderUI() end },
        { label = "Hide", active = not onOff("bagBadges", true), onClick = function() s.bagBadges = false ns.BagBadges.Refresh() ns.RenderUI() end },
    })
    P.Choices("Window size:", {
        { label = "Full", active = sizeMode() == "full", onClick = function() ns.SetWindowSize("full") end },
        { label = "Compact (character panel size)", active = sizeMode() == "compact", onClick = function() ns.SetWindowSize("compact") end },
    })
    P.Choices("Beside the game's profession window:", {
        { label = "Show Capybaras' Almanac advice", active = onOff("professionPanel", true), onClick = set("professionPanel", true) },
        { label = "Don't", active = not onOff("professionPanel", true), onClick = set("professionPanel", false) },
    })
    P.Choices("In dungeons, show what's wanted there:", {
        { label = "Show the panel", active = onOff("wantedPanel", true), onClick = set("wantedPanel", true) },
        { label = "Chat line only", active = not onOff("wantedPanel", true), onClick = set("wantedPanel", false) },
    })
    P.Choices("When the addon records something new:", {
        { label = "Tell me in chat", active = onOff("tellRecords", true), onClick = set("tellRecords", true) },
        { label = "Quietly", active = not onOff("tellRecords", true), onClick = set("tellRecords", false) },
    })
    P.Choices("Sound:", {
        { label = "On", active = onOff("celebrateSound", true), onClick = set("celebrateSound", true) },
        { label = "Off", active = not onOff("celebrateSound", true), onClick = set("celebrateSound", false) },
    })
    P.Choices("Advice on item tooltips:", {
        { label = "On", active = onOff("tooltip", true), onClick = set("tooltip", true) },
        { label = "Off", active = not onOff("tooltip", true), onClick = set("tooltip", false) },
    })
    P.SubHeader("Display")
    P.Choices("Touch mode (bigger window):", {
        { label = "On", active = onOff("touch", false), onClick = function() ns:SetTouch(true) ns.RenderUI() end },
        { label = "Off", active = not onOff("touch", false), onClick = function() ns:SetTouch(false) ns.RenderUI() end },
    })
    local mmShown = not (ns.db.minimap and ns.db.minimap.hide)
    P.Choices("Minimap button:", {
        { label = "Show", active = mmShown, onClick = function() ns:SetMinimapShown(true) ns.RenderUI() end },
        { label = "Hide", active = not mmShown, onClick = function() ns:SetMinimapShown(false) ns.RenderUI() end },
    })

    P.Section("Data", "Data", 4)
    P.SubHeader("Feedback")
    local about = ns.NotePage()
    P.Row({ icon = "Interface\\Icons\\INV_Misc_Note_02", title = "Leave a note", sub = "About the " .. about .. " page: what looks off, or what would help.",
            onClick = function() StaticPopup_Show("CAPYBARASALMANAC_NOTE", about) end })
    P.Row({ icon = ICONS.Quest, title = "Share notes and errors", sub = "Opens your notes, ready to copy and paste into Discord for the addon's author.",
            onClick = function() ns.Share.Open() end })
    P.SubHeader("Saved data")
    P.Note("Each character's bags, bank, gear and recipes are saved so pages can plan across characters. Prices, notes and settings are shared.", GRAY)
    P.Row({ title = color("ff6060", "Reset this character's data..."), sub = "Asks first. Bags and gear refresh right away; open your bank and profession windows again.",
            onClick = function() SlashCmdList.CAPYBARASALMANAC("reset") end })
    P.Row({ title = color("ff6060", "Reset every character's data..."), sub = "Asks first. Prices, notes and settings are kept.",
            onClick = function() SlashCmdList.CAPYBARASALMANAC("resetall") end })
    P.Row({ icon = ICONS.Quest, title = "Show errors the addon caught", sub = "Also saved for troubleshooting",
            onClick = function() SlashCmdList.CAPYBARASALMANAC("errors") end })
end

-- A talent's own icon (WoW's), as in the talent window; nil if unknown.
local function talentIcon(name)
    local ok, data = pcall(ns.C.GetTalentTrees)
    for _, tr in pairs(ok and type(data) == "table" and data.trees or {}) do
        for _, tl in ipairs(type(tr) == "table" and tr.talents or {}) do if tl.name == name and tl.icon then return tl.icon end end
    end
end
pages.Talents = function()
    local r = ns.Spec.Report()
    local spec = r.spec
    local label = r.manual and "Spec (chosen by you)" or (r.guess and "Spec (guessed)" or "Spec (detected)")
    if r.modern then
        P.Tiles({ { spec.name .. "  " .. color(GRAY, spec.role), label, r.guess and "f0a040" or BLUE } })
        P.Header("Couldn't read your talents")
        P.Note("The game didn't report a talent tree Capybaras' Almanac can read. Gear advice still works using the spec above; " ..
            "pick a different one on the Gear page if it's wrong.", GRAY)
        P.Note("What the game reports (also saved so it can be checked outside the game):", GRAY)
        for _, line in ipairs(ns.Spec.SaveDiagnostics()) do P.Row({ title = line }) end
        return
    end
    -- One summary line instead of tiles.
    do
        local spent, parts = 0, {}
        for i, tree in ipairs(r.trees) do
            spent = spent + (tree.points or 0)
            if (tree.points or 0) > 0 then parts[#parts + 1] = (tree.name or ("Tree " .. i)) .. " " .. tree.points end
        end
        P.Note(spec.name .. color(GRAY, "  ·  " .. spent .. " points spent" .. (#parts > 1 and (" (" .. table.concat(parts, ", ") .. ")") or "")
            .. (r.guess and "  ·  spec guessed, pick yours on Gear" or ""))
            .. (r.unspent > 0 and color(GREEN, "  ·  " .. r.unspent .. " to spend") or ""))
        y = y + 4
    end

    local tree = r.specTree and r.trees[r.specTree]
    P.Section("Taken", "Your talents", 2)
    local any = false
    for _, t in ipairs(tree and tree.talents or {}) do
        if t.rank > 0 then
            any = true
            P.Row({ title = t.name, right = t.rank >= t.max and color(GREEN, "maxed") or string.format("%d / %d", t.rank, t.max) })
        end
    end
    if not any then P.Note(tree and "No points in this tree yet." or "Couldn't tell which tree is " .. spec.name .. ".", GRAY) end

    local g = r.guide
    if g then
        local treeName = {}
        for _, s in ipairs(D.Specs[ns.char.class] or {}) do treeName[s.tree] = treeName[s.tree] or s.name end
        local function why(s)
            local parts = {}
            local tn = s.tree and s.tree ~= spec.tree and treeName[s.tree]
            if tn and not (s.note and s.note:find("^" .. tn)) then parts[#parts + 1] = tn .. " talent" end
            if s.note then parts[#parts + 1] = s.note end
            return #parts > 0 and table.concat(parts, ". ") or nil
        end
        -- "rank 1 of 3", or "ranks 1-2 of 3" when this step takes several.
        local function ranks(s)
            local from = s.from or (s.rank + 1)
            if s.target > from then return string.format(", ranks %d-%d of %d", from, s.target, s.max) end
            return string.format(", rank %d of %d", s.target, s.max)
        end
        local function lockedWhy(s)
            if s.open then return nil end
            if s.needPts and s.treeName then
                return string.format("Opens after %d more point%s in %s", s.needPts, s.needPts == 1 and "" or "s", s.treeName)
            end
            return "Opens after an earlier talent in the build"
        end
        P.Section("Next", "Best next", 1)
        P.Tip("talents", "You get a talent point every level from 10. This shows the next pick in a proven leveling build; your class trainer can reset talents for a small fee if you change your mind.")
        if g.best then
            -- Spec decides the lead (your tree's pick when you chose it or play
            -- in groups); the guide's own pick is shown below as the solo option.
            local b, other = g.best, (g.guidePick and g.guidePick ~= g.best) and g.guidePick or nil
            local free = r.unspent or (UnitCharacterPoints and UnitCharacterPoints("player")) or 0
            local lead = free > 0 and "Take " or ("At level " .. (UnitLevel("player") + 1) .. ": take ")
            -- One point per level: name the rank you take now; the rest of
            -- this step follows over the next levels.
            local more = b.target - (b.rank + 1)
            local after = (more == 1 and string.format("Rank %d comes with your next point.", b.target))
                or (more > 1 and string.format("Ranks %d-%d come with your next %d points.", b.rank + 2, b.target, more)) or nil
            local w = why(b)
            P.Hero({ icon = talentIcon(b.name) or ICONS.Talents, title = lead .. b.name .. string.format(", rank %d of %d", b.rank + 1, b.max),
                     sub = (w and after) and (w .. ". " .. after) or w or after })
            if other then
                local s = other
                P.Row({ title = "The build's own pick: " .. s.name .. ranks(s),
                        sub = why(s), right = string.format("%d / %d", s.rank, s.max) })
            elseif b.tree and b.tree ~= spec.tree and g.bestInTree then
                local s = g.bestInTree
                P.Row({ title = "Rather stay in " .. spec.name .. "?  " .. s.name .. string.format("   rank %d of %d", s.rank + 1, s.max),
                        sub = s.note or "The next " .. spec.name .. " pick in the same build", right = string.format("%d / %d", s.rank, s.max) })
            end
        else
            P.Note(#g.remaining > 0 and "The next talents in the build unlock after more points in this tree."
                or "You've finished this build.", GRAY)
        end
        if #g.remaining > 1 then
            P.SubHeader("Then")
            local shown, rest = 0, {}
            -- Filler picks that were skipped (you already have the points they
            -- were there for) go last.
            local skipped, beforeBest = {}, true
            for _, s in ipairs(g.remaining) do
                if s == g.best then beforeBest = false end
                if beforeBest and s.note and s.note:find("^Filler") then skipped[s.name] = true end
            end
            local plain, fillers = {}, {}
            for _, s in ipairs(g.remaining) do
                if skipped[s.name] then fillers[#fillers + 1] = s else plain[#plain + 1] = s end
            end
            -- Points the picks above add to each tree: a row they open isn't
            -- "locked" for you (you'll get there by following the list).
            local added = {}
            local function add(s, pts) if s.treeName then added[s.treeName] = (added[s.treeName] or 0) + pts end end
            local function pts(s) return s.target - ((s.from or (s.rank + 1)) - 1) end
            -- A skipped filler comes back just before the pick that needs its
            -- points to open; the ones never needed go last.
            local ordered = {}
            do
                local sim = {}
                local function simAdd(s, n) if s.treeName then sim[s.treeName] = (sim[s.treeName] or 0) + n end end
                if g.best then simAdd(g.best, g.best.target - g.best.rank) end
                for _, s in ipairs(plain) do
                    if s ~= g.best and not s.open and s.needPts and s.treeName then
                        local i = 1
                        while (sim[s.treeName] or 0) < s.needPts and i <= #fillers do
                            local f = fillers[i]
                            if f.treeName == s.treeName then
                                ordered[#ordered + 1] = f
                                simAdd(f, pts(f))
                                table.remove(fillers, i)
                            else
                                i = i + 1
                            end
                        end
                    end
                    ordered[#ordered + 1] = s
                    if s ~= g.best then simAdd(s, pts(s)) end
                end
                for _, f in ipairs(fillers) do ordered[#ordered + 1] = f end
            end
            if g.best then add(g.best, g.best.target - g.best.rank) end
            for _, s in ipairs(ordered) do
                if s ~= g.best then
                    local onTheWay = not s.open and s.needPts and (added[s.treeName or ""] or 0) >= s.needPts
                    local locked = not s.open and not onTheWay
                    add(s, pts(s))
                    if shown < 4 then
                        shown = shown + 1
                        P.Row({ icon = talentIcon(s.name), title = s.name .. color(GRAY, ranks(s)), sub = why(s), sub2 = locked and lockedWhy(s) or nil,
                                right = locked and color(GRAY, "locked") or nil })
                    else
                        rest[#rest + 1] = s.name .. color(GRAY, ranks(s))
                    end
                end
            end
            if #rest > 0 then P.Row({ key = "build-rest", title = color(GRAY, #rest .. " more in this build"), more = rest }) end
        end
        if ns.db.settings.debug then
            local m = {}
            for _, s in ipairs(g.steps) do if not s.found then m[#m + 1] = s.name end end
            if #m > 0 then P.Note("Not in your talent tree: " .. table.concat(m, ", "), GRAY) end
        end
        -- Which build, and why: ours for your play style (change it in Settings).
        local about = g.build.summary and (" " .. g.build.summary) or ""
        if g.style then
            P.Row({ icon = ICONS.Talents, title = "Our " .. g.build.name .. " build, for " .. ns.Spec.StyleLabel(g.style),
                    sub = g.build.summary, right = color("ffd100", "Change"), onClick = go("Settings", "Play") })
        else
            P.Note(color(GRAY, "Build: " .. g.build.name .. (g.build.source and (", from " .. g.build.source) or "") .. "." .. about))
        end
    else
        P.Section("Next", "Best next", 1)
        -- No Forever leveling build for this spec yet: still say when the next
        -- point comes and what's open, rather than just listing the tree.
        local free = r.unspent or (UnitCharacterPoints and UnitCharacterPoints("player")) or 0
        local firstOpen
        -- The deepest open talent: deeper tiers are usually the stronger picks,
        -- and they lead toward the tree's big talents.
        for _, t in ipairs(r.next or {}) do
            if t.open and t.rank < t.max and (not firstOpen or (t.tier or 0) > (firstOpen.tier or 0)) then firstOpen = t end
        end
        P.Hero({ icon = ICONS.Talents,
                 title = (free > 0 and "You have a talent point to spend" or ("Next talent point at level " .. (UnitLevel("player") + 1)))
                     .. (firstOpen and (": " .. firstOpen.name .. " is open") or ""),
                 sub = "There's no Forever leveling build for " .. spec.name .. " here yet. The talents open in your tree are below, top first." })
        local shown = 0
        for _, t in ipairs(r.next or {}) do
            if shown >= 8 then break end
            shown = shown + 1
            P.Row({ title = t.open and t.name or color(GRAY, t.name),
                    sub = t.open and (t.rank > 0 and "Keep ranking this up" or "Open to take") or "Locked until you spend more points in this tree",
                    right = string.format("%d / %d", t.rank, t.max) })
        end
        if shown == 0 then P.Note("Nothing left to take in this tree.", GRAY) end
    end

    -- Other trees, briefly (with your talents).
    P.Section("Taken", "Your talents", 2)
    for i, other in ipairs(r.trees) do
        if i ~= r.specTree and other.points > 0 then
            local names = {}
            for _, t in ipairs(other.talents) do if t.rank > 0 then names[#names + 1] = t.name .. " " .. t.rank end end
            P.Note((other.name or ("Tree " .. i)) .. ": " .. table.concat(names, ", "), GRAY)
        end
    end
end

pages.Quests = function()
    local s = ns.Quests.XPStats()
    local t = ns.Quests.Triage()
    -- One line instead of tiles.
    -- (The rate once there is one; nothing about it before. Audit, 2026-12-06.)
    P.Note(color(PURPLE, ns.Num(s.toGo) .. " XP") .. color(GRAY, " to the next level")
        .. ((s.perHour and s.perHour > 0 and s.eta) and color(GRAY, "  ·  " .. ns.Num(math.floor(s.perHour)) .. " XP an hour  ·  about " .. ns.Duration(s.eta)) or ""))
    y = y + 4
    if #t.complete > 0 then
        P.Section("Turn in", "Turn in (" .. #t.complete .. ")", 1)
        local toLevel = (UnitXPMax and UnitXP) and (UnitXPMax("player") - UnitXP("player")) or nil
        local openXP, insideXP, insideName = 0, 0, nil
        for _, q in ipairs(t.complete) do
            if q.turnInDungeon then insideXP, insideName = insideXP + (q.xp or 0), q.turnInDungeon
            else openXP = openXP + (q.xp or 0) end
        end
        local inside = insideXP > 0 and (color(GRAY, "  ·  " .. ns.Num(insideXP) .. " more inside " .. insideName .. " ") .. GROUP_ICON) or ""
        if toLevel and toLevel > 0 and openXP >= toLevel then
            P.Note(color(GREEN, ns.Num(openXP) .. " XP") .. color(GRAY, " you can turn in now: levels you up.") .. inside)
        else
            P.Note(color(GREEN, ns.Num(openXP) .. " XP") .. color(GRAY, string.format(" you can turn in now, %.0f%% of a level", s.max > 0 and openXP / s.max * 100 or 0)) .. inside)
        end
        for _, q in ipairs(t.complete) do
            -- Where to turn it in, right on the row.
            local spot = q.questID and ns.Pins.ForQuest(q.questID, true)
            P.Row({ key = "ti:" .. tostring(q.questID or q.title), icon = ICONS.Quest, title = q.title,
                    right = q.xp > 0 and (ns.Num(q.xp) .. " XP") or color(GRAY, "no XP"),
                    sub = (function()
                        local who = spot and ns.Pins.WhoWhere(spot)
                        if not who and q.questID and ns.Pins.TurnInText then
                            local ok, t = ns.Try("Pins.TurnInText", ns.Pins.TurnInText, q.questID)
                            who = ok and t or nil
                        end
                        local inside = q.turnInDungeon and (color(GRAY, "  ·  inside " .. q.turnInDungeon .. " ") .. GROUP_ICON) or ""
                        -- (Who and where: the tab already says "Turn in".)
                        return who and (color(GRAY, who) .. inside) or (inside ~= "" and inside:gsub("^  ·  ", "") or nil)
                    end)(),
                    -- (Tap: the map, at whoever takes it in.)
                    tip = q.questID and "Show who takes it in on the map" or nil, pin = true,
                    onClick = q.questID and function() ns.Pins.TrackQuest(q.questID, true) end or nil })
        end
    end
    P.Section("Active", "Active (" .. #t.active .. ")", 2)
    P.Tip("quests", "Quest colors compare the quest to your level: yellow and orange give the best XP, green is quick and easy, gray gives little XP, red is too hard for now.")
    if #t.active == 0 then P.Note("Your quest log is empty. The Zones tab shows good places to pick some up.", GRAY) end
    for _, q in ipairs(t.active) do
        local hex = ns.Quests.DiffHex[q.diff]
        -- A group quest: the group icon after its name; the zone underneath.
        -- (Elite quests too: the game gives no player count for them. Review, 2026-12-06.)
        local grouped = q.dungeon or q.raid or (q.group or 0) >= 2 or q.groupKind == "group"
        local sub = q.zone or (not grouped and q.advice) or nil
        sub = color(GRAY, "Lvl " .. (q.level or 0)) .. (sub and color(GRAY, "  ·  " .. sub) or "")
        -- Tapping a quest opens the map at it, as clicking one in WoW's quest
        -- log does (a guildmate, 2026-12-06: "instead of Show on map,
        -- clicking on the quest automatically pulls the map").
        P.Row({ title = color(hex, q.title) .. (grouped and ("  " .. GROUP_ICON) or ""), sub = sub,
                right = q.xp > 0 and (ns.Num(q.xp) .. " XP") or nil,
                tip = q.questID and "Show it on the map" or nil, pin = true,
                onClick = q.questID and function() ns.Pins.TrackQuest(q.questID, q.complete) end or nil })
    end
    -- Worth doing: quests for a bag, a recipe or a handy item, and the
    -- quests for dungeons at (or a little above) your level.
    if P.Section("Worth", "Rewards", 2.5) then
        local worth = ns.Quests.WorthDoing()
        -- One row per chain: a reward further along a chain whose earlier
        -- step is also worth having goes under that step's row (Barbaric
        -- Battlements, then four more Blacksmithing plans: one row, not five).
        do
            local steps = {}
            for _, w in ipairs(worth) do
                local ok, chain = ns.Try("QuestDB.Chain", ns.QuestDB.Chain, w.quest.id)
                steps[w] = ok and chain and chain.byId or {}
            end
            local function root(w)
                -- The earliest other reward in this one's chain.
                local best
                for _, o in ipairs(worth) do
                    if o ~= w and o.quest.id ~= w.quest.id and steps[w][o.quest.id] then
                        if not best or steps[o][best.quest.id] == nil and steps[best][o.quest.id] then best = o end
                    end
                end
                return best
            end
            local kept = {}
            for _, w in ipairs(worth) do w.then_ = nil end
            for _, w in ipairs(worth) do
                local r = root(w)
                if r then r.then_ = r.then_ or {} table.insert(r.then_, w) else kept[#kept + 1] = w end
            end
            -- (Along the chain in order: the shorter chain comes first.)
            for _, w in ipairs(kept) do
                if w.then_ then
                    table.sort(w.then_, function(a, b)
                        local na, nb = 0, 0
                        for _ in pairs(steps[a]) do na = na + 1 end
                        for _ in pairs(steps[b]) do nb = nb + 1 end
                        return na < nb
                    end)
                end
            end
            worth = kept
        end
        P.SubHeader("Rewards worth having")
        local noQuestie = missingNote("Quest suggestions need Questie: the addon can't see %s.", { ["quest rewards"] = true })
        if #worth == 0 and not noQuestie then
            P.Note("No quest near your level rewards a bigger bag, a recipe for your professions or a handy item you don't have.", GRAY)
        end
        -- The ones you can take now, then (on their own) the ones a few levels off.
        local now, later = {}, {}
        for _, w in ipairs(worth) do
            local list = w.soon and later or now
            if #now + #later < 8 then list[#list + 1] = w end
        end
        if #worth > 0 and #now == 0 then P.Note("None you can take at your level yet.", GRAY) end
        for _, w in ipairs(now) do P.Row(worthRow(w)) end
        if #later > 0 then
            P.SubHeader("In a few levels")
            for _, w in ipairs(later) do P.Row(worthRow(w)) end
        end
        -- (Library books are the Library tab's, right beside it: not repeated here.)
        -- Gear rewards and drops are their own list.
        P.Row({ icon = ICONS.Gear, title = "Gear from quests and dungeons",
                sub = color(GRAY, "Upgrades for you, where to get each one"), onClick = go("Gear", "Chase") })
    end

    -- Dungeons: every one for your level (and a few levels ahead), each
    -- opening into its quests to pick up before you go, each with its map
    -- pin; the entrance pin on the row. Its own tab (2026-12-06: Hearts of
    -- Zeal was only in Worth doing's dungeon details, and looked missing).
    -- A dungeon's wings share its quests: one row, by the dungeon's name.
    if P.Section("Dungeons", "Dungeons", 2.4) then
        local noQuestie = missingNote("Dungeon quests need Questie: the addon can't see %s.", { ["quest rewards"] = true })
        local level = UnitLevel("player")
        local places = dungeonPlaces(level)
        if #places == 0 then P.Note("No dungeon is at your level right now.", GRAY) end
        -- Two groups, each row the same shape (2026-12-06: "all data I want
        -- there but not flowing well"): the level range in the right-hand
        -- column, and its quests as WoW's quest icons with counts (! to pick
        -- up, ? in your log, a check done), named on hover.
        -- (Yours now first, then the ones ahead, nearest first.)
        for i, pl in ipairs(places) do pl.order = i end
        table.sort(places, function(a, b)
            local aa, ba = a.lo > level, b.lo > level
            if aa ~= ba then return not aa end
            if aa and a.lo ~= b.lo then return a.lo < b.lo end
            return a.order < b.order
        end)
        local saidNow, saidSoon = false, false
        for _, pl in ipairs(places) do
            local ahead = pl.lo > level
            if ahead and not saidSoon then saidSoon = true P.SubHeader("In a few levels")
            elseif not ahead and not saidNow then saidNow = true P.SubHeader("For your level") end
            local okQ, list = ns.Try("QuestDB.DungeonQuests", ns.QuestDB.DungeonQuests, pl.name)
            list = okQ and list or {}
            local done = ns.QuestDB.DungeonQuestsDone and ns.QuestDB.DungeonQuestsDone(pl.name) or 0
            -- Its quests: in your log, to pick up, and done. (In your log
            -- also from the quest log itself: Rig Wars was in it while
            -- Gnomeregan said "no quests known", 2026-12-04.)
            local dk = normDungeon(pl.name)
            local have, pick, seen = 0, 0, {}
            for _, q in ipairs(list) do
                if q.inLog then have = have + 1 seen[q.name] = true else pick = pick + 1 end
            end
            local logged = {}
            for _, q in ipairs(t.active) do
                if q.dungeon and not seen[q.title] and sameDungeon(normDungeon(q.dungeon), dk) then
                    have = have + 1 seen[q.title] = true logged[#logged + 1] = q
                end
            end
            local marks, words = questMarks(pick, have, done)
            local sub
            if marks ~= "" then
                sub = marks
            elseif not noQuestie then
                -- None near your level: say why (2026-12-06: "no quests left for
                -- your level" didn't say whether they were done, later or too low).
                local okR, range = ns.Try("QuestDB.DungeonQuestRange", ns.QuestDB.DungeonQuestRange, pl.name)
                range = okR and range or nil
                sub = color(GRAY, (not range and "no quests known") or (range.lo > level and ("quests from level " .. range.lo)) or "its quests are below your level")
            end
            P.Row({ key = "wd:" .. pl.name, icon = ICONS.Dungeon, title = pl.name, sub = sub,
                    tip = words ~= "" and (pl.name .. ": " .. words) or nil,
                    right = rangeText(pl.lo, pl.hi),
                    pinAt = ns.Pins.ForDungeon(pl.name),
                    children = (#list + #logged > 0) and function()
                        local rows = {}
                        for _, q in ipairs(list) do rows[#rows + 1] = questStartRow(q, { key = "dq:" .. q.id }) end
                        for _, q in ipairs(logged) do
                            rows[#rows + 1] = { key = "dl:" .. tostring(q.questID or q.title), icon = ICONS.Quest,
                                                title = "Finish " .. q.title, tip = q.questID and "Show it on the map" or nil, pin = true,
                                                onClick = q.questID and function() ns.Pins.TrackQuest(q.questID, q.complete) end or nil }
                        end
                        return rows
                    end or nil })
        end
    end

    -- Library books: a collection you fill over many levels. Books lie out
    -- in the world; the librarian rewards 10, 20, 25 and 35 handed in.
    if P.Section("Library", "Library", 2.7) then
        local okL, lib = ns.Try("QuestDB.LibraryBooks", ns.QuestDB.LibraryBooks)
        if not (okL and lib and lib.total > 0) then
            if not missingNote("Library books need Questie: the addon can't see where they are.", { ["quest rewards"] = true }) then
                P.Note("Library books show here once Questie has loaded its WoW: Forever quest data.", GRAY)
            end
        else
            local who = lib.librarian
            local city = who and who.spot and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(who.spot.area)
            local bring = (who and who.name or "your librarian") .. (city and (" in " .. city) or "")
            local nextStep = libraryNext(lib.handed)
            P.Row({ key = "lib:sum", icon = BOOK_ICON,
                    title = lib.handed .. " of " .. lib.total .. " library books handed in",
                    -- (One line: the next reward. Where books are and who takes
                    -- them is in its details. Audit, 2026-12-06.)
                    sub = nextStep and color("ffd100", (nextStep[1] - lib.handed) .. " more for " .. nextStep[3] .. " (" .. nextStep[4] .. ")") or nil,
                    more = function()
                        local lines = { color(GRAY, "Books, scrolls and tomes lie out in the world. Bring them to " .. bring .. ".") }
                        for _, st in ipairs(ns.QuestDB.LIBRARY_STEPS) do
                            lines[#lines + 1] = color(lib.handed >= st[1] and GREEN or "ffd100", st[1] .. " books: ")
                                .. st[3] .. ", " .. st[4]
                        end
                        lines[#lines + 1] = (#lib.handedNames > 0)
                            and (color(GREEN, "Handed in: ") .. table.concat(lib.handedNames, ", "))
                            or color(GRAY, "None handed in yet on this character.")
                        lines[#lines + 1] = who and who.spot and ns.Pins.Directions(who.spot) or nil
                        return lines
                    end,
                    pinAt = who and who.spot or nil })
            -- Grouped: in your bags, this zone, zones for your level, elsewhere.
            local GROUPS = { "To hand in", "In this zone", "Zones for your level", "Elsewhere" }
            local shown = 0
            for rank, header in ipairs(GROUPS) do
                local any = false
                for _, b in ipairs(lib.books) do
                    if b.rank == rank then
                        if not any then P.SubHeader(header) any = true end
                        P.Row(bookRow(b, lib, true))
                        shown = shown + 1
                    end
                end
            end
            if shown == 0 then P.Note("You've handed in every library book this character can reach.", GREEN) end
        end
    end

    -- Flight paths you haven't learned: in this zone, safe to reach, later.
    if P.Section("Flights", "Flights", 2.8) then
        local okF, fp = ns.Try("Pins.FlightPaths", ns.Pins.FlightPaths)
        if not (okF and fp) then
            if not missingNote("Flight paths need Questie: the addon can't see where flight masters are.", { ["quest rewards"] = true }) then
                P.Note("Flight masters show here once Questie's WoW: Forever data has been read (a minute after logging in).", GRAY)
            end
        else
            -- Before the first flight map, that's the headline: the list below
            -- is every flight master, not just the ones you're missing.
            P.Row({ key = "fp:sum", icon = UnitFactionGroup("player") == "Alliance" and "Interface\\Icons\\Ability_Mount_Gryphon_01" or "Interface\\Icons\\Ability_Mount_Wyvern_01",
                    title = fp.seen and (fp.known .. " of " .. fp.total .. " flight paths")
                        or color(WARN, "Talk to any flight master once"),
                    sub = color(GRAY, (not fp.seen) and ("Then this lists only the flight paths this character is missing. Until then, all "
                            .. fp.total .. " " .. UnitFactionGroup("player") .. " flight masters are below.")
                        or (#fp.list > 0 and "Nearest first")
                        or "You have every one."),
                    -- (How it works on hover, not a sentence on the row. Audit.)
                    tip = "Learning a flight path is free: talk to its flight master. Tap one below for a map pin." })
            -- A flight map shows only its own continent: the others are unchecked.
            for _, u in ipairs(fp.unchecked or {}) do
                P.Note("Open a flight map in " .. u.name .. " once to check its " .. u.count .. " flight path"
                    .. (u.count > 1 and "s" or "") .. ".", WARN)
            end
            local GROUPS = { [2] = "In this zone", [3] = "Safe to reach", [4] = "Later (higher-level zones)" }
            for _, rank in ipairs({ 2, 3, 4 }) do
                local any = false
                for _, f in ipairs(fp.list) do
                    if f.rank == rank then
                        if not any then P.SubHeader(GROUPS[rank]) any = true end
                        P.Row(flightRow(f))
                    end
                end
            end
        end
    end

    -- (Each tab above works out its contents only while it's showing.)
    -- (Tabs in order: your log (Turn in, In progress), where to go next
    -- (Zones, Dungeons), then the extras (Rewards, Library, Flights).)
    if not P.Section("Zones", "Zones", 2.3) then return end
    local zones = ns.Quests.ZoneList()
    if #zones == 0 then
        if not missingNote("Questing zones need Questie: the addon can't see which zones fit your level.", { ["quest rewards"] = true }) then
            P.Note((ns.db.zoneLevels and ns.db.zoneLevels[UnitFactionGroup("player")])
                and "You've outgrown the questing zones here. Try a dungeon (the Dungeons tab) or Gear, Upgrades."
                or "Working out Forever zone levels from Questie's quests; check back in a minute.", GRAY)
        end
    end
    -- Each zone is a row that opens (like the others) into its quests, each
    -- with its own map pin, not one pin for the whole zone.
    -- Quests in your log, by the zone they're filed under.
    local logByZone = {}
    for _, q in ipairs(t.active) do
        if q.zone then logByZone[q.zone] = logByZone[q.zone] or {} table.insert(logByZone[q.zone], q) end
    end
    for i, z in ipairs(zones) do
        if i > 8 then break end
        local mine = logByZone[z.name] or {}
        -- As on the Dungeons tab: its quests as icons, the levels on the right.
        local marks, words = questMarks(z.count, #mine, 0)
        -- Opens into its quests to pick up, then yours there (Hillsbrad had
        -- none new and didn't open, with two of yours there: 2026-12-04).
        local kids = (z.count > 0 or #mine > 0) and function()
            local rows = (z.qz and z.count > 0) and zoneQuestRows(z) or {}
            for _, q in ipairs(mine) do
                rows[#rows + 1] = { key = "zl:" .. tostring(q.questID or q.title), icon = ICONS.Quest,
                                    title = color(ns.Quests.DiffHex[q.diff], q.title) .. color(GRAY, "  ·  in your log"),
                                    tip = q.questID and "Show it on the map" or nil, pin = true,
                                    onClick = q.questID and function() ns.Pins.TrackQuest(q.questID, q.complete) end or nil }
            end
            return rows
        end or nil
        P.Row({ key = "zone:" .. z.name, icon = ICONS.Zone, title = z.name, sub = marks ~= "" and marks or color(GRAY, "no new quests for you"),
                tip = words ~= "" and (z.name .. ": " .. words) or nil, right = rangeText(z.lo, z.hi), children = kids })
    end
end

----------------------------------------------------------------------
-- Frame
----------------------------------------------------------------------
local function updateFooter()
    local isBags = current == "Bags"
    local atVendor = ns.Bags.MerchantOpen()
    local isDocked = sizeMode() == "docked"
    -- Something to sell? (Gray junk; anything on the Vendor tab.)
    local has = {}
    if isBags then
        for _, it in ipairs(ns.char and ns.char.bags or {}) do
            if it.quality == 0 and not it.noValue then has[1] = true break end
        end
        local _, totals = ns.Disposition.EvaluateBags()
        has[2] = (totals and totals.VENDOR or 0) > 0
    end
    for i, b in ipairs(footerButtons) do
        -- Beside your bags, the sell buttons only show at a vendor; with
        -- nothing to sell, a button is dimmed instead of looking ready.
        b:SetShown(isBags and (atVendor or not isDocked))
        local ready = atVendor and has[i]
        if ready then b:Enable() else b:Disable() end
        b:SetAlpha(ready and 1 or 0.6)
    end
    if isBags and not atVendor then
        footerText:SetText(color(GRAY, "Talk to a vendor to use the sell buttons."))
    else
        footerText:SetText(color(GRAY, PAGE_HINTS[current .. "/" .. tostring(sectionState[current])] or PAGE_HINTS[current] or ""))
    end
    footerText:ClearAllPoints()
    if isBags then footerText:SetPoint("LEFT", footerButtons[2], "RIGHT", 12, 0)
    else footerText:SetPoint("BOTTOMLEFT", SIDEBAR + 14, 16) end
    footerText:SetPoint("RIGHT", frame, "RIGHT", -16, 0)
    footerText:SetWordWrap(false)
    -- Beside a WoW window there's no room for page hints; the Bags buttons
    -- keep theirs, with the list ending above them.
    footerText:SetShown(not isDocked)   -- beside a window the disabled buttons say it on hover
    if isDocked then
        scroll:SetPoint("BOTTOMRIGHT", -16, (isBags and atVendor) and 46 or 24)
    end
end

-- The tab bar for the current page's sections.
local function drawSectionTabs()
    if not sec.tabsY then return end
    -- (Beside the map: its side tabs are the tabs. Only while it's there:
    -- after the map closed, the full window's Quests page had no tabs at
    -- all. Tour, 2026-12-06.)
    if mapDock and docked == _G.WorldMapFrame and current == "Quests" then return 0 end
    if #sec.list < 2 then return 0 end   -- one section: no tab bar needed
    local list = {}
    for _, s in ipairs(sec.list) do list[#list + 1] = s end
    table.sort(list, function(a, b) return a.order < b.order end)
    local x, rowY = 0, sec.tabsY + 4
    for _, s in ipairs(list) do
        local b = acquire("sectiontab", function()
            -- WoW's own top tab when the client has it; a simple tab otherwise.
            local ok, f = pcall(CreateFrame, "Button", nil, content, "PanelTopTabButtonTemplate")
            if ok and f then
                f.native = true
            else
                f = CreateFrame("Button", nil, content)
                f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                f.text:SetPoint("CENTER", 0, 1)
                f.line = f:CreateTexture(nil, "ARTWORK")
                f.line:SetPoint("BOTTOMLEFT", 1, 1)
                f.line:SetPoint("BOTTOMRIGHT", -1, 1)
                f.line:SetHeight(2)
                f.line:SetColorTexture(1, 0.82, 0, 1)
                local hl = f:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 1, 1, 0.08)
            end
            f:HookScript("OnMouseDown", dragStart)
            f:SetScript("OnClick", function(self)
                if wasDrag() then return end
                sectionState[current] = self.section
                scroll:SetVerticalScroll(0)
                ns.RenderUI()
                -- Tabs far down the page: scroll so the tab and its content show.
                C_Timer.After(0, function()
                    local ty = ns.tabsY
                    if ty and ty + 160 > (scroll:GetHeight() or 0) then
                        scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange() or 0, math.max(0, ty - 6)))
                    end
                end)
            end)
            return f
        end)
        local active = sectionState[current] == s.name
        b.section = s.name
        local w
        if b.native then
            b:SetText(s.label)
            if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 6) end
            if active then pcall(PanelTemplates_SelectTab, b) else pcall(PanelTemplates_DeselectTab, b) end
            w = b:GetWidth()
        else
            b.text:SetText(s.label)
            if active then b.text:SetFontObject(GameFontHighlight) else b.text:SetFontObject(GameFontNormal) end
            b.line:SetShown(active)
            w = b.text:GetStringWidth() + 20
            b:SetSize(w, 34)
        end
        if x + w > CONTENT_W and x > 0 then x, rowY = 0, rowY + 46 end
        b:SetPoint("TOPLEFT", content, "TOPLEFT", x, -rowY)
        x = x + w + 2
    end
    return math.floor((rowY - sec.tabsY - 4) / 46) + 1
end

-- A redraw has been asked for (see ns.RefreshUI); drawing the page answers it.
local redrawWanted = false
-- Items drawn before the game had their details (a garbled or empty name):
-- the page redraws once they arrive (see GET_ITEM_INFO_RECEIVED below).
local sawUnloaded = false
local waitingFor = {}    -- item ID -> true: shown before it loaded
local askedFor = {}      -- item ID -> times asked this session (at most 3)
noteLink = function(link)
    if type(link) ~= "string" then return end
    for id in link:gmatch("|Hitem:(%d+)") do
        id = tonumber(id)
        if id and not ns.C.GetItemInfo(id) and (askedFor[id] or 0) < 3 then
            askedFor[id] = (askedFor[id] or 0) + 1
            waitingFor[id] = true
            sawUnloaded = true
            ns.C.RequestLoad(id)
        end
    end
end
ns.NoteLink = noteLink
-- The page a note is about: the one you're on, or, from Settings (where
-- "Leave a note" lives), the one you were on before it.
local notePage
ns.NotePage = function() return notePage or (current ~= "Settings" and current) or "Overview" end
local renderPage
renderPage = function()
    sawUnloaded = false
    wipe(waitingFor)
    if not (frame and frame:IsShown() and ns.char) then return end
    redrawWanted = false
    resetPools()
    resetSections()
    rowIndex = 0
    if current ~= "Settings" then notePage = current end
    local ok, err = pcall(pages[current])
    -- No section drawn (first visit, or the remembered one is gone): open the
    -- first tab and draw again.
    if ok and sec.tabsY and not sec.found and #sec.list > 0 then
        local first = sec.list[1]
        for _, s in ipairs(sec.list) do if s.order < first.order then first = s end end
        sectionState[current] = first.name
        resetPools()
        resetSections()
        rowIndex = 0
        ok, err = pcall(pages[current])
    end
    sec.skipping = false
    local rows = drawSectionTabs()
    ns.lastTabRows = rows   -- (for tests: the tab bar's rows, 0 when none)
    -- Tabs wrapped onto more rows than space was left for: draw again with room.
    -- (Part of the same draw: it's counted once.)
    if rows and rows ~= (tabRows[current] or 1) then
        tabRows[current] = rows
        return renderPage()
    end
    if not ok then
        ns:LogError("page " .. current, err)
        P.Note("Something went wrong drawing this page (saved to the error log): " .. tostring(err), RED)
    end
    content:SetHeight(math.max(y + 10, 10))
    if ns.UpdateScrollFade then C_Timer.After(0, ns.UpdateScrollFade) end
    for name, b in pairs(navButtons) do b:SetActive(name == current) end
    if ns.UpdateMapTabs then ns.UpdateMapTabs() end
    local c = ns.char
    subtitle:SetText(string.format("%s, level %d %s", c.name or "", UnitLevel("player"), UnitClass("player") or ""))
    updateFooter()
end
ns.RenderUI = renderPage

-- What each page shows, by the change messages (and other reasons to redraw)
-- it depends on. A change the page on screen doesn't show doesn't redraw it;
-- any page is drawn fresh when you open it. When in doubt, a reason is listed.
-- Every page shows your level (the subtitle), so LEVEL_CHANGED is in all of them.
--   XP            PLAYER_XP_UPDATE
--   TALENTS       a talent point spent or the talent build changed
--   MERCHANT      a vendor window opened or closed (the sell buttons)
--   RESEARCH      the gear research finished with a different answer
--   RECIPE_LISTS  Recipes to get / Make money finished with a different answer
--   QUESTDB       a Questie scan finished (quest rewards, zones, pattern sources)
--   PROF_SELECTED a recipe selected in WoW's profession window
local PAGE_NEEDS = {}
for page, list in pairs({
    Overview = { "MONEY", "DURABILITY", "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "BAGS_CHANGED", "PRICES_CHANGED", "PROFESSIONS_CHANGED",
                 "RECIPES_CHANGED", "TRAINING_CHANGED", "KEEP_CHANGED", "SETTINGS_CHANGED", "QUESTS_CHANGED",
                 "XP", "TALENTS", "RESEARCH", "QUESTDB" },
    Gear = { "MONEY", "DURABILITY", "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "BAGS_CHANGED", "PRICES_CHANGED", "RECIPES_CHANGED",
             "PROFESSIONS_CHANGED", "TRAINING_CHANGED", "KEEP_CHANGED", "SETTINGS_CHANGED", "TALENTS", "RESEARCH", "QUESTDB" },
    Bags = { "MONEY", "DURABILITY", "BAGS_CHANGED", "PRICES_CHANGED", "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "KEEP_CHANGED",
             "SETTINGS_CHANGED", "PROFESSIONS_CHANGED", "RECIPES_CHANGED", "TRAINING_CHANGED", "MERCHANT" },
    Money = { "MONEY", "DURABILITY", "BAGS_CHANGED", "PRICES_CHANGED", "PROFESSIONS_CHANGED", "RECIPES_CHANGED", "KEEP_CHANGED", "SETTINGS_CHANGED",
              "TRAINING_CHANGED", "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "QUESTDB" },
    Professions = { "MONEY", "DURABILITY", "PROFESSIONS_CHANGED", "RECIPES_CHANGED", "BAGS_CHANGED", "PRICES_CHANGED", "GEAR_CHANGED", "SPEC_CHANGED",
                    "LEVEL_CHANGED", "TRAINING_CHANGED", "KEEP_CHANGED", "SETTINGS_CHANGED", "RECIPE_LISTS", "PROF_SELECTED",
                    "QUESTDB", "RESEARCH" },
    Talents = { "TALENTS", "SPEC_CHANGED", "LEVEL_CHANGED", "GEAR_CHANGED", "SETTINGS_CHANGED" },
    Quests = { "QUESTS_CHANGED", "XP", "LEVEL_CHANGED", "QUESTDB", "SETTINGS_CHANGED", "RESEARCH" },
    Settings = { "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "BAGS_CHANGED", "PROFESSIONS_CHANGED", "RECIPES_CHANGED",
                 "PRICES_CHANGED", "TRAINING_CHANGED", "KEEP_CHANGED", "SETTINGS_CHANGED" },
}) do
    PAGE_NEEDS[page] = {}
    for _, reason in ipairs(list) do PAGE_NEEDS[page][reason] = true end
end
ns.PageNeeds = PAGE_NEEDS

-- Asks for a redraw of the page on screen. Requests within 0.1 s become one
-- redraw, and a page that's drawn meanwhile (you clicked something) answers
-- them. With a reason (a change message), only a page that shows it redraws;
-- with none, the page on screen always does.
local function redrawIfWanted()
    if redrawWanted then ns.RenderUI() end
end
-- XP and gold on the Overview: only its header shows them as they tick
-- (the rest follows on the next real change), so it's updated in place.
-- XP only changes the header. Gold also changes the safety-net and "your
-- bag items would cover it" cards, so it redraws the page (gathered).
local HEADER_ONLY = { Overview = { XP = true } }
ns.RefreshUI = function(reason)
    if not (frame and frame:IsShown()) then return end   -- drawn when it opens
    if reason and HEADER_ONLY[current] and HEADER_ONLY[current][reason] and not redrawWanted then
        ns:Debounce("ui-header", 0.1, function()
            if frame:IsShown() and HEADER_ONLY[current] and not redrawWanted and ns.UpdateHeader then ns.Try("UpdateHeader", ns.UpdateHeader) end
        end)
        return
    end
    local needs = reason and reason ~= "ITEMINFO" and PAGE_NEEDS[current]
    if needs and not needs[reason] then return end
    redrawWanted = true
    ns:Debounce("ui", 0.1, redrawIfWanted)
end

-- An item the page showed half-loaded just arrived: redraw (gathered, at
-- most twice a second while many arrive).
ns:On("GET_ITEM_INFO_RECEIVED", function(_, itemID, success)
    -- Only for an item this page showed half-loaded, and only once it loaded
    -- (an item that never loads would otherwise redraw the page forever).
    if not (itemID and waitingFor[itemID] and success ~= false) then return end
    waitingFor[itemID] = nil
    if sawUnloaded and frame and frame:IsShown() then
        ns:Debounce("ui-iteminfo", 0.5, function() if sawUnloaded then ns.RefreshUI("ITEMINFO") end end)
    end
end)

-- Shows the window and draws its page, once: opening it draws it (OnShow);
-- when it's already open, it's drawn here.
local function showAndDraw()
    if frame:IsShown() then ns.RenderUI() else frame:Show() end
end

-- A page tab on the window's right edge, like WoW's spellbook and
-- profession side tabs: the page's icon, its name on hover.
local SIDE_TAB = "Interface\\SpellBook\\SpellBook-SkillLineTab"
-- WoW's modern side tab (as on the Character window, and as our tab there
-- copies): the tab frame, the icon trimmed by the tab's own rounded mask,
-- and its selected and hover glows.
local MODERN_TAB = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("common-sidetab") ~= nil
-- The icon and its rounded mask sit where WoW puts them in its own tab
-- (learned from the Character window's tab, ns.db.ui.tabIcon / tabMask);
-- until then, the icon fills the tab, centered.
local tabButtons = {}
local function validGeom(g)
    return type(g) == "table" and type(g.x) == "number" and type(g.y) == "number"
        and type(g.w) == "number" and type(g.h) == "number" and g.w > 0 and g.h > 0 and g.w < 3 and g.h < 3
end
local function place(b, region, g, fallback)
    if not region then return end
    local w, h = b:GetWidth(), b:GetHeight()
    region:ClearAllPoints()
    if validGeom(g) then
        region:SetSize(g.w * w, g.h * h)
        region:SetPoint("TOPLEFT", b, "TOPLEFT", g.x * w, -g.y * h)
    else
        fallback(region, w, h)
    end
end
local function all(r) r:SetAllPoints() end
local function fitTabIcon(b)
    local geo = ns.db and ns.db.ui and ns.db.ui.tabGeom
    if type(geo) ~= "table" then geo = {} end
    place(b, b.tab, geo.bg, all)
    place(b, b.checked, geo.selected, all)
    place(b, b.hover, geo.hover, all)
    place(b, b.mask, geo.mask, all)
    place(b, b.icon, geo.icon, function(r, w, h) r:SetSize(w * 50 / 55, h * 50 / 60) r:SetPoint("CENTER") end)
end
function ns.FitTabIcons() for _, b in ipairs(tabButtons) do fitTabIcon(b) end end
-- A side tab (not yet placed): its icon, its name on hover. Used for the
-- window's page tabs and the world map's quest tabs.
local function makeSideTab(parent, name, iconPath)
    local b = CreateFrame("Button", nil, parent)
    -- (A count in its corner: quests to turn in, quests in your log. On a
    -- dark badge with an outline: over the icons it was hard to read,
    -- 2026-12-06.)
    local function addCount()
        b.countBg = b:CreateTexture(nil, "OVERLAY", nil, 6)
        b.countBg:SetColorTexture(0, 0, 0, 0.8)
        b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
        local font, size = b.count:GetFont()
        if font then b.count:SetFont(font, math.max(size or 14, 14), "OUTLINE") end
        b.count:SetDrawLayer("OVERLAY", 7)
        b.count:SetPoint("BOTTOMRIGHT", -3, 3)
        b.count:SetTextColor(1, 0.82, 0)
        b.countBg:SetPoint("TOPLEFT", b.count, "TOPLEFT", -3, 2)
        b.countBg:SetPoint("BOTTOMRIGHT", b.count, "BOTTOMRIGHT", 2, -2)
        b.countBg:Hide()
        function b:SetCount(n)
            local has = n and n ~= "" and n ~= 0
            self.count:SetText(has and tostring(n) or "")
            self.countBg:SetShown(has and true or false)
        end
    end
    if MODERN_TAB then
        -- 55 x 60 in WoW's own windows; a little smaller here, same shape.
        b:SetSize(44, 48)
        b.tab = b:CreateTexture(nil, "BACKGROUND")
        b.tab:SetAllPoints()
        b.tab:SetAtlas("common-sidetab")
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(iconPath)
        b.icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)   -- (the item icon's dark border trimmed)
        if b.CreateMaskTexture and b.icon.AddMaskTexture then
            b.mask = b:CreateMaskTexture()
            b.mask:SetAtlas("common-sidetab-mask")
            b.icon:AddMaskTexture(b.mask)
        end
        tabButtons[#tabButtons + 1] = b
        b.checked = b:CreateTexture(nil, "OVERLAY")
        b.checked:SetAtlas("common-sidetab-selected")
        b.checked:Hide()   -- (only the current page's tab)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAtlas("common-sidetab-hover")
        b.hover = hl
        -- On a touch screen the pointer stays where you tapped: no hover glow
        -- (it looked like a second selected tab).
        if ns.db and ns.db.settings.touch then hl:Hide() end
        b.label = b:CreateFontString(nil, "OVERLAY")
        b.label:Hide()
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(name, 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        function b:SetActive(on) self.checked:SetShown(on) end
        addCount()
        fitTabIcon(b)
        return b
    end
    b:SetSize(32, 32)
    b.tab = b:CreateTexture(nil, "BACKGROUND")
    b.tab:SetSize(64, 64)
    b.tab:SetPoint("TOPLEFT", -3, 11)
    if not GetFileIDFromPath or GetFileIDFromPath(SIDE_TAB) then b.tab:SetTexture(SIDE_TAB) end
    -- The icon sits inside the tab, smaller than the tab itself.
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(22, 22)
    b.icon:SetPoint("CENTER", 0, 0)
    b.icon:SetTexture(iconPath)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(22, 22)
    hl:SetPoint("CENTER")
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    b.checked = b:CreateTexture(nil, "OVERLAY")
    b.checked:SetSize(22, 22)
    b.checked:SetPoint("CENTER")
    b.checked:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    b.checked:SetBlendMode("ADD")
    b.label = b:CreateFontString(nil, "OVERLAY")   -- kept for layout code; names show on hover
    b.label:Hide()
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(name, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    function b:SetActive(on)
        self.checked:SetShown(on)
        self.icon:SetDesaturated(false)
    end
    addCount()
    return b
end
local function navButton(parent, name, index)
    local b = makeSideTab(parent, name, ICONS[name])
    -- At the window's edge (further in, its glow spilled onto the border).
    if MODERN_TAB then b:SetPoint("TOPLEFT", parent, "TOPRIGHT", -1, -44 - (index - 1) * 50)
    else b:SetPoint("TOPLEFT", parent, "TOPRIGHT", -4, -48 - (index - 1) * 42) end
    b:SetScript("OnClick", function() current = name scroll:SetVerticalScroll(0) ns.RenderUI() end)
    return b
end

local relayout
local laidOutDocked   -- (the look relayout last drew: docked beside a window, or the full window)
function ns.WindowLook() return laidOutDocked and "docked" or "full" end   -- (for tests)
local onWindowHide   -- what closing the window means for docking (defined with the docking code)
local function build()
    applySizeVars()
    -- WoW's classic dialog window: dark marble background and gold border.
    frame = CreateFrame("Frame", "CapybarasAlmanacFrame", UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:SetBackdrop(TH.DIALOG)
    tinsert(UISpecialFrames, "CapybarasAlmanacFrame")  -- Escape closes it

    -- Beside a WoW window: that window's own frame (metal border, rock
    -- background), so it reads as part of it.
    local chrome
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
        local ok, c = pcall(CreateFrame, "Frame", nil, frame, "NineSlicePanelTemplate")
        if ok and c and pcall(NineSliceUtil.ApplyLayoutByName, c, "ButtonFrameTemplateNoPortrait") then
            chrome = c
            chrome:SetAllPoints()
            chrome:SetFrameLevel(frame:GetFrameLevel() + 1)
            chrome.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
            chrome.bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
            chrome.bg:SetHorizTile(true)
            chrome.bg:SetVertTile(true)
            chrome.bg:SetPoint("TOPLEFT", 2, -21)
            chrome.bg:SetPoint("BOTTOMRIGHT", -2, 2)
            chrome:Hide()
            chrome.bg:Hide()
        elseif ok and c then
            c:Hide()
        end
    end

    -- The gold header plate with the title, like WoW's own dialogs.
    local header = frame:CreateTexture(nil, "ARTWORK")
    header:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
    header:SetSize(300, 64)
    header:SetPoint("TOP", 0, 12)
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", header, "TOP", 0, -14)
    title:SetText("Capybaras' Almanac")
    subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", 20, -20)
    subtitle:Hide()
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() frame:Hide() end)

    -- Page tabs down the right edge.
    navButtons = {}
    for i, name in ipairs(PAGE_ORDER) do navButtons[name] = navButton(frame, name, i) end

    -- Scrollable content with WoW's scrollbar.
    scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 18, -36)
    scroll:SetPoint("BOTTOMRIGHT", -16, 46)
    -- The template's scrollbar drew as odd loose buttons on this client; drag
    -- or the mouse wheel scrolls, and a fade says when there's more below.
    local bar = scroll.ScrollBar or (scroll:GetName() and _G[scroll:GetName() .. "ScrollBar"])
    if bar then bar:SetAlpha(0) bar:EnableMouse(false) end
    -- "More below": a small tappable line just under the list (never over its
    -- text). Tapping it scrolls down most of a page.
    local fadeHost = CreateFrame("Button", nil, frame)
    fadeHost:SetFrameLevel(scroll:GetFrameLevel() + 5)
    fadeHost:SetPoint("TOPLEFT", scroll, "BOTTOMLEFT", 0, 0)
    fadeHost:SetPoint("TOPRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
    fadeHost:SetHeight(16)
    local more = fadeHost:CreateTexture(nil, "OVERLAY")
    more:SetSize(14, 14)
    more:SetPoint("TOPRIGHT", 0, 1)
    more:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    local moreText = fadeHost:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    moreText:SetPoint("RIGHT", more, "LEFT", -2, 0)
    moreText:SetText("More below")
    fadeHost:SetScript("OnClick", function()
        local range = scroll:GetVerticalScrollRange() or 0
        scroll:SetVerticalScroll(math.min(range, (scroll:GetVerticalScroll() or 0) + scroll:GetHeight() * 0.8))
    end)
    fadeHost:Hide()
    -- A soft fade over the list's last stretch while there's more below, so
    -- a row cut by the edge reads as "continues", not as broken.
    local fadeEdge = CreateFrame("Frame", nil, frame)
    fadeEdge:SetFrameLevel(scroll:GetFrameLevel() + 4)
    fadeEdge:SetPoint("BOTTOMLEFT", scroll, "BOTTOMLEFT", 0, 0)
    fadeEdge:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
    fadeEdge:SetHeight(28)
    fadeEdge:EnableMouse(false)
    local grad = fadeEdge:CreateTexture(nil, "OVERLAY")
    grad:SetAllPoints()
    grad:SetColorTexture(1, 1, 1, 1)
    local faded = CreateColor and pcall(grad.SetGradient, grad, "VERTICAL", CreateColor(0.06, 0.05, 0.04, 0.95), CreateColor(0.06, 0.05, 0.04, 0))
    if not faded and grad.SetGradientAlpha then
        pcall(grad.SetGradientAlpha, grad, "VERTICAL", 0.06, 0.05, 0.04, 0.95, 0.06, 0.05, 0.04, 0)
        faded = true
    end
    if not faded then grad:Hide() end
    fadeEdge:Hide()
    local function updateFade()
        local range = scroll:GetVerticalScrollRange() or 0
        local more = range > 4 and (scroll:GetVerticalScroll() or 0) < range - 4
        fadeHost:SetShown(more)
        fadeEdge:SetShown(more)
    end
    scroll:HookScript("OnVerticalScroll", updateFade)
    scroll:HookScript("OnScrollRangeChanged", updateFade)
    ns.UpdateScrollFade = updateFade
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CONTENT_W, 10)
    scroll:SetScrollChild(content)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", dragStart)
    content:EnableMouse(true)
    content:SetScript("OnMouseDown", dragStart)
    frame:SetScript("OnUpdate", dragUpdate)

    -- Footer buttons (Bags only).
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:Hide()
    footerButtons = {}
    local function footerButton(label, tip, fn)
        local b = flatButton(frame)
        b:SetSize(140, 24)
        if #footerButtons == 0 then b:SetPoint("BOTTOMLEFT", 18, 16)
        else b:SetPoint("LEFT", footerButtons[#footerButtons], "RIGHT", 6, 0) end
        b:SetLabel(label)
        b:SetScript("OnClick", fn)
        b:SetMotionScriptsWhileDisabled(true)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        footerButtons[#footerButtons + 1] = b
    end
    footerButton("Sell gray junk", "Sells every gray (poor quality) item.", function() ns.Bags.SellJunk() end)
    footerButton("Sell vendor items", "Sells everything on the Vendor tab. You'll be asked first.",
        function() StaticPopup_Show("CAPYBARASALMANAC_SELL") end)
    footerText = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footerText:SetJustifyH("LEFT")

    -- Size switch: WoW's own shrink/grow button (the world map's), next to
    -- the close button, so it's seen at a glance. Its arrows show what a
    -- click does; the tooltip says it in words.
    -- (This client draws WoW's red buttons from atlases, like the close
    -- button's; older clients from files. If neither art exists, a small
    -- text label, so the switch never goes invisible: in game, 2026-12-04,
    -- the old files were missing and the button didn't show.)
    local sizeBtn = CreateFrame("Button", nil, frame)
    local function hasAtlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end
    local function hasFile(path) return GetFileIDFromPath and GetFileIDFromPath(path) ~= nil end
    local art = (hasAtlas("RedButton-Condense") and hasAtlas("RedButton-Expand") and "atlas")
        or (hasFile("Interface\\Buttons\\UI-Panel-SmallerButton-Up") and "file") or "text"
    if art == "atlas" then
        sizeBtn:SetSize(24, 24)
        sizeBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
    elseif art == "file" then
        sizeBtn:SetSize(32, 32)
        sizeBtn:SetPoint("RIGHT", close, "LEFT", 8, 0)
    else
        sizeBtn:SetSize(56, 20)
        sizeBtn:SetPoint("RIGHT", close, "LEFT", 0, 0)
        sizeBtn.label = sizeBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        sizeBtn.label:SetPoint("CENTER")
    end
    sizeBtn.art = art
    -- Above the window's metal title art, like the close button (it was
    -- drawn under it: found, but invisible).
    sizeBtn:SetFrameLevel(math.max(close:GetFrameLevel(), frame:GetFrameLevel() + 2) + 1)
    if ns.dev then ns.db.diag = ns.db.diag or {} ns.db.diag.sizeArt = art end
    function sizeBtn:SetMode(compact)
        if art == "atlas" then
            local base = compact and "RedButton-Expand" or "RedButton-Condense"
            self:SetNormalAtlas(base)
            self:SetPushedAtlas(base .. "-Pressed")
            self:SetHighlightAtlas("RedButton-Highlight", "ADD")
        elseif art == "file" then
            local base = compact and "Interface\\Buttons\\UI-Panel-BiggerButton" or "Interface\\Buttons\\UI-Panel-SmallerButton"
            self:SetNormalTexture(base .. "-Up")
            self:SetPushedTexture(base .. "-Down")
            self:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
        else
            self.label:SetText(compact and "Full size" or "Compact")
        end
        self.compact = compact
    end
    sizeBtn:SetScript("OnClick", function() ns.SetWindowSize(sizeMode() == "compact" and "full" or "compact") end)
    sizeBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.compact and "Full size" or "Compact window", 1, 1, 1)
        GameTooltip:AddLine(self.compact and "The full-width page. Click again for the compact one."
            or "About the character panel's width. Click again for full size.", 0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    sizeBtn:SetScript("OnLeave", GameTooltip_Hide)
    ns.sizeButton = sizeBtn   -- (for tests)

    function ns.ApplyTheme()
        TH.Reset()
        if relayout then relayout() end
    end

    -- Puts everything in place for the current size.
    relayout = function()
        applySizeVars()
        local mode = sizeMode()
        local compact = mode ~= "full"
        local isDocked = mode == "docked"
        laidOutDocked = isDocked
        frame:SetSize(WIDTH, HEIGHT)
        for _, nb in pairs(navButtons) do nb:SetShown(not isDocked) end
        -- WoW's own window frame (metal border, solid stone background) in
        -- both sizes; the old dialog look only if this client lacks it.
        header:SetShown(not chrome and not isDocked)
        title:ClearAllPoints()
        if chrome then title:SetParent(chrome) title:SetDrawLayer("OVERLAY") end
        if chrome then title:SetPoint("TOP", 0, -5)
        elseif isDocked then title:SetPoint("TOPLEFT", 14, -12)
        else title:SetPoint("TOP", header, "TOP", 0, -14) end
        close:ClearAllPoints()
        if chrome then close:SetPoint("TOPRIGHT", 1, 0) else close:SetPoint("TOPRIGHT", -5, -5) end
        -- Beside a WoW window its own close button (and our tab) close it.
        close:SetShown(not isDocked)
        sizeBtn:SetShown(not isDocked)
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", 16, (isDocked or chrome) and -30 or -36)
        scroll:SetPoint("BOTTOMRIGHT", -16, isDocked and 24 or 46)
        content:SetWidth(CONTENT_W)
        for i, fb in ipairs(footerButtons) do fb:SetWidth(compact and 118 or 140) end
        if chrome then chrome:Show() chrome.bg:Show() frame:SetBackdrop(nil)
        else frame:SetBackdrop(TH.DIALOG) frame:SetBackdropColor(1, 1, 1, 1) frame:SetBackdropBorderColor(1, 1, 1, 1) end
        -- Docked: scale, layer and height follow the WoW window (placeDocked).
        if not isDocked then
            frame:SetScale(ns.db.settings.touch and 1.25 or 1)
            frame:SetFrameStrata("HIGH")
        end
        sizeBtn:SetMode(mode == "compact")
        -- (Kept above the title art when the window moves between layers.)
        sizeBtn:SetFrameLevel(math.max(close:GetFrameLevel(), chrome and chrome:GetFrameLevel() or 0, frame:GetFrameLevel() + 2) + 1)
    end
    relayout()
    ns.ApplyTheme()
    frame:SetScript("OnShow", function()
        -- (The gear research runs only while the window is open: opening it
        -- brings it up to date. Opening draws the page once.)
        ns:Fire("UI_SHOWN")
        if laidOutDocked and not docked then relayout() end   -- (no longer docked: the full window's look)
        if docked and ns.StartDockTicker then ns.StartDockTicker() end
        ns.RenderUI()
    end)
    frame:HookScript("OnHide", function()
        if ns.StopDockTicker then ns.StopDockTicker() end
        ns:Fire("UI_HIDDEN")
        if onWindowHide then onWindowHide() end   -- (docking: defined below)
    end)
    frame:HookScript("OnDragStart", function() if docked then docked = nil end end)
    -- Dragged away from the window it was docked beside: once dropped, the
    -- full window's look again (its close and size buttons, its page tabs).
    -- It kept the docked look (in game, 2026-12-05: "can't resize or close it").
    -- (Its top-left corner stays where you dropped it: the docked page had
    -- the WoW window's scale, the full window has its own.)
    frame:HookScript("OnDragStop", function()
        if not (laidOutDocked and not docked) then return end
        local l, t, sc = frame:GetLeft(), frame:GetTop(), frame:GetEffectiveScale()
        relayout()
        if l and t and sc then
            local k = sc / frame:GetEffectiveScale()
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, t * k)
        end
    end)
    frame:Hide()
end

StaticPopupDialogs["CAPYBARASALMANAC_SELL"] = {
    text = "Sell everything on the Vendor tab? You can buy back the last 12 items from the vendor.",
    button1 = YES, button2 = NO,
    OnAccept = function() ns.Bags.SellAdvised() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Open the window on a page (used by the level-up card).
-- The full window on a page (and tab), even when it's docked beside a window.
function ns.OpenFull(page, tab)
    if not frame then build() end
    if tab then sectionState[page] = tab end
    current = page
    if docked and ns.Undock then ns.Undock() return end   -- (that draws the page)
    showAndDraw()
end

function ns:OpenPage(page)
    if not frame then build() end
    current = page or current
    showAndDraw()
end

-- Point a page at one of its tabs (used to follow WoW's windows).
function ns.SetPageSection(page, tab)
    if sectionState[page] ~= tab then sectionState[page] = tab end
end

-- Is the Almanac window (or its docked panel) showing?
function ns.UIShown() return frame ~= nil and frame:IsShown() end

-- /ca, the minimap button and the key binding open on the Overview page
-- (pages beside WoW's windows still open on their own page).
function ns:ToggleUI()
    if not frame then build() end
    if docked then current = "Overview" ns.Undock() return end
    if not frame:IsShown() then
        current = "Overview"
        frame:Show()   -- (its OnShow draws the page)
    else
        frame:Hide()
    end
end

----------------------------------------------------------------------
-- Docking: open beside WoW's own windows, on the matching page, and close
-- with them. Opening /ca yourself undocks it back to its own spot.
----------------------------------------------------------------------
local DOCK = {
    -- frame name, page, tab (or a function returning one)
    { "CharacterFrame", "Gear" },
    { "ContainerFrameCombinedBags", "Bags" },
    { "ContainerFrame1", "Bags" },
    { "MerchantFrame", "Bags", "VENDOR" },
    { "ProfessionsFrame", "Professions", function()
        local T = C_TradeSkillUI
        local ok, base = pcall(function() return T and T.GetBaseProfessionInfo and T.GetBaseProfessionInfo() end)
        local n = ok and base and base.professionName
        if n == "" then n = nil end
        if not n and T and T.GetChildProfessionInfo then
            local ok2, child = pcall(T.GetChildProfessionInfo)
            n = ok2 and child and (child.parentProfessionName ~= "" and child.parentProfessionName or child.professionName) or nil
            if n == "" then n = nil end
        end
        return n
    end },
    { "TradeSkillFrame", "Professions", function() return GetTradeSkillLine and GetTradeSkillLine() or nil end },
    { "ClassTalentFrame", "Talents", "Next" },
    { "PlayerTalentFrame", "Talents", "Next" },
    { "TalentFrame", "Talents", "Next" },
    { "QuestLogFrame", "Quests", "Active" },
    -- The world map and its quest log (in game, 2026-12-05: "our quest tab
    -- should show up when you open the map/log").
    { "WorldMapFrame", "Quests", "Active" },
}
-- The world map filling the screen: no side to dock on. Its tab still
-- shows; the page opens over the map's right edge only when you tap it.
local function isFullMap(host)
    if host ~= _G.WorldMapFrame then return false end
    if host.IsMaximized then
        local ok, maxed = pcall(host.IsMaximized, host)
        return ok and maxed and true or false
    end
    -- (No IsMaximized: as wide as the screen counts.)
    local sw = UIParent:GetWidth() or 0
    return sw > 0 and (host:GetWidth() or 0) * host:GetEffectiveScale() >= sw * UIParent:GetEffectiveScale() * 0.9
end
local dockClosed = {}   -- WoW windows you closed Capybaras' Almanac beside (until they close)
local savedPoint

-- The tabs hanging down a window's side (Forever's Character window and the
-- Professions window have them on the right), top to bottom.
local function sideTabs(host, right)
    local edge = right and host:GetRight() or host:GetLeft()
    local out = {}
    if not edge then return out end
    local seen = {}
    local function scan(f, depth)
        for _, c in ipairs({ f:GetChildren() }) do
            if c ~= frame and c:IsShown() and not seen[c] then
                local l, r, w, h = c:GetLeft(), c:GetRight(), c:GetWidth(), c:GetHeight()
                if l and r and w > 18 and w < 90 and h > 18 and h < 90 then
                    if (right and l >= edge - 8 and l <= edge + 12) or (not right and r <= edge + 8 and r >= edge - 12) then
                        seen[c] = true
                        out[#out + 1] = c
                    end
                end
                if depth < 2 then scan(c, depth + 1) end
            end
        end
    end
    pcall(scan, host, 1)
    table.sort(out, function(x, y) return (x:GetTop() or 0) > (y:GetTop() or 0) end)
    return out
end

-- How far a window's side tabs reach past its edge.
local tabs = {}   -- WoW window -> the Almanac tab on it
function ns.DockTabFor(host) return tabs[host] end   -- (for tests)
local function sideExtent(host, right)
    local edge = right and host:GetRight() or host:GetLeft()
    local far = edge or 0
    for _, c in ipairs(sideTabs(host, right)) do
        if right then far = math.max(far, c:GetRight() or far) else far = math.min(far, c:GetLeft() or far) end
    end
    return math.abs(far - (edge or far))
end

local function placeDocked(host)
    -- Like a panel the window slides out: same scale, layer, top and
    -- height, attached to its edge.
    frame:SetScale(host:GetEffectiveScale() / UIParent:GetEffectiveScale() * (ns.db.settings.touch and 1.25 or 1))
    frame:SetFrameStrata(host:GetFrameStrata())
    frame:SetFrameLevel(host:GetFrameLevel() + 20)
    local h = host:GetHeight()
    -- Windows down by the action bars (your bags) are short: the page lines
    -- up with their bottom and grows upward to a readable height.
    local low = (host:GetBottom() or 500) < 200
    local isBags = (host:GetName() or ""):find("^ContainerFrame") ~= nil
    -- Beside your bags: exactly the bags' height (a short list of what to do),
    -- not a tall panel sticking up into the middle of the screen.
    -- Nothing to do beside them: just a short note, not a big empty panel.
    local idle = false
    if isBags then
        local ok, list = ns.Try("Disposition.EvaluateBags", ns.Disposition.EvaluateBags)
        idle = true
        for _, a in ipairs(ok and list or {}) do if a.action ~= "KEEP" then idle = false break end end
    end
    if isBags and idle then frame:SetHeight(150)
    elseif isBags then frame:SetHeight(math.max(h or 0, 360))
    elseif low then frame:SetHeight(math.max(h or 0, 520))
    elseif h and h > 300 then frame:SetHeight(h) end
    frame:ClearAllPoints()
    -- (Beside the windowed map: the map's side tabs are its tabs.)
    mapDock = host == _G.WorldMapFrame and not isFullMap(host)
    if isFullMap(host) then
        frame:SetHeight(math.min(h or 600, 620))
        frame:SetPoint("TOPRIGHT", host, "TOPRIGHT", -16, -70)
        return
    end
    -- Separate bag windows stack beside the backpack: dock past all of them.
    local name = host:GetName() or ""
    if name:find("^ContainerFrame") then
        for i = 1, (NUM_CONTAINER_FRAMES or 13) do
            local b = _G["ContainerFrame" .. i]
            if b and b ~= host and b:IsShown() and b:GetLeft() and host:GetLeft() and b:GetLeft() < host:GetLeft() then host = b end
        end
    end
    -- Right side (where its tab is) when there's room and no other window
    -- there; otherwise the left; WoW's other open windows count as taken.
    local function freeSide(right)
        local hl, hr = host:GetLeft(), host:GetRight()
        if not (hl and hr) then return right end
        local sc = host:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local w = frame:GetWidth() * frame:GetScale() / (host:GetEffectiveScale() / UIParent:GetEffectiveScale()) + sideExtent(host, right)
        local l, r = right and hr or (hl - w), right and (hr + w) or hl
        if l * sc < 0 or r * sc > UIParent:GetWidth() then return false end
        local others = {}
        for _, key in ipairs({ "left", "center", "right", "doublewide" }) do others[#others + 1] = GetUIPanel and GetUIPanel(key) end
        -- Your bag windows count too.
        others[#others + 1] = _G.ContainerFrameCombinedBags
        for i = 1, (NUM_CONTAINER_FRAMES or 13) do others[#others + 1] = _G["ContainerFrame" .. i] end
        for _, other in pairs(others) do
            if other and other ~= host and other:IsShown() and other:GetLeft() then
                local os = other:GetEffectiveScale() / host:GetEffectiveScale()
                if other:GetRight() * os > l and other:GetLeft() * os < r then return false end
            end
        end
        return true
    end
    local onRight = freeSide(true) or not freeSide(false)
    local gap = sideExtent(host, onRight)
    -- The window frame's border is drawn a few units inside its edge.
    if gap > 10 then gap = gap - 5 end
    local v = low and "BOTTOM" or "TOP"
    -- Low windows: start just above the action bars so the page never covers them.
    local lift = 0
    if low then
        -- The tallest row of action buttons that's showing.
        local hb, top = host:GetBottom(), nil
        for _, n in ipairs({ "ActionButton1", "MultiBarBottomLeftButton1", "MultiBarBottomRightButton1" }) do
            local b = _G[n]
            if b and b:IsVisible() and b:GetTop() then
                local t = b:GetTop() * b:GetEffectiveScale() / host:GetEffectiveScale()
                if not top or t > top then top = t end
            end
        end
        if top and hb then
            lift = math.max(0, top - hb + 4)
            frame:SetHeight((isBags and idle) and 150 or math.max((isBags and math.max(h or 0, 360) or math.max(h or 0, 520)) - lift, 300))
        end
        -- Stop below your target and focus frames if they're in the way.
        local pageTop = (hb or 0) + lift + frame:GetHeight() * frame:GetScale() / (host:GetEffectiveScale() / UIParent:GetEffectiveScale())
        for _, n in ipairs({ "TargetFrame", "FocusFrame" }) do
            local t = _G[n]
            if t and t:IsVisible() and t:GetBottom() then
                local tb = t:GetBottom() * t:GetEffectiveScale() / host:GetEffectiveScale()
                local room = tb - 6 - ((hb or 0) + lift)
                if tb < pageTop and room >= 300 then
                    frame:SetHeight(room * (host:GetEffectiveScale() / UIParent:GetEffectiveScale()) / frame:GetScale())
                    pageTop = tb - 6
                end
            end
        end
    end
    -- On the left, clear of the window's corner portrait.
    if onRight then frame:SetPoint(v .. "LEFT", host, v .. "RIGHT", gap, lift)
    else frame:SetPoint(v .. "RIGHT", host, v .. "LEFT", -(gap + 10), lift) end
end

function ns.Undock()
    docked = nil
    mapDock = false
    if not frame then return end
    if relayout then relayout() end
    frame:ClearAllPoints()
    if savedPoint then frame:SetPoint(unpack(savedPoint)) else frame:SetPoint("CENTER") end
    showAndDraw()
end

-- A small tab on the edge of each WoW window; clicking it slides the
-- matching Capybaras' Almanac page out beside the window. Whether it's open
-- is remembered per window (ns.db.ui.dockOpen).
local openDock
-- The window's own bottom tabs (Character, Reputation, Currency...), in order.
local function hostTabs(host)
    local list = {}
    if type(host.Tabs) == "table" then
        for _, tb in ipairs(host.Tabs) do list[#list + 1] = tb end
    else
        local n = host:GetName()
        for i = 1, 12 do
            local tb = n and _G[n .. "Tab" .. i]
            if not tb then break end
            list[#list + 1] = tb
        end
    end
    -- Only tabs along the bottom edge, shown right now.
    local out = {}
    local bottom = host:GetBottom()
    for _, tb in ipairs(list) do
        local top = tb:IsShown() and tb:GetTop()
        if top and bottom and top <= bottom + 12 then out[#out + 1] = tb end
    end
    return out
end

-- WoW's own tab button, so it looks like one of the window's tabs.
local function nativeTab()
    for _, template in ipairs({ "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate", "CharacterFrameTabTemplate" }) do
        local ok, b = pcall(CreateFrame, "Button", nil, UIParent, template)
        if ok and b then return b end
    end
end

-- A side tab like the window's own (Forever's Character and Professions
-- windows have their tabs down the right side), with a book icon.
local function sideTab(like)
    -- A copy of the window's own last side tab (same size and textures), with
    -- a book for its icon, so it looks like one of WoW's tabs.
    local b = CreateFrame("Button", nil, UIParent)
    local w, h = like:GetWidth(), like:GetHeight()
    b:SetSize(w, h)
    local bl, bt = like:GetLeft(), like:GetTop()
    local copied, regions = 0, {}
    for _, r in ipairs({ like:GetRegions() }) do
        if r:IsObjectType("Texture") then
            local layer, sub = r:GetDrawLayer()
            local path = r.GetTextureFilePath and r:GetTextureFilePath() or r:GetTexture()
            local atlas = r.GetAtlas and r:GetAtlas()
            local isIcon = r == like.Icon or r == like.icon or (type(path) == "string" and path:lower():find("icons"))
            regions[#regions + 1] = string.format("%s %s %s %dx%d %s", tostring(layer), tostring(atlas), tostring(path),
                math.floor((r:GetWidth() or 0) + 0.5), math.floor((r:GetHeight() or 0) + 0.5), r:IsShown() and "shown" or "hidden")
            -- Remember where each piece of WoW's tab sits (as shares of the
            -- tab), so the main window's tabs are laid out exactly the same.
            do
                local rl, rt = r:GetLeft(), r:GetTop()
                local key = (r == like.Icon or r == like.icon or isIcon) and "icon"
                    or (type(atlas) == "string" and ((atlas:find("mask") and "mask") or (atlas:find("selected") and "selected")
                        or (atlas:find("hover") and "hover") or (atlas == "common-sidetab" and "bg")))
                if key and rl and bl and w > 0 and h > 0 and ns.db then
                    ns.db.ui = ns.db.ui or {}
                    ns.db.ui.tabGeom = ns.db.ui.tabGeom or {}
                    ns.db.ui.tabGeom[key] = { x = (rl - bl) / w, y = (bt - rt) / h, w = r:GetWidth() / w, h = r:GetHeight() / h }
                end
            end
            -- Not the "selected" frame: WoW's own tab stays the selected one.
            local selected = type(atlas) == "string" and atlas:find("selected")
            -- The icon's rounding mask: used to clip our icon, not drawn.
            local isMask = (r.IsObjectType and r:IsObjectType("MaskTexture")) or (type(atlas) == "string" and atlas:find("mask"))
            if isMask then
                local l, top = r:GetLeft(), r:GetTop()
                if b.CreateMaskTexture then
                    local m = b:CreateMaskTexture()
                    if atlas then m:SetAtlas(atlas) else m:SetTexture(r:GetTexture(), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") end
                    if l and bl then
                        m:SetSize(r:GetWidth(), r:GetHeight())
                        m:SetPoint("TOPLEFT", b, "TOPLEFT", l - bl, top - bt)
                    else
                        m:SetAllPoints()
                    end
                    b.iconMask = m
                end
            elseif not selected and (r:IsShown() or layer == "HIGHLIGHT") then
                local t = b:CreateTexture(nil, layer, nil, sub)
                if isIcon then
                    t:SetTexture("Interface\\AddOns\\CapybarasAlmanac\\icon")
                    -- Item icons carry a dark border; trim it so the book fills
                    -- the tab edge to edge like WoW's own tab art.
                    t:SetTexCoord(0.04, 0.96, 0.04, 0.96)
                    b.icon = t
                elseif atlas then
                    t:SetAtlas(atlas)
                else
                    t:SetTexture(r:GetTexture())
                    t:SetTexCoord(r:GetTexCoord())
                end
                t:SetVertexColor(r:GetVertexColor())
                t:SetAlpha(r:GetAlpha())
                t:SetBlendMode(r:GetBlendMode())
                local l, top = r:GetLeft(), r:GetTop()
                if l and bl then
                    t:SetSize(r:GetWidth(), r:GetHeight())
                    t:SetPoint("TOPLEFT", b, "TOPLEFT", l - bl, top - bt)
                else
                    t:SetAllPoints()
                end
                copied = copied + 1
            end
        end
    end
    -- Learned WoW's tab layout: lay out the main window's tabs the same.
    if ns.FitTabIcons then ns.FitTabIcons() end
    if ns.dev then   -- (for checking the look; developer builds only)
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.sideTabLook = { like = like:GetName() or "?", copied = copied, regions = regions }
    end
    -- Nothing to copy: the classic spellbook-style tab.
    if copied == 0 then
        b.tab = b:CreateTexture(nil, "BACKGROUND")
        b.tab:SetSize(w * 2, h * 2)
        b.tab:SetPoint("TOPLEFT", -3 * w / 32, 11 * h / 32)
        if not GetFileIDFromPath or GetFileIDFromPath(SIDE_TAB) then b.tab:SetTexture(SIDE_TAB) end
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 4, -4)
        b.icon:SetPoint("BOTTOMRIGHT", -4, 4)
        b.icon:SetTexture("Interface\\AddOns\\CapybarasAlmanac\\icon")
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        hl:SetBlendMode("ADD")
    end
    if b.icon and b.iconMask and b.icon.AddMaskTexture then b.icon:AddMaskTexture(b.iconMask) end
    if not b.icon then
        -- Copied the frame but found no icon: put the book inside it.
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", w * 0.16, -h * 0.16)
        b.icon:SetPoint("BOTTOMRIGHT", -w * 0.16, h * 0.16)
        b.icon:SetTexture("Interface\\AddOns\\CapybarasAlmanac\\icon")
    end
    b.side = true
    return b
end

-- The bag button's gold count: items to sell, auction or disenchant.
local function updateBagCount()
    for host, t in pairs(tabs) do
        if t.bagButton and t.count then
            local ok, list = ns.Try("Disposition.EvaluateBags", ns.Disposition.EvaluateBags)
            local n = 0
            for _, a in ipairs(ok and list or {}) do if a.action ~= "KEEP" then n = n + 1 end end
            t.count:SetText(n > 0 and n or "")
        end
    end
end
ns:Listen("BAGS_CHANGED", function() ns:Debounce("bagcount", 1, updateBagCount) end)

local function setTabSelected(t, on)
    if t.side then return end   -- WoW's own tab stays the selected one; this only adds a page beside
    if not t.native then return end
    if on and PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, t)
    elseif not on and PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, t) end
end

local function dockTab(host, page, tab)
    local name = host:GetName() or tostring(host)
    local t = tabs[host]
    if not t then
        -- Parented to the screen, not the window: some of WoW's windows clip
        -- anything drawn outside their edges.
        local side = sideTabs(host, true)
        local isBags = name:find("^ContainerFrame") ~= nil
        if isBags or host == _G.WorldMapFrame then
            -- Beside your bags: a small capybara button (like a bag slot) on top
            -- of the bag window, with a gold count when there's something to do.
            -- The map and quest log get the same button (no count): a side tab
            -- there pushed the page a tab's width further out (in game,
            -- 2026-12-05: "cappy on top so we can reduce how much screen").
            t = CreateFrame("Button", nil, UIParent)
            local sz = ns.db.settings.touch and 36 or 28
            t:SetSize(sz, sz)
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetAllPoints()
            t.icon:SetTexture("Interface\\AddOns\\CapybarasAlmanac\\icon")
            t:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            if isBags then
                t.count = t:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                t.count:SetPoint("BOTTOMRIGHT", 2, -2)
                t.count:SetTextColor(1, 0.82, 0)
                t.bagButton = true
            else
                t.topButton = true
            end
        else
            t = (side[1] and sideTab(side[#side])) or nativeTab()
        end
        if t and (t.side or t.bagButton or t.topButton) then
            -- nothing more: the icon says it
        elseif t then
            t.native = true
            t:SetText("Almanac")
            if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 0) end
        else
            t = CreateFrame("Button", nil, UIParent, "BackdropTemplate")
            t:SetBackdrop(ROUNDED)
            TH.SkinTooltip(t, 0.9)
            t.label = t:CreateFontString(nil, "OVERLAY")
            t.label:SetFontObject(GameFontNormalSmall)
            t.label:SetPoint("CENTER")
            t.label:SetText("Almanac")
            t:SetSize(math.ceil(t.label:GetStringWidth()) + 24, 26)
        end
        t:SetClampedToScreen(true)
        t:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Capybaras' Almanac", 1, 1, 1)
            GameTooltip:AddLine(self.bagButton and "Open the Bags page: what to sell, auction, disenchant or keep"
                or (docked == host and "Click to close" or ("Advice for this window: " .. page)), 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", GameTooltip_Hide)
        t:SetScript("OnClick", function(self)
            -- The capybara on your bags opens the main window on the Bags page
            -- (or closes it if that's what's showing).
            if self.bagButton then
                if frame and frame:IsShown() and not docked and current == "Bags" then frame:Hide()
                else ns.OpenFull("Bags") end
                return
            end
            ns.db.ui = ns.db.ui or {}
            ns.db.ui.dockOpen = ns.db.ui.dockOpen or {}
            if docked == host and frame and frame:IsShown() then
                ns.db.ui.dockOpen[name] = false
                frame:Hide()
                setTabSelected(self, false)
            else
                ns.db.ui.dockOpen[name] = true
                dockClosed[host] = nil
                openDock(host, page, tab)
            end
            if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        end)
        tabs[host] = t
        if t.bagButton then C_Timer.After(0.2, updateBagCount) end
    end
    -- Same scale and layer as the window, just above it.
    t:SetScale(host:GetEffectiveScale() / UIParent:GetEffectiveScale())
    t:SetFrameStrata(host:GetFrameStrata())
    t:SetFrameLevel(host:GetFrameLevel() + 30)
    t:ClearAllPoints()
    -- Below the window's own side tabs, or right after its last bottom tab;
    -- windows without either get it under their bottom-left corner.
    local own = t.side and sideTabs(host, true) or hostTabs(host)
    local last = own[#own]
    if t.topButton then
        -- On top of the map, at its right end. The full-screen map has no room
        -- above it: beside its own buttons, inside.
        local mm = host.BorderFrame and host.BorderFrame.MaximizeMinimizeFrame
        if isFullMap(host) and mm and mm:IsShown() then
            t:SetPoint("RIGHT", mm, "LEFT", -4, 0)
        elseif isFullMap(host) then
            t:SetPoint("TOPRIGHT", host, "TOPRIGHT", -60, -4)
        else
            t:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -10, 2)
        end
    elseif t.side and last then
        local prev = own[#own - 1]
        local gap = (prev and prev:GetBottom() and last:GetTop()) and (prev:GetBottom() - last:GetTop()) or 4
        t:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -gap)
    elseif t.side then
        t:SetPoint("TOPLEFT", host, "TOPRIGHT", 0, -60)
    elseif last then
        local prev = own[#own - 1]
        local gap = (prev and last:GetLeft() and prev:GetRight()) and (last:GetLeft() - prev:GetRight()) or 0
        t:SetPoint("TOPLEFT", last, "TOPRIGHT", gap, 0)
    elseif t.bagButton then
        t:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -10, 2)
    elseif (host:GetBottom() or 500) < math.max(120, ((MainMenuBar and MainMenuBar:IsShown() and MainMenuBar:GetTop()) or 0) + 36) then
        -- Down by the action bars (your bags): on top instead, where nothing covers it.
        t:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -12, -2)
    else
        t:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 12, t.native and 2 or 3)
    end
    setTabSelected(t, docked == host and frame and frame:IsShown())
    t:SetShown(ns.db.settings.dock ~= false)
    -- The windowed map has its side tabs (ns.UpdateMapTabs); the capybara on
    -- top is for the full-screen map.
    if host == _G.WorldMapFrame then
        if not isFullMap(host) then t:Hide() end
        if ns.UpdateMapTabs then ns.UpdateMapTabs(true) end   -- (the map opened: fresh counts)
    end
    -- Where it ended up, for checking from the saved file (developer builds only).
    if not ns.dev then return name end
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.dock = ns.db.diag.dock or {}
    ns.db.diag.dock.tabs = ns.db.diag.dock.tabs or {}
    local function n(v) return v and math.floor(v + 0.5) end
    ns.db.diag.dock.tabs[name] = {
        t = date("%H:%M:%S"), native = t.native or false, side = t.side or false, hostTabs = #own, visible = t:IsVisible(),
        sideTabs = (function()
            local out = {}
            for i, c in ipairs(sideTabs(host, true)) do
                if i > 8 then break end
                out[#out + 1] = string.format("%s L%d R%d T%d B%d", tostring(c:GetName() or c:GetObjectType()),
                    n(c:GetLeft()) or -1, n(c:GetRight()) or -1, n(c:GetTop()) or -1, n(c:GetBottom()) or -1)
            end
            return out
        end)(),
        left = n(t:GetLeft()), top = n(t:GetTop()), w = n(t:GetWidth()), h = n(t:GetHeight()),
        hostLeft = n(host:GetLeft()), hostRight = n(host:GetRight()), hostTop = n(host:GetTop()), hostBottom = n(host:GetBottom()),
    }
    return name
end

local function dockTo(host, page, tab)
    if ns.dev then
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.dock = ns.db.diag.dock or {}
        ns.db.diag.dock.last = { host = host:GetName(), page = page, t = date("%H:%M:%S"), setting = tostring(ns.db.settings.dock) }
    end
    if ns.db.settings.dock == false then return end
    local name = dockTab(host, page, tab)
    if ns.dev then
        local tb = tabs[host]
        ns.db.diag.dock.last.tabShown = tb and tb:IsShown() or false
        ns.db.diag.dock.last.tabVisible = tb and tb:IsVisible() or false
    end
    -- Only opens by itself if you left it open beside this window last time.
    -- Beside your bags it never opens by itself: the badges on your items say
    -- it at a glance (tap one for the full Bags page), and at a vendor it
    -- opens beside the vendor window instead. The capybara button opens it.
    if name:find("^ContainerFrame") then return end
    -- (Settings, "Tab only": it never opens by itself, only when you tap its tab.)
    if ns.db.settings.dockAutoOpen == false then return end
    -- (Over the full-screen map only when you tap its tab.)
    if isFullMap(host) then return end
    local remembered = ns.db.ui and ns.db.ui.dockOpen and ns.db.ui.dockOpen[name]
    -- The map: open the first time too (so you see it's there); after
    -- that, as you left it.
    if remembered == nil and host == _G.WorldMapFrame then remembered = true end
    if remembered then openDock(host, page, tab) end
end

-- The windowed map's side tabs, like modern WoW's side tabs: the Quests
-- page's tabs (Turn in, In progress, Zones, Dungeons...). Tapping one slides
-- the Quests page out beside the map on that tab; the tabs then sit on its
-- outer edge. Tapping the one showing puts it away. WoW's own quest list
-- is never covered. (2026-12-06: "maybe we should have them on the side";
-- "our map/quest shouldn't cover the default blizzard".)
local MAP_TABS = {
    -- (The capybara on top folds the strip away and back: 2026-12-06, "map /
    -- quest doesn't have a collapse option for the cappy menu". Remembered.)
    { key = "cappy", label = "Capybaras' Almanac: show or hide these tabs", icon = "Interface\\AddOns\\CapybarasAlmanac\\icon", toggle = true },
    { key = "Turn in", label = "Turn in", icon = "Interface\\Icons\\INV_Scroll_03", count = "complete", onlyWith = true },
    { key = "Active", label = "Active", icon = ICONS.Quest, count = "active" },
    { key = "Zones", label = "Zones", icon = ICONS.Zone },
    { key = "Dungeons", label = "Dungeons", icon = ICONS.Dungeon },
    { key = "Worth", label = "Rewards", icon = "Interface\\Icons\\INV_Misc_Bag_10" },
    { key = "Library", label = "Library", icon = BOOK_ICON },
    { key = "Flights", label = "Flights", icon = "Interface\\Icons\\Ability_Mount_Wyvern_01" },
}
local mapTabs = {}
function ns.MapTabs() return mapTabs end   -- (for tests)
local function besideMap()
    local host = _G.WorldMapFrame
    return host and docked == host and mapDock and frame and frame:IsShown()
end
local function mapTabClick(key)
    local host = _G.WorldMapFrame
    if not host then return end
    ns.db.ui = ns.db.ui or {}
    ns.db.ui.dockOpen = ns.db.ui.dockOpen or {}
    if key == "cappy" then
        -- Fold the tabs away (and put the page away with them), or back.
        ns.db.ui.mapTabsCollapsed = not ns.db.ui.mapTabsCollapsed or nil
        if ns.db.ui.mapTabsCollapsed and besideMap() then frame:Hide() end
    elseif besideMap() and current == "Quests" and sectionState.Quests == key then
        frame:Hide()   -- (the one showing: put it away; remembered as closed)
    elseif besideMap() then
        current = "Quests"
        sectionState.Quests = key
        scroll:SetVerticalScroll(0)
        ns.RenderUI()
    else
        ns.db.ui.dockOpen.WorldMapFrame = true
        dockClosed[host] = nil
        openDock(host, "Quests", key)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
    ns.UpdateMapTabs()
end
-- The tabs' counts, read from the quest log only when it changes or the map
-- opens (recount), not on every page redraw. (Review, 2026-12-06.)
local mapCounts
function ns.UpdateMapTabs(recount)
    local host = _G.WorldMapFrame
    local show = host and host:IsShown() and not isFullMap(host) and ns.db and ns.db.settings.dock ~= false
    if not show then
        for _, b in pairs(mapTabs) do b:Hide() end
        return
    end
    if recount or not mapCounts then
        local okT, tri = ns.Try("Quests.Triage", ns.Quests.Triage)
        tri = okT and tri or { complete = {}, active = {} }
        mapCounts = { complete = #(tri.complete or {}), active = #(tri.active or {}) }
    end
    local open = besideMap()
    local selected = (open and current == "Quests") and sectionState.Quests or nil
    -- On the outer edge: the page's when it's open on the map's right, else the map's.
    local edge = host
    if open then
        local fl, hr = frame:GetLeft(), host:GetRight()
        local k = frame:GetEffectiveScale() / host:GetEffectiveScale()
        if fl and hr and fl * k >= hr - 20 then edge = frame end
    end
    local scale = host:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local step = MODERN_TAB and 50 or 42
    local i = 0
    for _, def in ipairs(MAP_TABS) do
        local b = mapTabs[def.key]
        if not b then
            -- (The faction's flying mount for Flight paths.)
            local icon = def.icon
            if def.key == "Flights" and UnitFactionGroup("player") == "Alliance" then icon = "Interface\\Icons\\Ability_Mount_Gryphon_01" end
            -- Parented to the screen: the map clips what's drawn past its edge.
            b = makeSideTab(UIParent, def.label, icon)
            b:SetScript("OnClick", function() if not wasDrag() then mapTabClick(def.key) end end)
            b:SetClampedToScreen(true)
            mapTabs[def.key] = b
        end
        local n = def.count and (mapCounts[def.count] or 0) or 0
        local collapsed = ns.db.ui and ns.db.ui.mapTabsCollapsed
        local visible = not (def.onlyWith and n == 0) and (def.toggle or not collapsed)
        b:SetShown(visible)
        if visible then
            i = i + 1
            b:SetScale(scale)
            b:SetFrameStrata(host:GetFrameStrata())
            b:SetFrameLevel(math.max(host:GetFrameLevel(), frame and frame:GetFrameLevel() or 0) + 30)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", edge, "TOPRIGHT", MODERN_TAB and -1 or -4, -44 - (i - 1) * step)
            b:SetCount(n > 0 and n or nil)
            b:SetActive(def.key == selected)
        end
    end
end
-- (Quests turned in or picked up: the counts on the tabs.)
ns:Listen("QUESTS_CHANGED", function() if mapTabs.Active then ns.UpdateMapTabs(true) end end)

local lastShot
local pausedFor, pausing   -- a WoW window the page stepped aside for
openDock = function(host, page, tab)
    if InCombatLockdown() or ns.db.settings.dock == false or dockClosed[host] then return end
    if not frame then build() end
    -- Opened on its own already: leave it where it is, unless it's sitting
    -- under this window (then it's no use there: move it beside the window).
    if frame:IsShown() and not docked then
        local l, r, fl, fr = host:GetLeft(), host:GetRight(), frame:GetLeft(), frame:GetRight()
        local s = (frame:GetEffectiveScale() or 1) / (host:GetEffectiveScale() or 1)
        local under = l and fl and (fr * s > l and fl * s < r)
        if not under then return end
    end
    -- At the auction house there's no room beside your bags (and the AH has
    -- its own window): don't open the bag panel there.
    local ah = _G.AuctionHouseFrame or _G.AuctionFrame
    if ah and ah:IsShown() and (host:GetName() or ""):find("^ContainerFrame") then return end
    -- At a vendor, stay beside the vendor window when your bags open too
    -- (selling is what you're there for, and the bags sit on the other side).
    if docked and docked ~= host and docked == _G.MerchantFrame and docked:IsShown() and frame:IsShown()
        and host:GetName() and host:GetName():find("^ContainerFrame") then return end
    if not docked then
        local p = { frame:GetPoint(1) }
        if p[1] then savedPoint = p end
    end
    docked = host
    current = page
    mapDock = host == _G.WorldMapFrame and not isFullMap(host)
    if frame:IsShown() then ns.StartDockTicker() end   -- (already open: OnShow won't start it)
    if type(tab) == "function" then tab = tab() end
    if tab then sectionState[page] = tab end
    if relayout then relayout() end
    placeDocked(host)
    for h, tb in pairs(tabs) do setTabSelected(tb, h == host) end
    showAndDraw()
    -- For the author: a screenshot each time a page opens beside a window
    -- (/ca shots), so layout can be checked without pressing a key.
    if ns.dev and ns.db.settings.autoShots and Screenshot then
        local name = host:GetName() or "?"
        lastShot = lastShot or {}
        if not lastShot[name] or GetTime() - lastShot[name] > 10 then
            lastShot[name] = GetTime()
            C_Timer.After(0.8, function()
                if frame and frame:IsShown() and docked == host then
                    Screenshot()
                    ns.db.diag = ns.db.diag or {}
                    ns.db.diag.shots = ns.db.diag.shots or {}
                    table.insert(ns.db.diag.shots, 1, date("%H:%M:%S") .. " " .. name .. " " .. tostring(current) .. "/" .. tostring(sectionState[current]))
                    for i = #ns.db.diag.shots, 21, -1 do ns.db.diag.shots[i] = nil end
                end
            end)
        end
    end
end

local function onHostHide(host)
    dockClosed[host] = nil
    if tabs[host] then tabs[host]:Hide() end
    if host == _G.WorldMapFrame and ns.UpdateMapTabs then ns.UpdateMapTabs() end
    -- The window that pushed the page aside closed: bring it back.
    if pausedFor == host then
        pausedFor = nil
        if docked and docked:IsShown() and frame and not frame:IsShown() then
            if InCombatLockdown() then ns.dockBackAfterCombat = docked return end
            placeDocked(docked)
            showAndDraw()
        end
    end
    if docked ~= host then return end
    docked = nil
    mapDock = false
    -- Another docked window still open? Move there; otherwise close.
    for _, d in ipairs(DOCK) do
        local f = _G[d[1]]
        -- (Only if it actually docks there: beside your bags it doesn't open by
        -- itself, so then it closes instead of being left floating.)
        if f and f ~= host and f:IsShown() then
            dockTo(f, d[2], d[3])
            if docked then return end
        end
    end
    if frame then frame:Hide() if relayout then relayout() end end
end

local hooked = {}
-- Any WoW window opened over the page (Guild & Communities, Spellbook...):
-- step aside until it closes.
local function stepAsideFor(other)
    if not (other and other ~= docked and docked and frame and frame:IsShown() and other:IsShown()) then return end
    local l, r = other:GetLeft(), other:GetRight()
    local fl, fr = frame:GetLeft(), frame:GetRight()
    if not (l and fl) then return end
    local s = frame:GetEffectiveScale() / other:GetEffectiveScale()
    local hit = fr * s > l and fl * s < r
    if ns.dev then   -- (what was measured, for checking from the saved file)
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.stepAside = string.format("%s %s over %s: other %d-%d, page %d-%d -> %s", date("%H:%M:%S"),
            tostring(other:GetName()), tostring(docked:GetName()), l, r, fl * s, fr * s, hit and "step aside" or "clear")
    end
    if hit then
        pausedFor = other
        pausing = true
        frame:Hide()
        pausing = false
        if not other.fcStepHooked then
            other.fcStepHooked = true
            other:HookScript("OnHide", function(self)
                if pausedFor ~= self then return end
                pausedFor = nil
                if docked and docked:IsShown() and frame and not frame:IsShown() then
                    -- In a fight: come back when it ends (see PLAYER_REGEN_ENABLED).
                    if InCombatLockdown() then ns.dockBackAfterCombat = docked return end
                    placeDocked(docked)
                    showAndDraw()
                end
            end)
        end
    end
end
-- WoW sometimes places a window after our checks run (or without
-- ShowUIPanel): while docked, look twice a second for any WoW panel that
-- landed on the page. Only while docked and shown: it stops when the page
-- closes or undocks, and starts again when it opens beside a window.
local dockTicker
function ns.StopDockTicker()
    if dockTicker then dockTicker:Cancel() dockTicker = nil end
end
function ns.StartDockTicker()
    if dockTicker then return end
    dockTicker = C_Timer.NewTicker(0.5, function()
        if not (docked and frame and frame:IsShown() and GetUIPanel) then ns.StopDockTicker() return end
        for _, where in ipairs({ "left", "center", "right", "doublewide", "fullscreen" }) do
            local p = GetUIPanel(where)
            if p and p ~= docked and p ~= frame and p:IsShown() then pcall(stepAsideFor, p) end
            if not frame:IsShown() then return end
        end
    end)
end
if hooksecurefunc and ShowUIPanel then
    hooksecurefunc("ShowUIPanel", function(f)
        if f then
            C_Timer.After(0.05, function() pcall(stepAsideFor, f) end)
            C_Timer.After(0.4, function() pcall(stepAsideFor, f) end)
        end
    end)
end

local function hookHosts()
    for _, d in ipairs(DOCK) do
        local f = _G[d[1]]
        if f and not hooked[f] then
            hooked[f] = true
            if ns.dev then
                ns.db.diag = ns.db.diag or {}
                ns.db.diag.dock = ns.db.diag.dock or {}
                ns.db.diag.dock.hooked = ns.db.diag.dock.hooked or {}
                ns.db.diag.dock.hooked[d[1]] = date("%H:%M:%S")
            end
            f:HookScript("OnShow", function(self)
                C_Timer.After(0.4, function() pcall(stepAsideFor, self) end)
                C_Timer.After(0.05, function()
                if not self:IsShown() then return end
                -- WoW opened another window where the page is: step aside until it closes.
                if docked and docked ~= self and frame and frame:IsShown() then
                    local l, r = self:GetLeft(), self:GetRight()
                    local fl, fr = frame:GetLeft(), frame:GetRight()
                    local s = frame:GetEffectiveScale() / self:GetEffectiveScale()
                    if l and fl and fr * s > l and fl * s < r then
                        pausedFor = self
                        pausing = true
                        frame:Hide()
                        pausing = false
                    end
                end
                dockTo(self, d[2], d[3])
            end) end)
            f:HookScript("OnHide", function(self) onHostHide(self) end)
            -- The world map switching between windowed and full screen: the
            -- tab and the page follow (beside it, or over its right edge).
            if f == _G.WorldMapFrame then
                f:HookScript("OnSizeChanged", function(self)
                    ns:Debounce("map-dock", 0.1, function()
                        if not self:IsShown() then return end
                        if tabs[self] then dockTab(self, d[2], d[3]) end
                        if docked == self and frame and frame:IsShown() then placeDocked(self) end
                    end)
                end)
            end
            if f:IsShown() then dockTo(f, d[2], d[3]) end
        end
    end
end
ns:Listen("READY", function() C_Timer.After(1, hookHosts) end)
-- Professions and talents load on demand: hook them when they appear.
ns:On("ADDON_LOADED", function(_, name)
    if name and (name:find("Professions") or name:find("TradeSkill") or name:find("Talent") or name:find("WorldMap")) then C_Timer.After(0.1, hookHosts) end
end)
-- Closing Capybaras' Almanac beside a WoW window keeps it closed until that
-- window closes. (The window is built the first time it opens, not at
-- login; build() hooks this to its OnHide.)
onWindowHide = function()
    if pausing then return end   -- stepping aside for another window, not closed
    for _, tb in pairs(tabs) do setTabSelected(tb, false) end
    if docked then
        -- Closed by you (not because WoW's window closed): remember it for that window.
        local name = docked:GetName()
        if name then ns.db.ui = ns.db.ui or {} ns.db.ui.dockOpen = ns.db.ui.dockOpen or {} ns.db.ui.dockOpen[name] = false end
        dockClosed[docked] = true
        docked = nil
        mapDock = false
        if relayout then relayout() end
    end
    if ns.UpdateMapTabs then ns.UpdateMapTabs() end
end

-- Redraw the page on screen when something it shows changed (PAGE_NEEDS).
for _, msg in ipairs({ "GEAR_CHANGED", "SPEC_CHANGED", "LEVEL_CHANGED", "BAGS_CHANGED", "PROFESSIONS_CHANGED",
                       "RECIPES_CHANGED", "PRICES_CHANGED", "TRAINING_CHANGED", "KEEP_CHANGED", "SETTINGS_CHANGED",
                       "QUESTS_CHANGED" }) do
    ns:Listen(msg, function() ns.RefreshUI(msg) end)
end
ns:On("PLAYER_XP_UPDATE", function() ns.RefreshUI("XP") end)
-- (The quest log itself: QUESTS_CHANGED, fired only when its quests or their
-- completion change, not on every QUEST_LOG_UPDATE.)
for _, ev in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" }) do
    ns:On(ev, function() ns.RefreshUI("TALENTS") end)
end
-- (And once more when the trees are read again a moment later: Compat.)
ns:Listen("TALENTS_READ", function() ns.RefreshUI("TALENTS") end)

-- One render can ask for the same plan several times (Overview's sections,
-- the Next up card, tab counts). Within a render, each answer is worked out once.
do
    local memo
    local function wrap(tbl, name, label)
        local orig = tbl and tbl[name]
        if type(orig) ~= "function" then return end
        tbl[name] = function(...)
            if not memo then return orig(...) end
            local key = label  -- unique per module: Research.Plan and MoneyPlan.Plan differ
            for i = 1, select("#", ...) do key = key .. "|" .. tostring((select(i, ...))) end
            local hit = memo[key]
            if not hit then
                hit = { n = 0 }
                local started = ns.dev and ns.Now()
                local res = { orig(...) }
                if ns.dev then ns.Measure("calc " .. label, started) end   -- what a page's render is made of
                hit.res, hit.n = res, table.maxn(res)
                memo[key] = hit
            end
            return unpack(hit.res, 1, hit.n)
        end
    end
    ns:Listen("READY", function()
        wrap(ns.Disposition, "EvaluateBags", "Disposition.EvaluateBags")
        wrap(ns.Gear, "BagUpgrades", "Gear.BagUpgrades")
        wrap(ns.Spec, "Report", "Spec.Report")
        wrap(ns.Quests, "Triage", "Quests.Triage")
        wrap(ns.Research, "Plan", "Research.Plan")
        wrap(ns.MoneyPlan, "Plan", "MoneyPlan.Plan")
        wrap(ns.MoneyPlan, "Peek", "MoneyPlan.Peek")
        wrap(ns.Gold, "Reserve", "Gold.Reserve")
        wrap(ns.Gold, "Training", "Gold.Training")
        wrap(ns.Professions, "ToGet", "Professions.ToGet")
        wrap(ns.Professions, "Profitable", "Professions.Profitable")
        wrap(ns.Professions, "Path", "Professions.Path")
        wrap(ns.Professions, "Plan", "Professions.Plan")
        wrap(ns.Professions, "TrainerHint", "Professions.TrainerHint")
        wrap(ns.Professions, "TrainerAdvice", "Professions.TrainerAdvice")
        wrap(ns.Mats, "Source", "Mats.Source")
        wrap(ns.QuestDB, "PatternSources", "QuestDB.PatternSources")
        wrap(ns.QuestDB, "PatternFavor", "QuestDB.PatternFavor")
        wrap(ns.Quests, "WorthDoing", "Quests.WorthDoing")
        wrap(ns.QuestDB, "DungeonQuests", "QuestDB.DungeonQuests")
        wrap(ns.QuestDB, "LibraryBooks", "QuestDB.LibraryBooks")
        wrap(ns.Pins, "FlightPaths", "Pins.FlightPaths")
        wrap(ns.Training, "TrainNow", "Training.TrainNow")
        wrap(ns.Professions, "Verdict", "Professions.Verdict")
        wrap(ns.Professions, "TrainerTiers", "Professions.TrainerTiers")
        wrap(ns.ProfessionPanel, "SelectedText", "ProfessionPanel.SelectedText")
        wrap(ns.Crates, "Favor", "Crates.Favor")
        wrap(ns.Crates, "Plan", "Crates.Plan")
        wrap(ns.Mats, "Line", "Mats.Line")
        wrap(ns.Mats, "Summary", "Mats.Summary")
        wrap(ns.Gear, "Why", "Gear.Why")
        wrap(ns.Gear, "WeakSlots", "Gear.WeakSlots")
        wrap(ns.Research, "ForSlot", "Research.ForSlot")
        wrap(ns.Research, "Best", "Research.Best")
        wrap(ns.Research, "ComingSoon", "Research.ComingSoon")
        wrap(ns.Research, "MissingData", "Research.MissingData")
        wrap(ns.Pins, "Directions", "Pins.Directions")
        wrap(ns.Pins, "ForQuest", "Pins.ForQuest")
        wrap(ns.Pins, "ForDungeon", "Pins.ForDungeon")
        wrap(ns.Professions, "TrainableNow", "Professions.TrainableNow")
        wrap(ns.Mats, "Plan", "Mats.Plan")
    end)
    -- Drawing time too, per kind of widget (only counted while rendering, and
    -- only in developer builds).
    for _, n in ipairs(ns.dev and { "Row", "Detail", "DetailTable", "Meter", "Fold", "Note", "Choices" } or {}) do
        local f = P[n]
        if type(f) == "function" then
            P[n] = function(...)
                if not memo then return f(...) end
                local t = ns.Now()
                local a, b, c = f(...)
                ns.Measure("draw " .. n, t)
                return a, b, c
            end
        end
    end
    local render = ns.RenderUI
    ns.RenderUI = function(...)
        local outer = memo == nil
        if outer then memo = {} end
        local started = ns.dev and ns.Now()
        if ns.dev and outer then ns.sectionTimer = { name = "top", t = started } end
        local ok, err = pcall(render, ...)
        if ns.dev then ns.Measure("render " .. tostring(current), started) end
        local st = outer and ns.sectionTimer
        if st then ns.Measure("render " .. tostring(current) .. " > " .. st.name, st.t) ns.sectionTimer = nil end
        if outer then memo = nil end
        if not ok then ns:LogError("render", err) end
    end
end
ns:On("MERCHANT_SHOW", function() ns.RefreshUI("MERCHANT") end)
ns:On("MERCHANT_CLOSED", function() ns.RefreshUI("MERCHANT") end)

BINDING_HEADER_CAPYBARASALMANAC = "Capybaras' Almanac"
BINDING_NAME_CAPYBARASALMANAC_TOGGLE = "Toggle window"

function CapybarasAlmanac_Toggle() ns:ToggleUI() end

ns.CurrentPage = function() return current end

StaticPopupDialogs["CAPYBARASALMANAC_NOTE"] = {
    text = "Note about the %s page (saved when you /reload or log out):",
    button1 = "Save", button2 = CANCEL,
    hasEditBox = 1, editBoxWidth = 320, maxLetters = 500,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if eb then eb:SetText("") eb:SetFocus() end
    end,
    OnAccept = function(self)
        local eb = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if eb and ns:AddNote(eb:GetText()) then ns:Print("note saved. To send your notes, use Share notes in Settings > Data (or /ca share) and paste into Discord.") end
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        if ns:AddNote(self:GetText()) then ns:Print("note saved. To send your notes, use Share notes in Settings > Data (or /ca share) and paste into Discord.") end
        parent:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Your own savings goal: "<gold> <name>", e.g. "50 Epic staff".
local function setGoalFrom(text)
    local gold, name = (text or ""):match("^%s*(%d+)%s*(.-)%s*$")
    if not gold then ns:Print("type the gold first, then a name, e.g. 50 Epic staff.") return false end
    ns.char.goal = { name = (name ~= "" and name or "Savings goal"), amount = math.floor(tonumber(gold) * 10000) }
    ns.char.goalCelebrated = nil
    ns.RenderUI()
    return true
end
StaticPopupDialogs["CAPYBARASALMANAC_GOAL"] = {
    text = "Your savings goal: the gold, then a name (e.g. 50 Epic staff).",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = 1, editBoxWidth = 260, maxLetters = 60,
    OnShow = function(self)
        local eb = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if eb then eb:SetText("") eb:SetFocus() end
    end,
    OnAccept = function(self)
        local eb = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if eb then setGoalFrom(eb:GetText()) end
    end,
    EditBoxOnEnterPressed = function(self)
        setGoalFrom(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Touch mode: a bigger window that's easier to tap.
function ns.SetWindowSize(mode)
    ns.db.settings.windowSize = (mode == "compact") and "compact" or "full"
    if relayout then relayout() end
    if frame and frame:IsShown() then ns.RenderUI() end
end
ns:Command("compact", "switch between the full and compact window", function()
    ns.SetWindowSize(sizeMode() == "compact" and "full" or "compact")
end)

function ns:SetTouch(on)
    ns.db.settings.touch = on and true or false
    if frame then if relayout then relayout() else frame:SetScale(on and 1.25 or 1) end end
    ns:Print("touch mode " .. (on and "on" or "off") .. ".")
end
ns:Command("touch", "toggle touch mode (bigger window, easier to tap)", function() ns:SetTouch(not ns.db.settings.touch) end)

ns:Command("shots", "take a screenshot whenever a page opens beside a WoW window (for checking layout)", function()
    ns.db.settings.autoShots = not ns.db.settings.autoShots
    ns:Print(ns.db.settings.autoShots and "screenshots on: one each time a page opens beside a window. /ca shots again to stop."
        or "screenshots off.")
end)

-- "Interface action failed because of an AddOn": record what was blocked.
local blockedLog = CreateFrame("Frame")
blockedLog:RegisterEvent("ADDON_ACTION_BLOCKED")
blockedLog:RegisterEvent("ADDON_ACTION_FORBIDDEN")
blockedLog:SetScript("OnEvent", function(_, event, addon, fn)
    -- Every addon's, so "Interface action failed" can be traced even when
    -- WoW blames another addon.
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.blocked = ns.db.diag.blocked or {}
    table.insert(ns.db.diag.blocked, 1, string.format("%s %s %s %s in combat=%s %s", date("%H:%M:%S"), event, tostring(addon), tostring(fn),
        tostring(InCombatLockdown()), (debugstack and debugstack(3, 6, 6) or ""):gsub("\n", " | ")))
    for i = #ns.db.diag.blocked, 11, -1 do ns.db.diag.blocked[i] = nil end
end)

-- For UX reviews: opens every page and tab of the full window in turn and
-- takes a screenshot of each (/ca tour).
ns:Command("tour", "screenshot every page and tab of the full window, for a UX review", function()
    if InCombatLockdown() then ns:Print("after combat.") return end
    if not frame then build() end
    if docked then ns.Undock() end
    local steps, i, shots = {}, 0, 0
    for _, page in ipairs(PAGE_ORDER) do steps[#steps + 1] = { page = page } end
    local function nextStep()
        i = i + 1
        local st = steps[i]
        if not st then ns:Print("tour done: " .. shots .. " screenshots.") return end
        current = st.page
        if st.tab then sectionState[st.page] = st.tab end
        scroll:SetVerticalScroll(0)
        showAndDraw()
        -- First visit to a page with tabs: visit each tab instead.
        if not st.tab and sec.list and #sec.list > 1 then
            local list = {}
            for _, s in ipairs(sec.list) do list[#list + 1] = s end
            table.sort(list, function(a, b) return a.order < b.order end)
            for j = #list, 1, -1 do table.insert(steps, i + 1, { page = st.page, tab = list[j].name }) end
            C_Timer.After(0.1, nextStep)
            return
        end
        C_Timer.After(1.5, function()
            if InCombatLockdown() then ns:Print("tour stopped for combat.") return end
            Screenshot()
            shots = shots + 1
            ns.db.diag = ns.db.diag or {}
            ns.db.diag.tour = ns.db.diag.tour or {}
            ns.db.diag.tour[shots] = date("%H:%M:%S") .. " " .. st.page .. (st.tab and ("/" .. st.tab) or "")
            C_Timer.After(1.0, nextStep)
        end)
    end
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.tour = {}
    ns:Print("tour: a screenshot of each page and tab, about 2.5 s each. Don't press anything until it's done.")
    nextStep()
end)

-- Never cover your target or your view in a fight: the page beside a WoW
-- window hides for combat and comes back after.
local hiddenForCombat
ns:On("PLAYER_REGEN_DISABLED", function()
    if frame and frame:IsShown() and docked then
        hiddenForCombat = docked
        pausing = true
        frame:Hide()
        pausing = false
    end
end)
ns:On("PLAYER_REGEN_ENABLED", function()
    local host = hiddenForCombat or ns.dockBackAfterCombat
    hiddenForCombat, ns.dockBackAfterCombat = nil, nil
    if host and host:IsShown() and docked == host and frame and not frame:IsShown() then
        placeDocked(host)
        showAndDraw()
    end
end)
-- Opening the auction house: put away the panel beside your bags (it would
-- sit over them); it comes back when the auction house closes.
local hiddenForAH
ns:On("AUCTION_HOUSE_SHOW", function()
    if frame and frame:IsShown() and docked and (docked:GetName() or ""):find("^ContainerFrame") then
        hiddenForAH = docked
        pausing = true
        frame:Hide()
        pausing = false
    end
end)
ns:On("AUCTION_HOUSE_CLOSED", function()
    local host = hiddenForAH
    hiddenForAH = nil
    if host and host:IsShown() and docked == host and frame and not frame:IsShown() and not InCombatLockdown() then
        placeDocked(host)
        showAndDraw()
    end
end)
-- A new target: the page beside your bags makes room for its frame.
ns:On("PLAYER_TARGET_CHANGED", function()
    if frame and frame:IsShown() and docked and not InCombatLockdown() then placeDocked(docked) end
end)
