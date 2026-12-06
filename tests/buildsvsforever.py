# Our talent builds checked against WoW: Forever's real talent trees, as the
# game reported them (tests/fixtures/forever_<class>_tree.txt, recorded in
# game: Paladin, Priest, Druid). For every build (each spec and play style):
#   - every talent it names exists in Forever's tree (a renamed or Classic
#     talent would never be found, and its step would never be marked done);
#   - no talent gets more points than its max;
#   - each point is taken only once its row is open (row N needs (N-1) x 5
#     points in that tree), so the order is one you can follow;
#   - the whole build fits in 51 points (level 60).
# The talent "why" lines name real talents too.
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boot3 import new_runtime, start

oks = []
def check(n, c, extra=""):
    oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n + ("" if c else ("  " + str(extra) if extra else "")))

here = os.path.dirname(os.path.abspath(__file__))

def load_tree(cls):
    tree, rows_of = {}, {}
    for line in open(os.path.join(here, "fixtures", "forever_%s_tree.txt" % cls)):
        if line.startswith("#") or not line.strip(): continue
        t, name, mx, y, x = line.strip().split("|")
        tree[name.lower()] = (t, name, int(mx), int(y))
        rows_of.setdefault(t, set()).add(int(y))
    return tree, {t: {y: i + 1 for i, y in enumerate(sorted(ys))} for t, ys in rows_of.items()}

def check_class(CLS, Cls):
    tree, row_index = load_tree(CLS.lower())
    L, ns, T = new_runtime(setup='UnitClass = function() return "%s", "%s", 1 end' % (Cls, CLS))
    start(L, ns, T)
    D = ns.Data
    builds = D.ForeverBuilds[CLS]
    problems, nbuilds = [], 0
    for spec in list(builds.keys()):
        specb = builds[spec]
        for style in ("solo", "group", "both"):
            b = specb if specb.order is not None else specb[style]
            if b is None or b.same_as is not None or b.order is None: continue
            nbuilds += 1
            label = "%s/%s" % (spec, style if specb.order is None else "all")
            spent, have, total = {}, {}, 0
            for entry in str(b.order).split(","):
                name, pts = entry.strip().rsplit(":", 1)
                pts = int(pts)
                info = tree.get(name.lower())
                if not info:
                    problems.append("%s: '%s' isn't in Forever's tree" % (label, name)); continue
                t, real, mx, y = info
                need = (row_index[t][y] - 1) * 5
                if spent.get(t, 0) < need:
                    problems.append("%s: %s (row %d of %s) taken with only %d points in %s" % (label, real, row_index[t][y], t, spent.get(t, 0), t))
                have[real] = have.get(real, 0) + pts
                if have[real] > mx:
                    problems.append("%s: %s gets %d points, max %d" % (label, real, have[real], mx))
                spent[t] = spent.get(t, 0) + pts
                total += pts
            if total > 51:
                problems.append("%s: %d points, more than 51" % (label, total))
            if specb.order is not None: break   # (one build for every style)
    print("   %s builds checked: %d" % (Cls, nbuilds))
    for p in problems: print("   -", p)
    check("every %s build follows Forever's real tree (names, max ranks, row order, 51 points)" % Cls, nbuilds > 0 and not problems, "%d problems" % len(problems))
    why = D.TalentWhy[CLS]
    unknown = [str(k) for k in why.keys() if str(k).lower() not in tree] if why else []
    check("every %s 'why' line names a real Forever talent" % Cls, not unknown, unknown)
    return ns

# One fixture per class recorded in game (log in on the Mac's dev build and
# open the Talents page to record another).
for CLS, Cls in (("PALADIN", "Paladin"), ("PRIEST", "Priest"), ("DRUID", "Druid")):
    ns = check_class(CLS, Cls)
check("no errors", not ns.db.errors or len(ns.db.errors) == 0)
print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
