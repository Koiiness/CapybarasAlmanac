# The window's size switch: WoW's own shrink/grow button next to the close
# button (it was a small gray "Compact" text link: in game, 2026-12-04, the
# player didn't know the window could change size). Its arrows show what a
# click does; the tooltip says it in words.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime(setup=r'''
SetPortraitTexture = SetPortraitTexture or function() end
_TIP = {}
GameTooltip = GameTooltip or {}
GameTooltip.SetOwner = function() _TIP = {} end
GameTooltip.SetText = function(self, t) _TIP[#_TIP + 1] = tostring(t) end
GameTooltip.AddLine = function(self, t) _TIP[#_TIP + 1] = tostring(t) end
GameTooltip.Show = function() end
''')
start(L, ns, T)
G = L.globals()
L.eval('''function(ns)
  _TEX = {}
  ns.OpenPage(ns, "Overview")
  local b = ns.sizeButton
  b.SetNormalTexture = function(self, t) _TEX.normal = t end
  b.SetPushedTexture = function(self, t) _TEX.pushed = t end
  b.SetHighlightTexture = function(self, t) _TEX.highlight = t end
  ns.SetWindowSize("full")
end''')(ns)
b = ns.sizeButton
check("a button next to the close button (not a text link)", b is not None and b.SetMode is not None)
check("full size: WoW's shrink arrows", "UI-Panel-SmallerButton-Up" in str(G._TEX.normal), G._TEX.normal)
b.scripts.OnEnter(b)
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP) + 1))
check("its tooltip says what a click does: 'Compact window'", tip.startswith("Compact window") and "character panel" in tip, tip)
b.scripts.OnClick(b)
check("click: the compact window", str(ns.db.settings.windowSize) == "compact")
check("  and the button now shows WoW's grow arrows", "UI-Panel-BiggerButton-Up" in str(G._TEX.normal), G._TEX.normal)
b.scripts.OnEnter(b)
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP) + 1))
check("  tooltip: 'Full size'", tip.startswith("Full size"), tip)
b.scripts.OnClick(b)
check("click again: full size", str(ns.db.settings.windowSize) == "full")
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
for i in range(1, (len(ns.db.errors) if ns.db.errors else 0) + 1): print("   ERR", str(ns.db.errors[i].msg)[:300])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
