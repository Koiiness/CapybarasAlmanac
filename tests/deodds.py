# Disenchant odds: Forever's table, refined by your own disenchants.
# Facts from Wowhead's Forever disenchant counts (2026-12-04): armor follows the
# table by item level; green weapons of item level 16-30 give Greater Magic
# Essence, never Lesser or Greater Astral. Your recorded disenchants nudge
# the odds (the table counts as 20 disenchants), instead of replacing them
# outright after 5 (in game: 2 shards in 7 weapon disenchants read as a 29%
# shard chance).
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
-- name, quality, item level, class (2 weapon / 4 armor), equip slot
_ITEMS = {
  [801] = { "Bronze Axe", 2, 23, 2, "INVTYPE_WEAPON" },
  [802] = { "Bronze Greatsword", 2, 28, 2, "INVTYPE_2HWEAPON" },
  [803] = { "Green Gloves", 2, 23, 4, "INVTYPE_HAND" },
  [804] = { "Green Shoulders", 2, 28, 4, "INVTYPE_SHOULDER" },
  [805] = { "Green Mace", 2, 33, 2, "INVTYPE_WEAPON" },
}
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], "|cff1eff00|Hitem:" .. id .. "::|h[" .. i[1] .. "]|h|r", i[2], i[3], 1, "", "", 1, i[5], 0, 100, i[4], 0, 2
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_Item.GetDetailedItemLevelInfo = function(x) return select(4, GetItemInfo(x)) end
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
DS = ns.Disposition
NAMES = {10939: "Greater Magic Essence", 10998: "Lesser Astral Essence", 11082: "Greater Astral Essence",
         10940: "Strange Dust", 11083: "Soul Dust", 10978: "Small Glimmering Shard", 11084: "Large Glimmering Shard",
         11134: "Lesser Mystic Essence"}

def odds(item):
    out = DS.DEOutcomes(item)[0]
    return {int(out[i].id): (round(out[i].chance, 3), out[i].min, out[i].max) for i in range(1, len(out) + 1)}, out

def ids(o): return set(o[0].keys())

L.eval("function(ns) ns.db.deLog = {} end")(ns)

# Weapons 21-30: Greater Magic Essence, not Astral; dust and shard as the table.
o = odds(801)
print("   Bronze Axe (23):", o[0])
check("weapon, item level 23: Greater Magic Essence, 75%", o[0].get(10939, (0,))[0] == 0.75)
check("  never Lesser Astral Essence", 10998 not in o[0])
check("  Strange Dust 20% and Small Glimmering Shard 5% (the band's own)", o[0].get(10940, (0,))[0] == 0.2 and o[0].get(10978, (0,))[0] == 0.05)
o = odds(802)
check("weapon, item level 28: Greater Magic Essence, not Greater Astral", 10939 in o[0] and 11082 not in o[0], o[0])
check("  Soul Dust and Large Glimmering Shard (26-30)", 11083 in o[0] and 11084 in o[0])
# Armor: the table by item level, unchanged.
o = odds(803)
check("armor, item level 23: Strange Dust 75%, Lesser Astral 20%, shard 5%",
      o[0].get(10940, (0,))[0] == 0.75 and o[0].get(10998, (0,))[0] == 0.2 and o[0].get(10978, (0,))[0] == 0.05, o[0])
o = odds(804)
check("armor, item level 28: Greater Astral Essence (only weapons differ)", 11082 in o[0] and 10939 not in o[0])
o = odds(805)
check("weapon, item level 33: Lesser Mystic Essence (as the table)", 11134 in o[0])

# Your disenchants refine the table: in game, 7 weapons of 21-25 gave Greater
# Magic Essence 5 times and Small Glimmering Shard twice.
L.eval('''function(ns)
  ns.db.deLog = { ["weapon:2:b21"] = { n = 7, mats = { [10939] = { 5, 7, 1, 2 }, [10978] = { 2, 2, 1, 1 } } } }
end''')(ns)
o = odds(801)
print("   with your 7:", o[0])
sh = o[0][10978][0]
check("2 shards in 7 nudge the shard chance up, not to 29%% (%.0f%%)" % (sh * 100), 0.05 < sh < 0.15)
check("  and no dust in 7 lowers dust, without ruling it out", 0.1 < o[0][10940][0] < 0.2)
total = sum(v[0] for v in o[0].values())
check("  chances still add up to 100%% (%.3f)" % total, abs(total - 1) < 0.001)
check("  says it includes your 7", o[1].recordedN == 7)
lines = DS.OddsLines(L.eval("function(o) return { deOutcomes = o } end")(o[1]))
last = str(lines[len(lines)])
check("its note: Forever's odds, with your 7 disenchants", "Forever's odds, with your 7 disenchants" in last, last)
# Many of your own: they take over.
L.eval('''function(ns)
  ns.db.deLog["weapon:2:b21"] = { n = 200, mats = { [10939] = { 150, 225, 1, 2 }, [10940] = { 40, 160, 4, 6 }, [10978] = { 10, 10, 1, 1 } } }
end''')(ns)
o = odds(801)
check("200 of yours: close to your own results (essence %.0f%%)" % (o[0][10939][0] * 100), abs(o[0][10939][0] - 0.75) < 0.02)
# Value: the expected amount uses the blend.
L.eval("function(ns) ns.db.deLog = {} end")(ns)
L.eval('''function(ns)
  local P = ns.Prices
  P.Market = function(id) return ({ [10939] = 1000, [10940] = 100, [10978] = 2000 })[id] end
end''')(ns)
v = DS.DEValue(801)[0]
want = 0.75 * 1.5 * 1000 + 0.2 * 5 * 100 + 0.05 * 1 * 2000
check("value of a 23 weapon: %d (want %d)" % (v, want), abs(v - want) < 1)
lines = DS.OddsLines(L.eval("function(o) return { deOutcomes = o } end")(DS.DEOutcomes(801)[0]))
check("no disenchants of yours: says so", "your own disenchants refine them" in str(lines[len(lines)]))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
