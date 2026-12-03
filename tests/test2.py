import sys, re
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot import boot
fails = []
nchecks = [0]
def check(name, cond):
    nchecks[0] += 1
    print(('ok   ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)

L, ns, T = boot()
G = L.globals()
same = L.eval('function(a, b) return rawequal(a, b) end')
# Item stubs: one chest piece in the bags, nothing equipped.
L.execute('''
local ns = ...
''')
setup = L.eval('''function(ns)
  local C = ns.C
  _ITEMS = { [100] = { "Robe", "|cff1eff00|Hitem:100|h[Robe]|h|r", 2, 20, 18, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 } }
  C.GetItemInfo = function(x)
    local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
    local i = id and _ITEMS[id]
    if i then return unpack(i) end
  end
  C.GetItemStats = function() return { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 5 } end
  C.TooltipLines = function() return { "Robe", "+10 Intellect" }, true end
  _COMPARES = 0
end''')
setup(ns)
link = "|cff1eff00|Hitem:100|h[Robe]|h|r"
ns.Gear.Compare(link)   # (the very first read sets up the effect context, which starts the cache over)
a = ns.Gear.Compare(link)
b = ns.Gear.Compare(link)
check("compare: an answer (%s), and the same table the second time" % (a and a.delta), a is not None and same(a, b))
ns.Fire(ns, "GEAR_CHANGED")
c = ns.Gear.Compare(link)
check("compare: GEAR_CHANGED starts over", c is not None and not same(c, a))
ns.Fire(ns, "SPEC_CHANGED")
d = ns.Gear.Compare(link)
check("compare: SPEC_CHANGED starts over", not same(d, c))
T.fire("PLAYER_EQUIPMENT_CHANGED")
check("compare: swapping an item starts over", not same(ns.Gear.Compare(link), d))
# partial answers aren't kept
L.execute('_ITEMS[100] = nil')
ns.Fire(ns, "GEAR_CHANGED")
x = ns.Gear.Compare(link); y = ns.Gear.Compare(link)
check("compare: an item still loading isn't kept", not same(x, y) or x is None)

# Training cache
up = L.eval('function(ns) local a, b = ns.Training.Upcoming(30) return b end')
t1 = up(ns); t2 = up(ns)
check("training: same answer kept", same(t1, t2))
T.fire("SPELLS_CHANGED")
check("training: SPELLS_CHANGED starts over", not same(up(ns), t1))

# Money plan cache
p1 = ns.MoneyPlan.Plan(); p2 = ns.MoneyPlan.Plan()
check("money: plan kept", same(p1, p2))
ns.Fire(ns, "PRICES_CHANGED")
check("money: PRICES_CHANGED starts over", not same(ns.MoneyPlan.Plan(), p1))

# Path cache
setprof = L.eval('''function(ns) ns.C.GetProfessions = function() return { { name = "Tailoring", rank = 50, max = 150 } } end
  ns.char.recipes.Tailoring = { list = { ["Bolt"] = { diff = "optimal", num = 0, mats = "2589:2" } } } end''')
setprof(ns); ns.Professions.SnapshotSkills()
L.execute('_ITEMS[2589] = { "Linen Cloth", "|Hitem:2589|h[Linen Cloth]|h", 1, 5, 0, "Trade Goods", "Cloth", 20, "", 0, 10, 7, 5 }')
run = L.eval('function(PR) for i = 1, 50 do if PR.Runner.scripts.OnUpdate then PR.Runner.scripts.OnUpdate(PR.Runner) end end end')
p0 = ns.Professions.Path("Tailoring", 75)
check("path: worked out in the background, not while drawing (pending %s)" % ns.Professions.PathPending("Tailoring", 75),
      p0 is None and ns.Professions.PathPending("Tailoring", 75))
run(ns.Professions)
pa = ns.Professions.Path("Tailoring", 75); pb = ns.Professions.Path("Tailoring", 75)
check("path: kept (%s steps)" % (pa and len(pa.steps)), pa is not None and same(pa, pb))
ns.Fire(ns, "BAGS_CHANGED", L.eval('{ [4306] = true }'))
check("path: a bag change not touching its materials keeps it", same(ns.Professions.Path("Tailoring", 75), pa) and not ns.Professions.PathPending("Tailoring", 75))
ns.Fire(ns, "BAGS_CHANGED", L.eval('{ [2589] = true }'))
pk = ns.Professions.Path("Tailoring", 75)
check("path: one of its materials changed -> the old one shows while it's redone", same(pk, pa) and ns.Professions.PathPending("Tailoring", 75))
run(ns.Professions)
check("path: then a new one", not same(ns.Professions.Path("Tailoring", 75), pa))
L.eval('function(ns) ns.C.GetProfessions = function() return { { name = "Tailoring", rank = 51, max = 150 } } end end')(ns)
ns.Professions.SnapshotSkills()
pz = ns.Professions.Path("Tailoring", 76)
check("path: a skill-up shows the last path while the new one is worked out (no flicker)", pz is not None and ns.Professions.PathPending("Tailoring"))
run(ns.Professions)
L.execute('_ITEMS[2589] = nil')
ns.Fire(ns, "PRICES_CHANGED")
ns.Professions.Path("Tailoring", 75); run(ns.Professions)
pc = ns.Professions.Path("Tailoring", 75)
pd = ns.Professions.Path("Tailoring", 75)
check("path: costed with a material still loading isn't kept (redone next time)", pc is not None and ns.Professions.PathPending("Tailoring", 75))

print("\n-- player build (no Dev.lua)")
L2, ns2, T2 = boot(dev=False)
lines, total = ns2.PerfReport(50)
n = len(lines) if lines else 0
check("player build: profiler records nothing (%d entries)" % n, n == 0)
check("player build: ns.dev is off", not ns2.dev)
print("\n%d failure(s)" % len(fails))
n = nchecks[0]
print("PASS" if not fails else "SOME FAILED", n - len(fails), "/", n)
