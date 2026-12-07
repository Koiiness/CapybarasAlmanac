# Zone pins and per-quest pins.
# In game (2026-12-04): Thousand Needles' pin landed in Stonetalon. Its pin
# went to whoever gives the most of the zone's quests, and two Test of Lore
# steps are filed under Thousand Needles but start with Braug Dimspirit in
# Stonetalon. Now only givers standing in the zone count. And the player
# wanted a pin for the quest they want, not one for the whole zone: the
# Zones tab opens each zone into its quests; tapping one shows it on the map.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
SetPortraitTexture = function() end
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a/2), math.floor(b/2), m*2 end return r end }
local names = { [1] = "Test of Faith", [2] = "Test of Lore", [3] = "Test of Lore", [4] = "Hypercapacitor Gizmo" }
local starter = { [1] = 2986, [2] = 4489, [3] = 4489, [4] = 4630 }
local zone = { [2986] = 400, [4489] = 406, [4630] = 400 }
local npcName = { [2986] = "Dorn Plainstalker", [4489] = "Braug Dimspirit", [4630] = "Pozzik" }
LibQuestieDB = {
  Quest = {
    name = function(q) return names[q] end, startedBy = function(q) return { { starter[q] } } end,
    finishedBy = function(q) return { { starter[q] } } end,
    questLevel = function(q) return 30 + q end, requiredLevel = function() return 25 end,
    zoneOrSort = function() return 400 end, questFlags = function() return 0 end,
    -- (Two "Test of Lore" steps of one chain, both filed under the zone.)
    preQuestSingle = function(q) if q == 3 then return { 2 } end end, preQuestGroup = function() end, Exists = function() return true end,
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
  _ROWS, _ZONES, _FOLDS = {}, {}, 0
  local P = ns.PageKit
  local row, fold = P.Row, P.Fold
  P.Row = function(o, ...)
    if type(o) == "table" and tostring(o.key or ""):find("^zq:") then _ROWS[#_ROWS + 1] = o end
    if type(o) == "table" and tostring(o.key or ""):find("^zone:") then _ZONES[#_ZONES + 1] = o end
    return row(o, ...)
  end
  P.Fold = function(...) _FOLDS = _FOLDS + 1 return fold(...) end
  ns.OpenPage(ns, "Quests") ns.SetPageSection("Quests", "Zones") ns.RenderUI()
  _CLOSED = #_ROWS
  -- Tap the zone: it opens into its quests.
  _ROWS = {}
  P.SetRowOpen("Quests", "zone:Thousand Needles", true) ns.RenderUI()
end''')(ns, qz)
rows = [G._ROWS[i] for i in range(1, len(G._ROWS) + 1)]
print("   rows:", [str(r.title)[:60] for r in rows])
check("the zone is a row like the others (no + bar), closed at first", len(G._ZONES) >= 1 and G._FOLDS == 0 and G._CLOSED == 0)
check("  opened: its quests, each a row", len(rows) == 3)
check("  one chain filed twice under the zone: one row (the later step, with its track)", sum(1 for r in rows if "Test of Lore" in str(r.title)) == 1 and "|T" in [str(r.title) for r in rows if "Test of Lore" in str(r.title)][0])
# Each opens the map at itself on a tap, with the map pin (2026-12-06: "we
# can get rid of the drop down for quests in zones too"), no Show on map row.
check("  each a tap-to-map row with the pin, nothing to open", len(rows) == 3 and all(r.onClick is not None and r.pin == True and r.actions is None and r.more is None for r in rows))
L.eval('function(ns) _SHOWN = nil ns.Pins.Show = function(sp) _SHOWN = sp return true end end')(ns)
rows[0].onClick()
check("  tapping one shows its spot on the map", G._SHOWN is not None)
# The Overview's "Quest in Thousand Needles" opens the same quests in place
# (in game, 2026-12-05, on a laptop: fewer taps matter).
L.eval(r'''function(ns, qz)
  ns.Quests.ZoneList = function() return {
    { name = "Hillsbrad Foothills", lo = 24, hi = 33, count = 0 },
    { name = "Thousand Needles", lo = 25, hi = 35, count = 4, qz = qz } } end
  local P = ns.PageKit
  _OV, _ROWS = nil, {}
  local row = P.Row
  P.Row = function(o, ...)
    if type(o) == "table" and o.key == "z:Thousand Needles" then _OV = o end
    return row(o, ...)
  end
  ns.OpenPage(ns, "Overview") ns.SetPageSection("Overview", "Adventure") ns.RenderUI()
  _OVHERO = ns.heroZone
  _ROWS = {}
  P.SetRowOpen("Overview", "z:Thousand Needles", true) ns.RenderUI()
end''')(ns, qz)
ov = G._OV
print("   overview hero zone:", G._OVHERO)
rows = [G._ROWS[i] for i in range(1, len(G._ROWS) + 1)]
check("Overview: Quest in Thousand Needles opens its quests (no trip to the Quests page)",
      ov is not None and ov.children is not None and len(rows) == 3, (ov and ov.title, len(rows)))
# When it's the Next up card: its button opens those quests in Adventure.
L.eval(r'''function(ns)
  local P = ns.PageKit
  P.SetRowOpen("Overview", "z:Thousand Needles", false)
  _HERO = nil
  local hero = P.Hero
  P.Hero = function(o, ...) _HERO = o return hero(o, ...) end
  _OV, _ROWS = nil, {}
  ns.RenderUI()
  _OV0 = _OV
  _HERO.action()
end''')(ns)
hero = G._HERO
rows = [G._ROWS[i] for i in range(1, len(G._ROWS) + 1)]
check("Next up 'Good place to quest': its button is See the quests", hero is not None and str(hero.button) == "See the quests", hero and hero.button)
check("  closed, the zone isn't listed twice", G._OV0 is None)
check("  tapped: the zone's quests open in Adventure", G._OV is not None and len(rows) >= 3, len(rows))
check("  each a tap-to-map row with the pin", all(r.onClick is not None and r.pin == True and r.actions is None for r in rows))
# A zone with nothing new to pick up but two of your quests (Hillsbrad,
# 2026-12-04: "fits your level", no arrow): says so, and opens into them.
L.eval(r'''function(ns)
  ns.Quests.ZoneList = function() return { { name = "Hillsbrad Foothills", lo = 24, hi = 33, count = 0 } } end
  local tri = ns.Quests.Triage
  ns.Quests.Triage = function(...) local t = tri(...)
    t.active[#t.active + 1] = { title = "Bracers of Binding", zone = "Hillsbrad Foothills", diff = "yellow", level = 33, questID = 545, xp = 0 }
    t.active[#t.active + 1] = { title = "The Hammer May Fall", zone = "Hillsbrad Foothills", diff = "yellow", level = 32, questID = 676, xp = 0 }
    return t end
  local P = ns.PageKit
  _HB, _ROWS = nil, {}
  local row = P.Row
  P.Row = function(o, ...)
    if type(o) == "table" and o.key == "zone:Hillsbrad Foothills" then _HB = o end
    if type(o) == "table" and tostring(o.key or ""):find("^zl:") then _ROWS[#_ROWS + 1] = o end
    return row(o, ...)
  end
  ns.OpenPage(ns, "Quests") ns.SetPageSection("Quests", "Zones")
  P.SetRowOpen("Quests", "zone:Hillsbrad Foothills", true) ns.RenderUI()
  ns.Quests.Triage = tri
end''')(ns)
hb = G._HB
print("   hillsbrad:", hb and hb.sub)
check("Hillsbrad: '2 in your log' (named on hover), and it opens", hb is not None and "2 in your log" in str(hb.tip) and "IncompleteQuestIcon" in str(hb.sub) and hb.children is not None)
check("  opened: your two quests there", len(G._ROWS) == 2)
check("  tapping one opens the map at it (no Show on map button)", len(G._ROWS) == 2 and G._ROWS[1].onClick is not None and G._ROWS[1].actions is None)
check("  and shows a map pin, not the arrow that expands", len(G._ROWS) == 2 and G._ROWS[1].pin == True)
errs = ns.db.errors
check("no errors", not errs or len(errs) == 0, errs and [str(errs[i].msg)[:200] for i in range(1, len(errs) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
