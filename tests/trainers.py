import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start
fails = 0
nchecks = 0
def check(name, ok, extra=""):
    global fails, nchecks
    nchecks += 1
    if not ok: fails += 1
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else "  " + str(extra)))
SETUP = r'''
_TEST.faction = "Horde"
UnitFactionGroup = function() return _TEST.faction end
C_Map = C_Map or {}
local AREAS = { [1637] = "Orgrimmar", [1497] = "Undercity", [33] = "Stranglethorn Vale", [405] = "Desolace", [331] = "Ashenvale",
                [440] = "Tanaris", [45] = "Arathi Highlands", [15] = "Dustwallow Marsh", [1537] = "Ironforge", [1519] = "Stormwind City" }
C_Map.GetAreaInfo = function(a) return AREAS[a] end
SetPortraitTexture = function() end GetZoneText = function() return "Orgrimmar" end
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
T.level = 28
PR = ns.Professions
db = ns.db
L.execute('''local ns = ...''') if False else None
setTrainer = L.eval('''function(db) db.trainer = {
  ["Journeyman Blacksmith"] = { prof = "Blacksmithing", skill = 50, cost = 450, level = 10, npc = "James Van Brunt", zone = "Undercity" },
  ["Warder's Belt"] = { prof = "Blacksmithing", skill = 150, cost = 3825, level = 0, npc = "James Van Brunt", zone = "Undercity" },
} end''')
setTrainer(db)
P = L.eval('function(n, r, m) return { name = n, rank = r, max = m } end')
hint = lambda n, r, m: PR.TrainerHint(P(n, r, m))
h = hint("Blacksmithing", 150, 150); print(h)
check("BS 150 Horde -> Saru, Orgrimmar", h and h.startswith("Ready for Expert (225).") and "Saru Steelfury" in h and "Orgrimmar" in h, h)
a = PR.TrainerAdvice(P("Blacksmithing", 150, 150))
check("advice has a pin", a.spot and a.spot.area == 1637 and abs(a.spot.x - 82.4) < 1, a.spot)
h = hint("Blacksmithing", 75, 75); print(h)
check("Journeyman: the visited trainer who taught it", h and "James Van Brunt" in h, h)
h = hint("Blacksmithing", 225, 225); print(h)
check("Artisan at 28 -> level 35, Brikk", h and "unlocks at level 35" in h and "Brikk Keencraft" in h, h)
T.level = 40
h = hint("Blacksmithing", 225, 225); print(h)
check("Artisan ready -> Brikk in Booty Bay", h and h.startswith("Ready for Artisan") and "Booty Bay" in h, h)
T.level = 15
h = hint("Mining", 150, 150); print(h)
check("Mining has no level limit", h and h.startswith("Ready for Expert") and "Makaru" in h, h)
h = hint("Tailoring", 145, 150); print(h)
check("Tailoring 145 at level 15 -> level 20; Horde Expert is Josef", h and "unlocks at level 20" in h and "Josef Gregorian" in h, h)
T.level = 28
h = hint("Cooking", 150, 150); print(h)
check("Cooking Expert: book from Wulan (Horde)", h and "Buy the book \"Expert Cookbook\"" in h and "Wulan" in h and "Desolace" in h, h)
T.level = 40
h = hint("Cooking", 215, 225); print(h)
check("Cooking Artisan needs 225", h and "needs Cooking 225; you're 215" in h, h)
h = hint("First Aid", 225, 225); print(h)
check("First Aid Artisan: Triage from the Horde doctor", h and "Triage" in h and "Doctor Gregory Victor" in h, h)
h = hint("Enchanting", 225, 225); print(h)
a = PR.TrainerAdvice(P("Enchanting", 225, 225))
check("Annora: inside Uldaman", h and "Annora" in h and "inside Uldaman" in h, h)
T.faction = "Alliance"
T.level = 28
h = hint("Blacksmithing", 150, 150); print(h)
check("Alliance BS Expert -> not Saru", h and "Saru" not in h and ("Bengus Deepforge" in h or "Alard Schmied" in h), h)
h = hint("Fishing", 150, 150); print(h)
check("Fishing Expert: book from Old Man Heming", h and "The Bass and You" in h and "Old Man Heming" in h, h)
h = hint("Blacksmithing", 100, 150)
check("not near the cap: no hint", h is None, h)
# A visited trainer who taught Expert wins.
L.eval('function(db) db.trainer["Expert Blacksmith"] = { prof = "Blacksmithing", skill = 125, cost = 5000, level = 20, npc = "Alard Schmied", zone = "Dalaran" } end')(db)
h = hint("Blacksmithing", 150, 150); print(h)
check("recorded Expert trainer wins", h and "Alard Schmied" in h, h)
print("fails", fails)
# The pages draw the trainer row without errors.
T.faction = "Horde"; T.level = 28
L.eval('''function(ns) ns.char.professions = { { name = "Blacksmithing", rank = 150, max = 150 }, { name = "Mining", rank = 150, max = 150 } }
  ns.char.recipes = ns.char.recipes or {} end''')(ns)
ns.OpenPage(ns, "Professions"); T.advance(0.5)
ns.OpenPage(ns, "Overview"); T.advance(0.5)
errs = [ (e.where, e.msg) for e in (ns.db.errors or {}).values() ] if ns.db.errors else []
print("errors", errs[-3:])
check("pages draw without errors", not [e for e in errs if 'rofession' in str(e) or 'Overview' in str(e) or 'trainer' in str(e)], errs[-3:])
print("fails", fails)
print("PASS" if not fails else "SOME FAILED", nchecks - fails, "/", nchecks)
