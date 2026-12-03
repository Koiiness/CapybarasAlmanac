# "Can you go and get this now?" (R.Reachable) for a recipe you don't know
# yet needs only how much more skill it takes. It used to build the whole
# "how to get the pattern" sentence (R.CraftHow: QuestieDB pattern sources,
# world-drop zones, auction prices) to read that one number, for every craft
# find in every slot: saving the research answer took up to 16 ms.
# Fails on 8a93a7d (main before this): the pattern lookup runs.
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
  _WAYS = 0
  local way = ns.Research.PatternWay
  ns.Research.PatternWay = function(...) _WAYS = _WAYS + 1 return way(...) end
  _GAP = 5
  ns.Professions.TrainInfo = function() return { skill = 150, have = 150 - _GAP, gap = _GAP } end
end''')(ns)
G = L.globals()
find = L.eval('''function() return { id = 7000, reqLevel = 1, cmp = { delta = 3 },
  source = { kind = "craft", recipe = "Crusader's Chain Helm", prof = "Blacksmithing", mine = true, learned = false } } end''')()
check("5 skill points away: reachable now", R.Reachable(find) == True)
G._GAP = 30
check("30 away (more than 15): not now", R.Reachable(find) == False)
alt = L.eval('''function() return { id = 7001, reqLevel = 1, cmp = { delta = 3 },
  source = { kind = "craft", recipe = "Crusader's Chain Helm", prof = "Blacksmithing", mine = false, learned = false } } end''')()
check("an alt's recipe: reachable (they learn it)", R.Reachable(alt) == True)
check("no pattern lookups for any of that (%d)" % G._WAYS, G._WAYS == 0)
how, gap = R.CraftHow(find.source, find.id)
check("the sentence still has the gap (%s, %s)" % (how, gap), gap == 30 and "Blacksmithing 150" in how)

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
