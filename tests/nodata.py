# Without AtlasLoot or Questie, every section that would use them says which
# add-on is missing: never a silent empty list or an all-clear. Even with tips
# hidden ("I know WoW") and every tip dismissed, and on Overview with its setup
# steps shown or hidden; and a recipe with no known pattern source doesn't
# guess "your trainer"; and the What to chase list saved without Questie isn't
# reused once it's installed. Two cases: neither add-on, and Questie only.
# Fails on v0.6.0-beta.2 (most checks: that release named neither); run it there with
#   git archive v0.6.0-beta.2 CapybarasAlmanac | tar -x -C /tmp/old
#   CA_ADDON_DIR=/tmp/old/CapybarasAlmanac python tests/nodata.py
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
# What the pages draw: every text set on a frame, cleaned of color codes, links
# and textures. (Any version of the addon: no page helpers needed. Set before
# the addon loads: the stub frames keep whatever they were first given.)
L.execute(r'''
_TEXT = nil   -- (a list while recording)
local mt = getmetatable(CreateFrame("Frame"))
local function clean(t)
  return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h", ""):gsub("|h", ""))
end
mt.SetText = function(self, t) if _TEXT and t ~= nil then _TEXT[#_TEXT + 1] = clean(t) end end
mt.SetFormattedText = function(self, f, ...) if _TEXT then _TEXT[#_TEXT + 1] = clean(string.format(f, ...)) end end
''')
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
# The made-up save file (fixtures/): never a real one.
L.execute(open(HERE + 'fixtures/saved_variables.lua', encoding='utf-8').read())
G = L.globals(); ns = L.table()
load = L.eval('function(src, name, ns) _FILE = name local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("CapybarasAlmanac", ns) end')
for f in toc:
    if f == 'Dev.lua' and not DEV: continue
    load(open(ADDON + f).read(), f, ns)
T = G._TEST

T.fire("ADDON_LOADED", "CapybarasAlmanac")
nErr0 = len(ns.db.errors or [])   # (the save's old errors don't count)
T.fire("PLAYER_LOGIN"); T.fire("PLAYER_ENTERING_WORLD", True, False); T.advance(2)

T.level = 34
G._NS = ns
L.execute("SetPortraitTexture = function() end")
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
L.execute("""
_NS.db.settings.knowWoW = true   -- (the missing add-ons must show even with tips hidden)
_NS.db.tipsSeen = _NS.db.tipsSeen or {}
for k in pairs(_NS.db.tipsSeen) do _NS.db.tipsSeen[k] = true end
""")
# The window is open (the research runs only then), and has had time to look.
L.eval('function(ns) ns.UIShown = function() return true end end')(ns)
ns.Fire(ns, "UI_SHOWN")
def settle():
    R = ns.Research
    for _ in range(600):
        T.tickWorker(2); T.advance(0.1)
        if R.Settled() and R.Ready(): break
    T.advance(70)
    for _ in range(50): T.tickWorker(2); T.advance(0.1)
def draw(page, section):
    ns.OpenPage(ns, page); T.advance(0.5)
    L.execute("_NS.SetPageSection('%s', '%s') _NS.RenderUI()" % (page, section))
    T.advance(0.5)
    L.execute("_TEXT = {} _NS.RenderUI()")
    T.advance(0.5)
    text = " | ".join(G._TEXT[i] for i in range(1, len(G._TEXT) + 1))
    L.execute("_TEXT = nil")
    return text
NEEDS = {  # section -> add-ons it uses
    ("Gear", "Chase"): ["AtlasLoot", "Questie"],
    ("Gear", "Soon"): ["AtlasLoot", "Questie"],
    ("Quests", "Worth"): ["Questie"],
    ("Quests", "Library"): ["Questie"],
    ("Quests", "Zones"): ["Questie"],
}
def scenario(label, missing):
    print("== " + label)
    settle()
    for (page, sec), needs in NEEDS.items():
        want = [a for a in needs if a in missing]
        if not want: continue
        text = draw(page, sec)
        named = all(a in text for a in want)
        check("%s %s names %s" % (page, sec, " and ".join(want)), named)
        if not named: print("      shows:", text[:260].replace("\n", " "))
    # Overview, with its setup steps shown and with them hidden (the note
    # mustn't live only in the setup checklist).
    for hidden in (False, True):
        L.execute("_NS.char.setupHidden = %s" % ("true" if hidden else "nil"))
        ov = draw("Overview", "Adventure")
        named = all(a in ov for a in missing)
        check(("Overview with setup steps hidden still names " if hidden else "Overview (setup steps) names ") + " and ".join(missing), named)
        if not named: print("      shows:", ov[:260].replace("\n", " "))
    L.execute("_NS.char.setupHidden = nil")
L.execute("AtlasLoot = nil _SAVED_QDB = LibQuestieDB LibQuestieDB = nil")
# A recipe to learn, with no trainer and no known source: never "probably
# taught by your trainer" (a guess); name the missing add-ons instead.
L.execute("""
local PR = _NS.Professions
_OLD_TI = PR.TrainInfo
PR.TrainInfo = function() return nil end
""")
_, det = ns.Research.Describe(L.table_from({"id": 4325, "reqLevel": 1, "source": L.table_from({"kind": "craft", "prof": "Tailoring", "recipe": "Test Robe", "mine": True})}))
print("   recipe detail:", det)
check("an unknown pattern source names the missing add-ons, not 'your trainer'",
      bool(det) and "trainer" not in det and "AtlasLoot" in det and "Questie" in det)
L.execute("_NS.Professions.TrainInfo = _OLD_TI")
scenario("neither add-on", ["AtlasLoot", "Questie"])
# The What to chase list saved last session is reused only while its
# signature matches: installing Questie must change it. (The signature is
# kept for the current frame: read it again a moment later.)
sig_without = ns.Research.GearSig(); T.advance(0.1)
L.execute("LibQuestieDB = _SAVED_QDB if _NS.QuestDB.ClearQuestCaches then _NS.QuestDB.ClearQuestCaches() end")
sig_with = ns.Research.GearSig()
print("   gear signature without / with Questie:", sig_without, "/", sig_with)
check("a list worked out without Questie isn't reused once it's installed", sig_without != sig_with)
scenario("Questie only (no AtlasLoot)", ["AtlasLoot"])
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs[:5]: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
