# Training you can buy now: Overview says to go train, for your spec's spells (by
# spellbook tab) or brand-new ones; ranks only for other specs never nag.
# Made-up save + stubs; --nodev = player build.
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
tdb = ns.db.trainingDB.MAGE if ns.db.trainingDB else None
check("guild sharing is gone: a guildmate's old entry is removed at login, yours stays",
      tdb is not None and tdb.spells["Guild Sent~Rank 1"] is None and tdb.spells["Mine Recorded~Rank 1"] is not None
      and tdb.by is None and ns.db.settings.guildShare is None)
L.execute("""
_ITEMS = {
  { name = "Holy Light", rank = "Rank 6", level = 30, cost = 13000 },
  { name = "Seal of Command", rank = "Rank 3", level = 30, cost = 13000 },
  { name = "Blessing of Protection", rank = "Rank 2", level = 30, cost = 13000 },
  { name = "Lay on Hands", rank = "Rank 2", level = 30, cost = 13000 },
  { name = "Exorcism", rank = "Rank 4", level = 32, cost = 15000 },
}
_NS.Training.Upcoming = function(upTo) local out = {} for _, s in ipairs(_ITEMS) do if s.level <= upTo then out[#out + 1] = s end end return 0, out end
_NS.Gear.SpellbookTabs = function() return { ["Holy Light"] = "Holy", ["Seal of Command"] = "Retribution", ["Blessing of Protection"] = "Protection" } end
_NS.GetSpec = function() return { name = "Retribution", role = "DPS", w = "dps" } end
""")
tn = ns.Training.TrainNow()
lst = [(tn.list[i].name, tn.list[i].forSpec, tn.list[i].new) for i in range(1, len(tn.list)+1)]
print("   ", lst, tn.forSpec, tn.spec)
check("only what you can train at your level (not level 32's)", all(n != "Exorcism" for n, _, _ in lst) and len(lst) == 4)
check("your spec's (Retribution) and brand-new spells first", lst[0][0] in ("Seal of Command", "Lay on Hands") and lst[1][0] in ("Seal of Command", "Lay on Hands") and tn.forSpec == 2)
check("other specs' ranks are marked, not counted as yours", ("Holy Light", False, False) in lst and ("Blessing of Protection", False, False) in lst)
L.execute("""
_DRAWN = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == 'table' then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. ' || ' .. tostring(o.sub) end return row(o, ...) end
""")
ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
row = [d for d in drawn if d.startswith("Train at your class trainer")]
print("   ", row[:1])
# (Short: your spec's spells by name; ranks and other specs are in its details.)
check("Overview: go train, your spec's spells by name", row and "Seal of Command" in row[0] and "Lay on Hands (new)" in row[0])
check("  short: no ranks, no other specs on the row", row and "Rank" not in row[0] and "other specs" not in row[0] and "Holy Light" not in row[0])
tn = ns.Training.TrainNow()
check("cost for your spec's spells kept apart from the total", tn.specCost == 26000 and tn.cost == 52000)
# Spellbook unreadable: nothing called "(new)".
L.execute("_TABS_SAVE = _NS.Gear.SpellbookTabs _NS.Gear.SpellbookTabs = function() return {} end")
tn = ns.Training.TrainNow()
check("spellbook not readable: nothing marked new", not any(tn.list[i].new for i in range(1, len(tn.list)+1)))
L.execute("_NS.Gear.SpellbookTabs = _TABS_SAVE")
# Only other specs' ranks left: no nagging.
L.execute("_ITEMS = { { name = 'Holy Light', rank = 'Rank 6', level = 30, cost = 13000 } } _DRAWN = {} _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("only other specs' ranks left: no reminder", not any(d.startswith("Train at your class trainer") for d in drawn))
L.execute("_ITEMS = {} _DRAWN = {} _NS.RenderUI()")
check("nothing to train: no reminder and no list", ns.Training.TrainNow() is None)
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs[:5]: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
