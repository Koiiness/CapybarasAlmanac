# Overview quest and dungeon rows: their details show the reward items
# themselves (not the Gear page's pick for that slot), and 'Item details' opens
# the reward's tooltip. Made-up save + stubs; --nodev = player build.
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
    preQuestSingle = function(q) if q == 79976 then return { 79975 } elseif q == 701 then return { 699 } elseif q == 98823 then return { 95664 } elseif q == 501 then return { 500, 502 } end end,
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
L.execute("""
local R = _NS.Research
R.Settled = function() return true end
local cmp = { delta = 4, pct = 25, size = 25, slot = 3 }
local reward = { link = "|cff1eff00|Hitem:930001::|h[Battle Shoulders]|h|r", cmp = cmp, source = { kind = "quest" }, reqLevel = 28 }
R.Plan = function() return {
  quests = { { name = "Heart of Disruption", items = { { slot = 3, f = reward } }, pickup = true, questID = 99001, when = "now", score = 5 } },
  dungeons = { { name = "Razorfen Kraul", lo = 29, hi = 38, items = { { slot = 3, f = { link = "|cff0070dd|Hitem:930002::|h[Thornweaver Drape]|h|r", cmp = cmp, source = { kind = "dungeon" } } } }, when = "now", score = 4 } },
} end
_NS.Gear.Why = function(link) return "+8 Strength, +5 Stamina" end
_ROWS = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == 'table' and o.title then _ROWS[#_ROWS + 1] = o end return row(o, ...) end
_SHOWN = nil
ItemRefTooltip.SetHyperlink = function(self, l) _SHOWN = l end
""")
ns.OpenPage(ns, "Overview"); T.advance(0.3)
L.execute("_ROWS = {} _NS.RenderUI()")
rows = [G._ROWS[i] for i in range(1, len(G._ROWS)+1)]
q = [r for r in rows if "Heart of Disruption" in str(r.title)]
check("the quest row is on Overview", len(q) > 0)
if q:
    r = q[0]
    more = r.more() if callable(r.more) else r.more
    lines = [more[i] for i in range(1, len(more)+1)] if more else []
    print("   details:", lines[:2])
    check("its details show the reward itself, with why", any("Battle Shoulders" in l and "+8 Strength" in l for l in lines))
    acts = r.actions() if callable(r.actions) else r.actions
    labels = [acts[i].label for i in range(1, len(acts)+1)]
    print("   buttons:", labels)
    check("'Item details' (not the Gear page)", "Item details" in labels and "Gear details" not in labels)
    item = [acts[i] for i in range(1, len(acts)+1) if acts[i].label == "Item details"][0]
    item.onClick()
    check("it opens the reward's own tooltip", G._SHOWN and "Battle Shoulders" in G._SHOWN)
d = [r for r in rows if "Razorfen Kraul" in str(r.title)]
if d:
    r = d[0]
    more = r.more()
    lines = [more[i] for i in range(1, len(more)+1)]
    acts = r.actions()
    labels = [acts[i].label for i in range(1, len(acts)+1)]
    check("dungeon row: its upgrades listed, and the Gear page button says so", any("Thornweaver Drape" in l for l in lines) and "All upgrades (Gear page)" in labels)
else:
    check("dungeon row on Overview", False)
# Worth doing: a quest whose chain starts with a step you're too low for
# (The First Step needs level 32; you're 30) isn't one to "pick up" now.
L.execute("""
local Q = LibQuestieDB.Quest
local req = Q.requiredLevel
Q.requiredLevel = function(q) if q == 79975 then return 32 end return req(q) end
local P = _NS.PageKit
local sh = P.SubHeader
P.SubHeader = function(t, ...) _ROWS[#_ROWS + 1] = { title = '## ' .. tostring(t) } return sh(t, ...) end
""")
T.fire("QUEST_ACCEPTED", 1)   # (QuestDB's answers worked out again)
info = ns.QuestDB.Info(79976)
need = ns.QuestDB.LevelNeeded(info) if ns.QuestDB.LevelNeeded else None
check("the level it needs is its chain's first step's (%s)" % need, need == 32)
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_NS.SetPageSection('Quests', 'Worth') _ROWS = {} _NS.RenderUI()")
rows = [G._ROWS[i] for i in range(1, len(G._ROWS)+1)]
titles = [str(r.title) for r in rows]
w = [i for i, t in enumerate(titles) if "This Must Be The Place" in t]
later = [i for i, t in enumerate(titles) if t == "## In a few levels"]
print("   Worth doing:", [t[:60] for t in titles[:5]])
check("Worth doing: it's under 'In a few levels'", w and later and later[0] < w[0])
if w:
    r = rows[w[0]]
    check("its title doesn't say 'Pick up' (%s)" % str(r.title)[:50], not str(r.title).startswith("Pick up"))
    check("and 'at level 32' is on the right (%s)" % r.right, "at level 32" in str(r.right))
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs[:5]: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
