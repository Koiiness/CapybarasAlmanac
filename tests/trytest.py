# ns.Try: pcall for the addon's own code. Same answers as pcall, and the
# first failure of each label in a session goes in the error list
# (Settings, Data, Show errors), instead of vanishing.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

L, ns, T = new_runtime()
start(L, ns, T)
n0 = len(ns.db.errors or [])
r = L.eval('''function(ns)
  local ok, a, b = ns.Try("Test.Fine", function(x) return x + 1, "two" end, 1)
  local bad1 = { ns.Try("Test.Broken", function() error("boom") end) }
  local bad2 = { ns.Try("Test.Broken", function() error("boom again") end) }
  return ok, a, b, bad1[1], bad2[1]
end''')(ns)
ok, a, b, bad1, bad2 = r
check("works: the same answers as pcall (true, 2, 'two')", ok is True and a == 2 and b == "two")
check("fails: false, like pcall", bad1 is False and bad2 is False)
e = ns.db.errors
new = [(e[i].where, str(e[i].msg)) for i in range(n0 + 1, len(e) + 1)] if e else []
print("   logged:", new)
check("the first failure is in the error list, under its label", len(new) >= 1 and new[0][0] == "Test.Broken" and "boom" in new[0][1])
check("the same label's next failure isn't logged again", len([x for x in new if x[0] == "Test.Broken"]) == 1)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
