# Made-up save file (fixtures/saved_variables.lua) + WoW API and QuestieDB stubs; --nodev = player build.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lupa import lua51
from load import ADDON, HERE
import boot3
toc = [l.strip() for l in open(ADDON + 'CapybarasAlmanac.toc') if l.strip().endswith('.lua')]
DEV = '--nodev' not in sys.argv
L = lua51.LuaRuntime(unpack_returned_tuples=True)
L.execute(open(HERE + 'stubs.lua').read())
L.execute(boot3.EXTRA)
L.execute(open(HERE + 'profstubs2.lua').read())
L.execute('''
_DONE = {}
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a/2), math.floor(b/2), m*2 end return r end }
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return _DONE[q] or false end
local items = { [270866] = "Titan Relic", [276891] = "Spidersilk Pouch", [7978] = "Plans: Barbaric Iron Shoulders", [211527] = "Cozy Sleeping Bag", [9001] = "Plans: Favor Helm", [9002] = "Plans: Dropped Helm", [9003] = "Pattern: Vendor Robe" }
_CALLS = { npcName = 0, npcDrops = 0 }
LibQuestieDB = {
  Item = {
    questRewards = function() return nil end,
    name = function(id) return items[id] end,
    vendors = function(id) if id == 9001 then return { 77 } elseif id == 9003 then return { 78 } end end,
    npcDrops = function(id) if id == 270866 then return { 260326 } end _CALLS.npcDrops = _CALLS.npcDrops + 1 if id == 9002 then local t = {} for i = 1, 31 do t[i] = 100 + i end return t end end,
    objectDrops = function() end,
    questRewards = function(id) return ({ [276891] = { 96260 }, [7978] = { 2752 }, [211527] = { 79976 } })[id] end,
    IdsByName = function(n) for id, nm in pairs(items) do if nm == n then return { id } end end return {} end,
  },
  Quest = {
    name = function(q) return ({ [96260] = "Stronger than Steel", [2752] = "On Iron Pauldrons", [79976] = "This Must Be The Place", [79975] = "The First Step",
      [2951] = "The Sparklematic 5200!", [4601] = "The Sparklematic 5200!", [4602] = "The Sparklematic 5200!",
      [2953] = "More Sparklematic Action", [4603] = "More Sparklematic Action",
      [700] = "Blueleaf Tubers", [701] = "Mortality Wanes", [699] = "A Visit to Mother", [95664] = "Elder Knowledge", [98823] = "Earthen Echo", [500] = "Talk to Bob", [501] = "Bob's Errand", [502] = "Side Path" })[q] or ("Quest " .. q) end,
    startedBy = function(q)
      if q == 95664 then return { nil, nil, { 270866 } } end
      if q == 98823 then return { { 9087 } } end
      if q == 500 or q == 501 or q == 502 or q == 96260 or q == 2752 or q == 79975 or q == 700 or q == 699 then return { { 77 } } end
      if q == 79976 then return { nil, { 406918 } } end
      if q == 701 then return { { 78 } } end
    end,
    finishedBy = function(q) return { { 9087 } } end,
    preQuestSingle = function(q) if q == 97286 then return { 78124, 78127 } elseif q == 79976 then return { 79975 } elseif q == 701 then return { 699 } elseif q == 98823 then return { 95664 } elseif q == 501 then return { 500, 502 } end end,
    preQuestGroup = function(q) end,
    questLevel = function(q) return ({ [96260] = 29, [2752] = 32, [79976] = 32, [79975] = 30, [700] = 26, [701] = 30, [699] = 24 })[q] or 31 end,
    requiredLevel = function(q) return ({ [96260] = 23, [2752] = 32, [79976] = 14, [79975] = 14, [700] = 20, [701] = 25, [699] = 20 })[q] or 24 end,
    exclusiveTo = function(q) return ({ [2951] = { 4601, 4602 }, [4601] = { 2951, 4602 }, [4602] = { 2951, 4601 }, [2953] = { 4603 }, [4603] = { 2953 } })[q] end,
    specialFlags = function(q) if q == 2953 or q == 4603 then return 1 end return 0 end,
    Exists = function() return true end, requiredRaces = function() return 0 end, requiredClasses = function() return 0 end, requiredMaxLevel = function() return 0 end,
    zoneOrSort = function() return 16732 end, questFlags = function() return 0 end,
  },
  Npc = { name = function(n) _CALLS.npcName = _CALLS.npcName + 1 if n == 260326 then return "Relic Guardian" elseif n == 9087 then return "Bashana Runetotem" elseif n == 77 then return "Nina Surefire" elseif n == 78 then return "Some Vendor" end return "Mob " .. n end,
          zoneID = function(n) if n == 260326 then return 16732 elseif n == 9087 then return 1638 end return 400 end, friendlyToFaction = function() return "AH" end,
          minLevel = function() return 30 end, maxLevel = function() return 30 end },
}
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return ({ [16732] = "Excavation Site: Wetlands", [1638] = "Thunder Bluff" })[a] or ("Area " .. a) end
''')
L.execute(open(HERE + 'fixtures/saved_variables.lua', encoding='utf-8').read())
G = L.globals(); ns = L.table()
load = L.eval('function(src, name, ns) _FILE = name local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("CapybarasAlmanac", ns) end')
for f in toc:
    if f == 'Dev.lua' and not DEV: continue
    load(open(ADDON + f).read(), f, ns)
L.execute(open(HERE + 'profhook.lua').read())
P = G.P; T = G._TEST
def phase(name, fn):
    T.requests = 0
    P.start(); fn(); print("== " + name + "  (item requests %s)" % T.requests); print(P.stop())


T.fire("ADDON_LOADED", "CapybarasAlmanac")
T.fire("PLAYER_LOGIN"); T.fire("PLAYER_ENTERING_WORLD", True, False); T.advance(2)


T.level = 30
G._NS = ns
L.execute("SetPortraitTexture = function() end")
nErr0 = len(ns.db.errors or [])
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
QD = ns.QuestDB
check("Friend of the Library: not offered before you hand in a library book", not QD.Available(78150))
check("Greater Friend of the Library: not either", not QD.Available(79536))
check("other quests unaffected", QD.Available(96260))
L.execute("_DONE[78127] = true")
T.fire("QUEST_TURNED_IN", 78127, 0, 0)
check("after handing in a book: offered", QD.Available(78150))
L.execute(r"""
local Q, N = LibQuestieDB.Quest, LibQuestieDB.Npc
local names = { [78124] = "Nar'thalas Almanac", [78127] = "The Dalaran Digest", [78142] = "Goaz Scrolls" }
local qn, sb = Q.name, Q.startedBy
Q.preQuestSingle = (function(old) return function(q) if q == 97286 then return { 78124, 78127, 78142 } end return old(q) end end)(Q.preQuestSingle)
Q.name = function(q) return names[q] or qn(q) end
Q.startedBy = function(q) local o = ({ [78124] = 409496, [78127] = 409501, [78142] = 409717 })[q] if o then return { { 211022 }, { o } } end return sb(q) end
Q.objectives = function(q) local it = ({ [78124] = 209843, [78127] = 209844, [78142] = 209848 })[q] if it then return { nil, nil, { { it } } } end end
LibQuestieDB.Object = { spawns = function(o) return ({ [409496] = { [148] = { { 59.6, 22.2 } } }, [409501] = { [130] = { { 63.5, 63.2 } } }, [409717] = { [11] = { { 33.6, 47.9 } } } })[o] end,
  name = function() return "Scrolls" end }
local nn = N.name
N.name = function(n) if n == 211022 then return "Owen Thadd" end return nn(n) end
N.spawns = function(n) if n == 211022 then return { [1497] = { { 73.4, 33 } } } end return {} end
local ga = C_Map.GetAreaInfo
C_Map.GetAreaInfo = function(a) return ({ [148] = "Darkshore", [130] = "Silverpine Forest", [11] = "Wetlands", [1497] = "Undercity" })[a] or ga(a) end
GetZoneText = function() return "Wetlands" end
UnitFactionGroup = function() return "Horde", "Horde" end
_HAVE = {}
GetItemCount = function(id) return _HAVE[id] or 0 end
_NS.db.zoneLevels = { Horde = { zones = { { name = "Silverpine Forest", lo = 10, hi = 20 }, { name = "Darkshore", lo = 11, hi = 19 }, { name = "Wetlands", lo = 20, hi = 30 } }, hostile = { [148] = true } } }
""")
lib = ns.QuestDB.LibraryBooks()
bk = [(lib.books[i].name, lib.books[i].zone, lib.books[i].rank, lib.books[i].enemy) for i in range(1, len(lib.books)+1)]
print("   ", lib.handed, lib.total, bk, lib.librarian.name)
check("lists books not handed in (78127 is done)", [b[0] for b in bk] == ["Goaz Scrolls", "Nar'thalas Almanac"] and lib.handed == 1 and lib.total == 3)
check("the one in your zone first", bk[0][2] == 2)
check("enemy territory is marked", bk[1][3])
check("names the books handed in", list(lib.handedNames.values()) == ["The Dalaran Digest"])
check("your librarian: Owen Thadd", lib.librarian.name == "Owen Thadd" and lib.librarian.spot is not None)
L.execute("_HAVE[209843] = 1")
lib = ns.QuestDB.LibraryBooks()
check("a book in your bags comes first, to hand in", lib.books[1].name == "Nar'thalas Almanac" and lib.books[1].have)
# Newer clients: no global GetItemCount, only C_Item.GetItemCount.
L.execute("_OLD_GIC = GetItemCount GetItemCount = nil C_Item = C_Item or {} _OLD_CGIC = C_Item.GetItemCount C_Item.GetItemCount = function(id) return _HAVE[id] or 0 end")
lib = ns.QuestDB.LibraryBooks()
check("in your bags on clients with only C_Item.GetItemCount", lib.books[1].name == "Nar'thalas Almanac" and lib.books[1].have)
L.execute("C_Item.GetItemCount = nil")
L.execute("table.insert(_NS.char.bags, { id = 209843, link = 'x', count = 1 })")
lib = ns.QuestDB.LibraryBooks()
check("and from the addon's own bag list when neither answers", lib.books[1].name == "Nar'thalas Almanac" and lib.books[1].have)
L.execute("table.remove(_NS.char.bags) GetItemCount = _OLD_GIC C_Item.GetItemCount = _OLD_CGIC")
L.execute("""
_DRAWN = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == "table" then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. " || " .. tostring(o.sub) .. (o.sub2 and (" || " .. tostring(o.sub2)) or "") end return row(o, ...) end
""")
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_NS.SetPageSection('Quests', 'Worth') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("Worth doing doesn't repeat the Library tab", not any(d.startswith("Library books:") for d in drawn))
L.execute("_DRAWN = {} _NS.SetPageSection('Quests', 'Library') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
for d in drawn:
    if "ibrary" in d or "Hand in" in d: print("   row:", d[:220])
check("Quests, Library: books handed in", any("1 of 3 library books handed in" in d and "9 more for Friend of the Library (a neck)" in d for d in drawn))
check("Quests: hand in the one you carry to Owen Thadd in Undercity", any(d.startswith("Hand in Nar'thalas Almanac") and "Owen Thadd in Undercity" in d for d in drawn))
check("Quests: where the next one lies", any("Library book: Goaz Scrolls" in d and "Wetlands (34, 48)" in d for d in drawn))
L.execute("_DRAWN = {}")
ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
print("   ov:", [d.split(" || ")[0][:50] for d in drawn]); print("   book:", ns.QuestDB.LibraryBooks().books[1].have, ns.QuestDB.LibraryBooks().books[1].inLog)
info = ns.QuestDB.Info(78150)
print("   Friend of the Library:", info.books, info.needs, ns.Quests.WhereToStart(info))
check("Friend of the Library: 9 more books, not 'pick up from Owen'", info.books == 9 and "9 more library books" in ns.Quests.WhereToStart(info))
info2 = ns.QuestDB.Info(79536)
check("Greater Friend: 19 more books, not 'do Friend of the Library first'", info2.books == 19 and info2.needs is None)
check("Overview: hand in the book you carry", any(d.startswith("Hand in Nar'thalas Almanac") for d in drawn))
L.execute("_HAVE[209843] = 0 _DRAWN = {}")
ns.OpenPage(ns, "Quests"); T.advance(0.3); ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
print("   overview rows:", [d.split(" || ")[0] for d in drawn][:8])
# Where a book really is: recorded when you click it (its quest is offered),
# used for its row and pin from then on; and a checked-in-game note.
L.execute("""
_NS.db.bookSpots = nil
_NS.Pins.UiMap = function(area) return 1413 end
C_Map.GetPlayerMapPosition = function(map, unit) return { GetXY = function() return 0.4612, 0.3577 end } end
GetSubZoneText = function() return "Wailing Caverns" end
IsIndoors = function() return true end
""")
ns.QuestDB.RecordBookSpot(78142)
rec = ns.db.bookSpots[78142] if ns.db.bookSpots else None
check("clicking a book records where you stood, on its zone's map", rec is not None and abs(rec.x - 46.1) < 0.01 and abs(rec.y - 35.8) < 0.01 and rec.sub == "Wailing Caverns" and rec.indoors)
lib = ns.QuestDB.LibraryBooks()
b = [lib.books[i] for i in range(1, len(lib.books)+1) if lib.books[i].id == 78142]
check("the recorded spot wins over Questie's, and says you were inside", b and b[0].spot.x == rec.x and b[0].spot.recorded and "inside" in (b[0].hint or "") and "Wailing Caverns" in b[0].hint)
L.execute("C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.9, 0.9 end } end")
ns.QuestDB.RecordBookSpot(78142)
check("recorded once: a second click doesn't move it", abs(ns.db.bookSpots[78142].x - 46.1) < 0.01)
ns.QuestDB.RecordBookSpot(96260)
check("only library books are recorded", ns.db.bookSpots[96260] is None)
# Nearest first within a group: two books in "Elsewhere"; the nearer one
# (Nar'thalas Almanac, Darkshore) comes before Goaz Scrolls (Wetlands),
# though alphabetically it's second. Distance shows on the row.
L.execute("""
_SAVE = { zl = _NS.db.zoneLevels, gzt = GetZoneText, ui = _NS.Pins.UiMap, bm = C_Map.GetBestMapForUnit, pp = C_Map.GetPlayerMapPosition,
          wp = C_Map.GetWorldPosFromMapPos, v2 = CreateVector2D, bs = _NS.db.bookSpots, bh = _NS.Data.BookHints, bsp = _NS.Data.BookSpots }
_NS.db.zoneLevels = nil _NS.db.bookSpots = nil _NS.Data.BookSpots = nil
GetZoneText = function() return "Nowhere" end
_NS.Pins.UiMap = function(area) return area end
local OFF = { [148] = 0, [11] = 5000, [999] = 0 }
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
C_Map.GetBestMapForUnit = function() return 999 end
C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.2) end
C_Map.GetWorldPosFromMapPos = function(map, v) return 1, CreateVector2D(OFF[map] + v.x * 1000, v.y * 1000) end
""")
lib = ns.QuestDB.LibraryBooks()
order = [(lib.books[i].name, round(lib.books[i].dist or -1)) for i in range(1, len(lib.books)+1)]
print("   order:", order)
check("nearest first within a group, not alphabetical", [o[0] for o in order][:2] == ["Nar'thalas Almanac", "Goaz Scrolls"] and order[0][1] < order[1][1])
L.execute("""
_DRAWN = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == 'table' then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. ' || ' .. tostring(o.sub) .. (o.sub2 and (' || ' .. tostring(o.sub2)) or '') end return row(o, ...) end
""")
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_DRAWN = {} _NS.SetPageSection('Quests', 'Library') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("the row says how far it is", any("Nar'thalas Almanac" in d and "~100 yd away" in d for d in drawn))
L.execute("""
_NS.db.zoneLevels, GetZoneText, _NS.Pins.UiMap, C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition = _SAVE.zl, _SAVE.gzt, _SAVE.ui, _SAVE.bm, _SAVE.pp
C_Map.GetWorldPosFromMapPos, CreateVector2D, _NS.db.bookSpots, _NS.Data.BookHints, _NS.Data.BookSpots = _SAVE.wp, _SAVE.v2, _SAVE.bs, _SAVE.bh, _SAVE.bsp
""")
# A library book's tooltip and bag advice say what it's for.
a = ns.Disposition.Evaluate(L.table_from(dict(id=209848, link="|cffffffff|Hitem:209848::|h[Goaz Scrolls]|h|r", count=1, bound=True)))
print("   advice:", a and a.action, a and a.reason)
check("a library book's advice: bring it to the librarian, and how many more", a and a.action == "KEEP" and "library book" in a.reason and "Owen Thadd" in a.reason and "more for" in a.reason)
# Alliance: the same book goes to Garion Wendell in Stormwind.
L.execute("""
_OLD_FG, _OLD_NN, _OLD_NS, _OLD_GA = UnitFactionGroup, LibQuestieDB.Npc.name, LibQuestieDB.Npc.spawns, C_Map.GetAreaInfo
UnitFactionGroup = function() return "Alliance", "Alliance" end
LibQuestieDB.Npc.name = function(n) if n == 211033 then return "Garion Wendell" end return _OLD_NN(n) end
LibQuestieDB.Npc.spawns = function(n) if n == 211033 then return { [1519] = { { 48.9, 86.5 } } } end return _OLD_NS(n) end
C_Map.GetAreaInfo = function(a) if a == 1519 then return "Stormwind City" end return _OLD_GA(a) end
""")
adv = ns.QuestDB.BookAdvice()
print("   alliance:", adv)
check("Alliance: bring books to Garion Wendell in Stormwind City", adv and "Garion Wendell in Stormwind City" in adv)
L.execute("UnitFactionGroup, LibQuestieDB.Npc.name, LibQuestieDB.Npc.spawns, C_Map.GetAreaInfo = _OLD_FG, _OLD_NN, _OLD_NS, _OLD_GA")
# On WoW: Forever you loot the book itself: that records it too.
L.execute("LOOT_ITEM_SELF = 'You receive loot: %s.' C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.596, 0.222 end } end")
T.fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:209843::::::::30:::::::|h[Nar'thalas Almanac, Vol. 74]|h|r.")
check("looting a book records where you stood", ns.db.bookSpots[78124] is not None and abs(ns.db.bookSpots[78124].x - 59.6) < 0.01)
T.fire("CHAT_MSG_LOOT", "Someone receives loot: |cffffffff|Hitem:209844::::::::30:::::::|h[The Dalaran Digest]|h|r.")
check("someone else's loot isn't recorded", ns.db.bookSpots[78127] is None)
L.execute("_NS.db.bookSpots = nil _NS.Data.BookHints = { [78124] = 'in the cave at the entrance to Wailing Caverns' }")
lib = ns.QuestDB.LibraryBooks()
b = [lib.books[i] for i in range(1, len(lib.books)+1) if lib.books[i].id == 78124]
check("a checked-in-game note shows on the book", b and b[0].hint == "in the cave at the entrance to Wailing Caverns")
L.execute("_NS.Data.BookSpots = { [78124] = { 46.0, 36.5 } }")
lib = ns.QuestDB.LibraryBooks()
b = [lib.books[i] for i in range(1, len(lib.books)+1) if lib.books[i].id == 78124]
check("a corrected spot replaces Questie's where it's wrong", b and b[0].spot.x == 46.0 and b[0].spot.y == 36.5)
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
