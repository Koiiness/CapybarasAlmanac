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
-- This client draws WoW's red buttons from atlases (the close button's).
C_Texture = { GetAtlasInfo = function(n) if n:find("^RedButton%-") then return { width = 32 } end end }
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
  b.SetNormalAtlas = function(self, t) _TEX.normal = t end
  b.SetPushedAtlas = function(self, t) _TEX.pushed = t end
  b.SetHighlightAtlas = function(self, t) _TEX.highlight = t end
  b.SetFrameLevel = function(self, l) _TEX.level = l end
  ns.SetWindowSize("full")
end''')(ns)
b = ns.sizeButton
check("a button next to the close button (not a text link)", b is not None and b.SetMode is not None)
check("uses the client's red-button art (atlas), like the close button", str(b.art) == "atlas")
check("drawn above the window's title art (it was under it: invisible)", (G._TEX.level or 0) > 100, G._TEX.level)
check("full size: WoW's shrink arrows", str(G._TEX.normal) == "RedButton-Condense" and str(G._TEX.pushed) == "RedButton-Condense-Pressed", G._TEX.normal)
b.scripts.OnEnter(b)
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP) + 1))
check("its tooltip says what a click does: 'Compact window'", tip.startswith("Compact window") and "character panel" in tip, tip)
b.scripts.OnClick(b)
check("click: the compact window", str(ns.db.settings.windowSize) == "compact")
check("  and the button now shows WoW's grow arrows", str(G._TEX.normal) == "RedButton-Expand", G._TEX.normal)
b.scripts.OnEnter(b)
tip = " | ".join(G._TIP[i] for i in range(1, len(G._TIP) + 1))
check("  tooltip: 'Full size'", tip.startswith("Full size"), tip)
b.scripts.OnClick(b)
check("click again: full size", str(ns.db.settings.windowSize) == "full")
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
for i in range(1, (len(ns.db.errors) if ns.db.errors else 0) + 1): print("   ERR", str(ns.db.errors[i].msg)[:300])
# Neither the atlas nor the old files: a text label, never an invisible button.
L2, ns2, T2 = new_runtime(setup="SetPortraitTexture = function() end C_Texture = { GetAtlasInfo = function() end } GetFileIDFromPath = function() end")
start(L2, ns2, T2)
L2.eval('function(ns) ns.OpenPage(ns, "Overview") ns.SetWindowSize("full") end')(ns2)
b2 = ns2.sizeButton
check("no art on this client: a text label instead (never invisible)", str(b2.art) == "text" and b2.label is not None)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
