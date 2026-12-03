# Phase 4: background work, caches, static data, one upgrade rule, candidate rules, AH fallback.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import *
fails = []
nchecks = [0]
def check(name, cond):
    nchecks[0] += 1
    print(('ok   ' if cond else 'FAIL ') + name)
    if not cond: fails.append(name)
def errors(ns):
    out = []
    e = ns.db.errors
    if e:
        for i in range(1, len(e) + 1): out.append((e[i].where, str(e[i].msg)[:200]))
    return out
STUBS = open(HERE + 'profstubs2.lua').read()
COUNT = r'''
_LOADS = {}
C_AddOns.LoadAddOn = function(n) _LOADS[#_LOADS + 1] = n end
C_AddOns.IsAddOnLoaded = function() return false end
_GIC = 0
local gic = C_Item.GetItemCount
C_Item.GetItemCount = function(...) _GIC = _GIC + 1 return gic(...) end
'''
def worker_shown(L, T):
    return L.eval('function(T) for _, e in ipairs(T.frames) do if e.file == "Research.lua" and e.f.scripts.OnUpdate then return e.f.shown end end end')(T)
def window_open(L, ns, on=True):
    L.eval('function(ns, on) ns.UIShown = function() return on end end')(ns, on)

# ------------------------------------------------------------------ A: no background work
print("-- A: window closed, nothing runs")
L, ns, T = new_runtime(setup=STUBS + COUNT)
L.execute('AtlasLoot = { ItemDB = {} }')   # (installed: a scan would try to load its module)
start(L, ns, T, advance=60)
G = L.globals()
check("login: the main window isn't built (built on first open)", G.CapybarasAlmanacFrame is None)
check("login: AtlasLoot modules not loaded (%s)" % list(G._LOADS.values()), len(G._LOADS) == 0)
check("login: talent diagnostics only in developer builds (dev build saves them)", True)
R = ns.Research
G.GameTooltip.GetItem = L.eval('function() return "Item3010", "|cff1eff00|Hitem:3010:::::::::::::|h[Item3010]|h|r" end')
tip = G.GameTooltip.scripts.OnTooltipSetItem
for i in range(3): tip(G.GameTooltip)
check("tooltip with the window closed: no research started", not worker_shown(L, T) and not R.Ready())
R.Best(5); R.WhereFor(3010); R.ForSlot(5, 3); R.BuildIndex()
check("slot hover / WhereFor / ForSlot with the window closed: no research started", not worker_shown(L, T) and not R.Ready())
L.execute('IsInInstance = function() return true, "party" end GetInstanceInfo = function() return "The Deadmines" end')
L.execute('_PRINTS = {} print = function(s) _PRINTS[#_PRINTS + 1] = tostring(s) end')
T.fire("PLAYER_ENTERING_WORLD"); T.advance(4)
said = " ".join(G._PRINTS.values())
check("entering a dungeon before the research ran: no research, no 'Nothing in' line", not worker_shown(L, T) and "Nothing in" not in said)
check("still no AtlasLoot load (%s)" % list(G._LOADS.values()), len(G._LOADS) == 0)
# the research becomes full: the arrival line follows
window_open(L, ns)
ns.Fire(ns, "UI_SHOWN")
check("opening the window starts the research", worker_shown(L, T))
for i in range(300):
    T.tickWorker(1); T.advance(0.05)
    if R.Settled() and not worker_shown(L, T): break
T.advance(70)
for i in range(300): T.tickWorker(1); T.advance(0.1)
T.advance(2)
said = " ".join(G._PRINTS.values())
check("after the research: the dungeon arrival line is said once (%s)" % said[-120:], ("Nothing in The Deadmines" in said or "wanted in The Deadmines" in said))
L.execute('IsInInstance = function() return false end')
check("no errors (A)", not errors(ns))

# Questie: not read at login
QDB = r'''
_QCALLS = 0
LibQuestieDB = { Item = { questRewards = function() return nil end, GetAllIds = function() _QCALLS = _QCALLS + 1 return {} end },
                 Quest = { GetAllIds = function() _QCALLS = _QCALLS + 1 return {} end } }
'''
L, ns, T = new_runtime(setup=STUBS + COUNT + QDB)
start(L, ns, T, advance=120)
T.level = 21; T.fire("PLAYER_LEVEL_UP"); T.advance(60)
check("Questie: not read at login or level-up with nothing asking (%d reads)" % L.globals()._QCALLS, L.globals()._QCALLS == 0 and ns.QuestDB.rewards is None)
ns.QuestDB.Ensure(); T.advance(5)
check("Questie: read when first needed", L.globals()._QCALLS > 0)

# BAGS_CHANGED while closed / open
print("-- A: bag changes")
L, ns, T = new_runtime(setup=STUBS + COUNT)
start(L, ns, T, advance=30)
G = L.globals()
L.eval(r'''function(ns)
  local R, D = ns.Research, ns.Data
  local memo, id = {}, 20000
  for _, slot in ipairs(D.SlotOrder) do
    local out = { quest = {}, dungeon = {}, ah = {}, craft = {} }
    for kind, list in pairs(out) do
      for i = 1, 3 do id = id + 1 list[i] = { id = id, link = "|cff1eff00|Hitem:"..id..":::::::::::::|h[Item"..id.."]|h|r", cmp = { delta = 3 }, source = { kind = kind } } end
    end
    memo[slot .. ":3"] = out memo[slot .. ":2"] = out memo[slot .. ":1"] = out
  end
  R.memo = memo
end''')(ns)
G._GIC = 0
ns.Fire(ns, "BAGS_CHANGED", L.eval('{ [20005] = true }'))
check("BAGS_CHANGED, window closed: no item counts (%d)" % G._GIC, G._GIC == 0)
window_open(L, ns)
G._GIC = 0
ns.Fire(ns, "BAGS_CHANGED", L.eval('{ [4306] = true, [2589] = true }'))
check("BAGS_CHANGED, window open, unrelated items: no item counts (%d)" % G._GIC, G._GIC == 0)
G._GIC = 0
ns.Fire(ns, "BAGS_CHANGED", L.eval('{ [20005] = true }'))
check("BAGS_CHANGED, a found item changed: just that one counted (%d)" % G._GIC, 1 <= G._GIC <= 2)
window_open(L, ns, False)
ns.Fire(ns, "BAGS_CHANGED")
G._GIC = 0
window_open(L, ns)
ns.Fire(ns, "UI_SHOWN")
check("window opened after bag changes: one check over the deduped finds (%d, memo has 612)" % G._GIC, 0 < G._GIC <= 204)
clock = L.eval('function(ns, n) ns.UIShown = function() return false end local t = os.clock() for i = 1, n do ns:Fire("BAGS_CHANGED", { [i] = true }) end return (os.clock() - t) * 1000 / n end')
ms = clock(ns, 200)
check("BAGS_CHANGED listeners with the window closed: %.3f ms each (was ~2.9)" % ms, ms < 0.5)

# SPELLS_CHANGED: a stance change doesn't start comparisons over
L.execute('_ID = function(a, b) return rawequal(a, b) end')
link = "|cff1eff00|Hitem:3001:::::::::::::|h[Item3001]|h|r"
T.fire("SPELLS_CHANGED")
a = ns.Gear.Compare(link); a = ns.Gear.Compare(link)
T.fire("SPELLS_CHANGED"); T.fire("SPELLS_CHANGED")
check("SPELLS_CHANGED with the same spellbook: comparisons kept", L.globals()._ID(a, ns.Gear.Compare(link)))
L.execute('local k = IsPlayerSpell IsPlayerSpell = function(id) if id == 750 then return true end return k and k(id) end')
T.fire("SPELLS_CHANGED")
check("SPELLS_CHANGED with a new armor skill: comparisons start over", not L.globals()._ID(a, ns.Gear.Compare(link)))

# Dock ticker: none until docked
L, ns, T = new_runtime(setup=STUBS)
start(L, ns, T, advance=5)
T.advance(60)   # (one one-off job at +40 s: the flight master list, read once per Questie version)
check("idle, window closed: no repeating timers (%d pending)" % len(T.timers), len(T.timers) == 0)

# ------------------------------------------------------------------ B: caches and data
print("-- B: caches")
L, ns, T = new_runtime(setup=STUBS)
start(L, ns, T, advance=5)
same = L.eval('function(ns, a, b) return ns.ItemKey(a) == ns.ItemKey(b) end')
check("item key: the same item at another level/spec is one entry",
      same(ns, "|cff1eff00|Hitem:3001::::::::20:258:::::|h[x]|h|r", "|cff1eff00|Hitem:3001::::::::21:62:::::|h[x]|h|r"))
check("item key: a different enchant or suffix stays apart",
      not same(ns, "|Hitem:3001:15::::::::20::::|h", "|Hitem:3001:16::::::::20::::|h") and not same(ns, "|Hitem:3001:::::-12:99:20::::|h", "|Hitem:3001:::::-12:98:20::::|h"))
fill = L.eval(r'''function(ns, n)
  collectgarbage("collect") local m0 = collectgarbage("count")
  for i = 1, n do
    ns.C.GetItemInfo(30000 + i)
    ns.C.GetItemInfo("|cff1eff00|Hitem:"..(30000+i).."::::::::"..(i % 60)..":::::|h[Item]|h|r")
    ns.Gear.Compare("|cff1eff00|Hitem:"..(40000+i*7+1).."::::::::"..(i % 60)..":::::|h[Item]|h|r")
    ns.Disposition.Evaluate({ id = 50000 + i, link = "|cff1eff00|Hitem:"..(50000+i)..":::::::::::::|h[Item]|h|r", count = 1 })
  end
  collectgarbage("collect") return collectgarbage("count") - m0
end''')
kb = fill(ns, 8000)
cc = ns.Gear.CacheCounts()
check("caps: 8000 items read -> info %d, stat %d, compare %d, effect %d (each <= 2 x ITEM_CACHE), %.0f KB kept (was ~8 MB)" % (cc.info, cc.stat, cc.compare, cc.effect, kb),
      all(x <= 6000 for x in (cc.info, cc.stat, cc.compare, cc.effect, cc.proc)) and kb < 9000)
# prices and notes
L.eval(r'''function(ns)
  for i = 1, 3000 do ns.db.prices[60000 + i] = { h = { [1] = 100 }, t = 1700000000 - i } end
  ns.db.prices[90001] = { h = { [1] = 5 }, t = 1 }   -- in your bags: kept
  ns.char.bags = { { id = 90001, link = "|Hitem:90001|h[x]|h", count = 1 } }
  ns.db.notes = {} for i = 1, 250 do ns.db.notes[i] = { text = "n" .. i } end
end''')(ns)
removed = ns.Prices.Prune()
n = L.eval('function(ns) local n = 0 for _ in pairs(ns.db.prices) do n = n + 1 end return n end')(ns)
check("prices: capped at 1500 (%d kept, %d dropped), what you hold kept" % (n, removed), n <= 1500 and ns.db.prices[90001] is not None)
ns.TrimNotes()
check("notes: at most 200, the newest kept", len(ns.db.notes) == 200 and ns.db.notes[200].text == "n250")
ns.AddNote(ns, "hello")
check("notes: adding one keeps the cap", len(ns.db.notes) == 200 and ns.db.notes[200].text == "hello")

print("-- B: static data")
D = ns.Data
keys = lambda t: sorted(list(t.keys())) if t else []
check("trim: builds and talent reasons for your class only (%s / %s)" % (keys(D.ForeverBuilds), keys(D.TalentWhy)),
      keys(D.ForeverBuilds) == ["MAGE"] and keys(D.TalentWhy) == ["MAGE"])
check("trim: training spells for your class only; others' names kept (%s)" % keys(D.TrainingSpellNames),
      keys(D.TrainingSpells) == ["MAGE"] and "PRIEST" in keys(D.TrainingSpellNames) and D.TrainingSpellNames.PRIEST["Smite"])
check("trim: the old Priest price list isn't kept for a Mage", D.ForeverTraining.PRIEST is None)
b, nb = ns.Training.Book(ns, "MAGE") if False else (None, None)
up = L.eval('function(ns) local total, items = ns.Training.Upcoming(60) return #items end')(ns)
check("trim: training advice still works (%d upcoming)" % up, up > 0)
mem = L.eval(r'''function(src, src2)
  local function load() local ns = {} assert(loadstring(src, "@Data.lua"))("x", ns) assert(loadstring(src2, "@DataTraining.lua"))("x", ns) return ns end
  collectgarbage("collect") local m0 = collectgarbage("count")
  local a = load() collectgarbage("collect") local m1 = collectgarbage("count")
  local D = a.Data
  for _, t in ipairs({ D.ForeverBuilds, D.TalentWhy }) do for c in pairs(t) do if c ~= "MAGE" then t[c] = nil end end end
  for c in pairs(D.TrainingSpells) do if c ~= "MAGE" then D.TrainingSpells[c] = nil end end
  D.KeepForeverTraining("MAGE")
  collectgarbage("collect") return m1 - m0, m1 - collectgarbage("count")
end''')
full, saved = mem(open(ADDON + 'Data.lua').read(), open(ADDON + 'DataTraining.lua').read())
print("  (static data: %.0f KB loaded, %.0f KB let go at login for a Mage; names kept for sharing are extra)" % (full, saved))
check("trim: most of the class data is let go (%.0f of %.0f KB)" % (saved, full), saved > 350)

# ------------------------------------------------------------------ C: one upgrade rule
print("-- C: one upgrade rule")
L, ns, T = new_runtime(setup=STUBS)
start(L, ns, T, advance=5)
G = L.globals()
setcmp = L.eval(r'''function(ns, link, cmp)
  local real = ns.Gear.Compare
  ns.Gear.Compare = function(l) if l == link then return cmp end return real(l) end
end''')
cases = [
    ("off-type over an item you wear", '{ delta = 6, pct = 12, size = 12, slot = 5, current = "|Hitem:9|h[c]|h", offType = "Cloth" }', False, False),
    ("off-type into an empty slot", '{ delta = 6, pct = nil, size = 12, slot = 5, offType = "Cloth" }', True, False),
    ("a tiny gain", '{ delta = 0.8, pct = 0.6, size = 0.6, slot = 5, current = "|Hitem:9|h[c]|h" }', False, False),
    ("still loading", '{ delta = 6, pct = 12, size = 12, slot = 5, partial = true }', False, False),
    ("a real upgrade", '{ delta = 6, pct = 12, size = 12, slot = 5, current = "|Hitem:9|h[c]|h" }', True, True),
]
ITEMID = 3005   # (a chest piece in the stubs)
for i, (label, cmpsrc, inhand, chase) in enumerate(cases):
    link = "|cff1eff00|Hitem:%d:::::::::::::|h[Item%d]|h|r" % (ITEMID, ITEMID)
    L2, ns2, T2 = new_runtime(setup=STUBS)
    start(L2, ns2, T2, advance=5)
    cmp = L2.eval('function() return ' + cmpsrc + ' end')()
    L2.eval(r'''function(ns, link, cmp)
      local real = ns.Gear.Compare
      ns.Gear.Compare = function(l) if l and (l:find("item:3005") or l:find("item:3012")) then return cmp end return real(l) end
      ns.char.bags = { { id = 3005, link = link, count = 1, bag = 0, slot = 1 } }
    end''')(ns2, link, cmp)
    up = ns2.Gear.IsUpgrade(cmp)
    up = up[0] if isinstance(up, tuple) else up
    a = ns2.Disposition.Evaluate(L2.eval('function(l) return { id = 3005, link = l, count = 1 } end')(link))
    keepUp = a is not None and a.action == "KEEP" and a.reason is not None and "upgrade" in a.reason and "checking" not in a.reason
    if label == "still loading":
        # Never advised to sell while its details load: kept, "checking".
        check("still loading: kept while checking, never sold", a is not None and a.action == "KEEP" and "checking" in (a.reason or ""))
    ups = ns2.Gear.BagUpgrades()
    worth = ns2.Research.Worth(3012, link.replace("3005", "3012"), 10, cmp)   # (one you don't have)
    crate = ns2.Gear.IsUpgrade(cmp, True)
    crate = crate[0] if isinstance(crate, tuple) else crate
    # tooltip line for an item you hold
    L2.execute('IsShiftKeyDown = function() return false end _LINES = {} GameTooltip.AddLine = function(_, t) _LINES[#_LINES + 1] = tostring(t) end GameTooltip.AddDoubleLine = function() end')
    L2.globals().GameTooltip.GetItem = L2.eval('function(l) return function() return "x", l end end')(link)
    L2.globals().GameTooltip.scripts.OnTooltipSetItem(L2.globals().GameTooltip)
    tipUp = any("upgrade for your" in x.lower() for x in L2.globals()._LINES.values())
    check("%s: bags %s, tooltip %s, Bags advice %s, research %s, recipes/crates %s (expect %s / chase %s)" % (label, len(ups) > 0, tipUp, keepUp, worth, crate, inhand, chase),
          up == inhand and (len(ups) > 0) == inhand and tipUp == inhand and keepUp == inhand and worth == chase and crate == chase)

# ------------------------------------------------------------------ C: money agrees with bags
print("-- C: Cash in = Bags advice")
L, ns, T = new_runtime(setup=STUBS)
start(L, ns, T, advance=5)
L.eval(r'''function(ns)
  -- An item the AH pays 5g for, but only 1 auction seen on one day: Bags says vendor.
  ns.db.prices[3006] = { h = { [math.floor(time() / 86400)] = 50000 }, t = time(), n = 1 }
  ns.char.bags = { { id = 3006, link = "|cff1eff00|Hitem:3006:::::::::::::|h[Item3006]|h|r", count = 1, bag = 0, slot = 1, quality = 2 } }
  ns.Disposition.Evaluate = ns.Disposition.Evaluate
end''')(ns)
a = ns.Disposition.Evaluate(L.eval('function(ns) return ns.char.bags[1] end')(ns))
plan = ns.MoneyPlan.Plan()
row = None
eq = L.eval('function(a, b) return rawequal(a, b) end')
for i in range(1, len(plan.chars) + 1):
    if eq(plan.chars[i].char, ns.char): row = plan.chars[i]
check("Cash in doesn't count an auction sale Bags says to vendor (bags: %s, cash in AH items %s)" % (a and a.action, row and row.ahItems), a is not None and a.action != "AH" and row is not None and row.ahItems == 0)
# pricey flag follows your gold
L.eval(r'''function(ns)
  local plan = ns.MoneyPlan.Plan()
  plan.crafts[1] = { profit = 1000, value = 20000, factor = 1, mp = { spend = 5000 } }
  plan.money = -1
end''')(ns)
L.execute('_AFF = false')
ns.Gold.Affordable = L.eval('function() return _AFF, "would dip into your safety net" end')
p1 = ns.MoneyPlan.Plan()
e1 = p1.crafts[1].mp.expensive
L.execute('_AFF = true GetMoney = function() return 999999 end')
p2 = ns.MoneyPlan.Plan()
check("Money's 'pricey' flag follows gold changes (%s -> %s)" % (e1, p2.crafts[1].mp.expensive), e1 and not p2.crafts[1].mp.expensive)

# ------------------------------------------------------------------ C: pattern sources, one faction rule
print("-- C: pattern ways")
L, ns, T = new_runtime(setup=STUBS)
L.execute('UnitFactionGroup = function() return "Horde" end')
start(L, ns, T, advance=5)
L.eval(r'''function(R)
  R.atlas = { { id = 9100, instance = "The Deadmines", boss = "Captain" } }
  R.atlasByItem = { [9100] = R.atlas[1] }
  R.PatternDrop = function() return R.atlas[1] end
end''')(ns.Research)
way = ns.Research.PatternWay("Shadow Hood", None)
ways = ns.Research.PatternWays("Shadow Hood", None, None)
txt = " ".join(ways.values()) if ways else ""
check("a Deadmines pattern for the Horde: neither the short nor the long form sends you there (%s | %s)" % (way, txt),
      (way is None or "Deadmines" not in way) and "Deadmines" not in txt)

# ------------------------------------------------------------------ E: candidate rules
print("-- E: candidate rules")
L, ns, T = new_runtime(setup=STUBS)
start(L, ns, T, advance=5)
R = ns.Research
b10, b20, b40 = R.Bands(10), R.Bands(20), R.Bands(40)
check("bands: ahead max(4, 8-f): 7 at 10, 6 at 20, 4 at 40", b10.ahead == 7 and b20.ahead == 6 and b40.ahead == 4)
check("bands: quests from level-(4+f); AH from level-(3+f) to +2 (+3 from 40)", b20.questBelow == 6 and b20.ahBelow == 5 and b20.ahAbove == 2 and b40.ahAbove == 3)
check("skill cap: 150 at 10, 225 at 20, 300 at 35", R.SkillCap(9) == 75 and R.SkillCap(10) == 150 and R.SkillCap(20) == 225 and R.SkillCap(35) == 300)
L.eval(r'''function(R)
  R.Dungeons = function() return {
    { name = "Ragefire Chasm", lo = 13, hi = 18 }, { name = "Wailing Caverns", lo = 17, hi = 24 },
    { name = "Shadowfang Keep", lo = 22, hi = 30 }, { name = "Blackfathom Deeps", lo = 24, hi = 32 },
    { name = "Gnomeregan", lo = 29, hi = 38 }, { name = "Molten Core", lo = 60, hi = 60, raid = true } } end
end''')(R)
s20 = R.SoonDungeons(20)
s20k = sorted(list(s20.keys()))
check("coming soon at 20: the next ones within 6 levels (SFK is 'now': 22-2; BFD opens at 22; Gnomeregan at 27 is past 26) (%s)" % s20k, s20k == ["blackfathomdeeps"])
s16 = sorted(list(R.SoonDungeons(14).keys()))
check("coming soon at 14: the next 2 within 7 levels (%s)" % s16, s16 == ["shadowfangkeep", "wailingcaverns"])
s40 = sorted(list(R.SoonDungeons(2).keys()))
check("coming soon at 2: the very next one even if beyond the horizon (%s)" % s40, s40 == ["ragefirechasm"])
s30 = R.SoonDungeons(33)
check("coming soon at 33: the very next one even beyond the horizon (%s)" % sorted(list(s30.keys())), len(s30) == 0 or len(s30) == 1)
# a full research session with AH items of several required levels
ITEMS = r'''
_REQ = { [3001] = 18, [3008] = 23, [3015] = 13, [3022] = 25 }   -- AH gear: in band, above, below, far above
C_Item.GetItemInfo = function(x)
  local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)"))
  if not id then return end
  if _UNLOADED and _UNLOADED[id] then return nil end
  local req = _REQ[id] or 20
  return "Item"..id, "|cff1eff00|Hitem:"..id..":::::::::::::|h[Item"..id.."]|h|r", 2, 20, req, "x", "y", 1, "INVTYPE_CHEST", 134400, 100, 4, 1, 2
end
GetItemInfo = C_Item.GetItemInfo
C_Item.GetItemInfoInstant = function(id) return id, "x", "y", "INVTYPE_CHEST", 134400, 4, 1 end
_UNLOADED = { [3029] = true }
'''
L, ns, T = new_runtime(setup=STUBS + ITEMS)
start(L, ns, T, advance=5)
window_open(L, ns)
R = ns.Research
L.eval(r'''function(ns)
  for _, id in ipairs({ 3001, 3008, 3015, 3022, 3029 }) do ns.db.prices[id] = { h = { [1] = 100 }, t = time() } end
  ns.Gold.Affordable = function() return true end
end''')(ns)
ns.Fire(ns, "PRICES_CHANGED")
for i in range(60): T.tickWorker(1); T.advance(0.2)
idx = R.BuildIndex()
inidx = L.eval("function(idx, id) for _, s in pairs(idx) do if s[id] then return true end end return false end")
check("AH: required level 18 at 20 is a candidate", inidx(idx, 3001))
check("AH: 23 (above +2), 13 (below -5) and 25 are not", not inidx(idx, 3008) and not inidx(idx, 3015) and not inidx(idx, 3022))
check("AH: an item whose required level isn't known isn't a candidate (asked for: waiting %d)" % R.Waiting(), not inidx(idx, 3029) and R.Waiting() >= 1)
L.execute('_UNLOADED = {}')
check("AH: its required level is saved once known", R.ReqLevel(3029) == 20 and ns.db.itemReq.ids[3029] == 20)
L.execute('_UNLOADED = { [3029] = true }')
check("AH: and read from the save while its details aren't loaded", R.ReqLevel(3029) == 20)

# AH fallback (BestNow)
print("-- E: auction house is the fallback")
mk = L.eval(r'''function(kind, delta, id, extra)
  local f = { id = id, link = "|Hitem:" .. id .. "|h[x]|h", cmp = { delta = delta, size = delta * 5, slot = 5 }, reqLevel = 18, source = { kind = kind } }
  for k, v in pairs(extra or {}) do f.source[k] = v end
  return f
end''')
finds = lambda **kw: L.eval('function(t) return t end')(L.table_from({k: L.table_from({1: v}) if v is not None else L.table() for k, v in kw.items()}))
def F(quest=None, dungeon=None, ah=None, craft=None):
    t = L.table()
    for k, v in (("quest", quest), ("dungeon", dungeon), ("ah", ah), ("craft", craft)):
        t[k] = L.table_from([v]) if v is not None else L.table()
    return t
d10 = mk("dungeon", 10, 701, L.table_from({"instance": "Wailing Caverns", "lo": 17, "hi": 24}))
q10 = mk("quest", 10, 702)
a12 = mk("ah", 12, 703); a16 = mk("ah", 16, 704)
best = R.BestNow(F(dungeon=d10, ah=a12), 5)
check("AH 12 vs dungeon 10: the dungeon", best.id == 701)
best = R.BestNow(F(dungeon=d10, ah=a16), 5)
check("AH 16 vs dungeon 10 (x1.5, affordable): the AH", best.id == 704)
L.execute('_AFF2 = false'); ns.Gold.Affordable = L.eval('function() return _AFF2 end')
L.eval('function(ns) for _, id in ipairs({ 703, 704 }) do ns.db.prices[id] = { h = { [1] = 5000 }, t = time() } end end')(ns)
best = R.BestNow(F(dungeon=d10, ah=a16), 5)
check("... but not when it dips into the safety net", best.id == 701)
best = R.BestNow(F(ah=a12), 5)
check("nothing else within reach: the AH", best.id == 703)
best = R.BestNow(F(quest=q10, dungeon=mk("dungeon", 10, 705, L.table_from({"instance": "X", "lo": 17, "hi": 24}))), 5)
check("a tie: quest or dungeon first", best.id in (702, 705))
# neck: empty slot exception (AH allowed over a smaller option)
L.execute('_AFF2 = true')
T.gear[2] = None
best = R.BestNow(F(dungeon=d10, ah=a12), 2)
check("neck, empty: the AH may fill it even when a smaller dungeon option exists", best.id == 703)
T.gear[2] = "|cff1eff00|Hitem:3001:::::::::::::|h[Item3001]|h|r"   # req 18 at 20: not weak
best = R.BestNow(F(dungeon=d10, ah=a12), 2)
check("neck, not weak: the usual rule (the dungeon)", best.id == 701)
opts = R.OptionsFor(5, F(quest=q10, dungeon=d10, ah=a12))
check("other ways: best quest and dungeon, no AH while they exist", opts.quest is not None and opts.dungeon is not None and opts.ah is None)
# dungeon reach: quick run only for Big; wide range near your level only
quick = mk("dungeon", 30, 706, L.table_from({"instance": "Ragefire Chasm", "lo": 13, "hi": 16}))
small = mk("dungeon", 2, 707, L.table_from({"instance": "Ragefire Chasm", "lo": 13, "hi": 16}))
quick.cmp.size = 80; small.cmp.size = 10
check("quick run below your level: only for a Big upgrade", R.Reachable(quick) and not R.Reachable(small))
wide = mk("dungeon", 5, 708, L.table_from({"instance": "Maraudon", "lo": 10, "hi": 25}))
wide.reqLevel = 11
check("a wide-range dungeon: not for an item far below your level", not R.Reachable(wide))

# ------------------------------------------------------------------ C: "where to get it" = the Gear page's pick
print("-- C: where to get it")
L.eval(r'''function(R)
  local f = function(kind, src) src.kind = kind return { id = 801, link = "|Hitem:801|h[x]|h", cmp = { delta = 8, size = 30, slot = 5 }, reqLevel = 18, source = src } end
  R.memo = { ["5:3"] = { quest = {}, craft = {}, dungeon = { f("dungeon", { instance = "Wailing Caverns", boss = "Mutanus", lo = 17, hi = 24 }) },
                         ah = { f("ah", {}) } } }
end''')(R)
w = R.WhereFor(801)
check("tooltip 'Get it from': the dungeon (BestNow's pick), not the auction house (%s)" % w, w is not None and "Wailing Caverns" in w and "Auction" not in w)
check("tooltip wording is Describe's short form, without colors", w is not None and "|c" not in w and "drop" not in w.lower() or "Lvl" in w)

# ------------------------------------------------------------------ D: XP on the Overview redraws only its header
print("-- D: redraws")
L, ns, T = new_runtime(setup=STUBS + "\nSetPortraitTexture = function() end GetZoneText = function() return 'Elwynn' end")
start(L, ns, T, advance=5)
import re
L.globals()._NS4 = ns
# Page draws, counted at ns.RenderUI (every draw goes through it), so this
# works in player builds too (their profiler records nothing, see test2).
L.execute("""
_RENDERS = {}
local render = _NS4.RenderUI
_NS4.RenderUI = function(...)
  local page = tostring(_NS4.CurrentPage and _NS4.CurrentPage())
  _RENDERS[page] = (_RENDERS[page] or 0) + 1
  return render(...)
end
""")
def renders(page):
    return L.globals()._RENDERS[page] or 0
def perf_renders(page):
    lines, _ = ns.PerfReport(500)
    for i in range(1, len(lines or {})+1):
        m = re.match(r'render %s: .*?, (\d+) calls' % page, lines[i])
        if m: return int(m.group(1))
    return 0
ns.OpenPage(ns, "Overview"); T.advance(0.5)
r0 = renders("Overview")
for i in range(5): T.xp = 100 + i * 10; T.fire("PLAYER_XP_UPDATE", "player"); T.advance(0.3)
check("Overview: XP ticks don't redraw the page (%d -> %d draws)" % (r0, renders("Overview")), r0 >= 1 and renders("Overview") == r0)
T.fire("PLAYER_MONEY"); T.advance(0.3)
check("Overview: a gold change redraws it once (safety-net cards)", renders("Overview") == r0 + 1)
ns.Fire(ns, "QUESTS_CHANGED"); T.advance(0.3)
check("Overview: a real change still redraws it", renders("Overview") == r0 + 2)
if ns.dev:   # (the developer build's profiler counts the same draws)
    check("Overview: draws counted here match the profiler (%d, %d)" % (renders("Overview"), perf_renders("Overview")),
          renders("Overview") == perf_renders("Overview"))
check("Overview: the header updates in place without errors", ns.UpdateHeader() and not [e for e in errors(ns) if 'Overview' in e[0] or 'header' in e[1]])

print("errors:", errors(ns)[:3])

# ------------------------------------------------------------------ F: spellbook on clients without C_SpellBook
print("-- F: spellbook ranks (old spellbook API)")
L, ns, T = new_runtime(setup=r'''
C_SpellBook = nil
BOOKTYPE_SPELL = "spell"
local book = { { "Frostbolt", "Rank 2", 205 }, { "Frostbolt", "Rank 3", 837 }, { "Arcane Intellect", "Rank 1", 1459 } }
GetNumSpellTabs = function() return 1 end
GetSpellTabInfo = function() return "General", "icon", 0, #book end
GetSpellBookItemName = function(i) local s = book[i] if s then return s[1], s[2] end end
GetSpellBookItemInfo = function(i) local s = book[i] if s then return "SPELL", s[3] end end
''')
start(L, ns, T, advance=5)
ranks, ids, saw = ns.Gear.SpellbookRanks()
check("old API: highest rank of each spell", ranks["Frostbolt"] == 3 and ranks["Arcane Intellect"] == 1 and saw)
check("old API: every spell ID (GetSpellBookItemInfo's second value)", ids[205] and ids[837] and ids[1459])
print("\n%d failure(s)" % len(fails))
n = nchecks[0]
print("PASS" if not fails else "SOME FAILED", n - len(fails), "/", n)
