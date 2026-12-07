# No "Show on map" buttons (2026-12-06: "show on map in general shouldn't
# exist"). A row whose only extra was the map is tapped to pin it (pin=true).
# A row with real details keeps them, and a small map pin button at its top
# right shows the map. A Next up card with a place has the same pin button.
import sys, os, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra != "" else "")))

# 1. Nowhere in the code: no "Show on map" label, no Pins.Action helper.
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "CapybarasAlmanac")
hits = []
for fn in sorted(os.listdir(root)):
    if not fn.endswith(".lua"): continue
    for i, line in enumerate(open(os.path.join(root, fn), encoding="utf-8"), 1):
        code = line.split("--", 1)[0]
        if re.search(r'["\']Show on map["\']', code) or "Pins.Action" in code or "PN.Action" in code:
            hits.append("%s:%d %s" % (fn, i, line.strip()[:100]))
check("no Show on map button anywhere in the code", not hits, hits[:5])
# No "Item details" button either (2026-12-06: hover shows the item and the
# compare, the row's details say why, and Shift-click links it).
hits2 = []
for fn in sorted(os.listdir(root)):
    if not fn.endswith(".lua"): continue
    for i, line in enumerate(open(os.path.join(root, fn), encoding="utf-8"), 1):
        if re.search(r'["\']Item details["\']', line.split("--", 1)[0]):
            hits2.append("%s:%d" % (fn, i))
check("no Item details button anywhere in the code", not hits2, hits2[:5])

L, ns, T = new_runtime(setup="SetPortraitTexture = function() end")
start(L, ns, T)
G = L.globals()
G._NS = ns
nErr0 = len(ns.db.errors or {})
check("Pins.Action is gone", ns.Pins.Action is None)

# 2. A row with details and a place: the pin button. (Checked inside the
# render: the next render reuses the widgets.)
L.execute(r"""
_SHOWN, _R = nil, {}
local P = _NS.PageKit
local row, hero = P.Row, P.Hero
local done
_NS.Pins.Show = function(sp, ...) _SHOWN = sp return true end
P.Row = function(o, ...)
  local w = row(o, ...)
  if not done then
    done = true
    local a = row({ key = "test:pin", title = "Run Wailing Caverns", more = "Details", pinAt = { area = 17, x = 46, y = 36, label = "Wailing Caverns entrance" } })
    local b = row({ key = "test:nopin", title = "No place", more = "Details" })
    _R.shown = a and a.pinBtn and a.pinBtn:IsShown()
    _R.tip = a and a.pinBtn and a.pinBtn.tip
    _R.opens = a and a.onClick ~= nil
    if a and a.pinBtn then a.pinBtn:GetScript("OnClick")(a.pinBtn) end
    _R.label = _SHOWN and _SHOWN.label
    _R.noPin = b and not (b.pinBtn and b.pinBtn:IsShown())
    _SHOWN = nil
    local h = hero({ title = "Turn in 2 finished quests", pinAt = { area = 17, x = 52, y = 30, label = "Crossroads" }, onSkip = function() end })
    _R.heroPin = h and h.main:IsShown() and h.main.isPin
    _R.heroTip = h and h.main.tip
    if h then h.main:GetScript("OnClick")(h.main) end
    _R.heroLabel = _SHOWN and _SHOWN.label
    -- An item card (Gear page's top upgrade, Character tab): hover shows the
    -- item with the game's compare, plus its details; a plain card has none.
    local set = GameTooltip.SetHyperlink
    GameTooltip.SetHyperlink = function(self, l) _R.hovered = l end
    local lines = {}
    local add = GameTooltip.AddLine
    GameTooltip.AddLine = function(self, t, ...) lines[#lines + 1] = t end
    local cmpShown = GameTooltip_ShowCompareItem
    GameTooltip_ShowCompareItem = function() _R.compared = true end
    local ih = hero({ title = "Azure Silk Hood", link = "|Hitem:4313|h[Azure Silk Hood]|h", tip = "+12 Intellect\nDrops in Scarlet Monastery" })
    _R.itemHit = ih and ih.hit:IsShown()
    if ih then ih.hit:GetScript("OnEnter")(ih.hit) end
    _R.itemTip = table.concat(lines, "|")
    GameTooltip_ShowCompareItem = cmpShown
    GameTooltip.SetHyperlink, GameTooltip.AddLine = set, add
    local ph = hero({ title = "Turn in 2 finished quests", onSkip = function() end })
    _R.plainHit = ph and ph.hit:IsShown()
  end
  return w
end
_NS.OpenPage(_NS, "Overview") _NS.RenderUI()
P.Row, P.Hero = row, hero
""")
R = G._R
check("a row with a place has a pin button", R.shown)
check("  its tooltip says what it does", "map" in str(R.tip or "").lower())
check("  tapping it shows that place on the map", str(R.label) == "Wailing Caverns entrance", R.label)
check("  the row itself still opens its details", R.opens)
check("a row with no place: no pin button (rows are reused)", R.noPin)

# 3. A Next up card with a place: its button is the map pin.
check("Next up with a place: its button is the map pin", R.heroPin and "map" in str(R.heroTip or "").lower())
check("  tapping it shows the place", str(R.heroLabel) == "Crossroads", R.heroLabel)
check("an item card: hover shows the item (the game's compare comes with it)", R.itemHit and "Azure Silk Hood" in str(R.hovered or ""), R.hovered)
check("  and its details", "Scarlet Monastery" in str(R.itemTip or ""), R.itemTip)
check("  and the compare with what you wear, without Shift", R.compared == True)
check("  a card with no item has no item hover", not R.plainHit)

e = ns.db.errors
errs = [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(nErr0 + 1, len(e) + 1)] if e else []
check("no errors", not errs, errs[:3])
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
