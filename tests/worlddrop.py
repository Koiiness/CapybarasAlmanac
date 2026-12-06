# Gear you can buy on the auction house that also drops in the world says
# where it drops, then "or buy it" (in game, 2026-12-06: the Gear page offered
# a paladin Kaleidoscope Chain from the "Auction house" only: "if it's a BoE
# where does it drop? it should say where it drops and say or buy on AH").
# The drop data is Forever's (QuestieDB_Forever, item 13084): 14 enemies,
# among them Bloodscalp Shamans (33-34, Stranglethorn Vale) and Splinterbone
# Warriors (37-38, Razorfen Downs), plus chests and lockboxes.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra != "" else "")))

SETUP = r'''
local npcs = {
  [697]  = { "Bloodscalp Shaman", 33, 34, 33 },
  [940]  = { "Kurzen Medicine Man", 34, 35, 33 },
  [4396] = { "Mudrock Tortoise", 36, 37, 15 },
  [7333] = { "Withered Battle Boar", 34, 34, 722 },
  [7344] = { "Splinterbone Warrior", 37, 38, 722 },
  [250187] = { "Bladetooth Frenzy" },   -- (no level or zone in the data)
}
LibQuestieDB = {
  Item = {
    name = function(i) if i == 13084 then return "Kaleidoscope Chain" end if i == 4634 then return "Iron Lockbox" end end,
    npcDrops = function(i) if i == 13084 then return { 697, 940, 4396, 7333, 7344, 250187 } end end,
    objectDrops = function(i) if i == 13084 then return { 2852, 75296 } end end,
    itemDrops = function(i) if i == 13084 then return { 4634 } end end,
    vendors = function() end, questRewards = function() end,
  },
  Npc = {
    name = function(n) return npcs[n] and npcs[n][1] end,
    minLevel = function(n) return npcs[n] and npcs[n][2] end,
    maxLevel = function(n) return npcs[n] and npcs[n][3] end,
    zoneID = function(n) return npcs[n] and npcs[n][4] end,
    -- (Forever's data puts enemies inside a dungeon at -1, -1.)
    spawns = function(n) local z = npcs[n] and npcs[n][4] if not z then return end
      if z == 722 then return { [z] = { { -1, -1 } } } end return { [z] = { { 30, 20 } } } end,
    rank = function() return 0 end,
    friendlyToFaction = function() return nil end,
  },
  Object = { name = function(o) return ({ [2852] = "Solid Chest", [75296] = "Large Iron Bound Chest" })[o] end },
  Quest = {},
}
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return ({ [33] = "Stranglethorn Vale", [15] = "Dustwallow Marsh", [722] = "Razorfen Downs" })[a] end
'''
L, ns, T = new_runtime(setup=SETUP)
T.level = 34
start(L, ns, T)
G = L.globals()
import re
plain = lambda t: re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", str(t or ""))
L.eval("function(ns) ns.Prices.Market = function(id) if id == 13084 then return 125000 end end end")(ns)
entry = L.eval("function() return { id = 13084, source = { kind = 'ah' }, reqLevel = 30 } end")()
short = plain(L.eval("function(ns, e) return ns.Research.Describe(e, 'short', { plain = true }) end")(ns, entry))
full = plain(L.eval("function(ns, e) return (ns.Research.Describe(e)) end")(ns, entry))
print("   short:", short)
print("   full: ", full)
check("short: where it drops first (a mob near your level and its zone)", "Bloodscalp Shaman" in short and "Stranglethorn Vale" in short, short)
check("  then or buy it on the auction house, with the price", "or buy" in short.lower() and "12g" in short, short)
check("  out in the world first: not the boar inside Razorfen Downs", "Withered Battle Boar" not in short, short)
check("details: the mobs nearest your level, with levels and zones", "Bloodscalp Shaman" in full and "33-34" in full and "Kurzen Medicine Man" in full, full)
check("  a dungeon's enemies say so", "Razorfen Downs, dungeon" in full or "Razorfen Downs" not in full, full)
check("  how many more drop it", re.search(r"\d+ more", full) is not None, full)
check("  chests and lockboxes too", "chest" in full.lower() and "lockbox" in full.lower(), full)
check("  and or buy it for about 12g 50s", "or buy" in full.lower() and "12g" in full, full)
check("  labelled a world drop, not the auction house", full.startswith("World drop:"), full)
check("  a mob with no level or zone isn't named", "Bladetooth" not in full)

# Something nothing drops (crafted, sold on the AH): just the auction house.
entry2 = L.eval("function() return { id = 2000, source = { kind = 'ah' }, reqLevel = 30 } end")()
L.eval("function(ns) local m = ns.Prices.Market ns.Prices.Market = function(id) if id == 2000 then return 50000 end return m(id) end end")(ns)
short2 = plain(L.eval("function(ns, e) return ns.Research.Describe(e, 'short', { plain = true }) end")(ns, entry2))
check("nothing drops it: Auction house, as before", short2.startswith("Auction house") and "drop" not in short2.lower(), short2)

# Without Questie: the auction house, no error.
L.execute("LibQuestieDB = nil")
entry3 = L.eval("function() return { id = 13085, source = { kind = 'ah' }, reqLevel = 30 } end")()
short3 = plain(L.eval("function(ns, e) return ns.Research.Describe(e, 'short', { plain = true }) end")(ns, entry3))
check("without Questie: Auction house", short3.startswith("Auction house"), short3)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0, ns.db.errors and [str(ns.db.errors[i].msg)[:150] for i in range(1, len(ns.db.errors) + 1)])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
