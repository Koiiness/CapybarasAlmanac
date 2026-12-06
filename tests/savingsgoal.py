# Goals on the Money page, apart from the safety net (in game, 2026-12-06:
# "I don't think we have the riding mount goal anywhere now, or if someone
# enters a custom goal, it doesn't show. There's also dual spec and level 60
# mount... and that goal shouldn't be your safety net, those are different").
# A Goals tab lists, until you have them: riding and a mount (level 40), dual
# spec (level 40), riding at 60, and your own goal. Prices are Forever's as you
# saw them at a riding trainer or mount vendor, until then "about" the guides'
# amounts; dual spec is Forever's 50g at level 40.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime(setup="GetMoney = function() return 300000 end  GetNumTalentGroups = function() return _GROUPS or 1 end")
T.level = 33
start(L, ns, T)
G = L.globals()
import re
plain = lambda t: re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", str(t))
def draw(section):
    L.eval(r'''function(ns, sec)
      _METERS, _ROWS = {}, {}
      local P = ns.PageKit
      local meter, row = P.Meter, P.Row
      P.Meter = function(o, ...) _METERS[#_METERS + 1] = o return meter(o, ...) end
      P.Row = function(o, ...) _ROWS[#_ROWS + 1] = o return row(o, ...) end
      ns.OpenPage(ns, "Money") ns.SetPageSection("Money", sec) ns.RenderUI()
      P.Meter, P.Row = meter, row
    end''')(ns, section)
    meters = [plain(G._METERS[i].label) for i in range(1, len(G._METERS) + 1)]
    rows, seen = [], set()
    for i in range(1, len(G._ROWS) + 1):   # (the page draws more than once)
        r = (plain(G._ROWS[i].title), plain(G._ROWS[i].sub or ""), plain(G._ROWS[i].right or ""))
        if r[0] not in seen: seen.add(r[0]); rows.append(r)
    return meters, rows
def goal_rows(rows, word): return [r for r in rows if word.lower() in r[0].lower()]

# Nothing recorded yet: the guides' amounts, marked "about".
L.eval('function(ns) ns.char.goal = nil ns.db.ridingPrice = nil ns.db.ridingRanks = nil ns.db.mountPrice = nil end')(ns)
meters, rows = draw("Safety")
check("the safety net doesn't show a savings goal (they're different)", not any("Saving for" in m for m in meters), meters)
meters, rows = draw("Goals")
print("   goals:", [r[0] + " | " + r[2] for r in rows])
r40 = goal_rows(rows, "Riding")
check("riding and a mount at 40 is a goal", any("40" in r[0] or "40" in r[1] for r in r40), r40)
ds = goal_rows(rows, "Dual spec")
check("dual spec is a goal: Forever's 50g at level 40 (not 'about')", len(ds) == 1 and "50g" in ds[0][2] and "about" not in (ds[0][1] + ds[0][2]).lower() and "40" in ds[0][1], ds)
r60 = [r for r in r40 if "60" in r[0] or "60" in r[1]]
check("riding at 60 is a goal, about 1000g", len(r60) == 1 and "1000g" in r60[0][2].replace(",", ""), r60)
# Prices you saw at the trainers and vendors replace the guides'.
L.eval('''function(ns)
  ns.Gold.RecordRiding("Apprentice Riding", 800000, 40)
  ns.Gold.RecordRiding("Journeyman Riding", 9000000, 60)
  ns.db.mountPrice = { name = "Skeletal Horse", cost = 100000 }
end''')(ns)
meters, rows = draw("Goals")
print("   seen prices:", [r[0] + " | " + r[2] for r in rows])
r40 = [r for r in goal_rows(rows, "Riding") if "60" not in r[0] + r[1]]
check("riding at 40: training 80g + mount 10g = 90g", len(r40) == 1 and "90g" in r40[0][2], r40)
r60 = [r for r in goal_rows(rows, "Riding") if "60" in r[0] + r[1]]
check("riding at 60: the trainer's 900g", len(r60) == 1 and "900g" in r60[0][2], r60)
# Your own goal is listed too.
L.eval('function(ns) ns.char.goal = { name = "Epic staff", amount = 500000 } end')(ns)
meters, rows = draw("Goals")
check("your own goal is listed (Epic staff, 50g)", any("Epic staff" in r[0] and "50g" in r[2] for r in rows), rows)
# Progress counts only gold above your safety net.
check("  progress: what you can spend toward it, not your safety net", any("Epic staff" in r[0] and ("to go" in r[1] or "can afford" in r[1].lower()) for r in rows), rows)
# Once you have dual spec, it's not a goal.
L.execute("_GROUPS = 2")
meters, rows = draw("Goals")
check("dual spec learned: no longer listed", not goal_rows(rows, "Dual spec"), rows)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
