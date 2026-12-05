# A recipe pattern another of your characters hasn't learned: 'mail it to them'
# only when it can be mailed (not soulbound), with their skill against what it
# needs; on loot or an auction, who hasn't learned it. Made-up save + stubs;
# --nodev = player build.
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
L.execute(r"""
local C = _NS.C
local gi, tl = C.GetItemInfo, C.TooltipLines
-- id: name, bindType (1 soulbound on pickup, 2 when equipped)
local fake = { [910001] = { "Pattern: Test Robe", 2 }, [910002] = { "Pattern: Known Robe", 2 }, [910003] = { "Pattern: Bound Robe", 1 },
               [910004] = { "Pattern: Vendor Robe", 1 } }
local byName = {}
for id, f in pairs(fake) do byName[f[1]] = id end
byName["Pattern: Vendor Robe"] = nil   -- (not in the game's cache: not found by name)
local function fid(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) or byName[x] end
C.GetItemInfo = function(x, ...)
  local id = fid(x)
  local f = fake[id or 0]
  if f then return f[1], "|cff1eff00|Hitem:" .. id .. "::|h[" .. f[1] .. "]|h|r", 2, 30, 0, "", "", 1, "", 1, 100, 9, 2, f[2] end
  -- the robe a pattern makes (a head item)
  if id == 920001 then return "Test Robe", "|cff1eff00|Hitem:920001::|h[Test Robe]|h|r", 2, 30, 28, "", "", 1, "INVTYPE_HEAD", 1, 1810, 4, 1, 2 end
  return gi(x, ...)
end
C.TooltipLines = function(link, ...)
  local f = fake[fid(link) or 0]
  if f then return { f[1], "Requires Tailoring (125)" }, true end
  return tl(link, ...)
end
_NS.Professions.Rank = function() return nil end   -- (this character has no Tailoring)
_NS.db.chars["Player-6794-PRIEST01"] = { name = "Peaches", fullName = "Peaches Inacastle", class = "PRIEST", level = 34,
  professions = { { name = "Tailoring", rank = 151 } },
  recipes = { Tailoring = { list = { ["Known Robe"] = { learned = true } } } } }
""")
def ev(i, count=1, **kw):
    # (count: a stack size not asked before, so the advice isn't the cached one)
    return ns.Disposition.Evaluate(L.table_from(dict(id=i, link="|cff1eff00|Hitem:%d::|h[x]|h|r" % i, count=count, **kw)))
a = ev(910001, bound=False)
print("   ", a.action, "|", a.reason)
check("a tradeable pattern your Priest hasn't learned: mail it, with their skill",
      a.action == "KEEP" and a.altPattern is not None and "mail it to them" in a.reason and "Peaches Inacastle (Priest 34)" in a.reason and "Tailoring 125; they have 151" in a.reason)
check("one they already know: no", ev(910002, bound=False).altPattern is None)
check("soulbound in your bags (can't be mailed): no", ev(910001, bound=True).altPattern is None)
a = ev(910001, notOwned=True)
print("   ", a.reason)
check("on an auction or loot: who hasn't learned it, no 'mail it'", a.altPattern is not None and a.reason.startswith("Peaches Inacastle (Priest 34) hasn't learned this pattern") and "mail" not in a.reason)
check("binds when picked up, on loot: no (only the one who loots can use it)", ev(910003, notOwned=True).altPattern is None)
check("bound pattern at a vendor: buy it on them", (lambda a: a.altPattern is not None and "binds to whoever buys it, so buy it on them" in a.reason)(ev(910003, notOwned=True, bound=True, atVendor=True)))
check("bound pattern as loot (not at a vendor): nothing", ev(910003, notOwned=True, bound=True, count=3).altPattern is None)
# The tooltip: WoW hands back the item the pattern makes; the advice is about the pattern.
L.execute("""
_TIP = {}
_NS.db.settings.tooltip = true
GameTooltipTextLeft1 = { GetText = function() return "Pattern: Test Robe" end }
GameTooltip.GetItem = function() return "Test Robe", "|cff1eff00|Hitem:920001::|h[Test Robe]|h|r" end
GameTooltip.AddLine = function(self, t, r, g, b) _TIP[#_TIP + 1] = tostring(t) _TIPC = _TIPC or {} _TIPC[tostring(t)] = { r, g, b } end
GameTooltip.AddDoubleLine = function(self, t) _TIP[#_TIP + 1] = tostring(t) end
IsShiftKeyDown = IsShiftKeyDown or function() return false end
local f = GameTooltip.scripts and GameTooltip.scripts.OnTooltipSetItem
if f then f(GameTooltip) end
""")
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP)+1))
print("   tooltip:", tip[:260])
check("recipe tooltip: a line on whether your Priest knows it", "Peaches Inacastle (Priest 34) hasn't learned this pattern" in tip)
def colorOf(text):
    for k, v in G._TIPC.items():
        if text in k: return (v[1], v[2], v[3])
check("hasn't learned it: green", colorOf("hasn't learned this pattern") == (0.3, 1, 0.3))
check("and the made item's own advice stays (compared with your head)", "head" in tip.lower())
L.execute("""
_TIP = {}
GameTooltipTextLeft1 = { GetText = function() return "Pattern: Known Robe" end }
local f = GameTooltip.scripts and GameTooltip.scripts.OnTooltipSetItem
if f then f(GameTooltip) end
""")
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP)+1))
check("one she knows: says she already knows it", "Peaches Inacastle (Priest 34) already knows this recipe" in tip)
check("already knows it: gray, not the same color", colorOf("already knows this recipe") == (0.6, 0.6, 0.6))
# At a vendor, a pattern the game can't find by name: found on the vendor's list.
L.execute("""
_TIP = {}
MerchantFrame = CreateFrame("Frame", "MerchantFrame") MerchantFrame:Show()
GetMerchantNumItems = function() return 2 end
GetMerchantItemLink = function(i) return i == 2 and "|cff1eff00|Hitem:910004::|h[Pattern: Vendor Robe]|h|r" or "|cffffffff|Hitem:4291::|h[Silken Thread]|h|r" end
GameTooltipTextLeft1 = { GetText = function() return "Pattern: Vendor Robe" end }
local f = GameTooltip.scripts and GameTooltip.scripts.OnTooltipSetItem
if f then f(GameTooltip) end
""")
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP)+1))
print("   vendor:", tip[:200])
check("at a vendor: the pattern from the vendor's list, and buy it on her", "hasn't learned this pattern" in tip and "buy it on them" in tip)
L.execute("MerchantFrame:Hide()")
# Other client languages: the skill line is read through WoW's own wording.
L.execute("""
ITEM_MIN_SKILL = "Benötigt %s (%d)"
local tl = _NS.C.TooltipLines
_NS.C.TooltipLines = function(link, ...) if tostring(link):find("item:940001") then return { "Muster: Testrobe", "Benötigt Schneiderei (125)" }, true end return tl(link, ...) end
_SKILL = _NS.C.RecipeSkill("|cff1eff00|Hitem:940001::|h[x]|h|r", "Schneiderei")
ITEM_MIN_SKILL = nil
""")
check("a German client's 'Benötigt Schneiderei (125)' reads as 125", G._SKILL == 125)
# Settings, "whether your other characters know them": Hide says nothing.
L.execute("_NS.db.settings.altRecipes = false _NS:Fire('SETTINGS_CHANGED', 'altRecipes')")
check("setting off: no other-character advice on a pattern", ev(910001, bound=False, count=5).altPattern is None)
L.execute("""
_TIP = {}
GameTooltipTextLeft1 = { GetText = function() return "Pattern: Test Robe" end }
local f = GameTooltip.scripts and GameTooltip.scripts.OnTooltipSetItem
if f then f(GameTooltip) end
""")
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP)+1))
check("setting off: no line on the recipe tooltip", "Peaches Inacastle" not in tip)
L.execute("""
_LABELS = {}
local P = _NS.PageKit
local choices = P.Choices
P.Choices = function(label, opts, ...) if label then _LABELS[#_LABELS + 1] = tostring(label) end return choices(label, opts, ...) end
""")
ns.OpenPage(ns, "Settings"); T.advance(0.3)
L.execute("_NS.SetPageSection('Settings', 'Alerts') _NS.RenderUI()")
labels = [G._LABELS[i] for i in range(1, len(G._LABELS)+1)]
check("Settings, Look and alerts offers it", any("which of your characters can learn them" in l for l in labels))
L.execute("_NS.db.settings.altRecipes = nil _NS:Fire('SETTINGS_CHANGED', 'altRecipes')")
L.execute("_NS.db.chars['Player-6794-PRIEST01'].recipes = nil")
check("their recipes never read: no claim either way", ev(910001, bound=False, count=2).altPattern is None)
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs[:5]: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
