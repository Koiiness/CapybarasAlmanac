# AtlasLoot entries only the other faction can get are never suggested:
# "(Alliance Quest)", "Quest Rewards - Alliance Only", "Horde Only Quest
# Rewards", and dungeons deep in the other side's land. In game, 2026-12-04:
# a Horde paladin was shown Sword of Serenity, a Cathedral "Alliance Only"
# reward, on the Overview and the Gear page.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime(setup='UnitFactionGroup = function() return "Horde" end')
start(L, ns, T)
R = ns.Research
e = L.eval('function(i, b) return { instance = i, boss = b } end')
check("Horde: 'Quest Rewards - Alliance Only' is the other faction's", R.OtherFaction(e("Scarlet Monastery - Cathedral", "Quest Rewards - Alliance Only")))
check("Horde: 'Alliance Only Quest Rewards' too", R.OtherFaction(e("Scarlet Monastery - Cathedral", "Alliance Only Quest Rewards")))
check("Horde: '(Alliance Quest)' too", R.OtherFaction(e("Blackrock Depths", "A Bit of Wet Work (Alliance Quest)")))
check("Horde: 'Horde Only Quest Rewards' is yours", not R.OtherFaction(e("Scarlet Monastery - Cathedral", "Horde Only Quest Rewards")))
check("Horde: a boss's loot is for both", not R.OtherFaction(e("Scarlet Monastery - Cathedral", "Scarlet Commander Mograine")))
check("Horde: The Deadmines (deep in Alliance land) is the other side's", R.OtherFaction(e("The Deadmines", "Captain Greenskin")))
L.execute('UnitFactionGroup = function() return "Alliance" end')
check("Alliance: 'Quest Rewards - Alliance Only' is yours", not R.OtherFaction(e("Scarlet Monastery - Cathedral", "Quest Rewards - Alliance Only")))
check("Alliance: 'Horde Only Quest Rewards' isn't", R.OtherFaction(e("Scarlet Monastery - Cathedral", "Horde Only Quest Rewards")))
# Loot entries with a Horde and an Alliance version (AtlasLoot's
# [ATLASLOOT_IT_HORDE] = id, [ATLASLOOT_IT_ALLIANCE] = id, e.g. Seafury
# Gauntlets / Peacekeeper Gauntlets): your faction's version is read, not
# neither. And one marked for the other faction only isn't offered.
def scan(faction):
    L.execute('UnitFactionGroup = function() return "%s" end' % faction)
    L.eval(r'''function(ns)
      ATLASLOOT_IT_HORDE, ATLASLOOT_IT_ALLIANCE = 901, 902
      local db = { Raid = { name = "Ahn'Qiraj", LevelRange = { 60, 60, 60 }, items = {
        { name = "General Rajaxx", npcID = 15341, [1] = {
          { 1, 20000 },
          { 2, [901] = 20257, [902] = 20264 },
          { 3, 20300, [901] = true },
        } } } } }
      _G.AtlasLoot = { ItemDB = { Get = function() return db end } }
      ns.C.IsAddOnLoaded = function() return true end
      ns.Research.atlas = nil
      ns.Research.ScanAtlasLoot()
    end''')(ns)
    return {int(R.atlas[i].id) for i in range(1, len(R.atlas) + 1)}
ids = scan("Horde")
print("   Horde reads:", sorted(ids))
check("Horde: the Horde version of a paired item (Seafury Gauntlets)", 20257 in ids and 20264 not in ids, ids)
check("  and the Horde-only item", 20300 in ids, ids)
ids = scan("Alliance")
print("   Alliance reads:", sorted(ids))
check("Alliance: the Alliance version (Peacekeeper Gauntlets)", 20264 in ids and 20257 not in ids, ids)
check("  and not the Horde-only item", 20300 not in ids, ids)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
