-- Minimal WoW API stubs for loading the addon's files under plain Lua 5.1.
local T = { now = 0, timers = {} }
_TEST = T
function GetTime() return T.now end
function debugprofilestop() return T.now * 1000 end
function time() return 1700000000 + math.floor(T.now) end
function date(...) return os.date(...) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
function strjoin(sep, ...) return table.concat({ ... }, sep) end
function tostringall(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end return unpack(t) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function tinsert(t, v) table.insert(t, v) end
C_Timer = {}
function C_Timer.After(d, fn) table.insert(T.timers, { at = T.now + d, fn = fn }) end
function C_Timer.NewTicker(d, fn) local t = { Cancel = function() end } return t end
function T.advance(dt)
    T.now = T.now + dt
    local again = true
    while again do
        again = false
        table.sort(T.timers, function(a, b) return a.at < b.at end)
        local t = T.timers[1]
        if t and t.at <= T.now then table.remove(T.timers, 1) t.fn() again = true end
    end
end
-- A frame that does nothing but remembers scripts and shown state.
local frameMT = {}
local function newObj() return setmetatable({ scripts = {}, shown = true }, frameMT) end
frameMT.__call = function() return nil end
frameMT.__index = function(self, k)
    local m = frameMT[k]
    if m then return m end
    local o = newObj()
    rawset(self, k, o)
    return o
end
for _, n in ipairs({ "GetWidth", "GetHeight", "GetStringWidth", "GetStringHeight", "GetLeft", "GetRight", "GetTop", "GetBottom",
                     "GetVerticalScroll", "GetVerticalScrollRange", "GetNumLines", "GetFrameLevel" }) do
    frameMT[n] = function() return 100 end
end
frameMT.GetScale = function() return 1 end
frameMT.GetEffectiveScale = function() return 1 end
frameMT.GetName = function(self) return self.name end
frameMT.GetPoint = function() return nil end
frameMT.GetText = function() return "" end
frameMT.GetChildren = function() return end
frameMT.GetRegions = function() return end
frameMT.GetVertexColor = function() return 1, 1, 1, 1 end
frameMT.GetAlpha = function() return 1 end
frameMT.GetBlendMode = function() return "BLEND" end
frameMT.GetObjectType = function() return "Frame" end
function frameMT.SetScript(self, k, fn) self.scripts[k] = fn end
function frameMT.HookScript(self, k, fn)
    local prev = self.scripts[k]
    self.scripts[k] = prev and function(...) prev(...) fn(...) end or fn
end
function frameMT.GetScript(self, k) return self.scripts[k] end
function frameMT.RegisterEvent(self, e) T.events = T.events or {} T.events[e] = self end
function frameMT.Show(self) local was = self.shown self.shown = true if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function frameMT.Hide(self) self.shown = false end
function frameMT.SetShown(self, v) if v then self:Show() else self:Hide() end end
function frameMT.IsShown(self) return self.shown end
function frameMT.IsVisible(self) return self.shown end
function frameMT.CreateTexture() return newObj() end
function frameMT.CreateFontString() return newObj() end
function CreateFrame(kind, name) local f = newObj() f.name = name if name then _G[name] = f end return f end
function T.fire(event, ...)
    local f = T.events and T.events[event]
    if f and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
end
UnitLevel = function() return T.level or 20 end
UnitClass = function() return "Mage", "MAGE", 8 end
UnitName = function() return "Tester" end
UnitGUID = function() return "Player-1-0001" end
UnitRace = function() return "Human", "Human" end
UnitFactionGroup = function() return "Alliance" end
GetRealmName = function() return "Forever" end
GetMoney = function() return 12345 end
InCombatLockdown = function() return false end
RAID_CLASS_COLORS = { MAGE = {}, PRIEST = {} }
SlashCmdList = {}
StaticPopupDialogs = {}
UISpecialFrames = {}
hooksecurefunc = function() end
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
ItemRefTooltip = CreateFrame("GameTooltip", "ItemRefTooltip")
Minimap = CreateFrame("Frame", "Minimap")
UIParent = CreateFrame("Frame", "UIParent")
UnitXP = function() return T.xp or 100 end
UnitXPMax = function() return 1000 end
GetXPExhaustion = function() return 0 end
T.gear = {}
GetInventoryItemLink = function(_, slot) return T.gear[slot] end
GetInventoryItemDurability = function() return 10, 10 end
GetMaxPlayerLevel = function() return 60 end
