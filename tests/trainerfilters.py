# Reading a trainer (class spells; profession recipes and weapon skills) switches on its filters (to see learned and
# future spells) and puts them back. Each switch makes the game rebuild the
# trainer's list (38-49 ms per read at the trainer, with a read after every
# spell you buy), so only filters that are off are switched.
# Fails on 8a93a7d (main before this): 12 switches with every filter already on.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

TRAINER = r'''
_FILTERS = { available = 1, unavailable = 1, used = 1 }
_SWITCHES = 0
_SWITCHED = {}
local SPELLS = {
  { "Seal of Righteousness", "used", 0, 1 },
  { "Seal of Righteousness", "available", 1200, 30 },
  { "Holy Light", "used", 100, 1 },
  { "Holy Light", "unavailable", 2400, 34 },
}
local function visible()
  local out = {}
  for _, s in ipairs(SPELLS) do if _FILTERS[s[2]] == 1 then out[#out + 1] = s end end
  return out
end
GetNumTrainerServices = function() return #visible() end
GetTrainerServiceInfo = function(i) local s = visible()[i] return s[1], s[2], nil end
GetTrainerServiceCost = function(i) return visible()[i][3] end
GetTrainerServiceLevelReq = function(i) return visible()[i][4] end
GetTrainerServiceSkillReq = function() return nil end
IsTradeskillTrainer = function() return false end
GetTrainerServiceTypeFilter = function(f) return _FILTERS[f] end
SetTrainerServiceTypeFilter = function(f, on) _SWITCHES = _SWITCHES + 1 _SWITCHED[f] = true _FILTERS[f] = (on and on ~= 0) and 1 or nil end
'''

def visit(used_on):
    L, ns, T = new_runtime(setup=TRAINER)
    start(L, ns, T)
    G = L.globals()
    if not used_on: G._FILTERS.used = None
    G._SWITCHES = 0
    L.execute("_SWITCHED = {}")
    T.fire("TRAINER_SHOW"); T.advance(1)
    learned = ns.char.learned
    names = sorted(k for k in learned.keys()) if learned else []
    return G, ns, names

G, ns, names = visit(True)
print("    learned:", names)
check("every filter already on: none switched (%d)" % G._SWITCHES, G._SWITCHES == 0)
check("and both learned spells are recorded", len(names) == 2)
G, ns, names = visit(False)
# (Two readers look at every trainer: class spells, and profession recipes
# and weapon skills. Each switches 'used' on and back.)
check("'used' off: only it is switched, on and back (%d switches: %s)" % (G._SWITCHES, sorted(G._SWITCHED.keys())),
      sorted(G._SWITCHED.keys()) == ["used"] and G._SWITCHES == 4)
check("it's off again afterwards", G._FILTERS.used is None and G._FILTERS.available == 1 and G._FILTERS.unavailable == 1)
check("and the learned spells were still seen", len(names) == 2, names)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
