# The made-up save in fixtures/ loads, keeps its characters and data, and
# saves back the same way (recipes packed at logout, unpacked at load).
import sys
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from load import HERE
from boot3 import new_runtime, copy_into, load_into

FIXTURE = open(HERE + 'fixtures/saved_variables.lua', encoding='utf-8').read()
oks = []
def check(n, c): oks.append(bool(c)); print(("ok   " if c else "FAIL ") + n)

def login(db_text=None):
    L, ns, T = new_runtime(setup=open(HERE + 'profstubs2.lua').read())
    if db_text is None:
        L.execute(FIXTURE)
    else:
        L.globals().CapybarasAlmanacDB = load_into(L, db_text)
    T.fire("ADDON_LOADED", "CapybarasAlmanac")
    nErr0 = len(ns.db.errors or [])
    T.fire("PLAYER_LOGIN"); T.fire("PLAYER_ENTERING_WORLD", True, False); T.advance(2)
    return L, ns, T, nErr0

def new_errors(ns, n0):
    e = ns.db.errors
    return [str(e[i].where) + ": " + str(e[i].msg)[:200] for i in range(n0 + 1, len(e) + 1)] if e else []

L, ns, T, nErr0 = login()
me = ns.char
# (Name and level are read from the game again at login.)
check("logs in as the saved character (by GUID)", me is not None and me.guid == "Player-9999-00000001" and me.recipesAnnounced is not None and me.recipesAnnounced.Tailoring == 48)
check("its saved choices are kept (play style)", me.playStyle == "solo" and me.playStyleChosen)
alt = ns.db.chars["Player-9999-00000002"]
check("the other character is kept", alt is not None and alt.fullName == "Sample Alttest" and alt.level == 12)
tl = me.recipes.Tailoring
lst = tl.list if tl else None
check("packed recipes are unpacked at load", lst is not None and tl.k is None)
bolt = lst and lst["Bolt of Linen Cloth"]
check("a known recipe gets its difficulty and the book's facts", bolt is not None and bolt.diff == "trivial" and bolt.item == 2996 and bolt.mats == "2589:2")
vest = lst and lst["Brown Linen Vest"]
check("a recipe in the book but not known is listed as not learned", vest is not None and vest.learned is False and vest.source == "Trainer")
check("old errors in the save are kept", nErr0 == 2 and len(ns.db.errors) >= 2)
check("prices are kept", ns.db.prices[2589] is not None)

T.fire("PLAYER_LOGOUT")
tl = ns.db.chars["Player-9999-00000001"].recipes.Tailoring
check("logout packs recipes again", tl.list is None and tl.k is not None and tl.k["Linen Cloak"] == "easy:0" and tl.k["Brown Linen Vest"] is None)
check("the recipe book keeps every recipe's facts", ns.db.recipeBook.Tailoring["Brown Linen Vest"].mats == "2996:1,2320:1")
errs = new_errors(ns, nErr0)
check("no errors", not errs)
for x in errs: print("   ", x)

# What was saved loads again the same way (as after /reload).
saved = copy_into(L, ns.db)
L2, ns2, T2, n2 = login(saved)
b2 = ns2.char.recipes.Tailoring.list
check("after a reload: same character, same recipes", ns2.char.guid == "Player-9999-00000001" and b2 and b2["Linen Cloak"].diff == "easy")
errs = new_errors(ns2, n2)
check("after a reload: no errors", not errs)
for x in errs: print("   ", x)

print("PASS" if all(oks) else "SOME FAILED", sum(oks), "/", len(oks))
