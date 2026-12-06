# Two quest facts that went wrong in game (Peaches Inacastle, 2026-12-06):
#   - Forever's Skyborne races are bits 32 and 33 of a quest's race mask
#     (2^32 Alliance, 2^33 Horde). WoW's bit library is 32-bit: bit.band
#     drops them, so a Skyborne character matched no race-limited quest
#     (Hearts of Zeal, mask 8589934770, was missing from Scarlet Monastery).
#   - Right after you hand a quest in, the game doesn't say it's done yet
#     (IsQuestFlaggedCompleted is still false for a moment). A redraw in that
#     moment (the XP you just got) kept the old step: Test of Lore still said
#     where the step you'd handed in was.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
-- WoW's bit library (Lua BitOp): numbers are taken modulo 2^32, results are
-- signed 32-bit. Bits 32 and up are lost.
local function band(a, b)
  a, b = a % 4294967296, b % 4294967296
  local r, m = 0, 1
  for _ = 1, 32 do
    if a % 2 == 1 and b % 2 == 1 then r = r + m end
    a, b, m = math.floor(a / 2), math.floor(b / 2), m * 2
  end
  if r >= 2147483648 then r = r - 4294967296 end
  return r
end
bit = bit or {}
bit.band = band
_DONE, _LOG = {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return _DONE[q] or false end
C_QuestLog.GetLogIndexForQuestID = function(q) return _LOG[q] end
C_QuestLog.IsComplete = function() return false end
-- Real Forever data: Hearts of Zeal (1113) and Going, Going, Guano! (1109)
-- share this race mask: Orc, Undead, Tauren, Troll and Skyborne (Horde).
local RACES = { [1113] = 8589934770, [1109] = 8589934770 }
-- A made-up three-step chain: 901, then 902, then 903.
local NAMES = { [1113] = "Hearts of Zeal", [1109] = "Going, Going, Guano!", [901] = "First Step", [902] = "Second Step", [903] = "Third Step" }
local PRE = { [1113] = { 1109 }, [902] = { 901 }, [903] = { 902 } }
LibQuestieDB = {
  Enum = { raceMaskById = { [5] = 16, [10] = 512, [95] = 4294967296, [96] = 8589934592 }, classKeys = { PRIEST = 16 } },
  Quest = {
    Exists = function(q) return NAMES[q] ~= nil end,
    name = function(q) return NAMES[q] end,
    requiredRaces = function(q) return RACES[q] or 0 end,
    requiredClasses = function() return 0 end,
    preQuestSingle = function(q) return PRE[q] end,
    preQuestGroup = function() return nil end,
    questLevel = function() return 33 end,
    requiredLevel = function() return 30 end,
    zoneOrSort = function() return 796 end,
    startedBy = function() return nil end, finishedBy = function() return nil end,
  },
  Npc = { name = function() end, zoneID = function() end },
  Item = {},
}
'''
L, ns, T = new_runtime(setup=SETUP)
T.level = 35
start(L, ns, T)
G = L.globals()
QD = ns.QuestDB

# --- Race masks past 32 bits ---------------------------------------------
check("the test's bit.band loses bit 33, as WoW's does", G.bit.band(8589934770, 8589934592) == 0)
check("Skyborne (Horde): Hearts of Zeal is for you", QD.Available(1113, None, 8589934592))
check("Undead: Hearts of Zeal is for you", QD.Available(1113, None, 16))
check("Blood Elf: not in its mask, not for you", not QD.Available(1113, None, 512))
check("Skyborne (Alliance): not for you", not QD.Available(1113, None, 4294967296))

# --- A quest just handed in ----------------------------------------------
G._DONE[901] = True
G._LOG[902] = 1
T.fire("QUEST_ACCEPTED", 0, 902)
info = QD.Info(903)
check("Second Step in your log: Third Step needs it first", info.needs == "Second Step", info.needs)
# Hand it in: it leaves your log, but the game doesn't say it's done yet.
G._LOG[902] = None
T.fire("QUEST_TURNED_IN", 902, 0, 0)
info = QD.Info(903)   # (the redraw for the XP you just got)
check("just handed in: Third Step no longer waits on it", info.needs is None, info.needs)
check("  and its chain counts it done", [str(s.state) for s in QD.Chain(903).steps.values()][1] == "done")
# A moment later the game agrees; the quest log changed, so it's read again.
G._DONE[902] = True
ns.Fire(ns, "QUESTS_CHANGED")
check("  still right once the game says it's done", QD.Info(903).needs is None)

# A quest picked up while its details were worked out: they're read again
# once the quest log changes (it said "Pick up" for a quest in your log).
info = QD.Info(903)
check("Third Step not in your log yet", not info.inLog)
G._LOG[903] = 1
ns.Fire(ns, "QUESTS_CHANGED")
check("  in your log once the log changes", QD.Info(903).inLog)

check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
