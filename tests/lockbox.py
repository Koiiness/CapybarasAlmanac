# Lockboxes never go to the vendor (in game, 2026-12-06: "why is it telling
# me to vendor a lockbox?"), and never to the auction house either: it won't
# take a locked one ("AH says I can't put it up for auction"). A rogue opens
# it through the trade window's "Will not be traded" slot: pick it yourself
# (rogue), or have your rogue or any rogue do it.
# An unlocked one (or a clam, a satchel: "<Right Click to Open>") says open it.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_ITEMS = {
  -- name, quality, sell price, class, subclass, tooltip lines
  [4633] = { "Heavy Bronze Lockbox", 1, 25, 15, 0, { "Heavy Bronze Lockbox", "Locked", "Requires Lockpicking (25)" } },
  [7973] = { "Big-mouth Clam", 1, 0, 15, 0, { "Big-mouth Clam", "<Right Click to Open>" } },
}
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], "|cffffffff|Hitem:" .. id .. "::|h[" .. i[1] .. "]|h|r", i[2], 20, 0, "Miscellaneous", "Junk", 1, "", 0, i[3], i[4], i[5]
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
ev = L.eval('function(ns, id, owner) return ns.Disposition.Evaluate({ id = id, link = "|cffffffff|Hitem:" .. id .. "::|h[x]|h|r", count = 1, owner = owner }) end')
def advice(id):
    L.eval("function(ns) ns:Fire(\"KEEP_CHANGED\") end")(ns)
    a = ev(ns, id, None)
    return str(a.action), str(a.reason)
def prices(p):
    L.eval('function(ns, t) ns.Prices.SellPrice = function(id) return t[id] end end')(ns, L.table_from(p))

L.eval('function(ns) ns.char.class = "PALADIN" ns.db.chars = { ["me"] = ns.char } end')(ns)
prices({})
act, why = advice(4633)
print("   paladin, no rogue, no price:", act, why)
check("a locked lockbox, nobody to open it, no AH price: not the vendor", act != "VENDOR", (act, why))
check("  it says a rogue can open it in the trade window", "rogue" in why.lower() and "will not be traded" in why.lower(), why)
prices({4633: 150})
act, why = advice(4633)
print("   with an AH price:", act, why)
check("with an AH price: still not the auction house (it won't take a locked box)", act == "KEEP" and "auction" not in why.lower(), (act, why))
check("  nor the vendor", act != "VENDOR", (act, why))
L.eval('''function(ns) ns.db.chars["Player-rogue"] = { name = "Sneaky", fullName = "Sneaky Mcstab", class = "ROGUE", level = 30 } end''')(ns)
act, why = advice(4633)
print("   with a rogue alt:", act, why)
check("with a rogue alt: they can pick it (no mailing claim)", act == "KEEP" and "Sneaky" in why and "mail" not in why, (act, why))
L.eval('function(ns) ns.db.chars["Player-rogue"] = nil ns.char.class = "ROGUE" end')(ns)
act, why = advice(4633)
print("   you're a rogue:", act, why)
check("you're a rogue: pick its lock yourself", act == "KEEP" and "pick" in why.lower(), (act, why))
L.eval('function(ns) ns.char.class = "PALADIN" end')(ns)
act, why = advice(7973)
print("   clam:", act, why)
check("something to open (Right Click to Open): open it", act == "KEEP" and "open it" in why.lower(), (act, why))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
