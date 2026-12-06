# Dungeon entrances for map pins, from Forever's dungeon list (QuestieDB
# support/Forever/Zones/dungeons.lua). In game (tour, 2026-12-06): every
# dungeon row had a map pin except Scarlet Monastery's wings ("Scarlet
# Monastery - Armory" and the rest): Forever lists one "Scarlet Monastery"
# with its entrance, so a wing's name found nothing.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra != "" else "")))

SETUP = r'''
-- Real entries from Forever's dungeons.lua (name, subzones, zone, entrances).
local dungeons = {
  [796] = { "Scarlet Monastery", { 6109, 6386, 10008, 10009, 10010 }, 85, { { 85, 82.5, 33.3 } } },
  [6052] = { "Scarlet Halls", { 10076 }, 85, { { 85, 82.5, 33.3 } } },
  [719] = { "Blackfathom Deeps", nil, 331, { { 331, 14.1, 13.9 } } },
}
QuestieLoader = { ImportModule = function(self, name) if name == "ZoneDB" then return { GetDungeons = function() return dungeons end } end end }
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
def spot(name):
    s = L.eval("function(ns, n) return ns.Pins.ForDungeon(n) end")(ns, name)
    return s and (s.area, s.x, s.y, str(s.label))
for wing in ("Scarlet Monastery - Armory", "Scarlet Monastery - Graveyard", "Scarlet Monastery - Library", "Scarlet Monastery - Cathedral"):
    s = spot(wing)
    check(wing + ": the Scarlet Monastery entrance", s is not None and s[0] == 85 and abs(s[1] - 82.5) < 0.01, s)
check("  labelled for the wing", "Armory" in (spot("Scarlet Monastery - Armory") or ("", "", "", ""))[3], spot("Scarlet Monastery - Armory"))
check("a dungeon by its own name still works", spot("Blackfathom Deeps") is not None and spot("Blackfathom Deeps")[0] == 331)
check("'The' still doesn't matter", spot("The Blackfathom Deeps") is not None)
check("Scarlet Halls is its own entry", spot("Scarlet Halls") is not None)
check("a dungeon Forever's list doesn't have: no pin (not a guess)", spot("The Drowned City") is None)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
