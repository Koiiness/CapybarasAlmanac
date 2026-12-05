# A recipe of yours you haven't learned gets a book badge in your bags:
# bright when you can learn it now, gray when your skill isn't there yet.
# (In game, 2026-12-05: "an icon for if you can learn a recipe would be good".)
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)

SETUP = r'''
_ITEMS = { [7978] = "Plans: Barbaric Iron Shoulders", [7979] = "Plans: Barbaric Iron Breastplate" }
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local n = id and _ITEMS[id]
  if not n then return end
  return n, "|cff1eff00|Hitem:" .. id .. "::|h[" .. n .. "]|h|r", 2, 32, 0, "Recipe", "Blacksmithing", 1, "", 0, 100, 9, 4
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
L.eval(r'''function(ns)
  ns.char.professions = { { name = "Blacksmithing", rank = 162 } }
  ns.char.recipes = { Blacksmithing = { list = { ["Copper Bracers"] = { learned = true } } } }
  ns.C.RecipeSkill = function(link) if tostring(link):find("item:7978") then return 135 end return 175 end
end''')(ns)
kind = L.eval('''function(ns, id)
  local item = { id = id, link = "|cff1eff00|Hitem:" .. id .. "::|h[x]|h|r", count = 1 }
  local k = ns.BagBadges.KindFor(item, 32)
  local a = ns.Disposition.Evaluate(item)
  return k, a and a.reason
end''')
k1, r1 = kind(ns, 7978)
k2, r2 = kind(ns, 7979)
print("   ", k1, r1, "|", k2, r2)
check("Blacksmithing 135 at 162: the bright book, 'you can learn now'", k1 == "LEARN" and "can learn now" in str(r1))
check("Blacksmithing 175 at 162: the gray book, and the skill it needs", k2 == "LEARN_LATER" and "Blacksmithing 175" in str(r2))
# In your bank (WoW's tabbed bank panel): the same badge. (In game,
# 2026-12-05: "bag icons dont show in bank?")
L.eval(r'''function(ns)
  local LINK = "|cff1eff00|Hitem:7978::|h[Plans: Barbaric Iron Shoulders]|h|r"
  C_Container = C_Container or {}
  C_Container.GetContainerItemLink = function(bag, slot) if bag == 6 and slot == 3 then return LINK end end
  ns.char.bags = {}
  ns.char.bank = { { id = 7978, link = LINK, count = 1, bag = 6, slot = 3 } }
  _BTN = CreateFrame("Button")
  _BTN.GetBankTabID = function() return 6 end
  _BTN.GetContainerSlotID = function() return 3 end
  BankPanel = CreateFrame("Frame", "BankPanel")
  BankPanel:Show()
  BankPanel.EnumerateValidItems = function() local done = false return function() if done then return end done = true return _BTN end end
  ns.BagBadges.Refresh()
end''')(ns)
T.advance(1)
btn = G._BTN
check("bank: the pattern there gets the bright book", btn.fcBadge is not None and btn.fcBadge.IsShown(btn.fcBadge))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
