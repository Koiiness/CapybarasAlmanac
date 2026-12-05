# Recipes never go to the vendor (the owner, 2026-12-05: "basically all
# recipes, use, ah, or keep for guild bank usually"). One you know already,
# that nobody of yours needs: the auction house, even when it pays little; no
# price yet, or it may not sell: keep it for the guild bank. Ingredients
# aren't included: "vendor makes sense if you dont want to use them and the
# AH price is low". Meat when you cook: keep it.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_ITEMS = {
  -- name, quality, sell price, class, subclass
  [2697] = { "Recipe: Goretusk Liver Pie", 1, 25, 9, 5 },
  [769]  = { "Chunk of Boar Meat", 1, 4, 7, 8 },
  [2589] = { "Linen Cloth", 1, 13, 7, 5 },
  [2601] = { "Pattern: Gray Woolen Robe", 2, 250, 9, 2 },
}
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], "|cffffffff|Hitem:" .. id .. "::|h[" .. i[1] .. "]|h|r", i[2], 10, 0, "", "", 20, "", 0, i[3], i[4], i[5]
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_TooltipInfo = { GetHyperlink = function() return { lines = {} } end }
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
ev = L.eval('function(ns, id) return ns.Disposition.Evaluate({ id = id, link = "|cffffffff|Hitem:" .. id .. "::|h[x]|h|r", count = 1 }) end')
def advice(id):
    L.eval("function(ns) ns:Fire(\"KEEP_CHANGED\") end")(ns)
    a = ev(ns, id)
    return str(a.action), str(a.reason)
def prices(p):
    L.eval('function(ns, t) ns.Prices.SellPrice = function(id) return t[id] end end')(ns, L.table_from(p))

# You cook and know the recipe; the AH pays barely more than a vendor.
L.eval('''function(ns)
  ns.char.professions = { { name = "Cooking", rank = 60 } }
  ns.Professions.Recipe = function(prof, name) if name == "Goretusk Liver Pie" then return { learned = true } end end
end''')(ns)
prices({2697: 30, 769: 5, 2589: 15})
act, why = advice(2697)
print("   known recipe, AH 30c:", act, why)
check("a Cooking recipe you know: the auction house, not the vendor", act == "AH" and "recipe" in why, (act, why))
act, why = advice(769)
print("   meat, you cook:", act, why)
check("meat when you cook: keep it", act == "KEEP" and "Cooking" in why, (act, why))
act, why = advice(2589)
check("linen (not cooking) at 15c vs 13c: still the vendor", act == "VENDOR", (act, why))
# You don't cook: meat the AH barely pays for can go to the vendor.
L.eval('function(ns) ns.char.professions = {} end')(ns)
prices({769: 5})
act, why = advice(769)
print("   meat, no cook, AH 5c:", act, why)
check("meat, nobody cooks, AH barely more: the vendor is fine", act == "VENDOR", (act, why))
prices({})
act, why = advice(2697)
print("   recipe, no price:", act, why)
check("a recipe with no price: keep it for the guild bank (or list it)", act == "KEEP" and "guild bank" in why, (act, why))
# A Tailoring pattern nobody of yours uses: AH even below the vendor's 2s 50c.
prices({2601: 200})
act, why = advice(2601)
print("   tailoring pattern, AH 2s:", act, why)
check("a Tailoring pattern: the auction house, even under the vendor price", act == "AH", (act, why))
# Only one up, seen one day: it may not sell, so the guild bank.
L.eval('function(ns) ns.Prices.Demand = function() return 1, 1 end end')(ns)
act, why = advice(2601)
print("   may not sell:", act, why)
check("a recipe that may not sell: the guild bank, not the vendor", act == "KEEP" and "guild bank" in why, (act, why))
# A vendor's recipe for sale (not yours): no "guild bank" advice.
L.eval('function(ns) ns.Prices.SellPrice = function() end end')(ns)
a = L.eval('function(ns) return ns.Disposition.Evaluate({ id = 2601, link = "|cffffffff|Hitem:2601::|h[x]|h|r", count = 1, notOwned = true, atVendor = true }) end')(ns)
check("a recipe at a vendor: not told to put it in your guild bank", "guild bank" not in str(a.reason), a.reason)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
