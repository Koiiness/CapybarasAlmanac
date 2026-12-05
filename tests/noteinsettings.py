# "Leave a note" lives in Settings > Data, not as its own tab (in game,
# 2026-12-04: "it shouldn't be its own tab, it should be in the options").
# A note left from Settings is still about the page you were on before it.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime(setup=r'''
SetPortraitTexture = SetPortraitTexture or function() end
_POPUP = {}
StaticPopup_Show = function(which, arg) _POPUP = { which = which, arg = arg } end
''')
start(L, ns, T)
G = L.globals()
L.eval(r'''function(ns)
  _ROWS = {}
  local P = ns.PageKit
  local row = P.Row
  P.Row = function(o, ...) if type(o) == "table" then _ROWS[#_ROWS + 1] = o end return row(o, ...) end
  ns.OpenPage(ns, "Gear")
  _ROWS = {}
  ns.OpenPage(ns, "Settings") ns.SetPageSection("Settings", "Data") ns.RenderUI()
end''')(ns)
rows = [G._ROWS[i] for i in range(1, len(G._ROWS) + 1)]
note = [r for r in rows if str(r.title) == "Leave a note"][-1:]   # (the page draws more than once)
check("no note tab beside the page tabs", ns.noteButton is None)
check("Settings > Data has a Leave a note row", len(note) == 1, [str(r.title) for r in rows])
check("  it says which page the note is about: Gear (the one before Settings)", len(note) == 1 and "Gear" in str(note[0].sub), note and str(note[0].sub))
if note: note[0].onClick()
check("  tapping it opens the note box for the Gear page", str(G._POPUP.which) == "CAPYBARASALMANAC_NOTE" and str(G._POPUP.arg) == "Gear")
L.eval('function(ns) ns:AddNote("the chase list flickers") end')(ns)
n = ns.db.notes[len(ns.db.notes)]
check("the saved note is filed under Gear, not Settings", str(n.page) == "Gear", n.page)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
