-- Share: notes and recent errors as text ready to paste into Discord.
-- WoW can't reach the clipboard, so this opens a window with the text
-- already selected: press Cmd+C (Mac) or Ctrl+C (Windows), then paste.
local ADDON, ns = ...
local SH = {}
ns.Share = SH

local LIMIT = 1900   -- Discord allows 2000 characters per message

local function version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "?"
end

-- First line of an error, without the stack.
local function shortError(msg)
    msg = tostring(msg or ""):match("^[^\n]*") or ""
    return (msg:gsub("Interface/AddOns/", ""))
end

function SH.Text()
    local c = ns.char
    local who = c and ns.CharLabel(c, ns:CharKey()) or (UnitName("player") or "?")
    local header = string.format("**Capybaras' Almanac %s feedback** from %s, %s", version(), who, date("%Y-%m-%d"))
    local notes = ns.db.notes or {}
    local errors = ns.db.errors or {}
    local lines = { header }
    if #notes == 0 and #errors == 0 then
        lines[#lines + 1] = "(No notes or errors yet. Leave a note in Settings > Data, right-click the minimap button, or /ca note <text>.)"
        return table.concat(lines, "\n"), 0, 0
    end

    -- Newest notes first; drop the oldest if the message would be too long.
    local noteLines = {}
    for i = #notes, 1, -1 do
        local n = notes[i]
        noteLines[#noteLines + 1] = string.format("- [%s] %s page, level %s%s: %s", n.t or "?", n.page or "?",
            tostring(n.level or "?"), n.zone and (", " .. n.zone) or "", n.text or "")
            -- (What the game reported then: the talents, for a Talents note.)
            .. (n.ctx and ("\n  Game says: " .. n.ctx) or "")
    end
    local errLines = {}
    for i = #errors, math.max(1, #errors - 4), -1 do
        local e = errors[i]
        errLines[#errLines + 1] = string.format("- [%s] %s%s: %s", e.t or "?", e.where or "?",
            (e.n or 1) > 1 and (" x" .. e.n) or "", shortError(e.msg))
    end

    local function compose(nNotes)
        local out = { header }
        if nNotes > 0 then
            out[#out + 1] = "Notes:"
            for i = 1, nNotes do out[#out + 1] = noteLines[i] end
            if nNotes < #noteLines then out[#out + 1] = string.format("(%d older notes not included; send again after clearing these)", #noteLines - nNotes) end
        end
        if #errLines > 0 then
            out[#out + 1] = "Errors (newest first):"
            for _, l in ipairs(errLines) do out[#out + 1] = l end
        end
        return table.concat(out, "\n")
    end
    local count = #noteLines
    local text = compose(count)
    while #text > LIMIT and count > 1 do
        count = count - 1
        text = compose(count)
    end
    if #text > LIMIT then text = text:sub(1, LIMIT) .. "..." end
    return text, count, #errLines
end

----------------------------------------------------------------------
-- The window
----------------------------------------------------------------------
local win
local function build()
    local f = CreateFrame("Frame", "CapybarasAlmanacShare", UIParent, "BackdropTemplate")
    f:SetSize(560, 400)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.065, 0.08, 0.98)
    f:SetBackdropBorderColor(0.5, 0.83, 1, 0.8)
    tinsert(UISpecialFrames, "CapybarasAlmanacShare")

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 14, -12)
    title:SetText("Share notes")
    f.title = title
    local help = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    help:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    help:SetPoint("RIGHT", -14, 0)
    help:SetJustifyH("LEFT")
    help:SetText("The text is selected. Press |cffffd100" .. (IsMacClient and IsMacClient() and "Cmd+C" or "Ctrl+C")
        .. "|r to copy it, then paste it into Discord for the addon's author.")
    f.help = help

    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -64)
    scroll:SetPoint("BOTTOMRIGHT", -34, 60)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetFontObject("ChatFontNormal")
    box:SetWidth(500)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed", function() f:Hide() end)
    -- Keep the text as built (typing is ignored) and keep it selected.
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then self:SetText(f.text or "") self:HighlightText() end
    end)
    box:SetScript("OnMouseUp", function(self) self:HighlightText() end)
    scroll:SetScrollChild(box)
    f.box = box

    local function button(label, x, fn)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(170, 36)
        b:SetPoint("BOTTOMLEFT", x, 14)
        b:SetText(label)
        b:SetScript("OnClick", fn)
        return b
    end
    button("Select all again", 14, function() box:SetFocus() box:HighlightText() end)
    f.clear = button("Clear notes I've sent", 194, function()
        StaticPopup_Show("CAPYBARASALMANAC_CLEARNOTES")
    end)
    local count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    count:SetPoint("BOTTOMRIGHT", -16, 26)
    f.count = count
    f:Hide()
    return f
end

-- A short report on what the addon sees, for the author to debug with
-- ("/ca report", pasted into Discord): your class and spec, which data
-- sources it has, what the gear research found, What to chase's picks,
-- and recent errors. No gold, bags or other characters.
function SH.ReportText()
    local c = ns.char or {}
    local R, QD = ns.Research, ns.QuestDB
    local s = ns.db.settings or {}
    local function yes(b) return b and "yes" or "no" end
    local lines = {}
    local function add(x) lines[#lines + 1] = x end
    add(string.format("**Capybaras' Almanac %s report** from %s, %s", version(),
        ns.CharLabel(c, ns:CharKey()), date("%Y-%m-%d %H:%M")))
    local okSpec, spec = ns.Try("SpecLabel", ns.SpecLabel, ns)
    add(string.format("Char: %s %s %s, spec %s, style %s, avg ilvl %.1f", tostring(UnitFactionGroup("player")),
        tostring(c.class), tostring(UnitLevel("player")), okSpec and tostring(spec) or "?",
        tostring(ns:PlayStyle()), c.avgIlvl or 0))
    local tips = 0
    for _ in pairs(ns.db.tipsSeen or {}) do tips = tips + 1 end
    add(string.format("Settings: I know WoW %s, tips dismissed %d, tooltip %s", yes(s.knowWoW), tips, yes(s.tooltip)))
    local prices = TSM_API and "TSM" or (Auctionator and "Auctionator") or "own scan"
    local nPrices = 0
    for _ in pairs(ns.db.prices or {}) do nPrices = nPrices + 1 end
    add(string.format("Sources: AtlasLoot %s (%s), Questie %s (%s, %s quest rewards), prices %s (%d)",
        yes(R.HasAtlasLoot()), R.atlas and (#R.atlas .. " drops") or tostring(R.atlasStatus),
        yes(QD and QD.Has()), QD and tostring(QD.status) or "-", QD and QD.rewards and #QD.rewards or "-", prices, nPrices))
    local n = R.Counts or {}
    add(string.format("Research: settled %s, from last session %s, finds quest %d dungeon %d ah %d craft %d",
        yes(not R.Settled or R.Settled()), yes(R.FromSaved and R.FromSaved()), n.quest or 0, n.dungeon or 0, n.ah or 0, n.craft or 0))
    local picks = {}
    for _, slot in ipairs(ns.Data.SlotOrder) do
        local ok, f = ns.Try("Research.BestNow", R.BestNow, slot)
        if ok and f and f.cmp and ns.Gear.IsUpgrade(f.cmp, true) then
            local name = f.link and f.link:match("%[(.-)%]") or tostring(f.id)
            picks[#picks + 1] = string.format("%s: %s (%s, %s)", ns.Data.SlotNames[slot] or slot, name,
                f.source and f.source.kind or "?", ns.Gear.UpText(f.cmp))
        end
        if #picks >= 6 then break end
    end
    add("What to chase: " .. (#picks > 0 and table.concat(picks, "; ") or "nothing"))
    local okW, weak = ns.Try("Gear.WeakSlots", ns.Gear.WeakSlots)
    add("Weak slots: " .. (okW and #weak or "?"))
    local errors = ns.db.errors or {}
    for i = #errors, math.max(1, #errors - 2), -1 do
        local e = errors[i]
        add(string.format("Error [%s] %s: %s", e.t or "?", e.where or "?", shortError(e.msg)))
    end
    local text = table.concat(lines, "\n")
    if #text > LIMIT then text = text:sub(1, LIMIT) .. "..." end
    return text
end

function SH.Open(report)
    win = win or build()
    local text, nNotes, nErrors
    if report then text = SH.ReportText() else text, nNotes, nErrors = SH.Text() end
    win.text = text
    win.box:SetText(text)
    win.title:SetText(report and "Report for the author" or "Share notes")
    win.clear:SetShown(not report)
    win.count:SetText(report and (#text .. " characters")
        or string.format("%d note%s, %d error%s, %d characters", nNotes, nNotes == 1 and "" or "s",
            nErrors, nErrors == 1 and "" or "s", #text))
    win:Show()
    win.box:SetFocus()
    win.box:HighlightText()
end

StaticPopupDialogs["CAPYBARASALMANAC_CLEARNOTES"] = {
    text = "Clear your notes and the error log? Do this after you've pasted them into Discord.",
    button1 = YES, button2 = NO,
    OnAccept = function()
        ns.db.notes = {}
        ns.db.errors = {}
        if win and win:IsShown() then SH.Open() end
        ns:Print("notes and errors cleared.")
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

ns:Command("share", "copy your notes and recent errors to paste into Discord", function() SH.Open() end)
-- (Unlisted: the author asks a tester to run it.)
ns:Command("report", "copy a report on what the addon sees, for the author", function() SH.Open(true) end)
