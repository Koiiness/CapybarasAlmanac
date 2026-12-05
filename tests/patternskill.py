# The skill a recipe needs: the pattern's own "Requires Blacksmithing (135)"
# (Forever's), not AtlasLoot's learn skill (Classic's 160). In game
# (2026-12-04, PC): Plans: Barbaric Iron Shoulders said 135 while the
# Almanac said "Get it from Blacksmithing 160 (you're 159)".
# A trainer you've visited still wins; AtlasLoot is the last resort.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_PATTERN = 7914
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  if id == _PATTERN then return "Plans: Barbaric Iron Shoulders", "|cff1eff00|Hitem:7914::|h[Plans: Barbaric Iron Shoulders]|h|r", 2, 32, 0, "Recipe", "Blacksmithing", 1, "", 0, 100, 9, 4 end
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_TooltipInfo = { GetHyperlink = function(link)
  if tostring(link):find("item:7914") then return { lines = { { leftText = "Plans: Barbaric Iron Shoulders" }, { leftText = "Requires Blacksmithing (135)" } } } end
  return { lines = {} }
end }
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
PR = ns.Professions
L.eval(r'''function(ns)
  ns.QuestDB.PatternSources = function(name) if name == "Barbaric Iron Shoulders" then return { itemID = _PATTERN, vendors = {}, drops = {}, quests = {}, objects = {} } end end
  ns.char.professions = { { name = "Blacksmithing", rank = 159 } }
  -- AtlasLoot's learn skill for it: Classic's 160.
  _G.AtlasLoot = { Data = { Profession = {
    GetCraftSpellForCreatedItem = function() return 9811 end,
    GetProfessionData = function() return { nil, nil, 160, 185, 210 } end } } }
end''')(ns)
t = PR.TrainInfo("Barbaric Iron Shoulders", 7913, "Blacksmithing")
print("   train:", t and (t.skill, t.have, t.gap))
check("the pattern's 135, not AtlasLoot's 160", t is not None and t.skill == 135)
check("  so at 159 you can learn it now (no gap)", t is not None and t.gap == 0)
how, gap = ns.Research.CraftHow(L.eval('function() return { kind = "craft", recipe = "Barbaric Iron Shoulders", prof = "Blacksmithing", mine = true, learned = false } end')(), 7913)
print("   how:", how)
check("  the Gear page's line: Blacksmithing 135, no 'you're 159'", "Blacksmithing 135" in str(how) and "you're" not in str(how) and gap == 0)
# A trainer you've visited wins.
L.eval('function(ns) ns.db.trainer = { ["Barbaric Iron Shoulders"] = { skill = 140, prof = "Blacksmithing" } } end')(ns)
check("a visited trainer's number wins", PR.TrainInfo("Barbaric Iron Shoulders", 7913, "Blacksmithing").skill == 140)
L.eval('function(ns) ns.db.trainer = {} end')(ns)
# No pattern (a trainer recipe you haven't seen at a trainer): AtlasLoot's.
t = PR.TrainInfo("Some Trainer Recipe", 7913, "Blacksmithing")
check("no pattern: AtlasLoot's number", t is not None and t.skill == 160)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
