-- Core: event bus, saved variables, slash commands, helpers.
local ADDON, ns = ...
ns.name = ADDON

local DEFAULTS = {
    settings = {
        tooltip = true,        -- add advice lines to item tooltips
        autoSellJunk = false,  -- sell gray items automatically at a vendor
        autoScan = true,       -- full AH price scan when the AH opens (once per 15 min)
        touch = false,         -- bigger window for touch screens
        noGrind = true,        -- hide money ideas that need grinding far below your level
        playStyle = "both",    -- old account-wide play style; now per character (char.playStyle)
        reserveLevels = 2,     -- old account-wide value; now per character (char.reserveLevels)
        theme = "auto",        -- "auto" (your faction), "Horde" or "Alliance"
        tellRecords = true,    -- a chat line when the addon records something new
        celebrateStyle = "chat", -- upgrades and level-ups: "chat" line or "card"
        ahCutPct = 5,          -- auction house cut, percent
        ahMinGain = 1000,      -- copper: AH must beat the next option by this much to be worth listing
        -- specOverride moved to the character (char.specOverride): a spec picked by hand
        debug = false,
    },
    prices = {},   -- [itemID] = { p = copper per unit, t = time() }
    chars = {},    -- ["Realm - Name"] = per-character data
}

----------------------------------------------------------------------
-- Printing
----------------------------------------------------------------------
local PREFIX = "|cff7fd4ffCapybaras' Almanac|r: "
function ns:Print(...)
    print(PREFIX .. strjoin(" ", tostringall(...)))
end
-- Errors are kept (last 40) in the saved data so they can be read outside the game.
function ns:LogError(where, err)
    if not ns.db then return end
    ns.db.errors = ns.db.errors or {}
    local list = ns.db.errors
    local msg = tostring(err)
    local last = list[#list]
    if last and last.msg == msg and last.where == where then last.n = (last.n or 1) + 1 last.t = date("%Y-%m-%d %H:%M") return end
    list[#list + 1] = { t = date("%Y-%m-%d %H:%M"), where = tostring(where), msg = msg, n = 1 }
    while #list > 40 do table.remove(list, 1) end
end

-- pcall for the addon's own code: the same answers, but the first failure
-- of each label this session goes in the error list (Settings, Data, Show
-- errors; and "Share notes and errors"), instead of vanishing. For calls
-- that probe the game or other addons, plain pcall.
--   local ok, info = ns.Try("QuestDB.Info", ns.QuestDB.Info, qid)
local triedLabels = {}
local function tryDone(label, ok, ...)
    if not ok and not triedLabels[label] then
        triedLabels[label] = true
        ns:LogError(label, (...))
    end
    return ok, ...
end
function ns.Try(label, fn, ...)
    return tryDone(label, pcall(fn, ...))
end

-- "Recorded: ..." lines, so you know when the addon learns something
-- (trainer prices, recipes, disenchant results...). Once per kind per few
-- minutes; Settings can turn them off.
local lastRecorded = {}
function ns:Recorded(kind, text)
    if not ns.db or ns.db.settings.tellRecords == false then return end
    local now = GetTime()
    if lastRecorded[kind] and now - lastRecorded[kind] < 180 then return end
    lastRecorded[kind] = now
    print("|cff7fd4ffCapybaras' Almanac|r |cff9a9ca3recorded:|r " .. text)
end

-- WoW hides some unit details in instances (secret values); they can't be
-- used as table keys or compared. Returns nil for those.
function ns.Readable(v)
    if v == nil then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    if canaccessvalue and not canaccessvalue(v) then return nil end
    return v
end

function ns:Debug(...)
    if ns.dev and ns.db and ns.db.settings.debug then
        print("|cff888888[CA debug]|r " .. strjoin(" ", tostringall(...)))
    end
end

-- What happened when, for chasing a bug from the saved file (developer
-- builds only): ns.db.diag.trace, the last 400 entries.
function ns.Trace(what, a, b, c, d)
    if not (ns.dev and ns.db) then return end
    ns.db.diag = ns.db.diag or {}
    local t = ns.db.diag.trace
    if type(t) ~= "table" then t = {} ns.db.diag.trace = t end
    t[#t + 1] = string.format("%.1f %s %s %s %s %s", GetTime(), what, tostring(a or ""), tostring(b or ""), tostring(c or ""), tostring(d or ""))
    if #t > 400 then table.remove(t, 1) end
end

----------------------------------------------------------------------
-- Events (safe registration: unknown events on this client are skipped)
----------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}

function ns:On(event, fn)
    if not handlers[event] then
        local ok = pcall(frame.RegisterEvent, frame, event)
        if not ok then
            ns:Debug("event not available on this client:", event)
            return
        end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
end

-- A small profiler: how much time each event, message, delayed job and
-- page render takes. /ca perf shows the biggest costs.
local perf, now = {}, debugprofilestop or function() return GetTime() * 1000 end
local function measure(key, started)
    local ms = now() - started
    local p = perf[key]
    if not p then p = { calls = 0, ms = 0, max = 0 } perf[key] = p end
    p.calls, p.ms = p.calls + 1, p.ms + ms
    if ms > p.max then p.max = ms end
end
ns.Measure = measure
ns.Now = now
-- Wraps a function so its time is counted under key.
function ns.Timed(key, fn)
    if not ns.dev then return fn end   -- (only developer builds count time)
    return function(...)
        local t = now()
        local r1, r2, r3 = fn(...)
        measure(key, t)
        return r1, r2, r3
    end
end

-- (The profiler's own work, building a name for every event and message,
-- only runs in developer builds, where /ca perf can show it.)
local profiling = ns.dev
frame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    local t = profiling and now()
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, event, ...)
        if not ok then ns:Debug(event, "error:", err) ns:LogError(event, err) end
    end
    if profiling then measure("event " .. event, t) end
end)

-- Internal messages between modules ("GEAR_CHANGED", "BAGS_CHANGED", ...)
local listeners = {}
function ns:Listen(msg, fn)
    listeners[msg] = listeners[msg] or {}
    table.insert(listeners[msg], fn)
end
function ns:Fire(msg, ...)
    local t = profiling and now()
    for _, fn in ipairs(listeners[msg] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then ns:Debug(msg, "error:", err) ns:LogError(msg, err) end
    end
    if profiling then measure("message " .. msg, t) end
end

-- Coalesce bursts of events (BAG_UPDATE fires many times per loot).
local pending = {}
function ns:Debounce(key, delay, fn)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(delay, function()
        pending[key] = nil
        local t = profiling and now()
        local ok, err = pcall(fn)
        if profiling then measure("job " .. key, t) end
        if not ok then ns:Debug(key, "error:", err) ns:LogError(key, err) end
    end)
end

----------------------------------------------------------------------
-- Caches with a size limit. Two generations: when the newer one is full,
-- the older one is dropped and the newer takes its place; anything read
-- from the older one moves up. So the size stays under twice `cap`, and
-- what's in use stays. c:Get(k), c:Set(k, v) (nil removes), c:Wipe().
----------------------------------------------------------------------
local CacheMT = {}
CacheMT.__index = CacheMT
-- How many items the per-item caches keep (each holds this many to twice
-- this many). It must be more than the gear research reads in one pass
-- (~1.3-1.5k candidates, measured on a real save): with less, every pass
-- pushes out items it needs again, the game has sometimes dropped them too,
-- and upgrade lists flickered between two answers as they reloaded.
ns.ITEM_CACHE = 3000
function ns.NewCache(cap)
    return setmetatable({ cap = cap or 1000, n = 0, new = {}, old = {} }, CacheMT)
end
function CacheMT:Get(k)
    local v = self.new[k]
    if v ~= nil then return v end
    v = self.old[k]
    if v ~= nil then self:Set(k, v) end
    return v
end
function CacheMT:Set(k, v)
    if v == nil then self.new[k], self.old[k] = nil, nil return end
    if self.new[k] == nil then
        self.n = self.n + 1
        if self.n > self.cap then self.old, self.new, self.n = self.new, {}, 1 end
    end
    self.new[k] = v
end
function CacheMT:Wipe() self.new, self.old, self.n = {}, {}, 0 end
function CacheMT:Count()
    local n = 0
    for _ in pairs(self.new) do n = n + 1 end
    for k in pairs(self.old) do if self.new[k] == nil then n = n + 1 end end
    return n
end

-- The same item, whoever links it: an item link or string without the parts
-- that only say who linked it (your level and spec, and the item's unique
-- instance number). Used as the key for item caches, so a level-up doesn't
-- start a second copy of every entry. A number (an item ID) stays as it is.
function ns.ItemKey(item)
    if type(item) ~= "string" then return item end
    local s = item:match("item:([%-%d:]*)")
    if not s then return item end
    -- id, enchant, 4 gems, suffix, unique ID, link level, spec, the rest
    local head, suffix, unique, rest = s:match("^([^:]*:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*):([^:]*):([^:]*):[^:]*:[^:]*(.*)$")
    if not head then return s end
    -- (A negative suffix keeps its unique ID: that's where its stat factor is.)
    local sx = tonumber(suffix)
    if not (sx and sx < 0) then unique = "" end
    return head .. ":" .. suffix .. ":" .. unique .. "::" .. rest
end

----------------------------------------------------------------------
-- Formatting helpers
----------------------------------------------------------------------
-- 41906 -> "41,906", as WoW writes numbers.
function ns.Num(n)
    local s = tostring(math.floor((n or 0) + 0.5))
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""):gsub("^%-,", "-"))
end

function ns.Money(copper)
    if not copper then return "?" end
    copper = math.floor(copper + 0.5)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    -- Coin colors: gold, silver and copper.
    -- No zero parts ("56s", not "56s 0c"), and a no-break space between the
    -- parts so an amount never splits across lines.
    local NB = "\194\160"
    -- A silver or more: no copper (a glance, not an invoice: "+6s", not
    -- "+5s 61c"). Copper only for amounts under a silver.
    if g == 0 and copper >= 100 then
        s = math.floor((copper + 50) / 100)
        if s >= 100 then return string.format("|cffe9c46a%dg|r", 1) end
        return string.format("|cffc9ccd2%ds|r", s)
    end
    if g > 0 then return string.format("|cffe9c46a%dg|r", g) .. (s > 0 and (NB .. string.format("|cffc9ccd2%ds|r", s)) or "") end
    if s > 0 then return string.format("|cffc9ccd2%ds|r", s) .. (c > 0 and (NB .. string.format("|cffd39a6a%dc|r", c)) or "") end
    return string.format("|cffd39a6a%dc|r", c)
end

function ns.Color(hex, text) return "|cff" .. hex .. tostring(text) .. "|r" end

-- /ca perf: the addon's biggest time costs since login (also saved for troubleshooting).
function ns.PerfReport(n)
    local list = {}
    for k, p in pairs(perf) do list[#list + 1] = { k = k, calls = p.calls, ms = p.ms, max = p.max } end
    table.sort(list, function(a, b) return a.ms > b.ms end)
    local lines, total = {}, 0
    for _, e in ipairs(list) do total = total + e.ms end
    for i = 1, math.min(n or 12, #list) do
        local e = list[i]
        lines[#lines + 1] = string.format("%s: %.0f ms total, %d calls, %.1f ms each, %.0f ms worst", e.k, e.ms, e.calls, e.ms / e.calls, e.max)
    end
    if ns.db then
        ns.db.diag = ns.db.diag or {}
        ns.db.diag.perf = { t = date("%Y-%m-%d %H:%M"), session = math.floor(GetTime() - (ns.loginTime or 0)), total = math.floor(total), top = lines }
    end
    return lines, total
end

-- One format for every level range: "Lvl 13–18", or "Lvl 60".
function ns.LevelRange(lo, hi)
    if not lo then return "" end
    if not hi or hi == lo then return "Lvl " .. lo end
    return "Lvl " .. lo .. "–" .. hi
end

function ns.Duration(seconds)
    if not seconds or seconds == math.huge or seconds ~= seconds then return "--" end
    seconds = math.floor(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    if h > 0 then return string.format("%dh %dm", h, m) end
    return string.format("%dm", m)
end

----------------------------------------------------------------------
-- Saved variables
----------------------------------------------------------------------
local function applyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            applyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

----------------------------------------------------------------------
-- Saved caches: facts the game data never changes (which quests reward
-- gear, where a pattern comes from...), worked out once and kept for the
-- account in ns.db.<name>. Each has our format version and a key naming the
-- data it came from (QuestieDB's size, AtlasLoot's version); when either
-- differs it starts over. They're small: numbers packed into short strings
-- (base 36), and recipe names as a short hash.
----------------------------------------------------------------------
local B36 = "0123456789abcdefghijklmnopqrstuvwxyz"
function ns.B36(n)
    n = math.floor(tonumber(n) or 0)
    if n < 0 then return "-" .. ns.B36(-n) end
    local s = ""
    repeat
        local d = n % 36
        s = B36:sub(d + 1, d + 1) .. s
        n = (n - d) / 36
    until n == 0
    return s
end
-- A name as six base-36 characters (djb2 hash). Answers looked up by it are
-- checked against the name where they can be.
function ns.Hash36(s)
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 2176782336 end   -- (36^6)
    return ns.B36(h)
end
-- ns.db[name], started over unless it has this version and key.
function ns.SavedCache(name, version, key)
    local t = ns.db and ns.db[name]
    if type(t) ~= "table" or t.v ~= version or t.key ~= key then
        t = { v = version, key = key }
        if ns.db then ns.db[name] = t end
    end
    return t
end
-- Another addon's version string ("v1.5.0"), or "?".
function ns.AddOnVersion(addon)
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(meta or error, addon, "Version")
    return (ok and type(v) == "string" and v ~= "") and v or "?"
end
-- "k=v;k=v" <-> { k = v } (keys and values are short strings).
function ns.UnpackMap(s)
    local out = {}
    if type(s) ~= "string" then return out end
    for k, v in s:gmatch("([^=;]+)=([^;]*)") do out[k] = v end
    return out
end
function ns.PackMap(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys)
    local parts = {}
    for i, k in ipairs(keys) do parts[i] = k .. "=" .. tostring(t[k]) end
    return table.concat(parts, ";")
end

local function realmName()
    local r = GetRealmName and GetRealmName()
    if not r or r == "" then r = GetNormalizedRealmName and GetNormalizedRealmName() end
    if not r or r == "" then r = "Forever" end
    return r
end

-- Characters are keyed by their unique character ID (GUID). Name and realm
-- aren't enough: the realm can read as blank at login, and several
-- characters can share a name on different realms.
-- This character's play style: "solo", "group" or "both".
function ns:PlayStyle()
    return (ns.char and ns.char.playStyle) or "both"
end
function ns:SetPlayStyle(style)
    if not ns.char then return end
    ns.char.playStyle, ns.char.playStyleChosen = style, true
    ns:Fire("SETTINGS_CHANGED", "playStyle")
end

-- Levels of class training to keep gold for (this character).
function ns:ReserveLevels()
    return (ns.char and ns.char.reserveLevels) or 2
end

function ns:CharKey()
    return UnitGUID("player") or (realmName() .. " - " .. (UnitName("player") or "?"))
end

-- Full character name. Forever names have a first and last name; the last
-- name may come back as UnitName's second value or in GetUnitName's "First-Last".
function ns:FullName()
    local first, second = UnitName("player")
    if second and second ~= "" then return first .. " " .. second end
    local full = GetUnitName and GetUnitName("player", true)
    if full and full ~= "" then return (full:gsub("%-", " ")) end
    return first
end

-- How to show a character: "Peaches Foryouandme (Priest 33)".
function ns.CharLabel(char, key)
    if not char or not char.name then return tostring(key) end
    local class = char.class and (char.class:sub(1, 1) .. char.class:sub(2):lower()) or nil
    return (char.fullName or char.name) .. ((class or char.level) and (" (" .. (class or "") .. (char.level and (" " .. char.level) or "") .. ")") or "")
end

ns:On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    if not CapybarasAlmanacDB then CapybarasAlmanacDB = {} end
    applyDefaults(CapybarasAlmanacDB, DEFAULTS)
    ns.db = CapybarasAlmanacDB
    ns.db.diag = ns.db.diag or {}   -- (emptied at logout outside developer builds)
end)
ns:On("PLAYER_LOGOUT", function()
    if not ns.db then return end
    ns.db.fresh = nil   -- (a flag older versions set; no longer used)
    -- Diagnostics are for checking the addon: players' saves keep only a
    -- failed recipe load or save, if any (it helps with a bug report).
    if not ns.dev and type(ns.db.diag) == "table" then
        local d = ns.db.diag
        ns.db.diag = (d.unpackError or d.packError) and { unpackError = d.unpackError, packError = d.packError } or nil
    end
end)

ns:On("PLAYER_LOGIN", function()
    local key = ns:CharKey()
    local chars = ns.db.chars
    -- Older versions keyed characters by "Realm - Name", which mixed up
    -- same-named characters. Adopt an old entry only if its class matches.
    if not chars[key] then
        local myName, myClass = UnitName("player"), select(2, UnitClass("player"))
        for _, old in ipairs({ " - " .. (myName or "?"), "Forever - " .. (myName or "?"), realmName() .. " - " .. (myName or "?") }) do
            local o = chars[old]
            if old ~= key and o and not o.guid and o.class == myClass then
                chars[key], chars[old] = o, nil
                break
            end
        end
    end
    local existed = chars[key] ~= nil
    chars[key] = chars[key] or {}
    local char = chars[key]
    -- How much gold to keep for training, and a spec picked by hand, are per
    -- character too (they used to be account-wide).
    if char.reserveLevels == nil then char.reserveLevels = ns.db.settings.reserveLevels or 2 end
    -- The old account-wide pick moves to the first character of a class
    -- that has that spec (it stays put until then).
    local oldSpec = ns.db.settings.specOverride
    local myClass = select(2, UnitClass("player"))
    if oldSpec and char.specOverride == nil then
        for _, s in ipairs(ns.Data.Specs[myClass] or {}) do
            if s.name == oldSpec then
                char.specOverride = oldSpec
                ns.db.settings.specOverride = nil
                break
            end
        end
    end
    -- Play style is per character. Characters from before keep the one
    -- chosen for the account; new characters start at "both" and get asked.
    if not char.playStyle then
        if existed then
            char.playStyle = ns.db.settings.playStyle or "both"
            char.playStyleChosen = ns.db.settings.playStyleChosen or char.playStyle ~= "both" or nil
        else
            char.playStyle = "both"
        end
    end
    char.guid = UnitGUID("player")
    char.name = UnitName("player")
    char.fullName = ns:FullName()
    char.realm = realmName()
    char.class = select(2, UnitClass("player"))
    char.faction = UnitFactionGroup("player")
    char.level = UnitLevel("player")
    char.gear = char.gear or {}
    char.bags = char.bags or {}
    char.bank = char.bank or {}
    char.professions = char.professions or {}
    char.recipes = char.recipes or {}
    char.reagents = char.reagents or {}
    -- Bank snapshots from before banks recorded their owner may belong to another
    -- character; drop them (they come back the next time you open your bank).
    if char.bank and #char.bank > 0 and char.bankGuid ~= char.guid then
        char.bank = {}
        char.bankTime = nil
    end
    ns.char = char
    ns.loginTime = GetTime()
    ns:Fire("READY")
    if not ns.db.welcomed then
        ns.db.welcomed = true
        ns:Print("welcome! Type |cffffff00/ca|r or click the minimap button to open it, |cffffff00/ca help|r for commands.")
    end
end)

----------------------------------------------------------------------
-- Slash commands
----------------------------------------------------------------------
local commands = {}
function ns:Command(name, help, fn) commands[name] = { help = help, fn = fn } end

-- Commands for checking the addon itself: only in developer installs (Dev.lua),
-- listed under /ca dev, not /ca help.
local DEV = { talentdebug = true, testcard = true, tour = true, shots = true, perf = true, debug = true }
-- Commands that work everywhere but aren't listed in /ca help: things the
-- author asks a tester to run ("/ca report").
local UNLISTED = { report = true }

local function printHelp()
    ns:Print("commands:")
    local names = {}
    for k in pairs(commands) do if not DEV[k] and not UNLISTED[k] then names[#names + 1] = k end end
    table.sort(names)
    for _, k in ipairs(names) do
        print("  |cffffff00/ca " .. k .. "|r  " .. commands[k].help)
    end
end

SLASH_CAPYBARASALMANAC1 = "/ca"
SLASH_CAPYBARASALMANAC2 = "/almanac"
SlashCmdList.CAPYBARASALMANAC = function(msg)
    msg = strtrim(msg or "")
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" then
        if ns.ToggleUI then ns:ToggleUI() end
        return
    end
    if cmd == "help" then printHelp() return end
    if DEV[cmd] and not ns.dev then cmd = "?" .. cmd end   -- not in this build
    if cmd == "dev" and ns.dev then
        ns:Print("commands for checking the addon:")
        for k in pairs(DEV) do if commands[k] then print("  |cffffff00/ca " .. k .. "|r  " .. commands[k].help) end end
        return
    end
    local c = commands[cmd]
    if c then c.fn(rest) else
        ns:Print("unknown command '" .. cmd:gsub("^%?", "") .. "'.")
        printHelp()
    end
end

ns:Command("tooltip", "toggle advice lines on item tooltips", function()
    ns.db.settings.tooltip = not ns.db.settings.tooltip
    ns:Print("tooltip advice " .. (ns.db.settings.tooltip and "on" or "off"))
end)

ns:Command("autosell", "toggle selling gray items automatically at vendors", function()
    ns.db.settings.autoSellJunk = not ns.db.settings.autoSellJunk
    ns:Print("auto-sell junk " .. (ns.db.settings.autoSellJunk and "on" or "off"))
end)

ns:Command("debug", "toggle debug messages", function()
    ns.db.settings.debug = not ns.db.settings.debug
    ns:Print("debug " .. (ns.db.settings.debug and "on" or "off"))
end)

ns:Command("role", "tank, healer, dps, a spec name (e.g. fire, shadow, bear), or auto to detect from talents", function(arg)
    if not ns:SetSpec(arg) then
        local names = {}
        for _, s in ipairs(ns.Data.Specs[ns.char.class] or {}) do names[#names + 1] = s.name:lower() end
        ns:Print("try: tank, healer, dps, auto, or one of: " .. table.concat(names, ", "))
        return
    end
    local _, manual = ns:GetSpec()
    ns:Print("gear is now scored for " .. ns:SpecLabel() .. (manual and " (chosen by you)" or " (from your talents)"))
    -- (SetSpec tells the rest of the addon, SPEC_CHANGED, if the spec changed.)
end)

----------------------------------------------------------------------
-- Notes: messages you leave from inside the game. They're stored in the
-- saved data (written when you /reload or log out), where Claude can read them.
----------------------------------------------------------------------
function ns:AddNote(text)
    text = strtrim(text or "")
    if text == "" then return false end
    ns.db.notes = ns.db.notes or {}
    local page = (ns.NotePage and ns.NotePage()) or (ns.CurrentPage and ns.CurrentPage()) or nil
    -- What the game reported for that page, so the author can see it (a
    -- guildmate can't send their saved file). Talents: each talent's rank.
    local okC, ctx = false, nil
    if ns.NoteContext then okC, ctx = pcall(ns.NoteContext, page) end
    table.insert(ns.db.notes, { t = date("%Y-%m-%d %H:%M"), char = ns.CharLabel(ns.char, ns:CharKey()), level = UnitLevel("player"),
                                page = page, zone = GetZoneText and GetZoneText() or nil, text = text:sub(1, 2000),
                                ctx = okC and type(ctx) == "string" and ctx ~= "" and ctx:sub(1, 700) or nil })
    ns.TrimNotes()
    return true
end
-- A note's snapshot of what the game reported for its page (nil: nothing
-- for that page). Talents: "Frost 26 (0 unspent): Winter's Chill 5/5, ...".
function ns.NoteContext(page)
    if page ~= "Talents" then return end
    local t = ns.C.GetTalentTrees and ns.C.GetTalentTrees()
    if not (t and t.trees) then return "the game reported no talent trees" end
    local parts = {}
    for _, tr in ipairs(t.trees) do
        if (tr.points or 0) > 0 then
            local ranked = {}
            for _, tl in ipairs(tr.talents or {}) do
                if (tl.rank or 0) > 0 then ranked[#ranked + 1] = tl.name .. " " .. tl.rank .. "/" .. (tl.max or "?") end
            end
            parts[#parts + 1] = (tr.name or "?") .. " " .. tr.points .. ": " .. table.concat(ranked, ", ")
        end
    end
    return (t.unspent and (t.unspent .. " unspent; ") or "") .. (#parts > 0 and table.concat(parts, "; ") or "no points spent")
end

-- At most MAX_NOTES notes are kept (the oldest go first).
ns.MAX_NOTES = 200
function ns.TrimNotes()
    local notes = ns.db and ns.db.notes
    if type(notes) ~= "table" then return end
    local dropped = 0
    while #notes > ns.MAX_NOTES do table.remove(notes, 1) dropped = dropped + 1 end
    if dropped > 0 then
        ns:Print(string.format("kept your newest %d notes; %d older one%s removed (/ca share copies them first).",
            ns.MAX_NOTES, dropped, dropped == 1 and " was" or "s were"))
    end
end
ns:Listen("READY", function() ns.TrimNotes() end)

ns:Command("note", "<text> leave a note (saved when you /reload or log out)", function(arg)
    if ns:AddNote(arg) then
        ns:Print("note saved. To send your notes, use Share notes in Settings > Data (or /ca share) and paste into Discord.")
    else
        ns:Print("usage: /ca note <what you want to say>")
    end
end)

ns:Command("notes", "list your saved notes", function()
    local notes = ns.db.notes or {}
    if #notes == 0 then ns:Print("no notes yet. Add one with /ca note <text>.") return end
    for i, n in ipairs(notes) do print(string.format("  %d. [%s] %s", i, n.t, n.text)) end
end)

ns:Command("clearnotes", "delete all saved notes", function()
    ns.db.notes = {}
    ns:Print("notes cleared.")
end)

ns:Command("perf", "show what the addon spends its time on (to track down lag)", function()
    local lines, total = ns.PerfReport(12)
    ns:Print(string.format("%.1f seconds of work in %d minutes of play. Biggest costs:", total / 1000, math.floor((GetTime() - (ns.loginTime or 0)) / 60)))
    for _, l in ipairs(lines) do print("  " .. l) end
end)
-- Saved at logout too, so it can be read outside the game.
-- (Developer builds only.) The last few sessions are kept, not just the latest:
-- switching characters is a new session, and one short login would hide the rest.
ns:On("PLAYER_LOGOUT", function()
    if not ns.dev then return end
    if not pcall(ns.PerfReport, 30) then return end
    local d = ns.db.diag
    if type(d.perfHistory) ~= "table" then d.perfHistory = {} end
    d.perf.char = UnitName("player")
    table.insert(d.perfHistory, 1, d.perf)
    for i = #d.perfHistory, 6, -1 do d.perfHistory[i] = nil end
end)

ns:Command("errors", "show errors the addon has caught", function()
    local list = ns.db.errors or {}
    if #list == 0 then ns:Print("no errors logged.") return end
    for _, e in ipairs(list) do print(string.format("  [%s] %s x%d: %s", e.t, e.where, e.n or 1, e.msg)) end
end)

----------------------------------------------------------------------
-- Catch Lua errors from this addon and AtlasLoot (including ones outside
-- our own safety wrappers, like button clicks) and keep them in the log.
-- The game's normal error handling still runs afterwards.
----------------------------------------------------------------------
local pendingErrors = {}
do
    local previous = geterrorhandler and geterrorhandler()
    if seterrorhandler and previous then
        seterrorhandler(function(msg, ...)
            pcall(function()
                local text = tostring(msg)
                local stack = debugstack and debugstack(3, 8, 0) or ""
                -- Leave out this handler's own lines, or every error in the game
                -- (Blizzard's included) would look like ours.
                local ours = {}
                for line in stack:gmatch("[^\n]+") do
                    if not line:find("CapybarasAlmanac/Core.lua", 1, true) then ours[#ours + 1] = line end
                end
                stack = table.concat(ours, "\n")
                if text:find("CapybarasAlmanac", 1, true) or text:find("AtlasLoot", 1, true) or text:find("AtlasBIS", 1, true)
                    or stack:find("CapybarasAlmanac", 1, true) then
                    local entry = text .. (stack ~= "" and ("\n" .. stack) or "")
                    if ns.db then ns:LogError("lua", entry) else pendingErrors[#pendingErrors + 1] = entry end
                end
            end)
            return previous(msg, ...)
        end)
    end
end
ns:Listen("READY", function()
    for _, e in ipairs(pendingErrors) do ns:LogError("lua (startup)", e) end
    wipe(pendingErrors)
end)

----------------------------------------------------------------------
-- Resetting saved character data (prices, notes and settings are kept).
----------------------------------------------------------------------
local function freshChar(char)
    for _, k in ipairs({ "gear", "bags", "bank", "professions", "recipes", "reagents" }) do char[k] = {} end
    char.bankTime, char.bankGuid, char.avgIlvl, char.favor = nil, nil, nil, nil
end

StaticPopupDialogs["CAPYBARASALMANAC_RESET"] = {
    text = "Clear Capybaras' Almanac's saved data for %s?\n\nPrices, notes and settings are kept. Bags and gear refresh right away; open your bank and profession windows again to record them.",
    button1 = YES, button2 = NO,
    OnAccept = function(_, all)
        if all then
            for key, char in pairs(ns.db.chars) do
                if char == ns.char then freshChar(char) else ns.db.chars[key] = nil end
            end
        else
            freshChar(ns.char)
        end
        if ns.Research then ns.Research.Invalidate() end
        if ns.Bags then ns.Bags.SnapshotBags() end
        if ns.Gear then ns.Gear.Snapshot() end
        if ns.Professions then ns.Professions.SnapshotSkills() end
        -- Bank and recipes were emptied: everything worked out from them starts over
        -- (the snapshots above only speak up when what they read changed).
        ns:Fire("BAGS_CHANGED")
        ns:Fire("PROFESSIONS_CHANGED")
        ns:Fire("RECIPES_CHANGED")
        ns:Print(all and "cleared saved data for all characters." or "cleared saved data for this character.")
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

ns:Command("reset", "clear this character's saved data (asks first)", function()
    local dialog = StaticPopup_Show("CAPYBARASALMANAC_RESET", ns.CharLabel(ns.char, ns:CharKey()))
    if dialog then dialog.data = false end
end)

ns:Command("resetall", "clear saved data for every character (asks first)", function()
    local dialog = StaticPopup_Show("CAPYBARASALMANAC_RESET", "ALL characters")
    if dialog then dialog.data = true end
end)
