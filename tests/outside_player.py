# A real player who isn't one of ours (level 34 Undead Frost Mage, gear from
# the public armory: fixtures/outside_mage.lua) opens Gear, What to chase.
#   With AtlasLoot and Questie: real upgrades from dungeons near her level.
#   Without them: never "Every slot is in good shape"; it says what the
#   addon can't see (dungeon drops, quest rewards) and to install it.
# A guildmate saw that empty "good shape" list in 0.6.0-beta.2; this fails there:
#   git archive v0.6.0-beta.2 CapybarasAlmanac | tar -x -C /tmp/old
#   CA_ADDON_DIR=/tmp/old/CapybarasAlmanac python tests/outside_player.py
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from load import HERE
from boot3 import new_runtime
DEV = '--nodev' not in sys.argv

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

FIXTURE = open(HERE + 'fixtures/outside_mage.lua', encoding='utf-8').read()
PLAYER = r'''
local P, ITEMS = OUTSIDE, OUTSIDE_ITEMS
_TEST.level = P.level
UnitClass = function() return "Mage", P.class, P.classID end
UnitRace = function() return P.raceName, P.race end
UnitFactionGroup = function() return P.faction, P.faction end
UnitName = function() return P.name end
UnitGUID = function() return "Player-9999-00000034" end
GetRealmName = function() return "Forever" end
SetPortraitTexture = function() end
GetZoneText = function() return "Tirisfal Glades" end
IsInInstance = function() return false end
GetInstanceInfo = function() return "Tirisfal Glades", "none" end
GetTalentTabInfo = nil
-- A mage's proficiencies: cloth; staves, daggers, one-handed swords, wands.
local KNOWN = { [9078] = true, [227] = true, [1180] = true, [201] = true, [5009] = true }
IsPlayerSpell = function(id) return KNOWN[id] or false end
IsSpellKnown = IsPlayerSpell

local function idOf(x) return tonumber(x) or tonumber(tostring(x):match("item:(%d+)")) end
local function linkOf(id) local it = ITEMS[id] return it and ("|cff1eff00|Hitem:" .. id .. "::::::::|h[" .. it.name .. "]|h|r") end
local TYPE = { [2] = "Weapon", [4] = "Armor" }
GetItemInfo = function(x)
  local id = idOf(x) local it = id and ITEMS[id]
  if not it then return nil end
  return it.name, linkOf(id), it.quality, it.ilvl or 1, it.req, TYPE[it.classID], "", 1, it.loc, 134400, 100, it.classID, it.subclassID, 1
end
GetItemInfoInstant = function(x)
  local id = idOf(x) local it = id and ITEMS[id]
  if not it then return nil end
  return id, TYPE[it.classID], "", it.loc, 134400, it.classID, it.subclassID
end
C_Item = C_Item or {}
C_Item.GetItemInfo, C_Item.GetItemInfoInstant = GetItemInfo, GetItemInfoInstant
C_Item.GetItemStats = function(link)
  local it = ITEMS[idOf(link) or 0]
  local out = {}
  if it then for k, v in pairs(it.stats) do out[k] = v end end
  return out
end
GetItemStats = C_Item.GetItemStats
C_Item.GetItemCount = function() return 0 end
GetItemCount = C_Item.GetItemCount
C_Item.RequestLoadItemDataByID = function() end
C_Item.GetDetailedItemLevelInfo = function(link) local it = ITEMS[idOf(link) or 0] return it and it.ilvl end
C_TooltipInfo = { GetHyperlink = function(link)
  local it = ITEMS[idOf(link) or 0]
  if not it then return nil end
  local lines = { { leftText = it.name }, { leftText = "Binds when equipped" } }
  for _, l in ipairs(it.lines) do lines[#lines + 1] = { leftText = l } end
  return { lines = lines }
end }
GetInventoryItemLink = function(_, slot) local id = P.gear[slot] return id and linkOf(id) end
GetInventoryItemDurability = function() return 50, 50 end
C_Container = C_Container or {}
C_Container.GetContainerNumSlots = function() return 0 end
C_Container.GetContainerItemInfo = function() end
C_Container.GetContainerItemLink = function() end
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return "Area " .. a end
'''
# AtlasLoot Classic Forever, with only its DungeonsAndRaids data (fixture), and
# Questie's database present (no quest rewards in reach: the AtlasLoot drops
# are what this test is about).
SOURCES = r'''
AtlasLoot = { ItemDB = { Get = function(_, module) if module == "AtlasLootClassic_DungeonsAndRaids" then return OUTSIDE_ATLASLOOT end end }, Data = {} }
C_AddOns = C_AddOns or {}
C_AddOns.IsAddOnLoaded = function(n) return n == "AtlasLootClassic" or n == "AtlasLootClassic_DungeonsAndRaids" or n == "Questie" end
C_AddOns.LoadAddOn = function() end
LibQuestieDB = {
  Item = { questRewards = function() return nil end, GetAllIds = function() return {} end, name = function() end },
  Quest = { GetAllIds = function() return {} end, name = function() end },
  Npc = { name = function() end },
}
'''
NO_SOURCES = r'''
C_AddOns = C_AddOns or {}
C_AddOns.IsAddOnLoaded = function() return false end
C_AddOns.LoadAddOn = function() end
'''
# Every text the page sets, cleaned of color codes, links and textures. This
# works on any version of the addon (it doesn't need the page helpers). Set up
# before the addon loads: the stub frames keep whatever they were first given.
CAPTURE = r'''
_SHOWN = nil   -- (a list while recording)
local mt = getmetatable(CreateFrame("Frame"))
local function clean(t)
  return (tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h", ""):gsub("|h", ""))
end
mt.SetText = function(self, t) if _SHOWN and t ~= nil then _SHOWN[#_SHOWN + 1] = clean(t) end end
mt.SetFormattedText = function(self, f, ...) if _SHOWN then _SHOWN[#_SHOWN + 1] = clean(string.format(f, ...)) end end
'''
# Gear items the fixture offers (the upgrades the test looks for are among them).
CANDS = ["Embalmed Shroud", "Electromagnetic Gigaflux Reactivator", "Corpseshroud", "Mantle of Lady Falther'ess",
         "Robe of Doan", "Mantle of Doan", "Death's Head Vestment", "Beguiler Robes", "Deathmage Sash",
         "Bloodmage Mantle", "Blighted Leggings", "Thoughtcast Boots", "Acidic Walkers", "Hotshot Pilot's Gloves"]


def gear_page(with_sources, hide_tips=False):
    L, ns, T = new_runtime(setup=FIXTURE + PLAYER + CAPTURE + (SOURCES if with_sources else NO_SOURCES), dev=DEV)
    G = L.globals()
    T.fire("ADDON_LOADED", "CapybarasAlmanac")
    n0 = len(ns.db.errors or [])
    if hide_tips: ns.db.settings.knowWoW = True   # "I know WoW (hide tips)"
    T.fire("PLAYER_LOGIN"); T.fire("PLAYER_ENTERING_WORLD", True, False); T.advance(5)
    G._NS = ns
    # Her spec: Frost (the armory says so; the stubs have no talents to read).
    L.execute('_NS.char.specOverride = "Frost" if _NS.CheckSpec then _NS:CheckSpec() end _NS:Fire("SPEC_CHANGED")')
    # The window is open (the research runs only then), on the Gear page.
    L.eval('function(ns) ns.UIShown = function() return true end end')(ns)
    ns.Fire(ns, "UI_SHOWN")
    ns.OpenPage(ns, "Gear"); T.advance(0.3)
    R = ns.Research
    for _ in range(600):
        T.tickWorker(2); T.advance(0.1)
        if R.Settled() and R.Ready(): break
    T.advance(70)
    for _ in range(100): T.tickWorker(2); T.advance(0.1)
    # The Gear page's tabs: What to chase, then Coming soon (one draws at a time).
    def tab(name):
        L.execute("_SHOWN = {} _NS.SetPageSection('Gear', '%s') _NS.RenderUI()" % name)
        T.advance(1)
        return [G._SHOWN[i] for i in range(1, len(G._SHOWN) + 1)]
    chase, soon = tab("Chase"), tab("Soon")
    shown = chase + soon
    e = ns.db.errors
    errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(n0 + 1, len(e) + 1)] if e else []
    return ns, shown, chase, soon, errs


def named(texts): return [c for c in CANDS if any(c in t for t in texts)]


print("-- with AtlasLoot and Questie")
ns, shown, chase, soon, errs = gear_page(True)
for t in chase: print("    chase:", t[:170])
for t in soon: print("    soon: ", t[:170])
now, later = named(chase), named(soon)
check("the Gear page has What to chase and Coming soon tabs", "What to chase" in shown and "Coming soon" in shown, shown[:30])
check("research read AtlasLoot's drops (%s)" % ns.Research.atlasStatus, ns.Research.atlas is not None and len(ns.Research.atlas) > 0)
# Her Forever gear is good: against these Classic stats only her head has an
# upgrade she can wear now (Embalmed Shroud +31%, or the Gnomeregan
# headpiece, whose Use: effect isn't counted). Corpseshroud (level 35) and
# Mantle of Lady Falther'ess (36) follow in a level or two.
check("What to chase: an upgrade to get now (%s)" % now, len(now) >= 1, chase)
check("... for her head, from a dungeon near her level",
      ("Embalmed Shroud" in now or "Electromagnetic Gigaflux Reactivator" in now)
      and any("head" in t for t in chase) and any("Scarlet Monastery" in t or "Gnomeregan" in t for t in chase), chase)
check("Coming soon: upgrades a level or two away (%s)" % later,
      "Corpseshroud" in later or "Mantle of Lady Falther'ess" in later, soon)
check("at least 3 recommendations in all (%s)" % sorted(set(now + later)), len(set(now + later)) >= 3, chase + soon)
check("never 'good shape'", not any("good shape" in t for t in shown))
check("no 'can't see' note when both are there", not any("can't see" in t for t in shown))
check("no errors", not errs, errs)

print("-- without AtlasLoot and Questie")
ns, shown, chase, soon, errs = gear_page(False)
for t in chase: print("   ", t[:220])
check("never 'Every slot is in good shape'", not any("good shape" in t for t in shown), chase)
note = [t for t in shown if "can't see" in t]
check("says it can't see dungeon drops or quest rewards", note and "dungeon drops" in note[0] and "quest rewards" in note[0], chase)
check("says to install AtlasLoot and Questie", note and "AtlasLoot" in note[0] and "Questie" in note[0], note)
check("no errors", not errs, errs)

print("-- without them, tips hidden (\"I know WoW\"), as the guildmate had it")
ns, shown, chase, soon, errs = gear_page(False, hide_tips=True)
for t in chase: print("   ", t[:220])
check("still never 'good shape'", not any("good shape" in t for t in shown), chase)
check("the 'can't see dungeon drops or quest rewards' note still shows (it isn't a tip)",
      any("can't see dungeon drops or quest rewards" in t for t in shown), chase)
check("no errors", not errs, errs)

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
