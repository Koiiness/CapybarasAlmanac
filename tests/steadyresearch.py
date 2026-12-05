# What to chase and Overview stay steady while items load after a reload.
# After a reload WoW has to load most items again. The research gave up on
# an item after 3 passes (several a second right after login), then showed
# an answer without it: quest chains vanished and rows flickered as items
# arrived and every arrival rebuilt all 19 slots.
#   A. Saved finds stand in for items still loading: no row goes away while
#      they load; a row goes only for a real reason (the quest turned in).
#   B. Items are asked for by time (every 2 s, 3 times), not by pass.
#   C. Rows keep their order unless one clearly overtakes another (15%).
#   D. Once settled, an arriving item works out only its own slot again.
# Fails on 76be76a (main before this): A, B and D.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start, copy_into, load_into

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))
def errors(ns):
    e = ns.db.errors
    return [str(e[i].msg)[:200] for i in range(1, len(e) + 1)] if e else []

ITEMS = r'''
_ITEMS = {
  [100] = { "Robe", "|cff1eff00|Hitem:100::::::::20:::::|h[Robe]|h|r", 2, 20, 18, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 },
  [101] = { "Better Robe", "|cff0070dd|Hitem:101::::::::20:::::|h[Better Robe]|h|r", 3, 25, 19, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 900, 4, 1 },
  [102] = { "Quest Boots", "|cff1eff00|Hitem:102::::::::20:::::|h[Quest Boots]|h|r", 2, 20, 18, "Armor", "Cloth", 1, "INVTYPE_FEET", 0, 500, 4, 1 },
}
_LATE = {}      -- item IDs the game hasn't loaded yet
_ASKED = {}     -- times each item was asked for
_LOOKS = {}     -- times the research read each item's details
_DONE = {}
-- The game knows every item's slot at once, loaded or not.
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id)
  local i = _ITEMS[id]
  if i then return id, i[6], i[7], i[9], 0, 4, 1 end
end
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return _DONE[q] or false end
'''
QUESTS = '''{ { id = 100, title = "Robe Quest", qid = 900 }, { id = 102, title = "Boots Quest", qid = 901 } }'''

def setup(L, ns):
    L.eval('''function(ns, quests)
      ns.UIShown = function() return true end
      ns.Gold.Affordable = function() return true end
      local C = ns.C
      C.GetItemInfo = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
        if id then _LOOKS[id] = (_LOOKS[id] or 0) + 1 end
        if id and _LATE[id] then return nil end
        local i = id and _ITEMS[id]
        if i then return unpack(i) end
        if id then return "Thing " .. id, "|Hitem:" .. id .. "|h[Thing]|h", 1, 1, 1, "Misc", "Junk", 1, "", 0, 1, 15, 0 end
      end
      C.RequestLoad = function(id) _ASKED[id] = (_ASKED[id] or 0) + 1 end
      C.GetItemStats = function(link)
        local id = tonumber(tostring(link):match("item:(%d+)"))
        if id == 101 then return { ITEM_MOD_INTELLECT_SHORT = 40, ITEM_MOD_STAMINA_SHORT = 20 } end
        if id == 100 or id == 102 then return { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 5 } end
        return {}
      end
      C.TooltipLines = function() return { "x" }, true end
      ns.Quests.RewardItems = function()
        local out = {}
        for _, q in ipairs(_QUESTS) do
          if not _DONE[q.qid] then
            out[#out + 1] = { id = q.id, link = _ITEMS[q.id][2], quest = q.title, questID = q.qid, level = 20 }
          end
        end
        return out
      end
    end''')(ns)
    L.execute('_QUESTS = ' + QUESTS)

def settle(T, n=30, dt=0.2):
    for _ in range(n): T.tickWorker(1); T.advance(dt)
def names(R):
    p = R.Plan()
    return [p.quests[i].name for i in range(1, len(p.quests) + 1)]

# ---------------------------------------------------------------- session 1
L, ns, T = new_runtime(setup=ITEMS)
start(L, ns, T)
setup(L, ns)
R = ns.Research
ns.db.prices[101] = L.eval('{ p = 200, t = 1700000000 }')
ns.Fire(ns, "PRICES_CHANGED")
R.ForSlot(5, 3)
settle(T); T.advance(3); settle(T, 10)
print("-- session 1:", names(R), "best chest", R.BestNow(5) and R.BestNow(5).id)
saved = copy_into(L, ns.db)

# ---------------------------------------------------------------- A. a reload
print("-- A. reload: the quest rewards and the robe load late")
L, ns, T = new_runtime(setup=ITEMS)
G = L.globals()
G.CapybarasAlmanacDB = load_into(L, saved)
for i in (100, 101, 102): G._LATE[i] = True
start(L, ns, T, advance=1)
setup(L, ns)
R = ns.Research
check("at login: last session's rows at once", R.FromSaved() and sorted(names(R)) == ["Boots Quest", "Robe Quest"], names(R))
seen, best = [], []
# Passes in quick succession, as right after login.
for _ in range(40):
    T.tickWorker(1); T.advance(0.15)
    seen.append(tuple(sorted(names(R))))
    b = R.BestNow(5); best.append(b and b.id)
lost = [s for s in seen if s != ("Boots Quest", "Robe Quest")]
check("no quest row went away while their items loaded (%d passes)" % len(seen), not lost, lost[:3])
check("the chest's best find stayed the auction house robe", all(x == 101 for x in best), set(best))
T.advance(3); settle(T, 20)
check("the fresh answer took over (not the saved list)", not R.FromSaved() and R.Settled())
check("and it still has both quest rows, items still loading", sorted(names(R)) == ["Boots Quest", "Robe Quest"], names(R))
# The items arrive.
for i in (100, 101, 102):
    G._LATE[i] = None
    T.fire("GET_ITEM_INFO_RECEIVED", i, True)
T.advance(1.5); settle(T, 10)
check("loaded: same rows", sorted(names(R)) == ["Boots Quest", "Robe Quest"], names(R))
# A real reason: the boots quest is turned in.
G._DONE[901] = True
R.Invalidate("quest turned in")
settle(T, 20)
check("turned in: its row goes", names(R) == ["Robe Quest"], names(R))
check("no errors", not errors(ns), errors(ns))

# ---------------------------------------------------------------- B. asking
print("-- B. asking for items by time, not by pass")
L, ns, T = new_runtime(setup=ITEMS)
G = L.globals()
G._LATE[102] = True
start(L, ns, T)
setup(L, ns)
R = ns.Research
R.ForSlot(8, 3)
for _ in range(6):
    R.Invalidate("test"); T.tickWorker(3); T.advance(0.15)
check("6 passes in a second: asked once (%s)" % G._ASKED[102], G._ASKED[102] == 1)
check("and it still counts as loading", R.Waiting() >= 1)
for _ in range(20):
    R.Invalidate("test"); T.tickWorker(3); T.advance(1)
check("asked 3 times in all, then given up (%s)" % G._ASKED[102], G._ASKED[102] == 3)
# B2. In game (2026-12-04): an item's details "arrive" but it still reads as
# unknown. Clearing its count on arrival asked for it again at once, over
# and over (~74 arrivals a second), and the page sat on "Checking" for a
# minute. Now: not asked again for 30 s, and not counted as waiting.
L, ns, T = new_runtime(setup=ITEMS)
G = L.globals()
G._LATE[102] = True
start(L, ns, T)
setup(L, ns)
R = ns.Research
R.ForSlot(8, 3)
R.Invalidate("test"); T.tickWorker(3); T.advance(0.5)
asked = G._ASKED[102]
for _ in range(10):
    T.fire("GET_ITEM_INFO_RECEIVED", 102, True)   # "arrived", but still unknown
    R.Invalidate("test"); T.tickWorker(3); T.advance(2)
check("arrived but still unknown: not asked again for 30 s (%s, then %s)" % (asked, G._ASKED[102]), G._ASKED[102] == asked)
check("  and not counted as waiting", R.Waiting() == 0)
for _ in range(8):
    R.Invalidate("test"); T.tickWorker(3); T.advance(2)
check("  after 30 s: one more round (the game may have forgotten it)", G._ASKED[102] > asked)

# ---------------------------------------------------------------- C. order
print("-- C. steady order")
L, ns, T = new_runtime(setup=ITEMS)
start(L, ns, T)
R = ns.Research
mk = L.eval('function(n, s) return { name = n, score = s } end')
lst = L.eval('function(...) return { ... } end')
order = lambda out: [out[i].name for i in range(1, len(out) + 1)]
prev = L.table()
if R.SteadyOrder is None:
    check("steady order exists", False)
else:
  check("first time: best first", order(R.SteadyOrder(lst(mk("A", 100), mk("B", 95)), prev)) == ["A", "B"])
  check("B now 5% ahead: A stays first", order(R.SteadyOrder(lst(mk("B", 105), mk("A", 100)), prev)) == ["A", "B"])
  check("B now 20% ahead: B first", order(R.SteadyOrder(lst(mk("B", 120), mk("A", 100)), prev)) == ["B", "A"])
  check("a new row 1% ahead: after the shown ones", order(R.SteadyOrder(lst(mk("C", 121), mk("B", 120), mk("A", 100)), prev)) == ["B", "C", "A"])
  check("a new row well ahead: first", order(R.SteadyOrder(lst(mk("D", 200), mk("B", 120), mk("C", 121), mk("A", 100)), prev))[0:1] == ["D"])

# ---------------------------------------------------------------- D. one slot
print("-- D. an item arriving after the answer settled")
L, ns, T = new_runtime(setup=ITEMS)
G = L.globals()
G._LATE[102] = True
start(L, ns, T)
setup(L, ns)
R = ns.Research
R.ForSlot(5, 3)
settle(T); T.advance(3); settle(T, 10)
check("settled without the boots", R.Settled() and names(R) == ["Robe Quest"], names(R))
L.execute("_LOOKS = {}")
G._LATE[102] = None
T.fire("GET_ITEM_INFO_RECEIVED", 102, True)
took = None
for step in range(1, 41):
    T.advance(0.2); T.tickWorker(3)
    if "Boots Quest" in names(R): took = step * 0.2; break
check("its quest row is there within about a second (%s s)" % took, took is not None and took <= 1.4)
check("and the chest wasn't worked out again (robe looked at %s times)" % (G._LOOKS[100] or 0), not G._LOOKS[100])
check("no errors", not errors(ns), errors(ns))

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
