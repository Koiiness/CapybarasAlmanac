# A dungeon for your level whose loot list is known but has nothing better
# than what you wear says "no upgrades for you", not "loot not recorded
# yet" (in game, 2026-12-04: Shadowfang Keep at level 32). Only a dungeon
# with no loot list at all is "not recorded".
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime()
start(L, ns, T)
R = ns.Research
L.eval(r'''function(ns)
  local db = {
    ShadowfangKeep = { name = "Shadowfang Keep", LevelRange = { 14, 18, 25 }, items = {
      { name = "Arugal", npcID = 4275, [1] = { { 1, 6220 }, { 2, 6324 } } } } },
    ScarletMonastery = { name = "Scarlet Monastery", LevelRange = { 21, 26, 45 }, items = {
      { name = "Bloodmage Thalnos", npcID = 4543, [1] = { { 1, 7684 } } } } },
  }
  _G.AtlasLoot = { ItemDB = { Get = function() return db end } }
  ns.C.IsAddOnLoaded = function() return true end
  ns.Research.atlas = nil
  ns.Research.ScanAtlasLoot()
end''')(ns)
check("Shadowfang Keep: its loot list is known", R.HasLoot("Shadowfang Keep") == True)
check("a wing of a dungeon with a list: known too (Scarlet Monastery - Graveyard)", R.HasLoot("Scarlet Monastery - Graveyard") == True)
check("a dungeon with no list (a new Forever one): not known", R.HasLoot("Blackfathom Deeps") == False)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
