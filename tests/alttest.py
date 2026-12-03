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
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
ns.Gear.Snapshot()
me = ns.char
check("your role and skills are saved with your gear", me.role is not None and me.armorBest is not None and me.weapons is not None)
print("   saved:", me.role, me.armorBest, me.armorFloor, [k for k in me.weapons], me.shield, me.dualWield)
L.execute(r"""
local C = _NS.C
local gi, gs, tl = C.GetItemInfo, C.GetItemStats, C.TooltipLines
-- id: name, req, equipLoc, classID, subclass, stats
local fake = {
  [900001] = { "Mail Gauntlets", 27, "INVTYPE_HAND", 4, 3, { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8 } },
  [900002] = { "Cloth Gloves", 25, "INVTYPE_HAND", 4, 1, { ITEM_MOD_STRENGTH_SHORT = 12 } },
  [900003] = { "Future Gauntlets", 35, "INVTYPE_HAND", 4, 3, { ITEM_MOD_STRENGTH_SHORT = 20 } },
  [900005] = { "Big Sword", 28, "INVTYPE_2HWEAPON", 2, 8, { ITEM_MOD_STRENGTH_SHORT = 15 } },
  [900006] = { "Priestly Mail", 27, "INVTYPE_HAND", 4, 3, { ITEM_MOD_STRENGTH_SHORT = 10 } },
  [900007] = { "Weak Gauntlets", 27, "INVTYPE_HAND", 4, 3, { ITEM_MOD_STAMINA_SHORT = 2 } },
  [900008] = { "Soon Gauntlets", 31, "INVTYPE_HAND", 4, 3, { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 8 } },
  [900009] = { "Old Gloves", 20, "INVTYPE_HAND", 4, 3, { ITEM_MOD_STRENGTH_SHORT = 3 } },
}
local function fid(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
C.GetItemInfo = function(x, ...)
  local f = fake[fid(x) or 0]
  if f then return f[1], "|cff1eff00|Hitem:" .. fid(x) .. "::|h[" .. f[1] .. "]|h|r", 2, 30, f[2], "", "", 1, f[3], 1, 100, f[4], f[5], 2 end
  return gi(x, ...)
end
C.GetItemStats = function(link, ...) local f = fake[fid(link) or 0] if f then return f[6] end return gs(link, ...) end
C.TooltipLines = function(link, ...)
  local f = fake[fid(link) or 0]
  if f then
    local t = { f[1], "Binds when equipped" }
    if fid(link) == 900006 then t[#t + 1] = "Classes: Priest" end
    return t, true
  end
  return tl(link, ...)
end
_ALTKEY = "Player-9999-ALT00001"
_NS.db.chars[_ALTKEY] = { name = "Peaches", fullName = "Peaches Foryouandme", class = "PALADIN", level = 29, role = "dps",
  armorBest = 3, armorFloor = 3, weapons = { [7] = true, [1] = true }, shield = true,
  realm = _NS.char.realm, faction = _NS.char.faction,
  gear = { [10] = { link = "|cff1eff00|Hitem:900009::|h[Old Gloves]|h|r", score = 3 },
           [16] = { link = "|cff1eff00|Hitem:1::|h[x]|h|r", score = 10 }, [5] = { score = 20 }, [7] = { score = 15 } } }
""")
def L_(x): return "|cff1eff00|Hitem:%d::|h[x]|h|r" % x
def ev(i, bound=False, **kw):
    L.execute("_NS.Gear.ForgetForTest = true")
    it = L.table_from(dict(id=i, link=L_(i), count=1, bound=bound, **kw))
    return ns.Disposition.Evaluate(it)
a = ev(900001)
print("   ", a.action, "|", a.reason)
check("tradeable mail gloves the mage can't wear: mail them to the Paladin", a.action == "KEEP" and a.mailGear is not None and "mail it to Peaches Foryouandme (Paladin 29)" in a.reason and "a big upgrade for their hands" in a.reason)
check("not counted as money to cash in", ns.MoneyPlan.ItemValue(L.table_from(dict(id=900001, link=L_(900001), count=1, bound=False))).keep)
a = ev(900001, bound=True); check("soulbound: never suggested for an alt", a.mailGear is None)
check("cloth for a mail wearer: no", ev(900002).mailGear is None)
check("needs level 35 (alt is 29): no", ev(900003).mailGear is None)
a = ev(900008); print("   ", a.reason)
check("needs level 31 (within 3): says at level 31", a.mailGear is not None and "at level 31" in a.reason)
check("a weapon the alt hasn't trained (two-handed swords): no", ev(900005).mailGear is None)
L.execute("_NS.db.chars[_ALTKEY].weapons[8] = true _NS.Gear.Snapshot() _NS:Fire('GEAR_CHANGED')")
a = ev(900005); print("   ", a.reason)
check("once trained: yes, as a two-hand", a.mailGear is not None and "upgrade for their two-hand" in a.reason)
check("'Classes: Priest' on it: not for a Paladin", ev(900006).mailGear is None)
check("too small a gain: no", ev(900007).mailGear is None)
check("the item they wear already: no", ev(900009).mailGear is None)
check("loot or an auction you're looking at: not suggested", ev(900001, notOwned=True).mailGear is None)
L.execute("_NS.db.chars[_ALTKEY].faction = 'Other' _NS:Fire('GEAR_CHANGED')")
check("other faction (can't mail): no", ev(900001).mailGear is None)
L.execute("_NS.db.chars[_ALTKEY].faction = _NS.char.faction _NS.db.chars[_ALTKEY].role = nil _NS:Fire('GEAR_CHANGED')")
check("an alt not logged in since this update (no role saved): not checked", ev(900001).mailGear is None)
L.execute("_NS.db.chars[_ALTKEY].role = 'dps' _NS:Fire('GEAR_CHANGED')")
e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e)+1)] if e else []
check("no errors", not errs)
for x in errs: print("   ", x)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
