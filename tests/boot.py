import sys; import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from load import *
toc = [l.strip() for l in open(ADDON + 'CapybarasAlmanac.toc') if l.strip().endswith('.lua')]
def boot(dev=None):   # (None: --nodev decides; see load.py)
    L, ns, errs = new(toc, dev)
    assert not errs, errs
    T = L.globals()._TEST
    T.fire("ADDON_LOADED", "CapybarasAlmanac")
    T.fire("PLAYER_LOGIN")
    T.advance(30)
    return L, ns, T
if __name__ == '__main__':
    L, ns, T = boot()
    errs = ns.db.errors
    if errs:
        for i in range(1, len(errs)+1):
            e = errs[i]; print(e.where, e.n, str(e.msg)[:200])
    print('ready', ns.char is not None)
