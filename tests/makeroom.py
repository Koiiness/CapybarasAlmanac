# Bags full (out in a dungeon): the Bags page's "Bags almost full" card, what to drop.
# Everything the advice doesn't keep, cheapest per bag slot first, each with
# "Pick up to delete": WoW doesn't let addons destroy items (DeleteCursorItem
# is protected: blocked in game on 2026-12-03), so it picks one stack up and
# the player drops it outside their bags, where WoW asks first.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
-- name, quality, sell price, class (15 misc / 4 armor / 0 consumable), equip slot, required level
_ITEMS = {
  [900] = { "Rough Scale", 0, 5, 15, "" },
  [901] = { "Broken Shield", 0, 40, 4, "INVTYPE_SHIELD" },
  [903] = { "Nice Bracers", 2, 300, 4, "INVTYPE_WRIST" },
  [6948] = { "Hearthstone", 1, 0, 15, "" },
  [1205] = { "Melon Juice", 1, 1, 0, "", 5 },
  [929] = { "Healing Potion", 1, 25, 0, "", 22 },
  [3827] = { "Mana Potion", 1, 40, 0, "", 32 },
}
local function link(id) local i = _ITEMS[id] return i and ("|cff9d9d9d|Hitem:" .. id .. "::::::::30:::::|h[" .. i[1] .. "]|h|r") end
_LINK = link
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if not i then return end
  return i[1], link(id), i[2], 20, i[6] or 1, i[4] == 4 and "Armor" or "Miscellaneous", "Junk", 20, i[5], 0, i[3], i[4], 0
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
-- (Protected in WoW: an addon calling it is blocked.)
DeleteCursorItem = function() error("ADDON_ACTION_BLOCKED: DeleteCursorItem") end
C_TooltipInfo = { GetHyperlink = function() return { lines = { { leftText = "Item" }, { leftText = "Sell Price" } } } end }
'''
L, ns, T = new_runtime(setup=SETUP)
T.level = 30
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
  put(7, 1205, 5)                                 -- level 5 water at 30: use it up (or drop it)
  put(8, 929, 2)                                  -- a potion for your level: kept
  put(9, 3827, 1)                                 -- a potion for level 32: kept for then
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
check("cheapest per bag slot first: water (5c), scales (25c a slot), shield, bracers", [x[0] for x in order] == [1205, 900, 901, 903])
# Low-level consumables: never "vendor" (worth more used up), but Make room may drop them.
def advice(i):
    a = ns.Disposition.Evaluate(L.eval("function(i) local b = ns.char.bags[i] return { id = b.id, link = b.link, count = b.count, bound = b.bound, noValue = b.noValue } end".replace("ns.char", "_NS.char"))(i))
    return str(a.action), str(a.reason)
G._NS = ns
for i, want in ((7, "worth more used up"), (8, "consumable you can use"), (9, "for level 32")):
    act, why = advice(i)
    check("consumable %d: keep (%s)" % (i, why), act == "KEEP" and want in why, (act, why))
check("the potions aren't on the Make room list", 929 not in [x[0] for x in order] and 3827 not in [x[0] for x in order])
check("your hearthstone isn't on the list (kept)", 6948 not in [x[0] for x in order])
check("the scales: 3 stacks, 3 bag slots", len(drop[2].spots) == 3)
ns.OpenPage(ns, "Bags"); T.advance(0.3)
# A card at the top of the Bags page (it was a tab: "Make room (0 free)";
# 2026-12-06: tab names too long), opening into what to drop.
L.eval('''function(ns)
  local P = ns.PageKit
  local sec, row = P.Section, P.Row
  _TABS, _ROOM = {}, nil
  P.Section = function(name, label, order, ...) _TABS[#_TABS + 1] = tostring(label) return sec(name, label, order, ...) end
  P.Row = function(o, ...) if type(o) == "table" and o.key == "room" then _ROOM = o end return row(o, ...) end
  ns.RenderUI()
end''')(ns)
tabs = [G._TABS[i] for i in range(1, len(G._TABS) + 1)]
room = G._ROOM
print("   tabs:", tabs, "| card:", room and str(room.title))
check("no Make room tab", not any("Make room" in t for t in tabs), tabs)
check("a card at the top saying the bags are full", room is not None and "Bags almost full: 0 free slots" in str(room.title))
kids = room.children() if room is not None else None
rows = [kids[i] for i in range(2, len(kids) + 1)] if kids is not None else []
titles = [str(r.title) for r in rows]
print("   rows:", [t[-40:] for t in titles])
check("it opens into all four, water first, saying to use it up", len(rows) == 4 and "Melon Juice" in titles[0] and "use it up" in str(rows[0].sub), rows and str(rows[0].sub))
# Pick up to delete: one stack onto the cursor, never destroyed by the addon.
acts = rows[1].actions
check("its button says what happens", acts[1].label == "Pick up to delete")
acts[1].onClick()
cur = G._CURSOR
check("click: the first stack is on your cursor (%s)" % (cur and (cur.bag, cur.slot),), cur is not None and cur.bag == 0 and cur.slot == 1)
# Moved since the list was drawn: never picks up what's there now.
L.execute("_CURSOR = nil _SLOTS[0][1] = { id = 903, count = 1 }")
acts[1].onClick()
cur = G._CURSOR
check("its first slot now holds something else: picks up the next stack (%s)" % (cur and (cur.bag, cur.slot),), cur is not None and cur.slot == 2)
L.execute("_CURSOR = nil _SLOTS[0][2] = nil _SLOTS[0][3] = nil")
acts[1].onClick()
check("all moved: nothing picked up", G._CURSOR is None)
L.execute("_ROOM = nil _TABS = {} C_Container.GetContainerNumFreeSlots = function() return 10, 0 end")
L.eval("function(ns) ns.RenderUI() end")(ns)
check("bags with room: no card", G._ROOM is None)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0, ns.db.errors and [str(ns.db.errors[i].msg)[:150] for i in range(1, len(ns.db.errors) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
