# What gear your class can equip, and when. An "upgrade" you can't put on is a
# wrong fact. Classic rules Forever kept (its trainers teach them the same
# way, DataTraining.lua): hunters and shamans learn Mail at 40, warriors and
# paladins Plate at 40; weapons by class (weapon masters); shields only for
# warriors, paladins and shamans.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_ITEMS = {
  -- name, quality, req level, class, subclass, equip slot
  [9001] = { "Chainmail Vest", 2, 25, 4, 3, "INVTYPE_CHEST" },     -- mail
  [9002] = { "Plate Breastplate", 2, 40, 4, 4, "INVTYPE_CHEST" },  -- plate
  [9003] = { "Heavy Mace", 2, 25, 2, 5, "INVTYPE_2HWEAPON" },      -- 2h mace
  [9004] = { "Round Shield", 2, 25, 4, 6, "INVTYPE_SHIELD" },
  [9005] = { "Leather Vest", 2, 25, 4, 2, "INVTYPE_CHEST" },
}
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], "|cff1eff00|Hitem:" .. id .. "::|h[" .. i[1] .. "]|h|r", i[2], 30, i[3], "", "", 1, i[6], 0, 100, i[4], i[5]
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
_KNOWN = {}
IsPlayerSpell = function(id) return _KNOWN[id] == true end
IsSpellKnown = IsPlayerSpell
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
def can(id, cls, level, known=()):
    L.eval('function(ns, c) ns.char.class = c end')(ns, cls)
    T.level = level
    L.execute("_KNOWN = {}")
    for k in known: L.execute("_KNOWN[%d] = true" % k)
    r = L.eval('function(ns, id) local ok, why = ns.Gear.CanUse("|cff1eff00|Hitem:" .. id .. "::|h[x]|h|r") return { ok = ok, why = why } end')(ns, id)
    return bool(r.ok), (str(r.why) if r.why else None)

LEATHER, MAIL, PLATE = 9077, 8737, 750
# Hunters wear mail only from 40 (they learn Mail then).
ok, why = can(9001, "HUNTER", 30, (LEATHER,))
print("   hunter 30, mail vest (req 25):", ok, why)
check("a hunter at 30 can't wear a mail vest yet (Mail at 40)", (not ok) or (why and "40" in why), (ok, why))
ok, why = can(9001, "HUNTER", 40, (LEATHER, MAIL))
check("  at 40, with Mail learned: yes", ok and not why, (ok, why))
ok, why = can(9002, "PALADIN", 32, (MAIL,))
print("   paladin 32, plate (req 40):", ok, why)
check("a paladin at 32: plate is for level 40", (not ok) or (why and "40" in why), (ok, why))
ok, why = can(9005, "PRIEST", 30)
check("a priest can't wear leather", not ok, (ok, why))
ok, why = can(9003, "PRIEST", 30)
check("a priest can't use a two-handed mace", not ok, (ok, why))
ok, why = can(9003, "PALADIN", 30)
check("a paladin can use a two-handed mace", ok, (ok, why))
ok, why = can(9004, "ROGUE", 30)
check("a rogue can't use a shield", not ok, (ok, why))
ok, why = can(9004, "SHAMAN", 30)
check("a shaman can use a shield", ok, (ok, why))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
