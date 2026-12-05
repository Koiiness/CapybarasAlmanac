import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import *
fails = []
nchecks = [0]
def check(name, cond):
    nchecks[0] += 1
    print(('ok   ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)
def errors(ns):
    out = []
    e = ns.db.errors
    if e:
        for i in range(1, len(e) + 1): out.append((e[i].where, str(e[i].msg)[:200]))
    return out

# ------------------------------------------------------------------ journal
print("-- journal")
def db_with(L, src):
    return L.eval('function() return ' + src + ' end')()
for label, journal, expect_build in [
    ("fresh old journal", '{ t = 1700000000 - 86400, class = 8, loot = { { id = 5, instance = "Deadmines" } }, instances = 3 }', True),
    ("stale old journal", '{ t = 1700000000 - 30 * 86400, class = 8, loot = { { id = 5, instance = "Deadmines" } }, instances = 3 }', False),
]:
    L, ns, T = new_runtime()
    L.globals().CapybarasAlmanacDB = db_with(L, '{ journal = ' + journal + ' }')
    start(L, ns, T)
    j = ns.db.journal
    e = j[8]
    check(label + ": moved into its class slot (v2)", j.v == 2 and e is not None and e.loot[1].id == 5 and j.loot is None)
    check(label + ": build %s" % ("kept" if expect_build else "unset (read again)"), (e.build == "11508") == expect_build)
# corrupt journal
L, ns, T = new_runtime()
L.globals().CapybarasAlmanacDB = db_with(L, '{ journal = "garbage" }')
start(L, ns, T)
check("corrupt journal -> fresh v2 table, no error", ns.db.journal.v == 2 and not errors(ns))
# scanning: per class, kept until the build changes
L.execute('''
_SCANS = 0
EJ_GetNumTiers = function() _SCANS = _SCANS + 1 return 1 end
EJ_SelectTier = function() end
EJ_GetInstanceByIndex = function(i) if i == 1 then return 100, "Wailing Caverns" end end
EJ_SelectInstance = function() end
EJ_GetNumLoot = function() return 1 end
C_EncounterJournal = { GetLootInfoByIndex = function() return { itemID = 6460 } end }
''')
ns.db.journal[2] = L.eval('{ t = 1, build = "11508", loot = { { id = 77 } }, instances = 1 }')   # a paladin's
ns.Research.ReadSources()
check("scan: this class read once, other class kept", G := None or (L.globals()._SCANS == 1 and ns.db.journal[8].loot[1].id == 6460 and ns.db.journal[2].loot[1].id == 77))
L2, ns2, T2 = new_runtime()
L2.globals().CapybarasAlmanacDB = load_into(L2, copy_into(L, ns.db))
L2.execute('''
_SCANS = 0
EJ_GetNumTiers = function() _SCANS = _SCANS + 1 return 1 end
EJ_SelectTier = function() end
EJ_GetInstanceByIndex = function(i) if i == 1 then return 100, "Wailing Caverns" end end
EJ_SelectInstance = function() end
EJ_GetNumLoot = function() return 1 end
C_EncounterJournal = { GetLootInfoByIndex = function() return { itemID = 6460 } end }
''')
start(L2, ns2, T2)
ns2.Research.ReadSources()
check("next session, same build: no rescan", L2.globals()._SCANS == 0)
L3, ns3, T3 = new_runtime()
L3.globals().CapybarasAlmanacDB = load_into(L3, copy_into(L, ns.db))
L3.execute('''
_SCANS = 0
EJ_GetNumTiers = function() _SCANS = _SCANS + 1 return 1 end
EJ_SelectTier = function() end
EJ_GetInstanceByIndex = function(i) if i == 1 then return 100, "Wailing Caverns" end end
EJ_SelectInstance = function() end
EJ_GetNumLoot = function() return 1 end
C_EncounterJournal = { GetLootInfoByIndex = function() return { itemID = 6460 } end }
''')
T3.build = 11600
start(L3, ns3, T3)
ns3.Research.ReadSources()
check("new game build: rescanned", L3.globals()._SCANS == 1 and ns3.db.journal[8].build == "11600")

# ------------------------------------------------------------------ QuestieDB
print("-- quest index")
QDB = r'''
_CALLS = { class = 0, questLevel = 0, IdsByName = 0, startedBy = 0 }
local items = {}   -- id -> { class, rl, quests }
for i = 1, 300 do items[1000 + i] = { 4, (i % 60) + 1, { 5000 + i } } end
for i = 1, 50 do items[3000 + i] = { 0, 10, nil } end   -- not gear
items[9001] = { 9, 0, nil, "Pattern: Bolt of Silk" }
items[9002] = { 9, 0, nil, "Plans: Iron Shield" }
local ids = {}
for id in pairs(items) do ids[#ids + 1] = id end
table.sort(ids)
_QIDS = {}
local quests = {}   -- q -> { ql, req, zone }
for i = 1, 300 do quests[5000 + i] = { (i % 60) + 1, (i % 60) + 1 - 4, 400 + (i % 7) } end
for q in pairs(quests) do _QIDS[#_QIDS + 1] = q end
table.sort(_QIDS)
_DONE = {}
LibQuestieDB = {
  Enum = { classKeys = {}, raceMaskById = {}, factionRaceMasks = { Alliance = 1, Horde = 2 } },
  Item = {
    GetAllIds = function() return _ITEMIDS or ids end,
    class = function(id) _CALLS.class = _CALLS.class + 1 return items[id] and items[id][1] end,
    requiredLevel = function(id) return items[id] and items[id][2] end,
    questRewards = function(id) return items[id] and items[id][3] end,
    name = function(id) return items[id] and items[id][4] end,
    vendors = function(id) if id == 9001 then return { 77 } end end,
    npcDrops = function() end, objectDrops = function() end,
    IdsByName = function(n) _CALLS.IdsByName = _CALLS.IdsByName + 1
      for id, it in pairs(items) do if it[4] == n then return { id } end end
      return {} end,
  },
  Quest = {
    GetAllIds = function() return _QIDS end,
    Exists = function(q) return quests[q] ~= nil or (q >= 5001 and q <= 5300) end,
    questLevel = function(q) _CALLS.questLevel = _CALLS.questLevel + 1 return quests[q] and quests[q][1] end,
    requiredLevel = function(q) return quests[q] and quests[q][2] end,
    startedBy = function() _CALLS.startedBy = _CALLS.startedBy + 1 return nil end,
    zoneOrSort = function(q) return quests[q] and quests[q][3] end,
    requiredRaces = function() return 0 end, requiredClasses = function() return 0 end,
    requiredSkill = function() return nil end, requiredMaxLevel = function() return 0 end,
    name = function(q) return "Quest " .. q end,
  },
  Npc = { name = function() return "Vendor Bob" end, zoneID = function() return 400 end, friendlyToFaction = function() return "AH" end,
          minLevel = function() return 30 end, maxLevel = function() return 30 end },
}
C_QuestLog = { IsQuestFlaggedCompleted = function(q) return _DONE[q] or false end }
C_Map = { GetAreaInfo = function(a) return "Area " .. a end }
bit = bit or { band = function(a, b) local r, m = 0, 1 while a > 0 and b > 0 do if a % 2 == 1 and b % 2 == 1 then r = r + m end a, b, m = math.floor(a/2), math.floor(b/2), m*2 end return r end }
'''
L, ns, T = new_runtime(setup=QDB)
T.level = 30
start(L, ns, T, advance=1)
ns.QuestDB.Ensure(); T.advance(200)   # (read when first needed: the research asks)
G = L.globals()
QD = ns.QuestDB
def rewards_set(QD):
    s = set()
    r = QD.rewards
    if r:
        for i in range(1, len(r) + 1): s.add((r[i].item, r[i].quest))
    return s
expected30 = {(1000 + i, 5000 + i) for i in range(1, 301) if 20 <= (i % 60) + 1 <= 35}
check("rewards: full scan answer (%d)" % len(rewards_set(QD)), rewards_set(QD) == expected30)
qi = ns.db.questIndex
check("rewards: saved for your levels (lo=%s hi=%s)" % (qi.rewards.lo, qi.rewards.hi), qi.v == 1 and qi.rewards.lo == 20 and qi.rewards.hi == 45 and qi.rewards.key == "1.1.6:352")
classCalls = G._CALLS['class']
# level up within the window: filter only
T.level = 31
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.Ensure(); T.advance(200)
expected31 = {(1000 + i, 5000 + i) for i in range(1, 301) if 21 <= (i % 60) + 1 <= 36}
check("rewards: level-up re-filters the saved index (no item rescan)", G._CALLS['class'] == classCalls and rewards_set(QD) == expected31)
# completed quests drop out
G._DONE[5000 + 25] = True   # i=25 -> rl 26
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.Ensure(); T.advance(200)
check("rewards: a completed quest drops out", (1025, 5025) not in rewards_set(QD) and G._CALLS['class'] == classCalls)
# level beyond the window: rescans once and widens
T.level = 34
qi.rewards.hi = 35   # pretend the window ended lower
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.Ensure(); T.advance(200)
check("rewards: level outside the window -> one rescan", G._CALLS['class'] > classCalls and ns.db.questIndex.rewards.hi == 49)
# corrupt entries -> rebuild, no error
classCalls = G._CALLS['class']
ns.db.questIndex.rewards = L.eval('{ key = "1.1.6:352", lo = "x", hi = {}, data = 5 }')
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.Ensure(); T.advance(200)
check("rewards: corrupt saved entry -> rebuilt", G._CALLS['class'] > classCalls and type(ns.db.questIndex.rewards.data) == str)
ns.db.questIndex = "junk"
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.Ensure(); T.advance(200)
check("rewards: corrupt questIndex -> rebuilt", ns.db.questIndex.v == 1 and ns.db.questIndex.rewards is not None)
# QuestieDB changes (size): rebuilt
classCalls = G._CALLS['class']
L.execute('_ITEMIDS = LibQuestieDB.Item.GetAllIds() ; _ITEMIDS = (function(t) local c = {} for i, v in ipairs(t) do c[i] = v end c[#c+1] = 99999 return c end)(_ITEMIDS)')
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.Ensure(); T.advance(200)
check("rewards: new QuestieDB size -> rebuilt", G._CALLS['class'] > classCalls and ns.db.questIndex.rewards.key == "1.1.6:353")
L.execute('_ITEMIDS = nil')
check("rewards: no errors", not errors(ns))

# zones
def zone_quests(QD):
    s = set()
    z = QD.zones
    if z:
        for i in range(1, len(z) + 1):
            qs = z[i].quests
            for j in range(1, len(qs) + 1): s.add(qs[j])
    return s
L, ns, T = new_runtime(setup=QDB)
T.level = 30
start(L, ns, T, advance=1)
ns.QuestDB.EnsureZones(); T.advance(300)
G = L.globals(); QD = ns.QuestDB
exp = {5000 + i for i in range(1, 301) if 27 <= (i % 60) + 1 <= 33}
check("zones: full scan answer (%d quests)" % len(zone_quests(QD)), zone_quests(QD) == exp)
zq = ns.db.questIndex.zones.Alliance
check("zones: saved for your levels (lo=%s hi=%s)" % (zq.lo, zq.hi), zq.lo == 27 and zq.hi == 43 and zq.key == "1.1.6:300")
ql0 = G._CALLS['startedBy']   # (read only when walking every quest; the level-up card reads a few levels)
T.level = 32
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.EnsureZones(); T.advance(300)
exp32 = {5000 + i for i in range(1, 301) if 29 <= (i % 60) + 1 <= 35}
check("zones: level-up re-filters the saved index (no quest rescan)", G._CALLS['startedBy'] == ql0 and zone_quests(QD) == exp32)
# req above level is honoured from the packed data
pz = L.eval('function(QD) local out = {} QD.UnpackZones(QD.PackZones({ { 77, 30, 30, 5 }, { 78, 30, 20, 5 } }), 1, 60, function(q, ql, req, z) out[#out+1] = q .. ":" .. ql .. ":" .. req .. ":" .. z end) table.sort(out) return table.concat(out, " ") end')(QD)
check("zones: pack/unpack keeps a required level that matters (%s)" % pz, pz == "77:30:30:5 78:30:0:5")
ns.db.questIndex.zones = L.eval('{ Alliance = { key = "1.1.6:300", lo = 1, hi = 60, data = "zz=garbage|1=:;" } }')
T.fire("PLAYER_LEVEL_UP"); ns.QuestDB.EnsureZones(); T.advance(300)
check("zones: garbage data -> no error", not errors(ns))
# AtlasLoot's dungeon list arriving while a scan runs: the scan is marked
# to run again (it sorted dungeon quests by the game's shorter list; in game,
# 2026-12-05, Scarlet Monastery and Razorfen Kraul lost their quests).
QD.zonesStale = True
L.eval('''function(ns)
  ns.db.questIndex.zones = nil   -- (the garbage above: a real scan)
  ns.Research.atlasDungeons = nil
  -- (It arrives while the scan is sorting quests.)
  local was = ns.QuestDB.Available
  ns.QuestDB.Available = function(...) ns.Research.atlasDungeons = ns.Research.atlasDungeons or {} return was(...) end
end''')(ns)
ns.QuestDB.EnsureZones(); T.advance(300)
check("zones: AtlasLoot's list arrived mid-scan -> scanned again", bool(QD.zonesStale))
ns.QuestDB.EnsureZones(); T.advance(300)
check("  and the next scan, with the list from the start, is current", not QD.zonesStale)

# ------------------------------------------------------------------ pattern names
print("-- pattern names")
L, ns, T = new_runtime(setup=QDB)
start(L, ns, T)
G = L.globals(); QD = ns.QuestDB
QD.nameIndexReady = True
a = QD.PatternSources("Bolt of Silk")
b = QD.PatternSources("Linen Bandage")   # trainer recipe: no pattern
check("names: looked up with the index", a is not None and a.itemID == 9001 and b is None and G._CALLS['IdsByName'] > 0)
T.fire("PLAYER_LOGOUT")
pn = ns.db.patternNames
check("names: saved as hashes (%s | %s)" % (pn.pos, pn.neg), pn.v == 1 and pn.key == "1.1.6:352" and "=" in pn.pos and "Bolt" not in pn.pos and len(pn.neg) == 6)
saved = copy_into(L, ns.db)
SLOWINDEX = QDB + "\nLibQuestieDB.Item.BuildNameIndexAsync = function() while true do coroutine.yield() end end\n"
L2, ns2, T2 = new_runtime(setup=SLOWINDEX)
L2.globals().CapybarasAlmanacDB = load_into(L2, saved)
start(L2, ns2, T2)
G2 = L2.globals(); QD2 = ns2.QuestDB
a2 = QD2.PatternSources("Bolt of Silk")
b2 = QD2.PatternSources("Linen Bandage")
check("names: next session answers without the index", a2 is not None and a2.itemID == 9001 and a2.vendors[1].name == "Vendor Bob" and b2 is None
      and G2._CALLS['IdsByName'] == 0 and not QD2.nameIndexReady and QD2.PatternKnown("Bolt of Silk") and QD2.PatternKnown("Linen Bandage"))
check("names: an unknown recipe still needs the index", QD2.PatternSources("Iron Shield") is None and not QD2.PatternKnown("Iron Shield"))
# a wrong saved answer (hash shared with another name) is checked against the name
L3, ns3, T3 = new_runtime(setup=SLOWINDEX)
db3 = load_into(L3, saved)
h = L3.eval('function(ns, n) return ns.Hash36(n) end')
L3.globals().CapybarasAlmanacDB = db3
start(L3, ns3, T3)
ns3.db.patternNames.pos = h(ns3, "Iron Shield") + "=" + L3.eval('function(ns) return ns.B36(9001) end')(ns3)
L3.execute('local ns = ...')
check("names: a saved answer whose name doesn't match isn't used", ns3.QuestDB.PatternSources("Iron Shield") is None and not ns3.QuestDB.PatternKnown("Iron Shield"))
# QuestieDB changed -> started over
L4, ns4, T4 = new_runtime(setup=QDB)
L4.globals().CapybarasAlmanacDB = load_into(L4, saved)
L4.globals()._TEST.versions.QuestieDB = "1.1.7"
start(L4, ns4, T4)
check("names: new QuestieDB version -> saved answers dropped", not ns4.QuestDB.PatternKnown("Bolt of Silk") and ns4.db.patternNames.key == "1.1.7:352")
L5, ns5, T5 = new_runtime(setup=QDB)
L5.globals().CapybarasAlmanacDB = load_into(L5, '{ patternNames = { v = 1, key = "1.1.6:352", pos = 7, neg = {} } }')
start(L5, ns5, T5)
check("names: corrupt saved table -> no error", ns5.QuestDB.PatternSources("Bolt of Silk") is None and not errors(ns5))

# ------------------------------------------------------------------ pattern drops (AtlasLoot)
print("-- pattern drops")
AL = r'''
_INSTANT = 0
C_Item = C_Item or {}
C_Item.GetItemInfoInstant = function(id) _INSTANT = _INSTANT + 1 return id, "", "", "", 0, (id >= 9000 and 9 or 4) end
_NAMES = { [9001] = "Pattern: Bolt of Silk", [9002] = "Plans: Iron Shield", [100] = "Robe" }
C_Item.GetItemInfo = function(id) id = tonumber(id) or tonumber(tostring(id):match("item:(%d+)")) local n = _NAMES[id] if n then return n, "|Hitem:" .. id .. "|h[" .. n .. "]|h" end end
'''
def atlas(L, ns):
    L.eval('''function(R)
      R.atlas = { { id = 100, instance = "Deadmines" }, { id = 9001, instance = "Scholomance", boss = "Ras" }, { id = 9002, instance = "Uldaman" } }
      R.atlasByItem = {} for _, e in ipairs(R.atlas) do R.atlasByItem[e.id] = e end
    end''')(ns.Research)
L, ns, T = new_runtime(setup=AL)
start(L, ns, T); atlas(L, ns)
d = ns.Research.PatternDrop("Bolt of Silk")
check("drops: built from names", d is not None and d.instance == "Scholomance" and ns.db.patternDrops.key == "v1.5.0:3")
saved = copy_into(L, ns.db)
L2, ns2, T2 = new_runtime(setup=AL)
L2.globals().CapybarasAlmanacDB = load_into(L2, saved)
start(L2, ns2, T2); atlas(L2, ns2)
L2.execute('_NAMES[9001] = nil _NAMES[9002] = nil')   # names not loaded this session
d2 = ns2.Research.PatternDrop("bolt of silk"); n2 = ns2.Research.PatternDrop("Runecloth Bag")
check("drops: next session answers from the saved index (no name loads)", d2 is not None and d2.instance == "Scholomance" and n2 is None and L2.globals()._INSTANT == 0)
L3, ns3, T3 = new_runtime(setup=AL)
L3.globals().CapybarasAlmanacDB = load_into(L3, saved)
L3.globals()._TEST.versions.AtlasLootClassic = "v1.6.0"
start(L3, ns3, T3); atlas(L3, ns3)
d3 = ns3.Research.PatternDrop("Iron Shield")
check("drops: new AtlasLoot version -> rebuilt", d3 is not None and L3.globals()._INSTANT > 0 and ns3.db.patternDrops.key == "v1.6.0:3")
L4, ns4, T4 = new_runtime(setup=AL)
L4.globals().CapybarasAlmanacDB = load_into(L4, '{ patternDrops = { v = 1, key = "v1.5.0:3", map = { 1, 2 } } }')
start(L4, ns4, T4); atlas(L4, ns4)
check("drops: corrupt saved map -> rebuilt", ns4.Research.PatternDrop("Bolt of Silk") is not None and not errors(ns4))

# ------------------------------------------------------------------ Phase 3: the last gear list
print("-- saved gear list")
ITEMS = r'''
_ITEMS = {
  [100] = { "Robe", "|cff1eff00|Hitem:100::::::::20:::::|h[Robe]|h|r", 2, 20, 18, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 },
  [101] = { "Better Robe", "|cff0070dd|Hitem:101::::::::20:::::|h[Better Robe]|h|r", 3, 25, 19, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 900, 4, 1 },
  [200] = { "Old Shirt", "|cffffffff|Hitem:200::::::::20:::::|h[Old Shirt]|h|r", 1, 5, 1, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 10, 4, 1 },
}
C_Item = C_Item or {}
C_Item.GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  local i = id and _ITEMS[id]
  if i then return unpack(i) end
end
_INSTANT_LOC = {}
C_Item.GetItemInfoInstant = function(id) local loc = _INSTANT_LOC[id] if loc then return id, "", "", loc, 0, loc == "" and 0 or 4 end end
'''
# The research runs only while the window is open: pretend it is.
def window_open(L, ns):
    L.eval('function(ns) ns.UIShown = function() return true end end')(ns)
def gear_setup(L, ns):
    L.eval('''function(ns)
      local C = ns.C
      C.GetItemInfo = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
        local i = id and _ITEMS[id]
        if i then return unpack(i) end
        -- (Forever's own dungeon loot etc.: loaded, but not gear here.)
        if id then return "Thing " .. id, "|Hitem:" .. id .. "|h[Thing]|h", 1, 1, 1, "Misc", "Junk", 1, "", 0, 1, 15, 0 end
      end
      C.GetItemStats = function(link)
        local id = tonumber(tostring(link):match("item:(%d+)"))
        if id == 101 then return { ITEM_MOD_INTELLECT_SHORT = 20, ITEM_MOD_STAMINA_SHORT = 8 } end
        if id == 100 then return { ITEM_MOD_INTELLECT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 5 } end
        return {}
      end
      C.TooltipLines = function(l) return { "x" }, true end
    end''')(ns)
L, ns, T = new_runtime(setup=ITEMS)
start(L, ns, T)
gear_setup(L, ns)
window_open(L, ns)
R = ns.Research
check("no saved list: not settled before the research runs", not R.Settled())
ns.db.prices[100] = L.eval('{ p = 5000, t = 1700000000 }')
ns.Fire(ns, "GEAR_CHANGED")
R.ForSlot(5, 3)
for i in range(30): T.tickWorker(1); T.advance(0.2)
T.advance(2)
f = R.ForSlot(5, 3).ah[1]
lg = ns.db.lastGear
key = ns.CharKey(ns)
entry = lg and lg[key]
check("fresh answer settles (Robe for the chest)", R.Settled() and f is not None and f.id == 100)
check("saved for this character after it settled", entry is not None and lg.v == 1 and entry.list[1].n.startswith('5,100,') and entry.list[1].src.kind == "ah" and entry.sig == R.GearSig())
saved = copy_into(L, ns.db)

def session(saved_text, gear=None, level=20, build=False):
    L2, ns2, T2 = new_runtime(setup=ITEMS)
    L2.globals().CapybarasAlmanacDB = load_into(L2, saved_text)
    if gear:
        for slot, link in gear.items(): T2.gear[slot] = link
    T2.level = level
    start(L2, ns2, T2, advance=1)   # (before the gear snapshot and the research)
    gear_setup(L2, ns2)
    window_open(L2, ns2)
    return L2, ns2, T2
L2, ns2, T2 = session(saved)
R2 = ns2.Research
s0 = R2.Settled()
f2 = R2.ForSlot(5, 3).ah[1]
check("next login, same gear/spec/level: shown at once", s0 and R2.FromSaved() and f2 is not None and f2.id == 100 and f2.link.find("Robe") > 0)
cmp = f2.cmp
check("its comparison is worked out for just that item (delta %s)" % (cmp and cmp.delta), cmp is not None and cmp.delta > 0 and cmp.slot == 5)
check("Best now picks it", R2.BestNow(5) is not None and R2.BestNow(5).id == 100)
# the first gear snapshot (unchanged gear) keeps it
T2.advance(5)
check("first look at unchanged gear keeps it", R2.FromSaved() and R2.Settled())
# gear changes -> dropped
T2.gear[5] = "|cffffffff|Hitem:200::::::::20:::::|h[Old Shirt]|h|r"
T2.fire("PLAYER_EQUIPMENT_CHANGED"); T2.advance(1)
check("gear changed: the saved list is never shown", not R2.FromSaved() and not R2.Settled())
# different level at login -> not shown
L3, ns3, T3 = session(saved, level=21)
check("different level: not shown", not ns3.Research.Settled() and not ns3.Research.FromSaved())
# different gear at login -> not shown
L4, ns4, T4 = session(saved, gear={ 1: "|Hitem:555::::::::20:::::|h[Hat]|h" })
check("different gear: not shown", not ns4.Research.Settled())
# different spec at login -> not shown
L5, ns5, T5 = session(saved)
ns5.char.specOverride = "Frost"
check("different spec: not shown", not ns5.Research.Settled())
# corrupt saved entries
L6, ns6, T6 = session(saved)
lg6 = ns6.db.lastGear
lg6[ns6.CharKey(ns6)].list = L6.eval('{ "junk", { n = 5 }, { n = "x,1", link = "y", src = { kind = "nope" } }, { n = "5,,,", link = "z", src = { kind = "ah" } } }')
check("corrupt entries: skipped, no error", ns6.Research.Settled() and ns6.Research.ForSlot(5, 3).ah[1] is None and not errors(ns6))
L7, ns7, T7 = session(saved)
ns7.db.lastGear = L7.eval('{ v = 99 }')
check("other version: ignored", not ns7.Research.Settled())
# a fresh answer replaces the saved one (and is saved)
L8, ns8, T8 = session(saved)
R8 = ns8.Research
check("session 3: saved shown", R8.FromSaved())
ns8.db.prices[101] = L8.eval('{ p = 9000, t = 1700000000 }')
ns8.Fire(ns8, "PRICES_CHANGED")
R8.ForSlot(5, 3)
for i in range(30): T8.tickWorker(1); T8.advance(0.2)
T8.advance(3)
e8 = ns8.db.lastGear[ns8.CharKey(ns8)]
check("fresh answer replaces the saved list on screen", not R8.FromSaved() and R8.Settled() and R8.ForSlot(5, 3).ah[1].id == 101)
check("and replaces it in the save", e8.list[1].n.startswith('5,101,'))
check("no errors in these sessions", not errors(ns2) and not errors(ns8))

print("-- loading")
def run_for(ns, R, T, secs):
    for _ in range(int(secs)):
        R.ForSlot(5, 3); T.tickWorker(3); T.advance(1)
def slow_items(L, ns):
    # 40 priced items whose details never arrive
    L.eval("""function(ns)
      local get = ns.C.GetItemInfo
      ns.C.GetItemInfo = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
        if id and id >= 7000 and id < 7100 then return nil end
        return get(x)
      end
      for i = 7000, 7039 do ns.db.prices[i] = { p = 100, t = 1700000000 } end
    end""")(ns)
# no saved answer: stays "Checking" past 15 s, gives up after ~60 s
L9, ns9, T9 = session(saved)
ns9.db.lastGear = L9.eval('{ v = 1 }')
slow_items(L9, ns9)
R9 = ns9.Research
run_for(ns9, R9, T9, 5)
check("loading, nothing saved: 'Checking' while items load (waiting %d)" % R9.Waiting(), not R9.Settled() and R9.Waiting() > 20)
run_for(ns9, R9, T9, 70)
check("loading: shows what it has once the items are given up on", R9.Settled())
# saved answer: shown the whole time while loading, then replaced when settled
L10, ns10, T10 = session(saved)
slow_items(L10, ns10)
R10 = ns10.Research
run_for(ns10, R10, T10, 5)
check("loading with a saved answer: the saved list stays on screen", R10.Settled() and R10.FromSaved() and R10.ForSlot(5, 3).ah[1].id == 100)
check("loading with a saved answer: tooltips already have candidates", R10.WhereFor(100) is not None)
L10.execute("local ns = ...")
L10.eval("function(ns) for i = 7000, 7039 do ns.db.prices[i] = nil end end")(ns10)
ns10.Fire(ns10, "PRICES_CHANGED")
run_for(ns10, R10, T10, 6)
check("items loaded: the fresh answer replaces it", R10.Settled() and not R10.FromSaved())

print("-- level band")
L11, ns11, T11 = session(saved, level=20)
R11 = ns11.Research
L11.eval("""function(ns)
  _ITEMS[300] = { "High Robe", "|Hitem:300|h[High Robe]|h", 2, 50, 45, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 }
  _ITEMS[301] = { "Dungeon Robe", "|Hitem:301|h[Dungeon Robe]|h", 2, 22, 21, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 }
  _ITEMS[302] = { "Raid Robe", "|Hitem:302|h[Raid Robe]|h", 2, 66, 60, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 }
  _ITEMS[303] = { "Far Robe", "|Hitem:303|h[Far Robe]|h", 2, 40, 0, "Armor", "Cloth", 1, "INVTYPE_CHEST", 0, 500, 4, 1 }
  ns.db.prices[300] = { p = 1, t = 1700000000 }
  ns.Research.atlas = { { id = 301, instance = "Wailing Caverns", lo = 17, hi = 24 }, { id = 302, instance = "Molten Core", raid = true },
                        { id = 303, instance = "Uldaman", lo = 41, hi = 51 } }
  ns.Research.atlasByItem = {}
end""")(ns11)
L11.execute('_INSTANT_LOC[7500] = "" _INSTANT_LOC[7501] = "INVTYPE_CHEST"')
L11.eval("function(ns) ns.db.prices[7500] = { p = 1, t = 1 } ns.db.prices[7501] = { p = 1, t = 1 } ns.char.recipes.Alchemy = { list = { Potion = { item = 7502, learned = true } } } end")(ns11)
L11.execute('_INSTANT_LOC[7502] = ""')
L11.eval("""function(ns) local get = ns.C.GetItemInfo ns.C.GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  if id and id >= 7500 and id <= 7502 then return nil end
  return get(x) end end""")(ns11)
ns11.Fire(ns11, "GEAR_CHANGED")
run_for(ns11, R11, T11, 5)
idx = R11.BuildIndex()
inidx = L11.eval("function(idx, id) for _, s in pairs(idx) do if s[id] then return true end end return false end")
check("band: a dungeon at your level is a candidate", inidx(idx, 301))
check("band: a dungeon 20 levels up, a raid, and AH gear needing level 45 are not", not inidx(idx, 303) and not inidx(idx, 302) and not inidx(idx, 300))
check("band: DungeonNow lo-2..hi+2 at 20 (22-30 yes, 23-30 no, 10-18 yes, 10-17 no); raid at 54 no, 55 yes",
      R11.DungeonNow(22, 30, False, 20) and not R11.DungeonNow(23, 30, False, 20) and R11.DungeonNow(10, 18, False, 20)
      and not R11.DungeonNow(10, 17, False, 20) and not R11.DungeonNow(50, 60, True, 54) and R11.DungeonNow(50, 60, True, 55))
L11.execute("""local get = nil""")
check("band: non-gear (known at once) isn't loaded; unknown gear is (waiting %d)" % R11.Waiting(), R11.Waiting() == 1)
check("no errors in loading/band sessions", not errors(ns9) and not errors(ns10) and not errors(ns11))
print("\n%d failure(s)" % len(fails))
n = nchecks[0]
print("PASS" if not fails else "SOME FAILED", n - len(fails), "/", n)
