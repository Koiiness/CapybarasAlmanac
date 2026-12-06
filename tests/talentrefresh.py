# Talents are read again after you spend a point. The trees are cached and
# cleared on WoW's talent events, but the game can still report the old rank
# right after them: read then, the stale trees stayed (in game, 2026-12-06:
# "talent trees don't update when you put the point into it, even after
# applying changes"). Now they're read again a moment later as well.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_RANK = 0
GetNumTalentTabs = function() return 1 end
GetTalentTabInfo = function(t) return "Retribution", "", _RANK end
GetNumTalents = function(t) return 1 end
GetTalentInfo = function(t, i) return "Vindication", "icon", 1, 1, _RANK, 3 end
UnitCharacterPoints = function() return 1 - _RANK end
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
C = ns.C
def rank():
    t = C.GetTalentTrees()
    return t.trees[1].talents[1].rank
check("before: Vindication 0", rank() == 0)
_seen = []
L.eval('function(ns) ns:Listen("TALENTS_READ", function() _TR = (_TR or 0) + 1 end) end')(ns)
# You apply a point: the event fires, but the game still says 0 for a moment,
# and the page reads the trees right then.
T.fire("TRAIT_CONFIG_UPDATED")
check("right after the event the game still says 0 (and that's read)", rank() == 0)
L.execute("_RANK = 1")
check("  the stale read is still what's kept for now", rank() == 0)
T.advance(2)
check("a moment later the trees are read again: Vindication 1", rank() == 1, rank())
check("  and the pages are told (TALENTS_READ)", (L.eval("_TR") or 0) >= 1)
# A note left about the Talents page carries what the game reported, and
# Share puts it in the text a guildmate pastes (they can't send their save).
L.eval('function(ns) ns.NotePage = function() return "Talents" end ns:AddNote("recommends Vindication but I have it") end')(ns)
n = L.eval("function(ns) return ns.db.notes[#ns.db.notes] end")(ns)
print("   note ctx:", n.ctx)
check("the note keeps the talents as the game reported them", n.ctx is not None and "Vindication 1/3" in str(n.ctx) and "Retribution 1" in str(n.ctx), n.ctx)
txt = str(L.eval("function(ns) return (ns.Share.Text()) end")(ns))
check("  and Share's text includes it", "Game says:" in txt and "Vindication 1/3" in txt, txt[-200:])
L.eval('function(ns) ns.NotePage = function() return "Gear" end ns:AddNote("other page") end')(ns)
n2 = L.eval("function(ns) return ns.db.notes[#ns.db.notes] end")(ns)
check("a note about another page has no talent snapshot", n2.ctx is None)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
