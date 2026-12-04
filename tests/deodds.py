# Disenchant odds: Forever's (fixed by item type, from the Forever guide:
# armor 75/20/5, weapons 20/75/5), never moved by your own rolls; a few dozen
# would only add luck (in game: 2 shards in 7 weapon disenchants). Your
# recorded results check WHICH material a band gives: one the table doesn't
# list, 3+ times, with the listed one never seen, is swapped in.
# Facts from Wowhead's Forever disenchant counts (2026-12-04): armor follows the
# table by item level; green weapons of item level 16-30 give Greater Magic
# Essence, never Lesser or Greater Astral.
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
# The odds only show when one of your characters enchants.
L.eval('''function(ns)
  ns.db.chars = ns.db.chars or {}
  ns.db.chars["Player-alt"] = { name = "Peaches", fullName = "Peaches Inacastle", class = "PRIEST", level = 34,
    professions = { { name = "Enchanting", rank = 120 } } }
end''')(ns)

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

# Your 7 in game (weapons 21-25): Greater Magic Essence 5 times, Small
# Glimmering Shard twice. The odds stay Forever's.
L.eval('''function(ns)
  ns.db.deLog = { ["weapon:2:b21"] = { n = 7, mats = { [10939] = { 5, 7, 1, 2 }, [10978] = { 2, 2, 1, 1 } } } }
end''')(ns)
o = odds(801)
print("   with your 7:", o[0])
check("2 shards in 7 don't change the odds: shard 5%, dust 20%, essence 75%",
      o[0][10978][0] == 0.05 and o[0][10940][0] == 0.2 and o[0][10939][0] == 0.75, o[0])
lines = DS.OddsLines(L.eval("function(o) return { deOutcomes = o } end")(o[1]))
last = str(lines[len(lines)])
check("its note: just Forever's odds", last.endswith("(Forever's odds)|r"), last)
# A material the table doesn't list, 3 times, the listed one never: swapped in.
L.eval('''function(ns)
  ns.db.deLog = { ["armor:2:b21"] = { n = 9, mats = { [10940] = { 6, 30, 4, 6 }, [11082] = { 3, 4, 1, 2 } } } }
end''')(ns)
o = odds(803)
print("   armor 21-25, Greater Astral 3 times:", o[0])
check("your results keep giving Greater Astral, never Lesser: Greater Astral at the essence's 20%",
      o[0].get(11082, (0,))[0] == 0.2 and 10998 not in o[0], o[0])
check("  dust and shard as the table", o[0][10940][0] == 0.75 and o[0][10978][0] == 0.05)
lines = DS.OddsLines(L.eval("function(o) return { deOutcomes = o } end")(o[1]))
last = str(lines[len(lines)])
check("  its note says why: your 9 disenchants give it, not the listed one", "your 9 disenchants of this kind give" in last and ", not " in last, last)
# Not enough to swap: only twice, or the listed one also showed up.
L.eval('''function(ns)
  ns.db.deLog = { ["armor:2:b21"] = { n = 8, mats = { [10940] = { 6, 30, 4, 6 }, [11082] = { 2, 3, 1, 2 } } } }
end''')(ns)
check("only twice: the table's essence stays", 10998 in odds(803)[0])
L.eval('''function(ns)
  ns.db.deLog = { ["armor:2:b21"] = { n = 10, mats = { [10940] = { 6, 30, 4, 6 }, [11082] = { 3, 4, 1, 2 }, [10998] = { 1, 1, 1, 1 } } } }
end''')(ns)
check("the listed one showed up too: it stays", 10998 in odds(803)[0])
# A dust never replaces an essence (different kind).
L.eval('''function(ns)
  ns.db.deLog = { ["armor:2:b21"] = { n = 5, mats = { [11083] = { 5, 7, 1, 2 } } } }
end''')(ns)
o = odds(803)
check("Soul Dust 5 times, Strange Dust never: dust swapped, essence untouched", 11083 in o[0] and 10940 not in o[0] and 10998 in o[0], o[0])
# Value: Forever's odds times the middle amount.
L.eval("function(ns) ns.db.deLog = {} end")(ns)
L.eval('''function(ns)
  local P = ns.Prices
  P.Market = function(id) return ({ [10939] = 1000, [10940] = 100, [10978] = 2000 })[id] end
end''')(ns)
v = DS.DEValue(801)[0]
want = 0.75 * 1.5 * 1000 + 0.2 * 5 * 100 + 0.05 * 1 * 2000
check("value of a 23 weapon: %d (want %d)" % (v, want), abs(v - want) < 1)
lines = DS.OddsLines(L.eval("function(o) return { deOutcomes = o } end")(DS.DEOutcomes(801)[0]))
check("no disenchants of yours: Forever's odds", "(Forever's odds)" in str(lines[len(lines)]))
# Nobody enchants: no odds (the disenchant value still shows elsewhere).
L.eval('''function(ns) ns.db.chars["Player-alt"] = nil end''')(ns)
a = L.eval("function(o) return { deOutcomes = o } end")(DS.DEOutcomes(801)[0])
check("none of your characters enchants: no odds", len(DS.OddsLines(a)) == 0)
L.eval('''function(ns) ns.char.professions = { { name = "Enchanting", rank = 1 } } end''')(ns)
check("you enchant: the odds show", len(DS.OddsLines(a)) > 0)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
