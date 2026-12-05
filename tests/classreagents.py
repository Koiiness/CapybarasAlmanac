# Class spell reagents: never "sell" a priest's Light Feathers (Levitate).
# In game, 2026-12-05: the Almanac said to sell them on a priest. On another
# class it says which alt uses them; with nobody who does, the usual advice.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  if id == 17056 then
    return "Light Feather", "|cffffffff|Hitem:17056::::::::34:::::|h[Light Feather]|h|r", 1, 1, 0, "Miscellaneous", "Reagent", 20, "", 0, 2, 15, 1
  end
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_TooltipInfo = { GetHyperlink = function() return { lines = { { leftText = "Light Feather" } } } end }
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
DS = ns.Disposition
ev = L.eval('function(ns) return ns.Disposition.Evaluate({ id = 17056, link = "|cffffffff|Hitem:17056::::::::34:::::|h[Light Feather]|h|r", count = 12 }) end')
def advice():
    L.eval("function(ns) ns:Fire(\"KEEP_CHANGED\") end")(ns)
    a = ev(ns)
    return str(a.action), str(a.reason)
L.eval('function(ns) ns.char.class = "PRIEST" ns.db.chars = { ["me"] = ns.char } end')(ns)
act, why = advice()
print("   priest:", act, why)
check("a priest keeps Light Feathers: reagent for Levitate", act == "KEEP" and "Levitate" in why, (act, why))
L.eval('''function(ns)
  ns.char.class = "PALADIN"
  ns.db.chars["Player-alt"] = { name = "Peaches", fullName = "Peaches Inacastle", class = "PRIEST", level = 34 }
end''')(ns)
act, why = advice()
print("   paladin with a priest alt:", act, why)
check("a paladin with a priest alt: mail them to the priest", act == "KEEP" and "mail it to" in why and "Levitate" in why, (act, why))
# On a priest, looking at the paladin's bags: theirs, so mail it to the priest.
L.eval('function(ns) ns.char.class = "PRIEST" end')(ns)
other = L.eval('function(ns) return ns.Disposition.Evaluate({ id = 17056, link = "|cffffffff|Hitem:17056::::::::34:::::|h[Light Feather]|h|r", count = 3, owner = { class = "PALADIN", name = "Pally" } }) end')(ns)
print("   paladin's feathers, seen on the priest:", other.action, other.reason)
check("an alt's feathers: not 'reagent for your Levitate'", "your Levitate" not in str(other.reason), other.reason)
L.eval('function(ns) ns.char.class = "PALADIN" end')(ns)
L.eval('function(ns) ns.db.chars["Player-alt"] = nil end')(ns)
act, why = advice()
print("   nobody uses them:", act, why)
check("nobody uses them: not kept as a reagent", "Levitate" not in why and "Slow Fall" not in why, (act, why))
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
