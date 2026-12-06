# The Money page's first tab, one simple page (in game, 2026-12-06: "a simpler
# combined page that shows your safety net, just what you need to train, how
# much more you need for big milestones + the training at that level"; "these
# milestones are at even levels so it's going to be cost of training + the
# riding training + mount + dual spec if you want it").
#   Safety net: training now and the next levels, plus repairs.
#   Saving for: level 40 = class training at 40 + riding + a mount, dual spec
#   (Forever's 50g) if you want it; level 60 = training at 60 + riding at 60
#   + the fast mount; and your own goal. Training already in your safety net
#   isn't counted twice. Riding prices are Forever's as you saw them at a
#   riding trainer or mount vendor, until then "about" the guides' amounts.
import sys, re
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra != "" else "")))

L, ns, T = new_runtime(setup="GetMoney = function() return _MONEY or 300000 end  GetNumTalentGroups = function() return _GROUPS or 1 end")
T.level = 33
start(L, ns, T)
G = L.globals()
plain = lambda t: re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", str(t))
M = lambda c: plain(ns.Money(c))

def draw(section="Safety"):
    L.eval(r'''function(ns, sec)
      _METERS, _ROWS, _SECS = {}, {}, {}
      local P = ns.PageKit
      local meter, row, section = P.Meter, P.Row, P.Section
      P.Meter = function(o, ...) _METERS[#_METERS + 1] = o return meter(o, ...) end
      P.Row = function(o, ...) _ROWS[#_ROWS + 1] = o return row(o, ...) end
      P.Section = function(k, ...) _SECS[#_SECS + 1] = k return section(k, ...) end
      ns.OpenPage(ns, "Money") ns.SetPageSection("Money", sec) ns.RenderUI()
      P.Meter, P.Row, P.Section = meter, row, section
    end''')(ns, section)
    meters = [plain(G._METERS[i].label) for i in range(1, len(G._METERS) + 1)]
    secs = set(str(G._SECS[i]) for i in range(1, len(G._SECS) + 1))
    rows, seen = [], {}
    for i in range(1, len(G._ROWS) + 1):   # (the page draws more than once)
        o = G._ROWS[i]
        t = plain(o.title)
        if t in seen: continue
        tbl = []
        mt = o.moreTable
        if mt is not None and mt.rows is not None:
            for j in range(1, len(mt.rows) + 1):
                tbl.append(tuple(plain(mt.rows[j][k] or "") for k in (1, 2, 3)))
        seen[t] = True
        rows.append({"title": t, "sub": plain(o.sub or ""), "right": plain(o.right or ""), "table": tbl})
    return meters, rows, secs
def find(rows, start): return [r for r in rows if r["title"].startswith(start)]
def part(r, word): return [p for p in r["table"] if word.lower() in p[0].lower()]

train40 = L.eval("function(ns) return (ns.Training.Upcoming(40, 40)) end")(ns)
train60 = L.eval("function(ns) return (ns.Training.Upcoming(60, 60)) end")(ns)
print("   training at 40:", M(train40), " at 60:", M(train60))
check("the class price book has training at 40 and 60", train40 > 0 and train60 > 0)

# Nothing recorded yet: the guides' amounts, marked "about".
L.eval('function(ns) ns.char.goal = nil ns.db.ridingPrice = nil ns.db.ridingRanks = nil ns.db.mountPrice = nil ns.db.epicMountPrice = nil end')(ns)
meters, rows, secs = draw()
print("   rows:", [r["title"] + " | " + r["right"] for r in rows])
check("one page: no separate Goals tab", "Goals" not in secs, secs)
check("the safety net is on it", any("Safety net" in m for m in meters), meters)
check("  with class training and repairs", find(rows, "Class training") and find(rows, "Repairs"))
l40 = find(rows, "Level 40")
check("level 40 is a milestone", len(l40) == 1, [r["title"] for r in rows])
if l40:
    r = l40[0]
    print("   level 40:", r["sub"], "|", r["right"], r["table"])
    check("  it counts class training at 40", part(r, "training at level 40") and M(train40) in part(r, "training")[0][2], r["table"])
    check("  and riding and a mount, about 100g", part(r, "Riding") and "100g" in part(r, "Riding")[0][2] and "guide" in part(r, "Riding")[0][1].lower(), r["table"])
    check("  dual spec 50g, if you want it", part(r, "Dual spec") and "50g" in part(r, "Dual spec")[0][2] and "want" in part(r, "Dual spec")[0][1].lower(), r["table"])
    check("  total: training + riding and mount (dual spec on top)", r["right"].replace("about ", "") == M(train40 + 1000000), r["right"])
    check("  the row says dual spec is extra", "dual spec" in r["sub"].lower() and "50g" in r["sub"], r["sub"])
    check("  and how far along you are", "to go" in r["sub"] or "afford" in r["sub"].lower(), r["sub"])
l60 = find(rows, "Level 60")
check("level 60 is a milestone", len(l60) == 1)
if l60:
    r = l60[0]
    check("  training at 60 + riding at 60 (about 1000g)", r["right"].replace("about ", "") == M(train60 + 10000000) and part(r, "training at level 60"), (r["right"], r["table"]))

# Prices you saw at the trainers and vendors replace the guides'.
L.eval('''function(ns)
  ns.Gold.RecordRiding("Apprentice Riding", 800000, 40)
  ns.Gold.RecordRiding("Journeyman Riding", 9000000, 60)
  ns.db.mountPrice = { name = "Skeletal Horse", cost = 100000 }
  ns.db.epicMountPrice = { name = "Skeletal Warhorse", cost = 1000000 }
end''')(ns)
meters, rows, secs = draw()
r = find(rows, "Level 40")[0]
print("   seen prices:", r["right"], r["table"])
check("level 40 with seen prices: training + riding 80g + mount 10g, not 'about'", r["right"] == M(train40 + 900000)
      and part(r, "Riding") and "80g" in part(r, "Riding")[0][2] and part(r, "mount") and "10g" in part(r, "mount")[0][2], (r["right"], r["table"]))
r = find(rows, "Level 60")[0]
check("level 60: training + riding 900g + fast mount 100g", r["right"] == M(train60 + 10000000), (r["right"], r["table"]))

# Close to 40: its training is in your safety net already, not counted twice.
T.level = 39
meters, rows, secs = draw()
r = find(rows, "Level 40")
check("at 39, training at 40 is in the safety net: not counted again", r and r[0]["right"] == M(900000)
      and part(r[0], "training") and "safety net" in part(r[0], "training")[0][1].lower(), r and (r[0]["right"], r[0]["table"]))
# Past 40 without riding: riding and a mount still to save for, no training.
T.level = 45
meters, rows, secs = draw()
r = find(rows, "Level 40")
check("at 45 without riding: riding and a mount, no training at 40", r and r[0]["right"] == M(900000) and not part(r[0], "training at level 40"), r and r[0]["table"])

# Your own goal is listed too.
T.level = 33
L.eval('function(ns) ns.char.goal = { name = "Epic staff", amount = 500000 } end')(ns)
meters, rows, secs = draw()
check("your own goal is listed (Epic staff, 50g)", any("Epic staff" in r["title"] and "50g" in r["right"] for r in rows), [r["title"] for r in rows])
# Dual spec learned: not offered.
L.execute("_GROUPS = 2")
meters, rows, secs = draw()
r = find(rows, "Level 40")[0]
check("dual spec learned: not offered", not part(r, "Dual spec") and "dual spec" not in r["sub"].lower(), r)
# Riding learned: no milestones left but your own goal.
L.execute("IsPlayerSpell = function(id) return id == 33391 end")
meters, rows, secs = draw()
check("riding at 60 learned and dual spec: no level milestones", not find(rows, "Level 40") and not find(rows, "Level 60"), [r["title"] for r in rows])
check("no errors", not ns.db.errors or len(ns.db.errors) == 0, ns.db.errors and [str(ns.db.errors[i].msg)[:150] for i in range(1, len(ns.db.errors) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
