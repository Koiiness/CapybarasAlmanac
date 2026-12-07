# The crafting path (2026-12-06, Peaches Inacastle's Tailoring at 160):
#   - Crimson Silk Pantaloons were orange and an upgrade for her, yet Next up
#     said "Make 10 x Crimson Silk Vest" (cheaper). An upgrade you can make
#     that gives a point now comes first: make one, wear it.
#   - "New recipes are at 5/10s, so the goal should be those or the
#     increasing skill": the path aims at the next skill where your trainer
#     has a recipe you don't know (else 25 on, or your cap).
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot import boot

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra != "" else "")))

L, ns, T = boot()
G = L.globals()
T.level = 35   # (Peaches Inacastle: the pantaloons need 28)
L.eval('''function(ns)
  local C = ns.C
  _ITEMS = {
    [4305] = { "Bolt of Silk Cloth", "|Hitem:4305|h[Bolt of Silk Cloth]|h", 1, 35, 0, "Trade Goods", "Cloth", 20, "", 0, 100, 7, 5 },
    [7058] = { "Crimson Silk Vest", "|cff1eff00|Hitem:7058|h[Crimson Silk Vest]|h|r", 2, 32, 27, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 400, 4, 1 },
    [7062] = { "Crimson Silk Pantaloons", "|cff1eff00|Hitem:7062|h[Crimson Silk Pantaloons]|h|r", 2, 33, 28, "Armor", "Cloth", 1, "INVTYPE_LEGS", 0, 500, 4, 1 },
  }
  C.GetItemInfo = function(x)
    local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
    local i = id and _ITEMS[id]
    if i then return unpack(i) end
  end
  ns.Prices.Market = function(id) return ({ [4305] = 1000 })[id] end
  -- The pantaloons are a Big upgrade; the vest isn't (she wears better).
  ns.Gear.Compare = function(link)
    if tostring(link):find("7062") then return { slot = 7, delta = 20, pct = 30, size = 60 } end
    return { slot = 5, delta = -3, pct = -5 }
  end
  ns.C.GetProfessions = function() return { { name = "Tailoring", rank = 160, max = 225 } } end
  -- The vest takes 2 bolts, the pantaloons 4: the vest is cheaper per point.
  ns.char.recipes.Tailoring = { list = {
    ["Crimson Silk Vest"] = { diff = "optimal", num = 0, item = 7058, mats = "4305:2" },
    ["Crimson Silk Pantaloons"] = { diff = "optimal", num = 0, item = 7062, mats = "4305:4" },
  } }
  -- The trainer you visited: a new recipe at 165, one at 175.
  ns.db.trainer = {
    ["Long Silken Cloak"] = { prof = "Tailoring", skill = 165, cost = 1500, level = 0 },
    ["Azure Silk Belt"] = { prof = "Tailoring", skill = 175, cost = 1500, level = 0 },
    ["Crimson Silk Vest"] = { prof = "Tailoring", skill = 155, cost = 1500, level = 0 },
  }
end''')(ns)
ns.Professions.SnapshotSkills()
run = L.eval('function(PR) for i = 1, 200 do if PR.Runner.scripts.OnUpdate then PR.Runner.scripts.OnUpdate(PR.Runner) end end end')

goal, opens = ns.Professions.NextGoal("Tailoring")
names = [str(opens[i]) for i in range(1, len(opens) + 1)] if opens is not None else []
print("    goal:", goal, names)
check("the goal: 165, where the trainer has Long Silken Cloak for you", goal == 165 and names == ["Long Silken Cloak"])

def path(target):
    ns.Professions.Path("Tailoring", target); run(ns.Professions)
    p = ns.Professions.Path("Tailoring", target)
    return [(str(p.steps[i].name), int(p.steps[i].crafts), bool(p.steps[i].upgrade)) for i in range(1, len(p.steps) + 1)] if p else []
steps = path(goal)
print("    path:", steps)
check("step 1: make one Crimson Silk Pantaloons (orange, and an upgrade for you)", steps and steps[0] == ("Crimson Silk Pantaloons", 1, True))
check("  then the cheaper vest for the rest of the way", len(steps) >= 2 and steps[1][0] == "Crimson Silk Vest")
# Once you have the pantaloons (in your bags or worn), the cheapest way again.
G.GetItemCount = L.eval("function(id) if id == 7062 then return 1 end return 0 end")
ns.Fire(ns, "GEAR_CHANGED")
steps = path(goal)
print("    after making them:", steps)
check("once you have them: the vest straight away", steps and steps[0][0] == "Crimson Silk Vest" and not steps[0][2])
# Past the last recipe the trainer has: 25 on.
L.eval('function(ns) ns.db.trainer = {} end')(ns)
check("no new recipe known at a trainer: 25 points on", ns.Professions.NextGoal("Tailoring") == 185)
L.eval('function(ns) ns.C.GetProfessions = function() return { { name = "Tailoring", rank = 161, max = 225 } } end end')(ns)
ns.Professions.SnapshotSkills()
g = ns.Professions.NextGoal("Tailoring")
print("    from 161:", g)
check("from 161: 185, a multiple of 5 (not 186)", g == 185)
L.eval('function(ns) ns.C.GetProfessions = function() return { { name = "Tailoring", rank = 214, max = 225 } } end end')(ns)
ns.Professions.SnapshotSkills()
check("near the cap: the cap (225)", ns.Professions.NextGoal("Tailoring") == 225)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
