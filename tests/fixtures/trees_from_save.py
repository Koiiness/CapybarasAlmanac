# Writes tests/fixtures/forever_<class>_tree.txt for every class the Mac's
# dev build recorded (SavedVariables diag.talentTrees, one per class: log in
# once on each class). Then add the class to buildsvsforever.py.
#   python tests/fixtures/trees_from_save.py [path to CapybarasAlmanac.lua]
import os, re, sys
SV = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "/Applications/World of Warcraft/_forever_/WTF/Account/HOTLIPSHULAHAN/SavedVariables/CapybarasAlmanac.lua")
src = open(SV, encoding="utf-8", errors="replace").read()
block = re.search(r'\["talentTrees"\] = \{(.*?)\n\t*\},\n\t*\["', src, re.S)
if not block: sys.exit("no diag.talentTrees in the save yet (dev build, log in on a class, /reload)")
here = os.path.dirname(os.path.abspath(__file__))
for cls, body in re.findall(r'\["([A-Z]+)"\] = \{(.*?)\n\t*\},', block.group(1), re.S):
    rows = []
    for line in re.findall(r'"tree \d+ \'([^\']+)\' points \d+: ([^"]*)"', body):
        tree, entries = line
        for e in entries.split(", "):
            m = re.match(r"(.+) \d+/(\d+) r(\d+) c(\d+)$", e)
            if m: rows.append(f"{tree}|{m.group(1)}|{m.group(2)}|{m.group(3)}|{m.group(4)}")
    if not rows: continue
    dest = os.path.join(here, f"forever_{cls.lower()}_tree.txt")
    with open(dest, "w") as f:
        f.write(f"# WoW: Forever's {cls.title()} talent tree as the game reported it (C_Traits, the\n")
        f.write("# Mac's dev build: diag.talentTrees). tree|name|max|row(y)|col(x).\n")
        f.write("\n".join(rows) + "\n")
    print(cls, len(rows), "talents ->", dest)
