# Quest chains on WoW: Forever's real quest data (tests/fixtures/
# forever_quests.json, read from the QuestieDB_Forever install), not made-up
# chains. Facts checked:
#   - Test of Lore is 8 steps: Faith, Endurance, Strength, then five quests
#     all named "Test of Lore" (each step is told apart, not five "Test of
#     Lore (first part)");
#   - its track matches the tour's (two done, one in the log, five to come);
#   - Hearts of Zeal needs Going, Going, Guano! first;
#   - Heart of Disruption's chain has both of Dalaran Patrols' prerequisites.
import sys, json
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

here = os.path.dirname(os.path.abspath(__file__))
Q = json.load(open(os.path.join(here, "fixtures", "forever_quests.json")))

def lua_list(v):
    return "nil" if not v else "{ " + ", ".join(str(x) for x in v) + " }"
rows = []
for k, r in Q.items():
    rows.append("[%s] = { name = %s, level = %d, zone = %d, single = %s, group = %s }" % (
        k, json.dumps(r["name"]), r["level"] or 0, r["zone"] or 0, lua_list(r["preSingle"]), lua_list(r["preGroup"])))
SETUP = "_Q = { " + ", ".join(rows) + " }\n" + r'''
_DONE, _LOG = {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return _DONE[q] or false end
C_QuestLog.GetLogIndexForQuestID = function(q) return _LOG[q] end
C_QuestLog.IsComplete = function() return false end
LibQuestieDB = {
  Quest = {
    name = function(q) return _Q[q] and _Q[q].name end,
    preQuestSingle = function(q) return _Q[q] and _Q[q].single end,
    preQuestGroup = function(q) return _Q[q] and _Q[q].group end,
    questLevel = function(q) return _Q[q] and _Q[q].level end,
    requiredLevel = function(q) return _Q[q] and _Q[q].level - 4 end,
    zoneOrSort = function(q) return _Q[q] and _Q[q].zone end,
    startedBy = function() return nil end, finishedBy = function() return nil end,
  },
  Npc = { name = function() end, zoneID = function() end },
  Item = {},
}
'''
L, ns, T = new_runtime(setup=SETUP)
T.level = 33
start(L, ns, T)
QD = ns.QuestDB
def chain(q):
    c = QD.Chain(q)
    return [(int(c.steps[i].id), str(c.steps[i].name), str(c.steps[i].state)) for i in range(1, len(c.steps) + 1)], c

steps, c = chain(1160)
print("   Test of Lore:", [(i, n) for i, n, _ in steps])
check("Test of Lore is 8 steps, in order", [i for i, _, _ in steps] == [1149, 1150, 1151, 1152, 1154, 6627, 1159, 1160], [i for i, _, _ in steps])
lore = [n for i, n, _ in steps if n.startswith("Test of Lore")]
check("  its five 'Test of Lore' steps are told apart", len(set(lore)) == 5, lore)
check("  and none is called 'first part' when it isn't the first", sum("first part" in n for n in lore) <= 1, lore)
L.execute("_DONE[1149] = true _DONE[1150] = true _LOG[1151] = 3")
steps, c = chain(1160)
states = [s for _, _, s in steps]
print("   after Faith and Endurance, Strength in the log:", states)
check("  its track: two done, one in your log, five to come", states == ["done", "done", "active"] + ["later"] * 5, states)
steps, _ = chain(1113)
check("Hearts of Zeal: Going, Going, Guano! first", [n for _, n, _ in steps] == ["Going, Going, Guano!", "Hearts of Zeal"], steps)
steps, _ = chain(96984)
ids = [i for i, _, _ in steps]
print("   Heart of Disruption:", [n for _, n, _ in steps])
check("Heart of Disruption: both of Dalaran Patrols' prerequisites come before it",
      544 in ids and 93680 in ids and ids.index(544) < ids.index(545) and ids.index(93680) < ids.index(545) and ids[-1] == 96984, ids)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
