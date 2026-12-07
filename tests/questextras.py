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
L.execute("SetPortraitTexture = function() end GetZoneText = function() return 'The Barrens' end")
nErr0 = len(ns.db.errors or [])
L.execute('''
local C = _NS.C
local gi = C.GetItemInfo
local fake = {
  [276891] = { "Spidersilk Pouch", 1, 0 }, [7978] = { "Plans: Barbaric Iron Shoulders", 9, 4 }, [211527] = { "Cozy Sleeping Bag", 15, 0 },
}
C.GetItemInfo = function(x, ...)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  local f = id and fake[id]
  if f then return f[1], "|cffffffff|Hitem:" .. id .. "::|h[" .. f[1] .. "]|h|r", 1, 30, 0, "", "", 1, "", 1, 100, f[2], f[3] end
  return gi(x, ...)
end
local tl = C.TooltipLines
C.TooltipLines = function(link, ...)
  local id = tonumber(tostring(link):match("item:(%d+)"))
  if id == 276891 then return { "Spidersilk Pouch", "14 Slot Bag" } end
  if id == 7978 then return { "Plans: Barbaric Iron Shoulders", "Requires Blacksmithing (160)" } end
  if id == 211527 then return { "Cozy Sleeping Bag", "Use: Place a sleeping bag to rest." } end
  return tl(link, ...)
end
_NS.Disposition.SmallestEquippedBag = function() return 10, false end
local PR = _NS.Professions
PR.Rank = function(p) if p == "Blacksmithing" then return 150 end end
PR.Recipe = function() return nil end
GetItemCount = function() return 0 end
_NS.QuestDB.dungeonQuestIDs = { ["Razorfen Kraul"] = { 700, 701 }, ["Gnomeregan"] = { 4601, 2951, 4602, 2953, 4603 } }
_NS.QuestDB.ClearQuestCaches()
''')
QD = ns.QuestDB
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
ex = QD.Extras()
kinds = sorted(ex[i].kind for i in range(1, len(ex)+1))
check("candidates: bag, recipe and handy item near your level", kinds == ["bag", "handy", "recipe"])
w = ns.Quests.WorthDoing()
rows = [(w[i].kind, w[i].why, w[i].soon, ns.Quests.WhereToStart(w[i].quest)) for i in range(1, len(w)+1)]
for r in rows: print("   ", r)
check("the bag: bigger than your 10-slot one", any(r[0] == "bag" and "14-slot" in r[1] for r in rows))
check("the recipe: your Blacksmithing, within reach", any(r[0] == "recipe" and "Blacksmithing" in r[1] and "160" in r[1] for r in rows))
# "Blacksmithing 160": green when your skill is there, red when not yet
# (2026-12-06: it read "a Blacksmithing recipe (needs 160, you're ...)").
check("  shown as 'Blacksmithing 160', red: your skill isn't there yet", any(r[0] == "recipe" and "|cffff5050Blacksmithing 160|r" in r[1] and "needs" not in r[1] for r in rows))
check("the recipe's quest is for later (level 32)", any(r[0] == "recipe" and r[2] for r in rows))
check("the sleeping bag: its own Use line, chain start named", any(r[0] == "handy" and "sleeping bag" in r[1] and "The First Step" in r[3] for r in rows))
check("ones you can do now come first", rows and not rows[0][2])
L.execute("_NS.Disposition.SmallestEquippedBag = function() return 16, false end _NS.QuestDB.ClearQuestCaches()")
w2 = ns.Quests.WorthDoing()
check("a bag no bigger than yours isn't suggested", not any(w2[i].kind == "bag" for i in range(1, len(w2)+1)))
L.execute("table.insert(_NS.Data.ForeverDungeons, { name = 'Razorfen Kraul', lo = 33, hi = 40 }) _NS.Research.atlasDungeons = {}")
rk = [ (d.name, d.lo, d.hi) for d in ns.Research.Dungeons().values() if "Razorfen" in d.name ]
print("   dungeons known:", rk)
dq = QD.DungeonQuests("Razorfen Kraul")
names = [dq[i].name for i in range(1, len(dq)+1)]
print("   dungeon quests:", names, "| chain:", dq[2].first and dq[2].first.name if len(dq) > 1 else None)
check("a dungeon's quests, by level", names == ["Blueleaf Tubers", "Mortality Wanes"])
check("the chain quest names its first step", len(dq) > 1 and dq[2].needs == "A Visit to Mother")
gq = QD.DungeonQuests("Gnomeregan")
gn = [(gq[i].id, gq[i].name) for i in range(1, len(gq)+1)]
print("   Gnomeregan:", gn)
check("Sparklematic: listed once, the original (2951), no repeatable", gn == [(2951, "The Sparklematic 5200!")])
L.execute("_DONE[4601] = true _NS.QuestDB.ClearQuestCaches()")
check("done at another machine: not suggested again", len(QD.DungeonQuests("Gnomeregan")) == 0)
check("finds the dungeon by another spelling", len(QD.DungeonQuests("razorfen kraul")) == 2)
# pages draw, and show the rows
L.execute('''
_DRAWN = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == "table" then _DRAWN[#_DRAWN + 1] = tostring(o.title) .. " || " .. tostring(o.sub) .. (o.tip and (" || " .. tostring(o.tip)) or "") end return row(o, ...) end
''')
L.execute("_NS.Disposition.SmallestEquippedBag = function() return 10, false end _NS.QuestDB.ClearQuestCaches()")
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_NS.SetPageSection('Quests', 'Worth') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
for d in drawn[-8:]: print("   row:", d[:160])
check("Quests page, Worth doing: the bag quest", any("Stronger than Steel" in d for d in drawn))
check("Worth doing has no dungeon list now (the Dungeons tab has it)", not any(d.startswith("Razorfen Kraul ||") for d in drawn))
L.execute("_DRAWN = {} _NS.SetPageSection('Quests', 'Dungeons') _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("Quests page, Dungeons tab: the dungeon says how many quests to pick up", any(d.startswith("Razorfen Kraul ||") and "2 to pick up" in d for d in drawn))
check("its quests aren't rows of their own (one thing to open per dungeon)", not any("Mortality Wanes" in d for d in drawn))
L.execute('''
_MORE = nil
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == "table" and tostring(o.title) == "Razorfen Kraul" then _MORE = o.children end return row(o, ...) end
_DRAWN = {} _NS.RenderUI()
''')
more = G._MORE() if G._MORE else None
lines = [str(more[i].title) + " || " + str(more[i].sub) for i in range(1, len(more)+1)] if more else []
for l in lines: print("    opened:", l[:200])
check("opened: its quests, the chain quest saying where its chain starts", any("Mortality Wanes" in l and "A Visit to Mother" in l for l in lines))
L.execute("_DONE[700] = true _NS.QuestDB.ClearQuestCaches() _DRAWN = {} _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
rk = [d for d in drawn if d.startswith("Razorfen Kraul ||")]
print("   ", rk[:1])
check("one done: '1 to pick up', '1 done'", rk and "1 to pick up" in rk[0] and "1 done" in rk[0])
L.execute("_DONE[701] = true _NS.QuestDB.ClearQuestCaches() _DRAWN = {} _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
rk = [d for d in drawn if d.startswith("Razorfen Kraul ||")]
check("all done: '2 done', not 'no quests left'", rk and "2 done" in rk[0] and "no quests left" not in rk[0])
# A dungeon quest in your log (from the quest log itself, even when the scan
# didn't file it): "1 in your log", not "no quests left". (Rig Wars was in
# the log while Gnomeregan said "no quests known", 2026-12-04.)
L.execute("""
local tri = _NS.Quests.Triage
_NS.Quests.Triage = function(...) local t = tri(...) t.active[#t.active + 1] = { title = "Rig Wars", dungeon = "Razorfen Kraul", diff = "yellow", level = 35, questID = 2841, xp = 0 } return t end
_DRAWN = {} _NS.RenderUI()
_NS.Quests.Triage = tri
""")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
rk = [d for d in drawn if d.startswith("Razorfen Kraul ||")]
print("   ", rk[:1])
check("a dungeon quest in your log: '1 in your log'", rk and "1 in your log" in rk[0] and "no quests left" not in rk[0])
L.execute("_DONE[700] = nil _DONE[701] = nil _NS.QuestDB.ClearQuestCaches()")
L.execute("_DRAWN = {}")
ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
check("Overview draws", len(drawn) > 0)
for d in drawn:
    if "Stronger" in d or "Start early" in d or "quest" in d.lower(): print("   overview:", d[:200])
check("Overview: start the dungeon's chain early (the dungeon quest, its track, for the dungeon)", any(d.startswith("Mortality Wanes") and "|T" in d and "For Razorfen Kraul" in d for d in drawn))
T.level = 34
L.execute("_NS.QuestDB.ClearQuestCaches() _DRAWN = {}")
ns.OpenPage(ns, "Quests"); T.advance(0.3); ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
rk = [d for d in drawn if d.startswith("Run Razorfen Kraul")]
print("   ", rk[:1])
check("a dungeon suggested now says how many quests to pick up (icon, named on hover)", rk and "AvailableQuestIcon" in rk[0] and "2 to pick up" in rk[0])
# One of them in your log: "1 to pick up, 1 in your log", as the Dungeons tab
# says (it counted both as to pick up: "! 2". Review, 2026-12-06).
L.execute("""
_LOGQ = { [700] = 1 }
local logIdx = C_QuestLog.GetLogIndexForQuestID
C_QuestLog.GetLogIndexForQuestID = function(q) return _LOGQ[q] or (logIdx and logIdx(q)) end
""")
T.fire("QUEST_ACCEPTED", 0, 700)
L.execute("_DRAWN = {} _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
rk = [d for d in drawn if d.startswith("Run Razorfen Kraul")]
print("   ", rk[:1])
check("  one of them in your log: 1 to pick up, 1 in your log", rk and "1 to pick up" in rk[0] and "1 in your log" in rk[0])
L.execute("_LOGQ = {}")
T.fire("QUEST_ACCEPTED", 0, 0)
# Its buttons: Gear, and Quests (its quests on the Quests page, its row opened).
L.execute("""
_RK = nil
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == "table" and tostring(o.title):find("^Run Razorfen Kraul") then _RK = o end return row(o, ...) end
_NS.RenderUI()
P.Row = row
""")
rko = G._RK
acts = rko.actions() if rko is not None and rko.actions is not None else None
labels = [str(acts[i].label) for i in range(1, len(acts) + 1)] if acts is not None else []
print("    buttons:", labels)
check("  its buttons say Quests (2), not just gear", "Quests (2)" in labels and not any("page" in l for l in labels))
if "Quests (2)" in labels:
    acts[labels.index("Quests (2)") + 1].onClick()
    T.advance(0.3)
    check("  (the dungeon's row is open there)", ns.PageKit.IsRowOpen("Quests", "wd:Razorfen Kraul"))
# Scarlet Monastery: QuestieDB files its quests under the dungeon's own
# name; the research knows its wings. A zone that's the end of a dungeon's
# name isn't one ("Wetlands", "Excavation Site: Wetlands").
L.execute("table.insert(_NS.Data.ForeverDungeons, { name = 'Scarlet Monastery - Graveyard', lo = 26, hi = 36 }) table.insert(_NS.Data.ForeverDungeons, { name = 'Excavation Site: Wetlands', lo = 24, hi = 29 }) _NS.Research.atlasDungeons = {}")
check("'Scarlet Monastery' is a dungeon (its wings are)", ns.Research.IsDungeon("Scarlet Monastery") == True)
check("'Wetlands' isn't ('Excavation Site: Wetlands' is)", ns.Research.IsDungeon("Wetlands") == False)
# Dungeons tab (2026-12-06: Hearts of Zeal looked missing; it was only in
# Worth doing's dungeon details). Each opens into its quests; a dungeon's
# wings are one row (Scarlet Monastery, not Graveyard and Library apart).
L.execute("""
table.insert(_NS.Data.ForeverDungeons, { name = 'Scarlet Monastery - Library', lo = 29, hi = 39 })
_NS.QuestDB.dungeonQuestIDs["Scarlet Monastery"] = { 701 }
_NS.QuestDB.ClearQuestCaches()
_ZR, _HEADS = {}, {}
local P = _NS.PageKit
local row, sub = P.Row, P.SubHeader
P.Row = function(o, ...) if type(o) == "table" then _ZR[#_ZR + 1] = o end return row(o, ...) end
P.SubHeader = function(t, ...) _HEADS[#_HEADS + 1] = t return sub(t, ...) end
_NS.OpenPage(_NS, "Quests") _NS.SetPageSection("Quests", "Dungeons") _NS.RenderUI()
P.Row, P.SubHeader = row, sub
""")
zr = [G._ZR[i] for i in range(1, len(G._ZR) + 1)]
heads = [str(G._HEADS[i]) for i in range(1, len(G._HEADS) + 1)]
dz = {str(r.title): r for r in zr if str(r.key or "").startswith("wd:")}
print("    dungeons tab:", list(dz.keys()))
check("Dungeons tab: Razorfen Kraul is a place there, with its quests to pick up", "Razorfen Kraul" in dz and "to pick up" in str(dz["Razorfen Kraul"].tip))
kids = dz["Razorfen Kraul"].children() if "Razorfen Kraul" in dz else None
names = [str(kids[i].title) for i in range(1, len(kids) + 1)] if kids is not None else []
print("    its quests:", names)
check("  it opens into its quests (Blueleaf Tubers, Mortality Wanes)", any("Blueleaf Tubers" in n for n in names) and any("Mortality Wanes" in n for n in names))
check("  Scarlet Monastery's wings are one row, by the dungeon's name", "Scarlet Monastery" in dz and not any(" - " in t for t in dz))
# Two groups, the level range in the right column, quests as icons with
# counts (2026-12-06 mockup: "yes love the proposed").
print("    headings:", heads)
check("  grouped: 'For your level', then 'In a few levels'", "For your level" in heads and "In a few levels" in heads and heads.index("For your level") < heads.index("In a few levels"))
check("  the level range on the right ('29–38'), no 'Lvl' on the second line", "Razorfen Kraul" in dz and "–" in str(dz["Razorfen Kraul"].right) and "Lvl" not in str(dz["Razorfen Kraul"].sub))
check("  its quests as WoW's quest icons with counts", "Razorfen Kraul" in dz and "AvailableQuestIcon" in str(dz["Razorfen Kraul"].sub))
# None near your level: why (2026-12-06: "no quests left for your level:
# some in the future, I did them all, or too low?").
L.execute("""
_NS.QuestDB.dungeonQuestRange = { ["Krol'dok Stronghold"] = { lo = 44, hi = 46 }, ["City of Dalaran"] = { lo = 18, hi = 24 } }
_ZR = {}
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == "table" then _ZR[#_ZR + 1] = o end return row(o, ...) end
_NS.RenderUI()
P.Row = row
""")
subs = {str(G._ZR[i].title): str(G._ZR[i].sub) for i in range(1, len(G._ZR) + 1) if str(G._ZR[i].key or "").startswith("wd:")}
for k in ("The Drowned City", "Krol'dok Stronghold", "City of Dalaran"): print("    %s: %s" % (k, subs.get(k, "?")[-60:]))
check("  none in Questie's data: 'no quests known'", "no quests known" in subs.get("The Drowned City", ""))
check("  all higher: 'quests from level 44'", "quests from level 44" in subs.get("Krol'dok Stronghold", ""))
check("  all lower: 'its quests are below your level'", "its quests are below your level" in subs.get("City of Dalaran", ""))
# Next up and Adventure's zone row: never the same zone, even when QuestDB's
# scan order and the zone list Adventure uses disagree.
L.execute('''
local hb = { name = "Hillsbrad Foothills", count = 4, quests = {} }
local tn = { name = "Thousand Needles", count = 22, quests = {} }
_NS.QuestDB.zones = { hb, tn }
_NS.Quests.ZoneList = function() return { { name = "Thousand Needles", count = 22, qz = tn, lo = 28, hi = 37 }, { name = "Hillsbrad Foothills", count = 4, qz = hb, lo = 24, hi = 33 } } end
_NS.Quests.Triage = function() return { complete = {}, active = {}, completeXP = 0 } end
_NS.Gear.BagUpgrades = function() return {} end
_HERO = nil
local P = _NS.PageKit
local hero = P.Hero
P.Hero = function(o, ...) _HERO = o.title return hero(o, ...) end
_DRAWN = {}
''')
ns.OpenPage(ns, "Overview"); T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
zrows = [d.split(" ||")[0] for d in drawn if d.startswith("Quest in ")]
print("   next up:", G._HERO, "| zone row:", zrows)
heroZone = (G._HERO or "").replace("Good place to quest: ", "")
check("Next up and the zone row name different zones", G._HERO and zrows and ("Quest in " + heroZone) not in zrows)
check("Next up is the zone list's first (Thousand Needles)", G._HERO == "Good place to quest: Thousand Needles")
# A gray quest (low level for you): its giver's "!" is hidden unless
# low-level quests are turned on; the row says so. (Stronger than Steel is
# level 29: gray at 38, not at 30.)
T.level = 38
L.execute("_NS.QuestDB.ClearQuestCaches() _DRAWN = {}")
ns.OpenPage(ns, "Quests"); T.advance(0.3)
L.execute("_NS.SetPageSection('Quests', 'Worth') _DRAWN = {} _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
st = [d for d in drawn if "Stronger than Steel" in d]
print("   ", [d[:220] for d in st[:1]])
check("level 38: a level 29 quest's row says its ! is hidden", st and "Low level for you" in st[0])
T.level = 30
L.execute("_NS.QuestDB.ClearQuestCaches() _DRAWN = {} _NS.RenderUI()")
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
st = [d for d in drawn if "Stronger than Steel" in d]
check("level 30: no such note", st and "Low level for you" not in st[0])
T.level = 34
L.execute('''
_GO = nil
local P = _NS.PageKit
local row = P.Row
P.Row = function(o, ...) if type(o) == "table" and tostring(o.title):find("See all quests for you") then _GO = o.onClick end return row(o, ...) end
''')
ns.OpenPage(ns, "Overview"); T.advance(0.3)
check("'See all quests for you' has a link", G._GO is not None)
L.execute("_DRAWN = {} if _GO then _GO() end")
T.advance(0.3)
drawn = [G._DRAWN[i] for i in range(1, len(G._DRAWN)+1)]
for d in drawn[:6]: print("   after click:", d[:150])
check("it opens the Quests page's Zones tab", str(L.eval("_NS.CurrentPage()")) == "Quests" and any(d.startswith("Thousand Needles") or d.startswith("Hillsbrad") for d in drawn))
# An elite quest (no player count from the game): the group icon on the
# Active tab, as dungeon quests have (review, 2026-12-06: it lost its warning).
L.execute("""
_ACT = nil
local P = _NS.PageKit
local row, tri = P.Row, _NS.Quests.Triage
_NS.Quests.Triage = function(...) local t = tri(...) t.active = { { title = "The Vile Reef", level = 37, diff = "orange", zone = "Stranglethorn Vale", group = 0, groupKind = "group", xp = 2850, questID = 629 } } return t end
P.Row = function(o, ...) if type(o) == "table" and tostring(o.title):find("The Vile Reef") then _ACT = o end return row(o, ...) end
_NS.OpenPage(_NS, "Quests") _NS.SetPageSection("Quests", "Active") _NS.RenderUI()
P.Row, _NS.Quests.Triage = row, tri
""")
act = G._ACT
print("   elite:", act and str(act.title), "|", act and str(act.sub))
check("an elite quest keeps its group mark on the Active tab", act is not None and "INV_Misc_GroupNeedMore" in str(act.title))
# The Quests page's tabs in order: your log, where to go next, then the extras.
L.execute("""
_TABS = {}
local P = _NS.PageKit
local section = P.Section
P.Section = function(name, label, order, ...) _TABS[#_TABS + 1] = { name = name, order = order } return section(name, label, order, ...) end
_NS.OpenPage(_NS, "Quests") _NS.RenderUI()
P.Section = section
""")
tabs = sorted({(float(G._TABS[i].order), str(G._TABS[i].name)) for i in range(1, len(G._TABS) + 1)})
names = [n for _, n in tabs]
print("    tabs:", names)
want = ["Turn in", "Active", "Zones", "Dungeons", "Worth", "Library", "Flights"]
# (Turn in shows only with finished quests: none here.)
check("Quests tabs: (Turn in,) In progress, Zones, Dungeons, Worth doing, Library, Flight paths", [n for n in names if n in want] == [n for n in want if n in names] and len(names) >= 6)
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:160] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
