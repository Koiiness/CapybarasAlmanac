# Where a material comes from (QuestieDB), without a long frame.
# Linen Cloth drops from hundreds of NPCs. Reading every one (name, levels,
# zone) in one go was up to 50 ms inside the money plan's background work,
# which is meant to take 3 ms a frame.
#   - Only the shown NPC's name and zone are read.
#   - The money plan reads a material's sources a piece per frame.
# Each QuestieDB NPC read moves a fake clock on 0.02 ms (what ns.Now() sees).
# Fails on 8a93a7d (main before this): 600 names read, one 60 ms slice.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_CLOCK = 0
debugprofilestop = function() return _CLOCK end
_CALLS = { name = 0, zone = 0, levels = 0 }
local function cost() _CLOCK = _CLOCK + 0.02 end
local DROPPERS = {}
for i = 1, 600 do DROPPERS[i] = 1000 + i end
LibQuestieDB = {
  Item = {
    npcDrops = function(id) if id == 2589 then return DROPPERS end end,
    vendors = function() return nil end,
    name = function() return nil end,
  },
  Npc = {
    -- NPC 1000 + i is level 5 + i % 40 (the one nearest level 20 is shown).
    rank = function(npc) cost() return 0 end,
    minLevel = function(npc) cost() _CALLS.levels = _CALLS.levels + 1 return 5 + npc % 40 end,
    maxLevel = function(npc) cost() return 6 + npc % 40 end,
    name = function(npc) cost() _CALLS.name = _CALLS.name + 1 return "Defias Thug " .. npc end,
    zoneID = function(npc) cost() _CALLS.zone = _CALLS.zone + 1 return 40 end,
    friendlyToFaction = function() return "AH" end,
  },
  Quest = {},
}
GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  if not id then return end
  return "Item " .. id, "|cff1eff00|Hitem:" .. id .. "::::::::20:::::|h[Item " .. id .. "]|h|r", 1, 5, 1, "Trade Goods", "Cloth", 20, "", 0, 25, 7, 5
end
C_Item = C_Item or {}
C_Item.GetItemInfo = GetItemInfo
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) _CLOCK = _CLOCK + 0.02 return a == 40 and "Westfall" or ("Area " .. a) end
'''

# ---------------------------------------------------------------- Mats.Source
print("-- one material, 600 NPCs drop it")
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
s = ns.Mats.Source(2589, 5)
print("   ", s.how, "|", s.where)
check("it's farmed from the NPC nearest your level, with its zone", s.how == "farm" and s.where and "Defias Thug" in s.where and "Westfall" in s.where, (s.how, s.where))
check("only that NPC's name and zone are read (names %d, zones %d)" % (G._CALLS.name, G._CALLS.zone), G._CALLS.name == 1 and G._CALLS.zone == 1)
n0 = G._CALLS.levels
ns.Mats.Source(2589, 3)
check("asked again: nothing read again", G._CALLS.levels == n0 and G._CALLS.name == 1)

# ---------------------------------------------------------------- money plan
print("-- the money plan reads it a piece per frame")
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
L.eval(r'''function(ns)
  -- One learned Tailoring recipe that sells well; its material is Linen Cloth.
  local r = { item = 5000, learned = true }
  ns.char.recipes = { Tailoring = { list = { ["Linen Thing"] = r } } }
  ns.char.professions = { { name = "Tailoring", rank = 60, max = 75 } }
  ns.char.bags, ns.char.bank = {}, {}
  ns.Professions.Mats = function(x) if x == r then return { { id = 2589, qty = 2 } } end return {} end
  ns.Professions.TrustedPrice = function() return true end
  ns.Professions.Plan = function() return nil end
  ns.Prices.SellPrice = function(id) if id == 5000 then return 50000 end end
  ns.Prices.Market = function(id) if id == 2589 then return 100 end if id == 5000 then return 50000 end end
  ns.UIShown = function() return true end
end''')(ns)
MO = ns.MoneyPlan
MO.Peek()
w = MO.Worker
slices = []
for _ in range(500):
    if not w.shown: break
    t0 = G._CLOCK
    w.scripts.OnUpdate(w, 0.016)
    slices.append(G._CLOCK - t0)
plan = MO.Peek()
crafts = plan and plan.crafts
print("    %d frames, longest %.1f ms (fake clock), total %.1f ms" % (len(slices), max(slices), sum(slices)))
check("the plan finished with the craft", crafts is not None and len(crafts) == 1 and crafts[1].recipe == "Linen Thing", crafts and len(crafts))
check("its materials say where to farm Linen Cloth", crafts is not None and len(crafts) == 1 and crafts[1].mp and crafts[1].mp.mats[1].how == "farm")
check("no frame took more than 5 ms (longest %.1f)" % max(slices), max(slices) <= 5)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0, ns.db.errors and [str(ns.db.errors[i].msg)[:200] for i in range(1, len(ns.db.errors) + 1)])

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
