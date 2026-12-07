# Flight paths you haven't learned: which you know comes from the flight map
# (recorded per character, both client APIs); listed in this zone / safe to
# reach / later, nearest first; druid-only flights left out; Quests page and
# Overview rows. Made-up save file + stubs; --nodev = player build.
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
L.execute(open(HERE + 'fixtures/saved_variables.lua', encoding='utf-8').read())
G = L.globals(); ns = L.table()
load = L.eval('function(src, name, ns) _FILE = name local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("CapybarasAlmanac", ns) end')
for f in toc:
    if f == 'Dev.lua' and not DEV: continue
    load(open(ADDON + f).read(), f, ns)
L.execute(open(HERE + 'profhook.lua').read())
P = G.P; T = G._TEST
def phase(name, fn):
    T.requests = 0
    P.start(); fn(); print("== " + name + "  (item requests %s)" % T.requests); print(P.stop())


T.fire("ADDON_LOADED", "CapybarasAlmanac")
T.fire("PLAYER_LOGIN"); T.fire("PLAYER_ENTERING_WORLD", True, False); T.advance(2)


T.level = 30
G._NS = ns
L.execute("SetPortraitTexture = function() end")
nErr0 = len(ns.db.errors or [])
oks = []
def check(n, c, extra=""): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra != "" else "")))
L.execute("""
UnitFactionGroup = function() return "Horde", "Horde" end
GetZoneText = function() return "The Barrens" end
_NS.char.class = "MAGE"
_NS.db.flightMasters = { Horde = { n = 1, list = {
  { name = "Devrak", area = 17, x = 51.5, y = 30.3 },
  { name = "Thalon", area = 405, x = 21.6, y = 74.1 },
  { name = "Shyn", area = 357, x = 75.5, y = 44.4 },
  { name = "Bunthen Plainswind", area = 493, x = 44.3, y = 45.9 },
  { name = "Tal", area = 1638, x = 47.0, y = 49.8 },
  { name = "Michael Garrett", area = 1497, x = 63.3, y = 48.6 },
} } }
_NS.db.zoneLevels = { Horde = { zones = { { name = "The Barrens", lo = 10, hi = 25 }, { name = "Desolace", lo = 30, hi = 40 }, { name = "Feralas", lo = 40, hi = 50 } }, hostile = {} } }
local AREA = { [17] = "The Barrens", [405] = "Desolace", [357] = "Feralas", [493] = "Moonglade", [1638] = "Thunder Bluff", [1497] = "Undercity" }
local ga = C_Map.GetAreaInfo
C_Map.GetAreaInfo = function(a) return AREA[a] or ga(a) end
_NS.Pins.UiMap = function(area) return area end
local OFF = { [17] = 0, [405] = 3000, [357] = 6000, [493] = 9000, [1638] = 1500, [999] = 0, [1414] = 0, [1497] = 0, [1415] = 0 }
local CONT = { [1497] = 0, [1415] = 0 }   -- Undercity and the Eastern Kingdoms flight map: continent 0
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map.GetBestMapForUnit = function() return 999 end
C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.3) end
C_Map.GetWorldPosFromMapPos = function(map, v) return CONT[map] or 1, CreateVector2D(OFF[map] + v.x * 1000, v.y * 1000) end
""")
fp = ns.Pins.FlightPaths()
names = [(fp.list[i].name, fp.list[i].rank) for i in range(1, len(fp.list)+1)]
print("   before:", names, fp.total, fp.seen)
check("no flight map opened yet: says so, and lists every one", not fp.seen and len(names) == 5)
L.execute("""
_DRAWN = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == 'table' then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. ' || ' .. tostring(o.sub) .. (o.sub2 and (' || ' .. tostring(o.sub2)) or '') end return row(o, ...) end
""")
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_DRAWN = {} _NS.SetPageSection('Quests', 'Flights') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("before the first flight map, the top row says to talk to a flight master", any("Talk to any flight master once" in d.split(" || ")[0] and "all 5 Horde flight masters" in d for d in drawn))
check("druid-only flights left out for others", "Bunthen Plainswind" not in [n for n, _ in names] and fp.total == 5)
check("grouped: this zone, safe to reach, later; other continent last", names == [("Devrak", 2), ("Tal", 3), ("Thalon", 3), ("Michael Garrett", 3), ("Shyn", 4)])
check("nearest first within a group (Thunder Bluff before Desolace)", names[1][0] == "Tal")
# The flight map: Thunder Bluff known (modern C_TaxiMap)
L.execute("""
GetTaxiMapID = function() return 1414 end
C_TaxiMap = { GetAllTaxiNodes = function(map) return {
  { name = "Thunder Bluff, Mulgore", state = 1, position = CreateVector2D(1.970, 0.498) },
  { name = "Crossroads, The Barrens", state = 2, position = CreateVector2D(0.515, 0.303) },
} end }
""")
ns.Pins.RecordFlightPaths()
fp = ns.Pins.FlightPaths()
names = [fp.list[i].name for i in range(1, len(fp.list)+1)]
check("after a flight map: the known one is gone, unreachable ones stay", fp.seen and fp.known == 1 and "Tal" not in names and "Devrak" in names)
check("the other continent isn't 'missing', it's unchecked", "Michael Garrett" not in names and fp.total == 4
      and len(fp.unchecked) == 1 and fp.unchecked[1].name == "Eastern Kingdoms" and fp.unchecked[1].count == 1)
# Pages
L.execute("""
_DRAWN = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == 'table' then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. ' || ' .. tostring(o.sub) .. (o.sub2 and (' || ' .. tostring(o.sub2)) or '') end return row(o, ...) end
""")
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_DRAWN = {} _NS.SetPageSection('Quests', 'Flights') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
for d in drawn[:4]: print("   row:", d[:140])
L.execute("_NOTES = {} local P = _NS.PageKit local note = P.Note P.Note = function(t, ...) _NOTES[#_NOTES + 1] = tostring(t) return note(t, ...) end _NS.RenderUI()")
notes = [G._NOTES[i] for i in range(1, len(G._NOTES)+1)]
check("says to open a flight map in Eastern Kingdoms once", any("Open a flight map in Eastern Kingdoms once to check its 1 flight path." in n for n in notes))
check("Quests, Flight paths: 1 of 4, then the rows with distance", any(d.startswith("1 of 4 flight paths") for d in drawn)
      and any(d.startswith("Flight path: Devrak") and "right here" in d for d in drawn))
# A flight path row has nothing to open but the map: a tap pins it, with the
# map pin icon, no dropdown and no "Show on map" button (2026-12-06:
# "flight paths should also use the pin thing").
L.execute("""
_FP = nil
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == 'table' and tostring(o.key or ''):find('^fp:Devrak') then _FP = o end return row(o, ...) end
_SHOWN = nil
local show = _NS.Pins.Show
_NS.Pins.Show = function(sp, ...) _SHOWN = sp return show(sp, ...) end
_NS.RenderUI()
""")
fpRow = G._FP
check("flight path row: tap to pin, no dropdown", fpRow is not None and fpRow.pin and fpRow.onClick is not None
      and fpRow.actions is None and fpRow.more is None, fpRow and (fpRow.pin, fpRow.actions, fpRow.more))
check("  its tip says it's free to learn", fpRow is not None and "free" in str(fpRow.tip or ""))
if fpRow is not None and fpRow.onClick: fpRow.onClick()
check("  tapping it pins Devrak", G._SHOWN is not None and "Devrak" in str(G._SHOWN.label or ""), G._SHOWN and G._SHOWN.label)
L.execute("_DRAWN = {}")
ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("Overview: a new flight path in this zone", any(d.startswith("New flight path nearby: Devrak") for d in drawn))
# A flight map in the Eastern Kingdoms: Undercity known; Kalimdor's kept.
L.execute("""
GetTaxiMapID = function() return 1415 end
C_TaxiMap = { GetAllTaxiNodes = function(map) return { { name = "Undercity, Tirisfal", state = 0, position = CreateVector2D(0.633, 0.486) } } end }
""")
ns.Pins.RecordFlightPaths()
fp = ns.Pins.FlightPaths()
names = [fp.list[i].name for i in range(1, len(fp.list)+1)]
check("second continent: its path counts, the first continent's are kept", fp.known == 2 and fp.total == 5 and len(fp.unchecked) == 0 and "Tal" not in names and "Michael Garrett" not in names)
L.execute("GetTaxiMapID = function() return 1414 end")
# Older clients: NumTaxiNodes / TaxiNodeGetType
L.execute("""
C_TaxiMap = nil
NumTaxiNodes = function() return 1 end
TaxiNodeGetType = function(i) return "CURRENT" end
TaxiNodePosition = function(i) return 0.515, 0.303 end
TaxiNodeName = function(i) return "Crossroads, The Barrens" end
""")
ns.Pins.RecordFlightPaths()
fp = ns.Pins.FlightPaths()
names = [fp.list[i].name for i in range(1, len(fp.list)+1)]
check("older clients' flight map works too", "Devrak" not in names)
L.execute("_NS.char.class = 'DRUID'")
fp = ns.Pins.FlightPaths()
check("druids get the druid flight master", fp.total == 6)
# Saves from before (one list): still read, grouped by continent.
L.execute("_NS.char.flightPaths = nil _NS.char.flightNodes = { { cont = 1, x = 1970, y = 498 } }")
check("an older save's single list still counts", ns.Pins.FlightPaths().known == 1)
# A zone with only a few quests for you (Searing Gorge for the Horde) has a
# "minor" level band: its flight path is Later, not "Safe to reach" (it was,
# at level 32, 2026-12-04, with no level shown).
L.execute("""
local fms = _NS.db.flightMasters.Horde.list
fms[#fms + 1] = { name = "Grisha", area = 51, x = 34.8, y = 30.8 }
_NS.db.zoneLevels.Horde.minor = { ["Searing Gorge"] = { lo = 45, hi = 52 } }
local ga = C_Map.GetAreaInfo
C_Map.GetAreaInfo = function(a) if a == 51 then return "Searing Gorge" end return ga(a) end
local gw = C_Map.GetWorldPosFromMapPos
C_Map.GetWorldPosFromMapPos = function(map, v) if map == 51 then return 1, CreateVector2D(500 + v.x * 1000, v.y * 1000) end return gw(map, v) end
UnitLevel = function() return 32 end
""")
fp = ns.Pins.FlightPaths()
gr = [fp.list[i] for i in range(1, len(fp.list)+1) if str(fp.list[i].name) == "Grisha"]
check("Searing Gorge (a few quests, level 45-52) at 32: Later, with its level", bool(gr) and gr[0].rank == 4 and gr[0].lo == 45)
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs[:5]: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
