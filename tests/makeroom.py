# Bags full (out in a dungeon): the Bags page's Make room tab, what to drop.
# Everything the advice doesn't keep, cheapest per bag slot first, each with
# Delete, which asks first and deletes only what's still in that slot.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
-- name, quality, sell price, class (15 misc / 4 armor), equip slot
_ITEMS = {
  [900] = { "Rough Scale", 0, 5, 15, "" },
  [901] = { "Broken Shield", 0, 40, 4, "INVTYPE_SHIELD" },
  [903] = { "Nice Bracers", 2, 300, 4, "INVTYPE_WRIST" },
  [6948] = { "Hearthstone", 1, 0, 15, "" },
}
local function link(id) local i = _ITEMS[id] return i and ("|cff9d9d9d|Hitem:" .. id .. "::::::::30:::::|h[" .. i[1] .. "]|h|r") end
_LINK = link
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], link(id), i[2], 20, 1, i[4] == 4 and "Armor" or "Miscellaneous", "Junk", 20, i[5], 0, i[3], i[4], 0
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
-- What's really in each bag slot (the game's answer), and what was done.
_SLOTS = { [0] = {} }
_DONE = {}
_CURSOR = nil
C_Container = C_Container or {}
C_Container.GetContainerNumFreeSlots = function(bag) if bag == 0 then return 0, 0 end return 0, 0 end
C_Container.GetContainerItemInfo = function(bag, slot)
  local s = _SLOTS[bag] and _SLOTS[bag][slot]
  if not s then return end
  return { itemID = s.id, hyperlink = link(s.id), stackCount = s.count, quality = _ITEMS[s.id][2], isBound = s.bound, hasNoValue = _ITEMS[s.id][3] == 0 }
end
ClearCursor = function() _CURSOR = nil end
C_Container.PickupContainerItem = function(bag, slot) _CURSOR = { bag = bag, slot = slot } end
CursorHasItem = function() return _CURSOR ~= nil end
DeleteCursorItem = function() _DONE[#_DONE + 1] = _CURSOR.bag .. ":" .. _CURSOR.slot _CURSOR = nil end
C_TooltipInfo = { GetHyperlink = function() return { lines = { { leftText = "Item" }, { leftText = "Sell Price" } } } end }
_POPUP = nil
StaticPopup_Show = function(which, a, b, data) _POPUP = { which = which, a = a, b = b, data = data } end
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
L.eval(r'''function(ns)
  local bags = {}
  local function put(slot, id, count, bound)
    _SLOTS[0][slot] = { id = id, count = count, bound = bound }
    bags[#bags + 1] = { bag = 0, slot = slot, id = id, link = _LINK(id), count = count, quality = _ITEMS[id][2], bound = bound, noValue = _ITEMS[id][3] == 0 }
  end
  put(1, 900, 5) put(2, 900, 5) put(3, 900, 5)   -- 3 stacks of grey scales: 75c, 25c a slot
  put(4, 901, 1)                                  -- a grey shield: 40c
  put(5, 903, 1)                                  -- green bracers: 3s
  put(6, 6948, 1, true)                           -- your hearthstone: kept
  ns.char.bags = bags
  ns.UIShown = function() return true end
  _ROWS = {}
  local P = ns.PageKit
  local row = P.Row
  P.Row = function(o, ...) if type(o) == "table" and tostring(o.key or ""):find("^room:") then _ROWS[#_ROWS + 1] = o end return row(o, ...) end
end''')(ns)
drop = ns.Disposition.MakeRoom()
order = [(drop[i].id, drop[i].perSlot) for i in range(1, len(drop) + 1)]
print("   make room:", order)
check("cheapest per bag slot first: scales (25c a slot), shield, bracers", [x[0] for x in order] == [900, 901, 903])
check("your hearthstone isn't on the list (kept)", 6948 not in [x[0] for x in order])
check("the scales: 3 stacks, 3 bag slots", len(drop[1].spots) == 3)
ns.OpenPage(ns, "Bags"); T.advance(0.3)
# Its own tab (not at the top of the page): the tab says how many slots are free.
L.eval('''function(ns)
  local P = ns.PageKit
  local sec = P.Section
  _TABS = {}
  P.Section = function(name, label, order, ...) _TABS[#_TABS + 1] = tostring(label) return sec(name, label, order, ...) end
  _ROWS = {}
  ns.RenderUI()
end''')(ns)
tabs = [G._TABS[i] for i in range(1, len(G._TABS) + 1)]
print("   tabs:", tabs)
check("a tab of its own, saying the bags are full", "Make room (0 free)" in tabs)
check("not drawn on the other tabs", len(G._ROWS) == 0)
L.eval("function(ns) ns.SetPageSection('Bags', 'ROOM') _ROWS = {} ns.RenderUI() end")(ns)
rows = [G._ROWS[i] for i in range(1, len(G._ROWS) + 1)]
titles = [str(r.title) for r in rows]
print("   rows:", [t[-40:] for t in titles])
check("on its tab: all three, scales first", len(rows) == 3 and "Rough Scale" in titles[0])
# Delete asks first.
acts = rows[0].actions
acts[1].onClick()
pop = G._POPUP
check("Delete asks first (a confirm, nothing deleted yet)", pop is not None and pop.which == "CAPYBARASALMANAC_DELETE" and len(G._DONE) == 0)
check("and says what you'd lose", pop is not None and "75" in str(pop.b))
# Confirmed: every stack of it goes.
dlg = G.StaticPopupDialogs.CAPYBARASALMANAC_DELETE
dlg.OnAccept(L.table(), pop.data)
done = [G._DONE[i] for i in range(1, len(G._DONE) + 1)]
check("confirmed: its 3 stacks deleted (%s)" % done, done == ["0:1", "0:2", "0:3"])
# Moved since the list was drawn: never deletes what's there now.
L.execute("_DONE = {} _SLOTS[0][1] = { id = 903, count = 1 } _SLOTS[0][2] = { id = 900, count = 5 } _SLOTS[0][3] = { id = 900, count = 5 }")
dlg.OnAccept(L.table(), pop.data)
done = [G._DONE[i] for i in range(1, len(G._DONE) + 1)]
check("a stack moved away: only the two still there (%s)" % done, done == ["0:2", "0:3"])
L.execute("_ROWS = {} _TABS = {} C_Container.GetContainerNumFreeSlots = function() return 10, 0 end")
L.eval("function(ns) ns.RenderUI() end")(ns)
tabs = [G._TABS[i] for i in range(1, len(G._TABS) + 1)]
check("bags with room: the tab is just 'Make room'", "Make room" in tabs and not any("free)" in t for t in tabs), tabs)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0, ns.db.errors and [str(ns.db.errors[i].msg)[:150] for i in range(1, len(ns.db.errors) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
