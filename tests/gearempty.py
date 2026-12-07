# What to chase with nothing to show: never 'Every slot is in good shape' when
# AtlasLoot or Questie is missing (a guildmate's empty page), even with tips
# hidden; names what's missing once; says so plainly when both are there.
# Made-up save file + stubs; --nodev = player build.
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

T.level = 34
G._NS = ns
L.execute("SetPortraitTexture = function() end")
nErr0 = len(ns.db.errors or [])
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
L.execute("""
_NOTES = {}
local P = _NS.PageKit
local note, tip = P.Note, P.Tip
P.Note = function(t, ...) _NOTES[#_NOTES + 1] = "NOTE " .. tostring(t) return note(t, ...) end
P.Tip = function(k, t, ...) _NOTES[#_NOTES + 1] = "TIP " .. tostring(t) return tip(k, t, ...) end
local R = _NS.Research
R.ForSlot = function() return { quest = {}, dungeon = {}, ah = {}, craft = {} } end
R.Settled = function() return true end
_NS.Gear.WeakSlots = function() return {} end
_NS.db.settings.knowWoW = true
""")
def notes():
    ns.OpenPage(ns, "Gear"); T.advance(0.3)
    L.execute("_NOTES = {} _NS.SetPageSection('Gear', 'Chase') _NS.RenderUI()")
    return [G._NOTES[i] for i in range(1, len(G._NOTES)+1)]
L.execute("_SAVED_ATLAS, _SAVED_QDB = AtlasLoot, LibQuestieDB AtlasLoot = nil LibQuestieDB = nil")
n = notes()
for x in n: print("   ", x[:200])
check("no AtlasLoot or Questie: never 'good shape'", not any("good shape" in x for x in n))
check("says what it can't see, as a note even with tips hidden", any(x.startswith("NOTE Without AtlasLoot, this only knows gear you've come across") and "Questie every quest reward" in x and "To fix it: install AtlasLoot Classic Forever; install Questie" in x for x in n))
check("said once, not repeated by the old install hints", not any(x.startswith("NOTE Dungeon loot: install") or x.startswith("NOTE Quests you haven") for x in n))
# Without them, the list is your own weakest pieces (a guildmate read her
# Azure Silk Hood, "6 levels behind", as something to go get): the note says
# so first, and the rows sit under their own heading.
L.execute("""
_ORDER = {}
local P = _NS.PageKit
local note, sub, row = P.Note, P.SubHeader, P.Row
P.Note = function(t, ...) _ORDER[#_ORDER + 1] = "NOTE " .. tostring(t) return note(t, ...) end
P.SubHeader = function(t, ...) _ORDER[#_ORDER + 1] = "HEAD " .. tostring(t) return sub(t, ...) end
P.Row = function(o, ...) if type(o) == 'table' then _ORDER[#_ORDER + 1] = "ROW " .. tostring(o.title) .. " || " .. tostring(o.sub) end return row(o, ...) end
_NS.Gear.WeakSlots = function() return { { slot = 1, gap = 6, ilvl = 29, link = "|cff0070dd|Hitem:4313::::::::35|h[Azure Silk Hood]|h|r" } } end
_NS.SetPageSection('Gear', 'Chase') _NS.RenderUI()
_NS.Gear.WeakSlots = function() return {} end
P.Note, P.SubHeader, P.Row = note, sub, row
""")
order = [str(G._ORDER[i]) for i in range(1, len(G._ORDER) + 1)]
for x in order: print("   ", x[:160])
iNote = next((i for i, x in enumerate(order) if x.startswith("NOTE Without AtlasLoot, this only knows gear you've come across")), None)
iHead = next((i for i, x in enumerate(order) if x == "HEAD Your weakest gear"), None)
iRow = next((i for i, x in enumerate(order) if x.startswith("ROW ") and "Azure Silk Hood" in x), None)
check("no AtlasLoot or Questie, weak pieces: the note says what the list is, first", iNote is not None and iRow is not None and iNote < iRow and "weakest gear" in order[iNote] and "every item in the game" in order[iNote] and "install AtlasLoot" in order[iNote])
check("  your gear sits under 'Your weakest gear'", iHead is not None and iHead < iRow)
check("  its row says to replace it, not where to find it", iRow is not None and "replace it when you find better" in order[iRow] and "check the auction house" not in order[iRow])
chase = order[:next((i for i, x in enumerate(order) if "next few levels" in x), len(order))]   # (Upgrades; Coming soon is its own tab)
check("  the missing add-ons are named once on Upgrades", sum("install AtlasLoot" in x for x in chase) == 1)
L.execute("_DRAWN = {} local P = _NS.PageKit local row = P.Row P.Row = function(o, ...) if type(o) == 'table' then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. ' || ' .. tostring(o.sub) end return row(o, ...) end _NS.char.setupHidden = nil")
ns.OpenPage(ns, "Overview"); T.advance(0.3)
dr = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
st = [d for d in dr if "AtlasLoot" in d]
print("   setup:", st[:1])
check("Overview setup step names what's missing and why", any("Install AtlasLoot Classic Forever and Questie" in d and "For dungeon drops and quest rewards" in d and "CurseForge" in d for d in st))
L.execute("AtlasLoot = { ItemDB = {} } LibQuestieDB = _SAVED_QDB _NS.Research.atlasStatus = 'its Dungeons and Raids module is disabled' _NS.QuestDB.rewards = {}")
n = notes()
for x in n: print("   ", x[:200])
check("AtlasLoot installed but its dungeon module off: says so, not 'nothing better'", any("AtlasLoot:" in x for x in n if x.startswith("NOTE Without AtlasLoot's dungeon loot, this only knows")))
L.execute("_NS.Research.atlas = {} ")
n = notes()
for x in n: print("   ", x[:200])
check("both installed, nothing better: says so plainly", any("Nothing better for your level" in x for x in n))
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
