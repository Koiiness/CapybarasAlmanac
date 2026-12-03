# A quest giver whose map spot doesn't show how to reach them: Nalpak
# (Deviate Hides) stands in a cave high above the Wailing Caverns entrance,
# but his pin sat on the entrance, where there's nobody. His pin's
# directions now say how to get up there (Data NpcHints).
# Fails on 6d84b76 (main before this): no hint.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
LibQuestieDB = {
  Npc = {
    spawns = function(n) if n == 5767 then return { [17] = { { 45.99, 35.66 } } } elseif n == 3442 then return { [17] = { { 62.6, 36.3 } } } end end,
    zoneID = function() return 17 end,
    name = function(n) return ({ [5767] = "Nalpak", [3442] = "Sputtervalve" })[n] end,
  },
  Quest = {
    startedBy = function(q) if q == 1486 then return { { 5767 } } elseif q == 900 then return { { 3442 } } end end,
    name = function(q) return ({ [1486] = "Deviate Hides", [900] = "Some Quest" })[q] end,
    preQuestSingle = function() end, preQuestGroup = function() end,
  },
  Item = {}, Object = {},
}
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return a == 17 and "The Barrens" or ("Area " .. a) end
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
PN = ns.Pins
sp = PN.ForQuest(1486)
d = PN.Directions(sp) if sp else None
print("   ", d)
check("Deviate Hides: pinned at Nalpak", sp is not None and sp.label == "Nalpak")
check("its directions say how to reach him (the cave above the entrance)", d and "cave high above the Wailing Caverns entrance" in d and "skull" in d)
other = PN.ForQuest(900)
d2 = PN.Directions(other) if other else None
check("a quest giver without a note: plain directions", d2 and "cave" not in d2, d2)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
