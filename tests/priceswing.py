# The market value follows a big move: the median of the days, unless the
# newest day's price is under half or over double it. In game (2026-12-05):
# Pattern: Green Silk Armor fell ~81% in a day (about 63s to 8s) and the
# Almanac still said 63s, the median of its days.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime()
start(L, ns, T)
def market(days, scanned=True):
    # days: prices oldest to newest, one per day ending today. scanned:
    # today's price came from a full scan (not one listing seen browsing).
    return L.eval('''function(ns, days, scanned)
      local d = math.floor(time() / 86400)
      local h = {}
      for i = 1, #days do h[d - #days + i] = days[i] end
      return ns.Prices.MarketOf(h, scanned and d or nil, scanned and days[#days] or nil)
    end''')(ns, L.table_from(days), scanned)
v = market([6300, 6300, 800])
check("a crash today (63s, 63s, then 8s): today's 8s", v == 800, v)
v = market([6000, 6300, 5000])
check("ordinary ups and downs (60s, 63s, 50s): the median, 60s", v == 6000, v)
v = market([1000, 1100, 3000])
check("a spike over double (10s, 11s, then 30s): today's 30s", v == 3000, v)
v = market([1000, 1100, 2000])
check("under double (10s, 11s, then 20s): the median, 11s", v == 1100, v)
v = market([6000, 6200, 500], scanned=False)
check("one 5s listing seen browsing (60s, 62s, then 5s): not the market, the median 60s", v == 6000, v)
v = market([6300, 800, 6300])
check("a one-day dip that came back: the median", v == 6300, v)
# Through P.Market, with a saved record.
L.eval('''function(ns)
  local d = math.floor(time() / 86400)
  ns.db.prices[7090] = { h = { [d - 1] = 6300, [d] = 800 }, t = time(), n = 12, fd = d, fs = 800 }
end''')(ns)
v = L.eval("function(ns) return (ns.Prices.Market(7090)) end")(ns)
check("Pattern: Green Silk Armor saved as 63s yesterday, 8s today: 8s", v == 800, v)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
