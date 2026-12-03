import sys
from lupa import lua51
import os
# The tests folder, and the addon folder next to it (paths end in a slash).
HERE = os.path.dirname(os.path.abspath(__file__)) + os.sep
# CA_ADDON_DIR runs the suites against another copy of the addon (an older
# release, say: git archive v0.6.0-beta.2 CapybarasAlmanac | tar -x -C /tmp/old).
ADDON = os.path.join(os.environ.get('CA_ADDON_DIR') or os.path.join(os.path.dirname(HERE.rstrip(os.sep)), 'CapybarasAlmanac'), '')
# --nodev on any suite's command line: load the addon as players get it,
# without Dev.lua (the testing tools). The default for every loader below.
DEV_DEFAULT = '--nodev' not in sys.argv
def new(files, dev=None):
    if dev is None: dev = DEV_DEFAULT
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(HERE + 'stubs.lua').read())
    ns = L.table()
    load = L.eval('function(src, name, ns) local f, err = loadstring(src, "@" .. name) if not f then error(err) end return f("CapybarasAlmanac", ns) end')
    errs = []
    for f in files:
        if f == 'Dev.lua' and not dev: continue
        try:
            load(open(ADDON + f).read(), f, ns)
        except Exception as e:
            errs.append((f, str(e)[:300]))
    return L, ns, errs
if __name__ == '__main__':
    toc = [l.strip() for l in open(ADDON + 'CapybarasAlmanac.toc') if l.strip().endswith('.lua')]
    L, ns, errs = new(toc)
    for e in errs: print(e)
