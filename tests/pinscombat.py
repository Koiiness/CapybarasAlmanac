# A map waypoint the Almanac set is lifted as combat starts and put back
# after. WoW counts it as the addon's ("tainted"): opening the map in combat
# with it on set off ADDON_ACTION_BLOCKED SetPassThroughButtons (in game,
# 2026-12-05). A waypoint you set yourself meanwhile is left alone.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

SETUP = r'''
_WP = nil
C_Map = C_Map or {}
C_Map.CanSetUserWaypointOnMap = function() return true end
C_Map.SetUserWaypoint = function(p) _WP = p end
C_Map.ClearUserWaypoint = function() _WP = nil end
C_Map.HasUserWaypoint = function() return _WP ~= nil end
C_Map.GetUserWaypoint = function() return _WP end
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { uiMapID = map, position = { x = x, y = y } } end }
'''
L, ns, T = new_runtime(setup=SETUP)
start(L, ns, T)
G = L.globals()
L.eval('function(ns) ns.Pins.UiMap = function() return 1441 end ns.Pins.Directions = function() return "" end end')(ns)
L.eval('function(ns) ns.Pins.Show({ area = 400, x = 45, y = 50, label = "Test" }) end')(ns)
check("Show on map sets a waypoint", G._WP is not None)
T.fire("PLAYER_REGEN_DISABLED")
check("combat starts: our waypoint is lifted", G._WP is None)
T.fire("PLAYER_REGEN_ENABLED")
wp = G._WP
check("combat ends: it's back where it was", wp is not None and wp.uiMapID == 1441 and abs(wp.position.x - 0.45) < 1e-6)
# Yours, set during combat: left alone.
T.fire("PLAYER_REGEN_DISABLED")
L.execute("_WP = { uiMapID = 1413, position = { x = 0.1, y = 0.2 } }")
T.fire("PLAYER_REGEN_ENABLED")
check("a waypoint you set in combat stays yours", G._WP.uiMapID == 1413)
T.fire("PLAYER_REGEN_DISABLED")
check("  and isn't lifted next combat (not ours)", G._WP is not None and G._WP.uiMapID == 1413)
T.fire("PLAYER_REGEN_ENABLED")
# Tapping the same quest again re-pins it, but its directions print once
# (2026-12-06: "if you click the same thing many times it will just keep
# pinning"); another spot prints its own.
L.eval('function(ns) _SAID = 0 local p = ns.Print ns.Print = function(self, ...) _SAID = _SAID + 1 return p(self, ...) end end')(ns)
spot = 'function(ns, x) ns.Pins.Show({ area = 400, x = x, y = 50, label = "Test" }) end'
L.eval(spot)(ns, 47); L.eval(spot)(ns, 47); L.eval(spot)(ns, 47)
check("the same spot three times: its directions printed once", G._SAID == 1, G._SAID)
check("  and it's still pinned", G._WP is not None)
L.eval(spot)(ns, 60)
check("another spot: printed", G._SAID == 2, G._SAID)
T.advance(61)
L.eval(spot)(ns, 60)
check("the same spot a minute later: printed again", G._SAID == 3, G._SAID)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
