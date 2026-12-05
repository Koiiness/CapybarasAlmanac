# Zone pins and per-quest pins.
# In game (2026-12-04): Thousand Needles' pin landed in Stonetalon. Its pin
# went to whoever gives the most of the zone's quests, and two Test of Lore
# steps are filed under Thousand Needles but start with Braug Dimspirit in
# Stonetalon. Now only givers standing in the zone count. And the player
# wanted a pin for the quest they want, not one for the whole zone: the
# Zones tab opens each zone into its quests, each with Show on map.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
SetPortraitTexture = function() end
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a/2), math.floor(b/2), m*2 end return r end }
local names = { [1] = "Test of Faith", [2] = "Test of Lore", [3] = "Test of Lore (again)", [4] = "Hypercapacitor Gizmo" }
local starter = { [1] = 2986, [2] = 4489, [3] = 4489, [4] = 4630 }
local zone = { [2986] = 400, [4489] = 406, [4630] = 400 }
local npcName = { [2986] = "Dorn Plainstalker", [4489] = "Braug Dimspirit", [4630] = "Pozzik" }
LibQuestieDB = {
  Quest = {
    name = function(q) return names[q] end, startedBy = function(q) return { { starter[q] } } end,
    finishedBy = function(q) return { { starter[q] } } end,
    questLevel = function(q) return 30 + q end, requiredLevel = function() return 25 end,
    zoneOrSort = function() return 400 end, questFlags = function() return 0 end,
    preQuestSingle = function() end, preQuestGroup = function() end, Exists = function() return true end,
  },
  Npc = { name = function(n) return npcName[n] end, zoneID = function(n) return zone[n] end,
          spawns = function(n) return { [zone[n]] = { { 50, 40 } } } end, friendlyToFaction = function() return "AH" end },
  Item = {},
}
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return ({ [400] = "Thousand Needles", [406] = "Stonetalon Mountains" })[a] end
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
qz = L.eval('function() return { area = 400, quests = { 1, 2, 3, 4 } } end')()
sp = ns.Pins.ForZone(qz)
print("   zone pin:", sp and (sp.area, str(sp.label)))
check("the zone pin stays in Thousand Needles (not Braug in Stonetalon, who gives two of its quests)", sp is not None and sp.area == 400)
# The Zones tab: the zone opens into its quests, each with its own pin.
L.eval(r'''function(ns, qz)
  ns.QuestDB.Has = function() return true end
  ns.Quests.ZoneList = function() return { { name = "Thousand Needles", lo = 25, hi = 35, count = 4, qz = qz } } end
  _ROWS, _FOLDS = {}, {}
  local P = ns.PageKit
  local row, fold = P.Row, P.Fold
  P.Row = function(o, ...) if type(o) == "table" and tostring(o.key or ""):find("^zq:") then _ROWS[#_ROWS + 1] = o end return row(o, ...) end
  P.Fold = function(key, title, ...) _FOLDS[#_FOLDS + 1] = tostring(title) return fold(key, title, ...) end
  ns.OpenPage(ns, "Quests") ns.SetPageSection("Quests", "Zones") ns.RenderUI()
end''')(ns, qz)
rows = [G._ROWS[i] for i in range(1, len(G._ROWS) + 1)]
print("   folds:", [G._FOLDS[i] for i in range(1, len(G._FOLDS) + 1)], "| rows:", [str(r.title)[:40] for r in rows])
check("the zone is a group you open (first one open)", "Thousand Needles" in [G._FOLDS[i] for i in range(1, len(G._FOLDS) + 1)])
check("  its 4 quests, each a row", len(rows) == 4)
acts = [r.actions() if callable(r.actions) else r.actions for r in rows]
check("  each with its own Show on map", len(acts) == 4 and all(a is not None and len(a) >= 1 and str(a[1].label) == "Show on map" for a in acts))
errs = ns.db.errors
check("no errors", not errs or len(errs) == 0, errs and [str(errs[i].msg)[:200] for i in range(1, len(errs) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
