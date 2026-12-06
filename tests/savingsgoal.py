# The Money page's first tab, one simple page (in game, 2026-12-06: "a simpler
# combined page that shows your safety net, just what you need to train, how
# much more you need for big milestones + the training at that level"; "dual
# spec should be its own thing on saving for and it should be an option if
# you want it shown"; "an intuitive way to say this is how much it costs,
# this is where you're at, this is how much you'll need at that level total").
#   Safety net: training now and the next levels, plus repairs.
#   Saving for, one row each: riding and a mount (level 40), dual spec
#   (Forever's 50g at 40; Settings can hide it), riding and a fast mount
#   (level 60), your own goal. Each: its price on the right; "at level 40,
#   you'll need ~X in all (with class training)"; "You have Y: Z to go".
#   Riding prices are Forever's as you saw them at a riding trainer or mount
#   vendor, until then "about" the guides' amounts.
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
        rows.append({"title": t, "sub": plain(o.sub or ""), "sub2": plain(o.sub2 or ""), "right": plain(o.right or ""), "table": tbl})
    return meters, rows, secs
def find(rows, start): return [r for r in rows if r["title"].startswith(start)]
def part(r, word): return [p for p in r["table"] if word.lower() in p[0].lower()]

train40 = L.eval("function(ns) return (ns.Training.Upcoming(40, 40)) end")(ns)
train60 = L.eval("function(ns) return (ns.Training.Upcoming(60, 60)) end")(ns)
print("   training at 40:", M(train40), " at 60:", M(train60))
check("the class price book has training at 40 and 60", train40 > 0 and train60 > 0)

# Nothing recorded yet: the guides' amounts, marked "about". You have 30g.
L.eval('function(ns) ns.char.goal = nil ns.db.ridingPrice = nil ns.db.ridingRanks = nil ns.db.mountPrice = nil ns.db.epicMountPrice = nil end')(ns)
meters, rows, secs = draw()
print("   rows:", [r["title"] + " | " + r["right"] for r in rows])
check("one page: no separate Goals tab", "Goals" not in secs, secs)
check("the safety net is on it", any("Safety net" in m for m in meters), meters)
check("  with class training and repairs", find(rows, "Class training") and find(rows, "Repairs"))
need40 = train40 + 1000000
r40 = find(rows, "Riding and a mount")
check("riding and a mount: its own price on the right, about 100g", len(r40) == 1 and r40[0]["right"] == "about 100g", r40)
if r40:
    r = r40[0]
    print("   riding 40:", r["sub"], "/", r["sub2"], r["table"])
    check("  at level 40, what you'll need in all, with class training", "level 40" in r["sub"].lower() and M(need40) in r["sub"] and "in all" in r["sub"] and "training" in r["sub"], r["sub"])
    check("  where you're at: your gold, and what's left to go", "You have 30g" in r["sub2"] and M(need40 - 300000) + " to go" in r["sub2"], r["sub2"])
    check("  tap: the breakdown (riding and mount, training at 40)", part(r, "Riding") and part(r, "training at level 40") and M(train40) in part(r, "training")[0][2], r["table"])
ds = find(rows, "Dual spec")
check("dual spec: its own row, Forever's 50g (not 'about')", len(ds) == 1 and ds[0]["right"] == "50g" and "level 40" in ds[0]["sub"].lower(), ds)
check("  You have 30g: 20g to go", ds and "You have 30g" in ds[0]["sub2"] and "20g to go" in ds[0]["sub2"], ds and ds[0]["sub2"])
r60 = find(rows, "Riding and a fast mount")
check("riding and a fast mount: about 1000g, at 60 with training", len(r60) == 1 and r60[0]["right"] == "about 1000g"
      and "level 60" in r60[0]["sub"].lower() and M(train60 + 10000000) in r60[0]["sub"], r60)
titles = [r["title"] for r in rows]
check("  in order: riding at 40, dual spec, riding at 60", r40 and ds and r60 and titles.index(r40[0]["title"]) < titles.index(ds[0]["title"]) < titles.index(r60[0]["title"]))
# Settings: don't show dual spec.
L.eval("function(ns) ns.char.dualSpecGoal = false end")(ns)
meters, rows, secs = draw()
check("Settings off: no dual spec row", not find(rows, "Dual spec"))
L.eval("""function(ns)
  _OPTS = {}
  local P = ns.PageKit
  local choices = P.Choices
  P.Choices = function(label, opts, ...) _OPTS[#_OPTS + 1] = { label = label, opts = opts } return choices(label, opts, ...) end
  ns.OpenPage(ns, "Settings") ns.SetPageSection("Settings", "Gold") ns.RenderUI()
  P.Choices = choices
end""")(ns)
dsOpt = [G._OPTS[i] for i in range(1, len(G._OPTS) + 1) if "Dual spec" in str(G._OPTS[i].label)]
# The old "Savings goal: Riding and mount / My own goal / None" choice is gone
# (tour, 2026-12-06: beside Saving for it read like a duplicate, and None hid
# nothing). Your own goal is added on the Money page.
check("Settings, Gold: no old Savings goal choice", not any("Savings goal" in str(G._OPTS[i].label) for i in range(1, len(G._OPTS) + 1)))
check("Settings, Gold: a dual spec choice", len(dsOpt) >= 1)
if dsOpt:
    opts = dsOpt[0].opts
    on = [opts[i] for i in range(1, len(opts) + 1) if "save" in str(opts[i].label).lower()]
    check("  it shows off now", on and not on[0].active)
    if on: on[0].onClick()
meters, rows, secs = draw()
check("turned back on: the dual spec row is back", len(find(rows, "Dual spec")) == 1)

# Prices you saw at the trainers and vendors replace the guides'.
L.eval('''function(ns)
  ns.Gold.RecordRiding("Apprentice Riding", 800000, 40)
  ns.Gold.RecordRiding("Journeyman Riding", 9000000, 60)
  ns.db.mountPrice = { name = "Skeletal Horse", cost = 100000 }
  ns.db.epicMountPrice = { name = "Skeletal Warhorse", cost = 1000000 }
end''')(ns)
meters, rows, secs = draw()
r = find(rows, "Riding and a mount")[0]
print("   seen prices:", r["right"], r["sub"], r["table"])
check("seen prices: riding 80g + mount 10g = 90g, not 'about'", r["right"] == "90g"
      and part(r, "Riding") and "80g" in part(r, "Riding")[0][2] and part(r, "mount") and "10g" in part(r, "mount")[0][2], (r["right"], r["table"]))
check("  in all at 40: 90g + training", M(train40 + 900000) in r["sub"], r["sub"])
r = find(rows, "Riding and a fast mount")[0]
check("at 60: riding 900g + fast mount 100g = 1000g", r["right"] == "1000g" and M(train60 + 10000000) in r["sub"], (r["right"], r["sub"]))

# Past 40 without riding: just its price, ready now; no training at 40.
T.level = 45
meters, rows, secs = draw()
r = find(rows, "Riding and a mount")
check("at 45 without riding: 90g, no 'in all' or training at 40", r and r[0]["right"] == "90g" and "in all" not in r[0]["sub"]
      and not part(r[0], "training at level 40") and "60g to go" in r[0]["sub2"], r and (r[0]["sub"], r[0]["sub2"], r[0]["table"]))
d = find(rows, "Dual spec")
check("at 45: dual spec is at your class trainer now", d and "class trainer" in d[0]["sub"] and "level 40" not in d[0]["sub"].lower(), d)
# Enough gold: says so.
L.execute("_MONEY = 20000000")
meters, rows, secs = draw()
r = find(rows, "Riding and a mount")
check("enough gold: 'You have enough'", r and "enough" in r[0]["sub2"].lower(), r and r[0]["sub2"])
L.execute("_MONEY = nil")

# Your own goal is listed too.
T.level = 33
L.eval('function(ns) ns.char.goal = { name = "Epic staff", amount = 500000 } end')(ns)
meters, rows, secs = draw()
g = [r for r in rows if "Epic staff" in r["title"]]
check("your own goal: Epic staff, 50g; You have 30g: 20g to go", g and g[0]["right"] == "50g" and "20g to go" in g[0]["sub2"], g)
# Dual spec learned: not offered.
L.execute("_GROUPS = 2")
meters, rows, secs = draw()
check("dual spec learned: not offered", not find(rows, "Dual spec"), [x["title"] for x in rows])
# Riding learned: no riding rows.
L.execute("IsPlayerSpell = function(id) return id == 33391 end")
meters, rows, secs = draw()
check("riding at 60 learned and dual spec: no riding rows", not find(rows, "Riding"), [r["title"] for r in rows])
check("no errors", not ns.db.errors or len(ns.db.errors) == 0, ns.db.errors and [str(ns.db.errors[i].msg)[:150] for i in range(1, len(ns.db.errors) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
