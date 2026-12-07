# The panel beside WoW's windows (the dock): opens by itself only where you
# left it open, never with "Tab only", and Settings, Look and alerts offers
# the three choices and the window's keyboard shortcut (with a button to
# WoW's Key Bindings). A fake Character window stands in for WoW's.
# On v0.6.0-beta.2 the new checks fail (that release had neither).
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lupa import lua51
from load import ADDON, HERE
import boot3
toc = [l.strip() for l in open(ADDON + 'CapybarasAlmanac.toc') if l.strip().endswith('.lua')]
DEV = '--nodev' not in sys.argv
L = lua51.LuaRuntime(unpack_returned_tuples=True)
L.execute(open(HERE + 'stubs.lua').read())
L.execute(boot3.EXTRA)
L.execute(open(HERE + 'profstubs2.lua').read())
# What the pages draw (any version of the addon; set before it loads).
L.execute(r'''
_TEXT = nil   -- (a list while recording)
local mt = getmetatable(CreateFrame("Frame"))
local function clean(t)
  return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h", ""):gsub("|h", ""))
end
mt.SetText = function(self, t) if _TEXT and t ~= nil then _TEXT[#_TEXT + 1] = clean(t) end end
mt.SetFormattedText = function(self, f, ...) if _TEXT then _TEXT[#_TEXT + 1] = clean(string.format(f, ...)) end end
''')
L.execute('''
_DONE = {}
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a/2), math.floor(b/2), m*2 end return r end }
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return _DONE[q] or false end
local items = { [270866] = "Titan Relic", [276891] = "Spidersilk Pouch", [7978] = "Plans: Barbaric Iron Shoulders", [211527] = "Cozy Sleeping Bag", [9001] = "Plans: Favor Helm", [9002] = "Plans: Dropped Helm", [9003] = "Pattern: Vendor Robe" }
_CALLS = { npcName = 0, npcDrops = 0 }
LibQuestieDB = {
  Item = {
    questRewards = function() return nil end,
    name = function(id) return items[id] end,
    vendors = function(id) if id == 9001 then return { 77 } elseif id == 9003 then return { 78 } end end,
    npcDrops = function(id) if id == 270866 then return { 260326 } end _CALLS.npcDrops = _CALLS.npcDrops + 1 if id == 9002 then local t = {} for i = 1, 31 do t[i] = 100 + i end return t end end,
    objectDrops = function() end,
    questRewards = function(id) return ({ [276891] = { 96260 }, [7978] = { 2752 }, [211527] = { 79976 } })[id] end,
    IdsByName = function(n) for id, nm in pairs(items) do if nm == n then return { id } end end return {} end,
  },
  Quest = {
    name = function(q) return ({ [96260] = "Stronger than Steel", [2752] = "On Iron Pauldrons", [79976] = "This Must Be The Place", [79975] = "The First Step",
      [2951] = "The Sparklematic 5200!", [4601] = "The Sparklematic 5200!", [4602] = "The Sparklematic 5200!",
      [2953] = "More Sparklematic Action", [4603] = "More Sparklematic Action",
      [700] = "Blueleaf Tubers", [701] = "Mortality Wanes", [699] = "A Visit to Mother", [95664] = "Elder Knowledge", [98823] = "Earthen Echo", [500] = "Talk to Bob", [501] = "Bob's Errand", [502] = "Side Path" })[q] or ("Quest " .. q) end,
    startedBy = function(q)
      if q == 95664 then return { nil, nil, { 270866 } } end
      if q == 98823 then return { { 9087 } } end
      if q == 500 or q == 501 or q == 502 or q == 96260 or q == 2752 or q == 79975 or q == 700 or q == 699 then return { { 77 } } end
      if q == 79976 then return { nil, { 406918 } } end
      if q == 701 then return { { 78 } } end
    end,
    finishedBy = function(q) return { { 9087 } } end,
    preQuestSingle = function(q) if q == 79976 then return { 79975 } elseif q == 701 then return { 699 } elseif q == 98823 then return { 95664 } elseif q == 501 then return { 500, 502 } end end,
    preQuestGroup = function(q) end,
    questLevel = function(q) return ({ [96260] = 29, [2752] = 32, [79976] = 32, [79975] = 30, [700] = 26, [701] = 30, [699] = 24 })[q] or 31 end,
    requiredLevel = function(q) return ({ [96260] = 23, [2752] = 32, [79976] = 14, [79975] = 14, [700] = 20, [701] = 25, [699] = 20 })[q] or 24 end,
    exclusiveTo = function(q) return ({ [2951] = { 4601, 4602 }, [4601] = { 2951, 4602 }, [4602] = { 2951, 4601 }, [2953] = { 4603 }, [4603] = { 2953 } })[q] end,
    specialFlags = function(q) if q == 2953 or q == 4603 then return 1 end return 0 end,
    Exists = function() return true end, requiredRaces = function() return 0 end, requiredClasses = function() return 0 end, requiredMaxLevel = function() return 0 end,
    zoneOrSort = function() return 16732 end, questFlags = function() return 0 end,
  },
  Npc = { name = function(n) _CALLS.npcName = _CALLS.npcName + 1 if n == 260326 then return "Relic Guardian" elseif n == 9087 then return "Bashana Runetotem" elseif n == 77 then return "Nina Surefire" elseif n == 78 then return "Some Vendor" end return "Mob " .. n end,
          zoneID = function(n) if n == 260326 then return 16732 elseif n == 9087 then return 1638 end return 400 end, friendlyToFaction = function() return "AH" end,
          minLevel = function() return 30 end, maxLevel = function() return 30 end },
}
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return ({ [16732] = "Excavation Site: Wetlands", [1638] = "Thunder Bluff" })[a] or ("Area " .. a) end
''')
# The made-up save file (fixtures/): never a real one.
L.execute(open(HERE + 'fixtures/saved_variables.lua', encoding='utf-8').read())
G = L.globals(); ns = L.table()
load = L.eval('function(src, name, ns) _FILE = name local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("CapybarasAlmanac", ns) end')
# WoW's Character window, there before the addon loads (as in the game).
L.execute('CreateFrame("Frame", "CharacterFrame")')
# And the world map (windowed unless _MAP_MAX).
L.execute('local m = CreateFrame("Frame", "WorldMapFrame") m:SetSize(700, 500) m.IsMaximized = function() return _MAP_MAX == true end m:Hide()')
for f in toc:
    if f == 'Dev.lua' and not DEV: continue
    load(open(ADDON + f).read(), f, ns)
T = G._TEST

T.fire("ADDON_LOADED", "CapybarasAlmanac")
nErr0 = len(ns.db.errors or [])   # (the save's old errors don't count)
T.fire("PLAYER_LOGIN"); T.fire("PLAYER_ENTERING_WORLD", True, False); T.advance(2)

G._NS = ns
L.execute("SetPortraitTexture = function() end")
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
T.advance(2)   # (the window hooks are installed a second after READY)
def open_character():
    L.execute("CharacterFrame:Hide() if CapybarasAlmanacFrame then CapybarasAlmanacFrame:Hide() end CharacterFrame:Show()")
    T.advance(1)
    return bool(L.eval("CapybarasAlmanacFrame ~= nil and CapybarasAlmanacFrame:IsShown()"))
L.execute("_NS.db.ui = _NS.db.ui or {} _NS.db.ui.dockOpen = { CharacterFrame = true } _NS.db.settings.dock = true _NS.db.settings.dockAutoOpen = nil")
check("default: opens beside the Character window where you left it open", open_character())
# Dragged away from the Character window: once dropped, the full window's
# look (close and size buttons, page tabs), not the narrow docked one.
# (In game, 2026-12-05: "can't resize or close it".)
w_docked = str(L.eval("_NS.WindowLook and _NS.WindowLook() or \"?\""))
L.execute("local f = CapybarasAlmanacFrame f:GetScript('OnDragStart')(f) f:GetScript('OnDragStop')(f)")
w_free = str(L.eval("_NS.WindowLook and _NS.WindowLook() or \"?\""))
print("   look docked: %s, dragged out: %s" % (w_docked, w_free))
check("dragged out of its dock: the full window's look again (close, size, tabs)", w_docked == "docked" and w_free == "full")
L.execute("CapybarasAlmanacFrame:Hide()")
L.execute("_NS.db.ui.dockOpen.CharacterFrame = false")
check("closed there last time: doesn't open by itself", not open_character())
L.execute("_NS.db.ui.dockOpen.CharacterFrame = true _NS.db.settings.dockAutoOpen = false")
check("'Tab only': never opens by itself, even where you left it open", not open_character())
L.execute("_NS.db.settings.dockAutoOpen = nil")
check("back to 'Opens where I left it open': opens again", open_character())

# The setting in Settings, Look and alerts: all three choices drawn, and (where
# the page helpers can tell) the current one selected.
L.execute("""
_ACTIVE = nil
local P = _NS.PageKit
if P and P.Choices then
  local choices = P.Choices
  P.Choices = function(label, opts, ...)
    if type(opts) == 'table' then for _, o in ipairs(opts) do if o.active then _ACTIVE = _ACTIVE or {} _ACTIVE[tostring(o.label)] = true end end end
    return choices(label, opts, ...)
  end
end
""")
ns.OpenPage(ns, "Settings"); T.advance(0.3)
L.execute("_NS.SetPageSection('Settings', 'Alerts') _TEXT = {} _NS.RenderUI()")
T.advance(0.5)
texts = [G._TEXT[i] for i in range(1, len(G._TEXT) + 1)]
L.execute("_TEXT = nil")
print("   ", [t for t in texts if "open" in t.lower() or t == "Hide"][:6])
choices = ["Opens where I left it open", "Tab only: opens when I tap it", "Hide"]
check("Settings offers all three choices", all(c in texts for c in choices))
active = G._ACTIVE
check("... with the current one selected", active is not None and bool(active["Opens where I left it open"]))

# The "Keyboard shortcut" row there: the key or "None yet", and a button to
# WoW's Key Bindings. (Read through the page helpers; a version without them,
# or without the row, finds no row.)
L.execute("""
_ROWS = {}
local P = _NS.PageKit
if P and P.Row then
  local row = P.Row
  P.Row = function(o, ...) if type(o) == 'table' and o.title == 'Keyboard shortcut' then _ROWS[#_ROWS + 1] = o end return row(o, ...) end
end
""")
def shortcut_row():
    L.execute("_ROWS = {} _NS.RenderUI()")
    T.advance(0.3)
    return G._ROWS[1] if len(G._ROWS) else None
L.execute("GetBindingKey = function() return nil end")
r = shortcut_row()
check("no key set: says none yet and where to set it", r is not None and "None yet" in str(r.sub) and "Key Bindings" in str(r.sub))
L.execute("GetBindingKey = function(b) if b == 'CAPYBARASALMANAC_TOGGLE' then return 'CTRL-K' end end")
r = shortcut_row()
check("a key set: shows it", r is not None and "CTRL-K" in str(r.sub))
L.execute("_OPENED = nil Settings = { KEYBINDINGS_CATEGORY_ID = 7, OpenToCategory = function(id) _OPENED = id end }")
opened = False
if r is not None:
    L.execute("local a = _ROWS[1].actions if type(a) == 'function' then a = a() end if a and a[1] and a[1].onClick then a[1].onClick() end")
    opened = G._OPENED == 7
check("its button opens WoW's Key Bindings", opened)
# The world map: the Quests page docks beside it (2026-12-05: "our quest
# tab should show up when you open the map/log"); over a full-screen map it
# only opens when you tap its tab.
def open_map(maxed):
    L.execute("CharacterFrame:Hide() WorldMapFrame:Hide() if CapybarasAlmanacFrame then CapybarasAlmanacFrame:Hide() end")
    T.advance(1)
    L.execute("_MAP_MAX = %s WorldMapFrame:Show()" % ("true" if maxed else "false"))
    T.advance(1)
    return bool(L.eval("CapybarasAlmanacFrame ~= nil and CapybarasAlmanacFrame:IsShown()"))
L.execute("_NS.db.ui.dockOpen.WorldMapFrame = nil")
check("the map, the first time: opens beside it (so you see it's there)", open_map(False))
# The windowed map: side tabs (2026-12-06: "maybe we should have them on the
# side"), the Quests page's tabs. The page opens beside the map, never over
# WoW's quest list ("our map/quest shouldn't cover the default blizzard").
def map_tabs():
    return L.eval("""(function()
      local out = {}
      local order = { "cappy", "Turn in", "Active", "Zones", "Dungeons", "Worth", "Library", "Flights" }
      local t = _NS.MapTabs and _NS.MapTabs() or {}
      for _, k in ipairs(order) do
        local b = t[k]
        if b and b:IsShown() then out[#out + 1] = k .. (b.checked and b.checked:IsShown() and "*" or "") end
      end
      return table.concat(out, ",")
    end)()""")
tabs = str(map_tabs())
print("   map tabs:", tabs)
check("  side tabs: In progress, Zones, Dungeons, Worth doing, Library, Flight paths (no quest log tab: WoW's list stays)",
      tabs.replace("*", "") in ("cappy,Active,Zones,Dungeons,Worth,Library,Flights", "cappy,Turn in,Active,Zones,Dungeons,Worth,Library,Flights"))
check("  In progress is the one showing", "Active*" in tabs)
check("  no capybara button on top of the windowed map",
      bool(L.eval("(function() local t = _NS.DockTabFor and _NS.DockTabFor(WorldMapFrame) return t ~= nil and not t:IsShown() end)()")))
L.execute("_NS.MapTabs().Dungeons:GetScript('OnClick')(_NS.MapTabs().Dungeons)")
T.advance(0.3)
check("  tapping Dungeons shows the Dungeons tab", str(L.eval("_NS.CurrentPage()")) == "Quests" and "Dungeons*" in str(map_tabs())
      and bool(L.eval("CapybarasAlmanacFrame:IsShown()")))
L.execute("_NS.MapTabs().Dungeons:GetScript('OnClick')(_NS.MapTabs().Dungeons)")
T.advance(0.3)
check("  tapping the one showing puts it away (no tab selected)", not bool(L.eval("CapybarasAlmanacFrame:IsShown()")) and "*" not in str(map_tabs()))
L.execute("_NS.MapTabs().Zones:GetScript('OnClick')(_NS.MapTabs().Zones)")
T.advance(0.3)
check("  and a tab brings it back, on that tab", bool(L.eval("CapybarasAlmanacFrame:IsShown()")) and "Zones*" in str(map_tabs()))
L.execute("_NS.MapTabs().Zones:GetScript('OnClick')(_NS.MapTabs().Zones)")
T.advance(0.3)
# The capybara on top folds the strip (and the page) away, and back
# (2026-12-06: "map / quest doesn't have a collapse option for the cappy menu").
L.execute("_NS.MapTabs().Zones:GetScript('OnClick')(_NS.MapTabs().Zones)")
T.advance(0.3)
L.execute("_NS.MapTabs().cappy:GetScript('OnClick')(_NS.MapTabs().cappy)")
T.advance(0.3)
check("  the capybara folds the tabs away (and puts the page away)", str(map_tabs()) == "cappy" and not bool(L.eval("CapybarasAlmanacFrame:IsShown()")))
L.execute("WorldMapFrame:Hide()") ; T.advance(0.5) ; L.execute("WorldMapFrame:Show()") ; T.advance(0.5)
check("  folded is remembered when the map opens again", str(map_tabs()) == "cappy")
L.execute("_NS.MapTabs().cappy:GetScript('OnClick')(_NS.MapTabs().cappy)")
T.advance(0.3)
check("  tap it again: the tabs are back", "Zones" in str(map_tabs()) and "Dungeons" in str(map_tabs()))
L.execute("_NS.db.ui.dockOpen.WorldMapFrame = false")
check("closed there last time: doesn't open", not open_map(False))
L.execute("_NS.db.ui.dockOpen.WorldMapFrame = true")
check("the map: opens beside it where you left it open", open_map(False))
check("  on the Quests page", str(L.eval("_NS.CurrentPage()")) == "Quests")
# After the map closes, the full window's Quests page has its tab bar again
# (tour, 2026-12-06: no tabs at all, as if still beside the map).
check("  beside the map: no tab bar of its own (the side tabs are its tabs)", L.eval("_NS.lastTabRows") == 0)
L.execute("WorldMapFrame:Hide()")
T.advance(1)
L.execute("_NS.OpenFull('Quests', 'Zones')")
T.advance(0.5)
print("   full window after the map: tab rows", L.eval("_NS.lastTabRows"))
check("  map closed, full window on Quests: its tab bar is back", (L.eval("_NS.lastTabRows") or 0) >= 1)
L.execute("CapybarasAlmanacFrame:Hide()")
T.advance(0.5)
check("the full-screen map: doesn't open by itself over it", not open_map(True))
check("  the full-screen map: no side tabs, the capybara button on top instead",
      str(map_tabs()) == "" and bool(L.eval("(function() local t = _NS.DockTabFor(WorldMapFrame) return t:IsShown() and t.topButton == true end)()")))
L.execute("WorldMapFrame:Hide()")
T.advance(1)

e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs[:5]: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
