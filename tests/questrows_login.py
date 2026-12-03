# Quest rows right after a reload (a paladin's Heart of Disruption row was
# missing for half a minute after every reload).
#   1. The list saved for next login keeps a quest reward that isn't the
#      best for its slot, so Overview's quest rows show at once. (It used to
#      keep only the best find per slot: here an auction house robe.)
#   2. A reward item that loads just after a rebuild is looked at again within
#      seconds in the first minute and a half, not 20 seconds later.
# Fails on 0f46c78 (main before this fix): the saved list has no quest, and
# the late item is still missing 9 seconds after it loaded.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start, copy_into, load_into

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))
def errors(ns):
    out = []
    e = ns.db.errors
    if e:
        for i in range(1, len(e) + 1): out.append((e[i].where, str(e[i].msg)[:200]))
    return out

ITEMS = r'''
_ITEMS = {
  [100] = { "Robe", "|cff1eff00|Hitem:100::::::::20:::::|h[Robe]|h|r", 2, 20, 18, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 },
  [101] = { "Better Robe", "|cff0070dd|Hitem:101::::::::20:::::|h[Better Robe]|h|r", 3, 25, 19, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 900, 4, 1 },
  [102] = { "Quest Boots", "|cff1eff00|Hitem:102::::::::20:::::|h[Quest Boots]|h|r", 2, 20, 18, "Armor", "Cloth", 1, "INVTYPE_FEET", 0, 500, 4, 1 },
}
_LATE = {}   -- item IDs the game hasn't loaded yet
'''
def setup(L, ns, quests):
    L.eval('''function(ns, quests)
      ns.UIShown = function() return true end   -- (the research runs only while the window is open)
      local C = ns.C
      C.GetItemInfo = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
        if id and _LATE[id] then return nil end
        local i = id and _ITEMS[id]
        if i then return unpack(i) end
        if id then return "Thing " .. id, "|Hitem:" .. id .. "|h[Thing]|h", 1, 1, 1, "Misc", "Junk", 1, "", 0, 1, 15, 0 end
      end
      C.GetItemStats = function(link)
        local id = tonumber(tostring(link):match("item:(%d+)"))
        if id == 101 then return { ITEM_MOD_INTELLECT_SHORT = 40, ITEM_MOD_STAMINA_SHORT = 20 } end
        if id == 100 or id == 102 then return { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 5 } end
        return {}
      end
      C.TooltipLines = function() return { "x" }, true end
      -- (The robe on the auction house is within your gold: this is about
      -- the saved list, not the safety net.)
      ns.Gold.Affordable = function() return true end
      -- Quests in your log and their rewards (the quest log's own answer).
      ns.Quests.RewardItems = function()
        local out = {}
        for _, q in ipairs(quests) do
          out[#out + 1] = { id = q.id, link = _ITEMS[q.id][2], quest = q.title, questID = q.qid, level = 20 }
        end
        return out
      end
    end''')(ns, quests)

def settle(T, n=30):
    for _ in range(n): T.tickWorker(1); T.advance(0.2)

# ---------------------------------------------------------------- 1. saved list
print("-- 1. a quest reward that isn't the best for its slot")
L, ns, T = new_runtime(setup=ITEMS)
start(L, ns, T)
quests = L.eval('{ { id = 100, title = "Robe Quest", qid = 900 } }')
setup(L, ns, quests)
R = ns.Research
ns.db.prices[101] = L.eval('{ p = 200, t = 1700000000 }')
ns.Fire(ns, "PRICES_CHANGED")
R.ForSlot(5, 3)
settle(T); T.advance(3)
best = R.BestNow(5)
plan = R.Plan()
check("this session: the auction house robe is the chest's best find", best is not None and best.id == 101)
check("and Robe Quest is a quest row", len(plan.quests) == 1 and plan.quests[1].name == "Robe Quest")
entry = ns.db.lastGear[ns.CharKey(ns)]
ns_ = [entry.list[i].n for i in range(1, len(entry.list) + 1)] if entry else []
check("the saved list keeps the quest reward too (%s)" % ns_, any(n.startswith("5,100,") for n in ns_) and any(n.startswith("5,101,") for n in ns_))
saved = copy_into(L, ns.db)

L2, ns2, T2 = new_runtime(setup=ITEMS)
L2.globals().CapybarasAlmanacDB = load_into(L2, saved)
start(L2, ns2, T2, advance=1)   # (before the research has run)
setup(L2, ns2, L2.eval('{ { id = 100, title = "Robe Quest", qid = 900 } }'))
R2 = ns2.Research
check("next login: the saved list is shown at once", R2.Settled() and R2.FromSaved())
plan2 = R2.Plan()
check("Overview's quest row is there right away", len(plan2.quests) == 1 and plan2.quests[1].name == "Robe Quest",
      [plan2.quests[i].name for i in range(1, len(plan2.quests) + 1)])
check("the best find is still the auction house robe", R2.BestNow(5) is not None and R2.BestNow(5).id == 101)
check("no errors", not errors(ns) and not errors(ns2), errors(ns) + errors(ns2))

# ---------------------------------------------------------------- 2. late items
print("-- 2. a reward that loads just after a rebuild")
L3, ns3, T3 = new_runtime(setup=ITEMS)
start(L3, ns3, T3)
G3 = L3.globals()
G3._LATE[102] = True
G3._LATE[100] = True
setup(L3, ns3, L3.eval('{ { id = 100, title = "Robe Quest", qid = 900 }, { id = 102, title = "Boots Quest", qid = 901 } }'))
R3 = ns3.Research
R3.ForSlot(5, 3)
settle(T3); T3.advance(3); settle(T3, 10)
names = lambda p: [p.quests[i].name for i in range(1, len(p.quests) + 1)]
check("first answer: neither reward is loaded yet", names(R3.Plan()) == [], names(R3.Plan()))
# The robe arrives (a rebuild follows), then the boots a moment later.
G3._LATE[100] = None
T3.fire("GET_ITEM_INFO_RECEIVED", 100, True)
T3.advance(2.5); settle(T3, 10)
check("the robe's quest row comes with the next rebuild", names(R3.Plan()) == ["Robe Quest"], names(R3.Plan()))
G3._LATE[102] = None
T3.fire("GET_ITEM_INFO_RECEIVED", 102, True)
T3.advance(6); settle(T3, 10)
check("9 seconds after the boots loaded, their quest row is there", "Boots Quest" in names(R3.Plan()), names(R3.Plan()))
check("no errors", not errors(ns3), errors(ns3))

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
