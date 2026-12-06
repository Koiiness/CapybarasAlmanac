# Forever's talents as the game reports them (C_ClassTalents / C_Traits, one
# tree split into three by column), for a Frost mage who has Winter's Chill
# 5/5. A guildmate's Talents page (2026-12-06) still listed "Winter's Chill,
# ranks 2-5 of 5": the Almanac took it for rank 1. The ways the game's data
# could make a talent you have read low are tried here:
#   - the plain case (should just work);
#   - the same talent twice in the data (a second node, at a lower rank);
#   - the rank fields disagreeing (ranksPurchased lower than currentRank).
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

# name, column (x), row (y), max, ranks
ARCANE = [("Arcane Subtlety", 1020, 1620, 2, 0), ("Arcane Focus", 1620, 1620, 5, 0), ("Improved Arcane Missiles", 2220, 1620, 5, 0),
          ("Wand Specialization", 1020, 2220, 2, 0), ("Magic Absorption", 1620, 2220, 5, 0), ("Arcane Concentration", 2220, 2220, 5, 0)]
FIRE = [("Improved Fireball", 5020, 1620, 5, 0), ("Impact", 5620, 1620, 5, 0), ("Ignite", 6220, 1620, 5, 0),
        ("Flame Throwing", 5020, 2220, 2, 0), ("Improved Fire Blast", 5620, 2220, 3, 0), ("Incinerate", 6220, 2220, 2, 0)]
# The guildmate's 26 Frost points, with Winter's Chill 5/5.
FROST = [("Frost Warding", 9080, 1620, 2, 0), ("Improved Frostbolt", 9680, 1620, 5, 5), ("Ice Shards", 10280, 1620, 5, 4),
         ("Frostbite", 9080, 2220, 3, 2), ("Improved Frost Nova", 9680, 2220, 2, 0), ("Permafrost", 10280, 2220, 3, 0),
         ("Frost Channeling", 9080, 2820, 3, 1), ("Shatter", 9680, 2820, 3, 3), ("Improved Blizzard", 10280, 2820, 3, 0),
         ("Ice Lance", 9080, 3420, 1, 1), ("Cold Snap", 9680, 3420, 1, 1), ("Arctic Reach", 10280, 3420, 2, 0),
         ("Ice Block", 9080, 4020, 1, 0), ("Winter's Chill", 9680, 4020, 5, 5), ("Fingers of Frost", 10280, 4020, 2, 2),
         ("Improved Cone of Cold", 9080, 4620, 3, 0), ("Precision", 9680, 4620, 3, 0), ("Ice Barrier", 9680, 5220, 1, 1)]

def nodes_lua(extra=""):
    rows = []
    for i, (n, x, y, mx, r) in enumerate(ARCANE + FIRE + FROST):
        rows.append('{ id = %d, name = "%s", x = %d, y = %d, max = %d, purchased = %d, current = %d }' % (100 + i, n.replace('"', '\\"'), x, y, mx, r, r))
    return "_NODES = { " + ", ".join(rows) + " }\n" + extra

API = r'''
C_ClassTalents = { GetActiveConfigID = function() return 1 end }
C_Traits = {
  GetConfigInfo = function() return { treeIDs = { 1100 } } end,
  GetTreeNodes = function() local out = {} for _, n in ipairs(_NODES) do out[#out + 1] = n.id end return out end,
  GetNodeInfo = function(_, id)
    for _, n in ipairs(_NODES) do if n.id == id then
      return { ID = id, isVisible = n.visible ~= false, ranksPurchased = n.purchased, currentRank = n.current, activeRank = n.active,
               maxRanks = n.max, posX = n.x, posY = n.y, entryIDs = { id }, activeEntry = { entryID = id }, isAvailable = true }
    end end
  end,
  GetEntryInfo = function(_, id) return { definitionID = id } end,
  GetDefinitionInfo = function(id) for _, n in ipairs(_NODES) do if n.id == id then return { overrideName = n.name } end end end,
  GetTreeCurrencyInfo = function() return { { quantity = 0 } } end,
}
'''

def report(setup):
    L, ns, T = new_runtime(setup=nodes_lua(setup) + API)
    T.level = 35
    start(L, ns, T)
    r = ns.Spec.Report()
    trees = [r.trees[i] for i in range(1, len(r.trees) + 1)]
    names = [str(t.name) for t in trees]
    rem = []
    g = r.guide
    if g is not None:
        rem = [str(g.remaining[i].name) for i in range(1, len(g.remaining) + 1)]
    wc = None
    for t in trees:
        for i in range(1, len(t.talents) + 1):
            if str(t.talents[i].name) == "Winter's Chill": wc = (t.talents[i].rank, t.talents[i].max)
    return names, rem, wc, ns

# 1. Plain: Winter's Chill 5/5.
names, rem, wc, ns = report("")
print("   trees:", names, " WC:", wc, " still to take:", rem[:6])
check("the one tree splits into Arcane, Fire, Frost", names == ["Arcane", "Fire", "Frost"], names)
check("Winter's Chill reads 5/5", wc == (5, 5), wc)
check("  and isn't suggested", "Winter's Chill" not in rem, rem)

# 2. The same talent twice in the game's data: a second, unbought node
# (after the real one). It must not hide the 5 ranks you have.
names, rem, wc, ns = report('table.insert(_NODES, { id = 999, name = "Winter\'s Chill", x = 9680, y = 4020, max = 5, purchased = 1, current = 1 })\n')
print("   twice in the data, still to take:", rem[:6])
check("Winter's Chill twice in the data: still counted as had (5/5), not suggested", "Winter's Chill" not in rem, rem)

# 3. The rank fields disagree: ranksPurchased 1, currentRank 5.
names, rem, wc, ns = report('for _, n in ipairs(_NODES) do if n.name == "Winter\'s Chill" then n.purchased = 1 end end\n')
print("   purchased 1 / current 5, WC:", wc, " still to take:", rem[:6])
check("ranksPurchased 1 but currentRank 5: read as 5, not suggested", wc is not None and wc[0] == 5 and "Winter's Chill" not in rem, (wc, rem))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
