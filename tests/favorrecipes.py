# Merchant's Favor recipes: each row says the skill and level it needs, and
# calls it an upgrade only if you could make and wear it soon. In game
# (2026-12-04, level 32, Blacksmithing 162): Thorium recipes all said
# "Makes a big upgrade for you", with no skill, level or cost.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)

SETUP = r'''
_ITEMS = { [9601] = { "Thorium Greatmace", 55 }, [9602] = { "Bronze Favor Helm", 30 } }
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], "|cff1eff00|Hitem:" .. id .. "::|h[" .. i[1] .. "]|h|r", 2, i[2] + 5, i[2], "Armor", "Plate", 1, "INVTYPE_HEAD", 0, 100, 4, 4
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
'''
L, ns, T = new_runtime(setup=SETUP)
T.level = 32
start(L, ns, T)
L.eval(r'''function(ns)
  ns.char.professions = { { name = "Blacksmithing", rank = 162 } }
  ns.char.recipes = { Blacksmithing = { list = {
    ["Thorium Greatmace"] = { item = 9601, learned = false, source = "Merchant's Favor Cost: 40" },
    ["Bronze Favor Helm"] = { item = 9602, learned = false, source = "Merchant's Favor Cost: 20" },
  } } }
  ns.Professions.TrainInfo = function(name)
    local skill = name == "Thorium Greatmace" and 265 or 160
    return { prof = "Blacksmithing", skill = skill, have = 162, gap = math.max(0, skill - 162) }
  end
  -- Both would be big upgrades over what you wear.
  ns.Gear.Compare = function() return { delta = 20, pct = 30 } end
  ns.Gear.IsUpgrade = function(cmp) return cmp ~= nil end
end''')(ns)
w = ns.Crates.WantedRecipes()
rows = [w[i] for i in range(1, len(w) + 1)]
byname = {str(r.name): r for r in rows}
th, he = byname.get("Thorium Greatmace"), byname.get("Bronze Favor Helm")
print("   order:", [str(r.name) for r in rows])
check("Thorium Greatmace (level 55, Blacksmithing 265): for later, not an upgrade", th is not None and th.far and not th.upgrade)
check("Bronze Favor Helm (level 30, Blacksmithing 160): an upgrade", he is not None and he.upgrade and not he.far)
check("the one you can use comes first", str(rows[0].name) == "Bronze Favor Helm")
check("each knows its level and skill", th.reqLevel == 55 and th.train.skill == 265 and he.cost == 20)
# A Favor recipe with no cost in its source text (QuestieDB said who sells
# it): the cost read at the vendor's window. (In game, 2026-12-05: no row
# showed its cost.)
L.eval(r'''function(ns)
  ns.char.recipes.Blacksmithing.list["Justicar's Gauntlet"] = { item = 9602, learned = false, source = "Sold by Stondry Darkhammer" }
  GetMerchantNumItems = function() return 2 end
  GetMerchantItemInfo = function(i) return ({ "Plans: Justicar's Gauntlet", "Coarse Thread" })[i] end
  GetMerchantItemCostInfo = function(i) return i == 1 and 1 or 0 end
  GetMerchantItemCostItem = function(i, j) return 1, 35, nil, "Merchant's Favor" end
end''')(ns)
n = ns.Crates.RecordFavorCosts()
check("the vendor's window: 1 Favor price recorded", n == 1 and ns.db.favorCost["Justicar's Gauntlet"] == 35)
w = ns.Crates.WantedRecipes()
jg = [w[i] for i in range(1, len(w) + 1) if str(w[i].name) == "Justicar's Gauntlet"]
check("  and its row shows 35 Favor", len(jg) == 1 and jg[0].cost == 35)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
