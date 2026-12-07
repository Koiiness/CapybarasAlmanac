# Items the bag advice must not tell you to sell to a vendor (or destroy). Lockboxes,
# class reagents and recipes all fell through to "Vendor" before (2026-12-05
# and -06): an item the Almanac had no rule for, with a vendor price, ended
# up sold. Each kind below is run through the advice as the game describes it.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_ITEMS = {
  -- name, quality, sell price, class, subclass, tooltip lines, equip slot
  [2512] = { "Rough Arrow", 1, 1, 6, 2, { "Rough Arrow", "Projectile" }, "INVTYPE_AMMO" },
  [1307] = { "Gold Pickup Schedule", 1, 0, 15, 0, { "Gold Pickup Schedule", "This Item Begins a Quest" }, "" },
  [4401] = { "Mechanical Squirrel Box", 1, 100, 15, 2, { "Mechanical Squirrel Box", "Use: Right Click to summon and dismiss your squirrel." }, "" },
  [5656] = { "Brown Horse Bridle", 1, 2000, 15, 5, { "Brown Horse Bridle", "Requires Riding (75)", "Use: Summons and dismisses a rideable Brown Horse." }, "" },
  [5175] = { "Earth Totem", 1, 0, 15, 0, { "Earth Totem", "Tools for Earth totem spells" }, "" },
  [6265] = { "Soul Shard", 1, 0, 15, 0, { "Soul Shard" }, "" },
  [5976] = { "Guild Tabard", 1, 250, 4, 0, { "Guild Tabard", "Tabard" }, "INVTYPE_TABARD" },
  [15196] = { "Private's Tabard", 1, 0, 4, 0, { "Private's Tabard", "Tabard" }, "INVTYPE_TABARD" },
}
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], "|cffffffff|Hitem:" .. id .. "::|h[" .. i[1] .. "]|h|r", i[2], 10, 0, "", "", 200, i[7], 0, i[3], i[4], i[5]
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_TooltipInfo = { GetHyperlink = function(link)
  local id = tonumber(tostring(link):match("item:(%d+)"))
  local out = {}
  for _, l in ipairs(_ITEMS[id] and _ITEMS[id][6] or {}) do out[#out + 1] = { leftText = l } end
  return { lines = out }
end }
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
ev = L.eval('function(ns, id, n) return ns.Disposition.Evaluate({ id = id, link = "|cffffffff|Hitem:" .. id .. "::|h[x]|h|r", count = n or 1 }) end')
def advice(id, cls, n=1):
    L.eval('function(ns, c) ns.char.class = c ns.db.chars = { me = ns.char } ns:Fire("KEEP_CHANGED") end')(ns, cls)
    a = ev(ns, id, n)
    return str(a.action), str(a.reason)
L.eval('function(ns) ns.Prices.SellPrice = function() end end')(ns)

cases = [
    ("a hunter's arrows", 2512, "HUNTER", 200),
    ("an item that starts a quest", 1307, "PALADIN", 1),
    ("a pet (Mechanical Squirrel Box)", 4401, "PALADIN", 1),
    ("a mount (Brown Horse Bridle)", 5656, "PALADIN", 1),
    ("a shaman's Earth Totem", 5175, "SHAMAN", 1),
    ("a warlock's Soul Shard", 6265, "WARLOCK", 3),
    ("a guild tabard", 5976, "PRIEST", 1),
    ("another tabard (Private's Tabard)", 15196, "PRIEST", 1),
]
for label, id, cls, n in cases:
    act, why = advice(id, cls, n)
    print("   %-34s %s  %s" % (label + ":", act, why))
    check(label + ": not the vendor, and not 'destroy it'", act != "VENDOR" and "destroy" not in why, (act, why))
# A non-hunter's arrows can go.
act, why = advice(2512, "PALADIN", 200)
print("   a paladin's arrows:", act, why)
check("a paladin's arrows: fine to sell (not kept as ammo)", act != "KEEP" or "ammo" not in why.lower(), (act, why))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
