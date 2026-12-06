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
local items = { [17008] = "Small Scroll", [270866] = "Titan Relic", [9001] = "Plans: Favor Helm", [9002] = "Plans: Dropped Helm", [9003] = "Pattern: Vendor Robe" }
_CALLS = { npcName = 0, npcDrops = 0 }
LibQuestieDB = {
  Item = {
    questRewards = function() return nil end,
    name = function(id) return items[id] end,
    vendors = function(id) if id == 9001 then return { 77 } elseif id == 9003 then return { 78 } end end,
    npcDrops = function(id) if id == 270866 then return { 260326 } end if id == 17008 then return { 4421 } end _CALLS.npcDrops = _CALLS.npcDrops + 1 if id == 9002 then local t = {} for i = 1, 31 do t[i] = 100 + i end return t end end,
    objectDrops = function() end,
    IdsByName = function(n) for id, nm in pairs(items) do if nm == n then return { id } end end return {} end,
  },
  Quest = {
    name = function(q) return ({ [95664] = "Elder Knowledge", [98823] = "Earthen Echo", [500] = "Talk to Bob", [501] = "Bob's Errand", [502] = "Side Path", [6521] = "An Unholy Alliance", [6522] = "An Unholy Alliance",
      [96984] = "Heart of Disruption", [92434] = "Blood in the Streets", [545] = "Dalaran Patrols", [544] = "Prison Break In", [93680] = "Key to the City" })[q] or ("Quest " .. q) end,
    startedBy = function(q)
      if q == 95664 then return { nil, nil, { 270866 } } end
      if q == 6522 then return { nil, nil, { 17008 } } end
      if q == 6521 then return { { 2425 } } end
      if q == 98823 then return { { 9087 } } end
      if q == 500 or q == 501 or q == 502 then return { { 77 } } end
      if q == 92434 or q == 545 or q == 544 or q == 93680 then return { { 2410 } } end
      if q == 96984 then return { { 9087 } } end   -- (from whoever Blood in the Streets is handed in to)
    end,
    finishedBy = function(q) return { { 9087 } } end,
    preQuestSingle = function(q) if q == 6521 then return { 6522 } elseif q == 98823 then return { 95664 } elseif q == 501 then return { 500, 502 }
      elseif q == 96984 then return { 92434 } elseif q == 92434 then return { 545 } end end,
    preQuestGroup = function(q) if q == 545 then return { 544, 93680 } end end,
    questLevel = function() return 31 end, requiredLevel = function(q) if q == 544 or q == 93680 or q == 545 or q == 92434 then return 30 end return 24 end,
    zoneOrSort = function() return 16732 end, questFlags = function() return 0 end,
  },
  Npc = { name = function(n) _CALLS.npcName = _CALLS.npcName + 1 if n == 4421 then return "Charlga Razorflank" elseif n == 260326 then return "Relic Guardian" elseif n == 9087 then return "Bashana Runetotem" elseif n == 77 then return "Nina Surefire" elseif n == 78 then return "Some Vendor" end return "Mob " .. n end,
          zoneID = function(n) if n == 4421 then return 491 elseif n == 260326 then return 16732 elseif n == 9087 then return 1638 end return 400 end, friendlyToFaction = function() return "AH" end,
          minLevel = function() return 30 end, maxLevel = function() return 30 end,
          spawns = function(n) if n == 9087 then return { [1638] = { { 40.5, 55.2 } } } end end },
}
C_Map = C_Map or {}
C_Map.GetAreaInfo = function(a) return ({ [16732] = "Excavation Site: Wetlands", [491] = "Razorfen Kraul", [1638] = "Thunder Bluff" })[a] or ("Area " .. a) end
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
QD = ns.QuestDB
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)
info = QD.Info(98823)
print("needs:", info.needs, "| first:", info.first and info.first.name, "|", info.first and info.first.how)
check("Earthen Echo needs Elder Knowledge", info.needs == "Elder Knowledge")
check("the chain starts from the Titan Relic drop", info.first and "Titan Relic" in info.first.how and "Relic Guardian" in info.first.how and "Excavation Site: Wetlands" in info.first.how)
check("no pin at Bashana while Elder Knowledge isn't done", ns.Pins.ForQuest(98823) is None or (ns.Pins.ForQuest(98823).quest == "Elder Knowledge"))
G._DONE[95664] = True
L.execute("for k in pairs(_DONE) do end")
check("once done, no earlier step", QD.MissingPrereq(98823) is None)
# preQuestSingle: any one done is enough
check("one of several earlier quests missing: needed", QD.MissingPrereq(501) == 500)
G._DONE[502] = True
check("any one done is enough (preQuestSingle)", QD.MissingPrereq(501) is None)
# wording
src = L.eval('function() return { kind = "quest", pickup = true, quest = "Earthen Echo", qlevel = 31, needs = "Elder Knowledge", zone = "Thunder Bluff", starter = "Bashana Runetotem", firstHow = "loot a Titan Relic from the Relic Guardian in Excavation Site: Wetlands (it starts the quest)" } end')()
f = L.eval('function(src) return { id = 1, reqLevel = 24, source = src } end')(src)
short = ns.Research.Describe(f, "short", L.eval("function() return { plain = true } end")())
main, detail = ns.Research.Describe(f)
print("short:", short); print("long:", main); print("detail:", detail)
check("short line says what comes first, not Thunder Bluff", "first" in short and "Thunder Bluff" not in short)
check("details say where to start", detail and "Relic Guardian" in detail)
ua = QD.Info(6521)
print("   unholy:", ua.needs, "|", ua.first and ua.first.name, "|", ns.Quests.WhereToStart(ua))
check("same-name chain: 'its first part', not its own name", ua.needs == "its first part" and ua.first.name == "An Unholy Alliance (first part)")
check("and says where the first part starts", "start An Unholy Alliance (first part): loot a Small Scroll from Charlga Razorflank in Razorfen Kraul" in ns.Quests.WhereToStart(ua))
# Heart of Disruption: Prison Break In + Key to the City (both), then Dalaran
# Patrols, then Blood in the Streets. Naming only "Blood in the Streets" sent
# players to an NPC who wouldn't offer it yet.
def heart(inlog, level, done=()):
    L.execute("_INLOG = { %s } C_QuestLog.GetLogIndexForQuestID = function(q) return _INLOG[q] end" % ", ".join("[%d] = 1" % q for q in inlog))
    T.level = level
    for q in (544, 93680): G._DONE[q] = q in done
    T.fire("QUEST_ACCEPTED", 0, 0)   # (as in game: accepting a quest clears what was worked out)
    info = QD.Info(96984)
    return info.nextStep, ns.Quests.WhereToStart(info)
nxt, where = heart([544, 93680], 30)
print("   ", nxt, "|", where)
check("both first steps in your log: 'finish them first'", nxt == "finish Prison Break In and Key to the City first")
# The track: a mark per step (5), then what to do now.
ICON = {k: str(v) for k, v in QD.ChainIcons.items()}
def marks(text): return [k for pos, k in sorted((text.find("|T" + ICON[k] + ":", i), k) for k in ICON for i in range(0, len(text)) if text.startswith("|T" + ICON[k] + ":", i))]
print("    marks:", marks(where))
check("the track: both first steps in your log (?), three to come", marks(where) == ["active", "active", "later", "later", "later"])
check("  and what to do now: finish both", where.endswith("finish Prison Break In (in your quest log) and finish Key to the City (in your quest log)"))
nxt, where = heart([], 30)
check("not picked up: 'get them first'", nxt == "get Prison Break In and Key to the City first")
nxt, where = heart([], 28)
print("   ", nxt, "|", where)
check("too low: 'get them first, at level 30'", nxt == "get Prison Break In and Key to the City first, at level 30" and "at level 30" in where)
nxt, where = heart([544], 30)
check("one in your log, one not: finish one and get the other", nxt == "finish Prison Break In and get Key to the City first")
nxt, where = heart([], 30, done=(93680,))
check("one already done: only the other", nxt == "get Prison Break In first" and where.endswith("pick up Prison Break In from Mob 2410 in Area 400"))
check("  its track: ! for the one to pick up, a check for the one done", marks(where) == ["next", "done", "later", "later", "later"], )
# Further along: the first two done, Dalaran Patrols in your log; then Blood in the Streets in your log.
nxt, where = heart([545], 30, done=(544, 93680))
print("   ", nxt, "|", where)
check("mid-chain: what you're on now (Dalaran Patrols in your log)", nxt == "finish Dalaran Patrols first" and where.endswith("  finish Dalaran Patrols (in your quest log)"))
check("  two checks, then Dalaran Patrols (?), then two to come", marks(where) == ["done", "done", "active", "later", "later"])
chain = QD.Chain(96984)
check("  'step 3 of 5'", QD.ChainStepText(chain) == "step 3 of 5")
G._DONE[545] = True
nxt, where = heart([92434], 30, done=(544, 93680))
check("last step: finish Blood in the Streets", nxt == "finish Blood in the Streets first")
# In game (2026-12-04): Blood in the Streets done but not handed in. It said
# "finish Blood in the Streets"; what you do is hand it in, and the same
# person then gives you Heart of Disruption.
L.execute("C_QuestLog.IsComplete = function(q) return q == 92434 end")
nxt, where = heart([92434], 30, done=(544, 93680))
print("   ready:", where[-140:])
check("ready to hand in: says hand it in, to whom and where", "hand in Blood in the Streets to Bashana Runetotem in Thunder Bluff (41, 55)" in where)
check("  and that they then give you Heart of Disruption (one trip)", where.endswith("who then gives you Heart of Disruption"))
check("  its mark: the yellow ? (hand in)", marks(where) == ["done", "done", "done", "ready", "later"])
spot = ns.Pins.ForQuest(96984)
check("  the pin: where you hand it in", spot is not None and str(spot.label) == "Bashana Runetotem" and str(spot.quest) == "Blood in the Streets")
lines = QD.ChainLines(QD.Chain(96984))
check("  the details: every step, numbered, with how far you are", len(lines) == 5 and "4. Blood in the Streets" in str(lines[4]) and "ready to hand in" in str(lines[4]))
L.execute("C_QuestLog.IsComplete = nil")
# All handed in: Heart of Disruption itself is next.
G._DONE[92434] = True
nxt, where = heart([], 30, done=(544, 93680))
check("all earlier steps done: nothing missing", QD.MissingPrereq(96984) is None)
chain = QD.Chain(96984)
check("  its track: four checks, then its !", [s.state for s in [chain.steps[i] for i in range(1, 6)]] == ["done", "done", "done", "done", "next"])
G._DONE[92434] = False
# The pages draw with a chain on them (Quests, Overview), without errors.
L.execute("C_QuestLog.IsComplete = function(q) return q == 92434 end")
heart([92434], 30, done=(544, 93680))
L.execute("SetPortraitTexture = SetPortraitTexture or function() end")
before = len(ns.db.errors) if ns.db.errors else 0
for page in ("Quests", "Overview"):
    ns.OpenPage(ns, page); T.advance(0.3)
    L.eval("function(ns) ns.RenderUI() end")(ns)
errs = ns.db.errors
check("pages draw with a chain, no new errors", (len(errs) if errs else 0) == before)
# Rewards worth having (Quests, Worth doing): the chain's track once, after
# the title; under it what it's worth, then the next step. (In game it
# showed twice: the "where to start" line carried the track as well.)
L.eval('''function(ns)
  local info = ns.QuestDB.Info(96984)
  ns.Quests.WorthDoing = function() return { { item = 1, link = "[Battle Spaulders]", why = "a handy item", score = 10, quest = info, soon = false } } end
  _WROWS = {}
  local row = ns.PageKit.Row
  ns.PageKit.Row = function(o, ...) if type(o) == "table" and tostring(o.key or ""):find("^worth:") then _WROWS[#_WROWS + 1] = o end return row(o, ...) end
  ns.OpenPage(ns, "Quests") ns.SetPageSection("Quests", "Worth") ns.RenderUI()
end''')(ns)
wr = G._WROWS
r = wr[1] if wr and len(wr) > 0 else None
print("   worth row:", r and str(r.title)[-80:], "|", r and repr(str(r.sub)))
both = (str(r.title) + str(r.sub)) if r else ""
check("worth row: the track once (5 marks in all)", r is not None and both.count("|T") == 5 and str(r.sub).count("|T") == 0)
check("  under it: what it's worth, then the next step", r is not None and str(r.sub).find("a handy item") < str(r.sub).find("Step 4 of 5: Hand in Blood in the Streets"))
check("  no 'Pick up' while an earlier step is open", r is not None and not str(r.title).startswith("Pick up"))
# Two rewards along one chain (Blood in the Streets, then Heart of Disruption):
# one row, the earlier one, saying what comes after it.
L.eval('''function(ns)
  local a, b = ns.QuestDB.Info(92434), ns.QuestDB.Info(96984)
  ns.Quests.WorthDoing = function() return {
    { item = 1, link = "[Battle Spaulders]", why = "a handy item", score = 10, quest = b, soon = false },
    { item = 2, link = "[Plans: Something]", why = "a Blacksmithing recipe", score = 10, quest = a, soon = false } } end
  _WROWS = {}
  ns.RenderUI()
end''')(ns)
import re
plain = lambda t: re.sub(r"\|c[0-9a-fA-F]{8}|\|r", "", t)
wr = G._WROWS
rows = [wr[i] for i in range(1, len(wr) + 1)]
print("   one chain:", [str(x.title)[:40] for x in rows], "|", rows and repr(str(rows[0].sub))[:200])
check("one chain, two rewards: one row (the earlier step's)", len(rows) == 1 and "Blood in the Streets" in str(rows[0].title))
both = str(rows[0].title) + str(rows[0].sub) if rows else ""
check("  and it shows it's a chain: the whole track (5 marks) once, after the title", len(rows) == 1 and both.count("|T") == 5 and str(rows[0].sub).count("|T") == 0)
check("  with where you are on it", len(rows) == 1 and "Step 4 of 5: Hand in Blood in the Streets" in plain(str(rows[0].sub)))
check("  short: '+1 more reward along this chain'", len(rows) == 1 and "+1 more reward along this chain" in plain(str(rows[0].sub)) and "Heart of Disruption" not in plain(str(rows[0].sub)).split("Step")[0])
# (No dropdown: a tap shows it on the map. Its tooltip names the rewards.)
ml = plain(str(rows[0].tip)) if rows else ""
check("  its tooltip names the rewards along it", "Rewards along it: Blood in the Streets (a Blacksmithing recipe), Heart of Disruption (a handy item)" in ml)
check("  and a tap shows it on the map (the pin, no dropdown)", len(rows) == 1 and rows[0].onClick is not None and rows[0].pin == True and rows[0].more is None)
for i in range(before + 1, (len(errs) if errs else 0) + 1): print("   ERR", str(errs[i].msg)[:600])
L.execute("C_QuestLog.IsComplete = nil")
G._DONE[545] = False
# A long chain (Test of Lore, 8 steps) folds runs into one icon and a count,
# so its track stays on one line: check x2, ?, dot x5.
long = L.eval('''function(ns)
  local st = {}
  for i, s in ipairs({ "done", "done", "active", "later", "later", "later", "later", "later" }) do st[i] = { id = i, name = "s" .. i, state = s } end
  return ns.QuestDB.ChainTrack({ steps = st })
end''')(ns)
print("   8-step track:", long)
check("an 8-step chain: 3 marks, with x2 and x5", str(long).count("|T") == 3 and "x2" in str(long) and "x5" in str(long))
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
