# Rebuilds forever_quests.json from the QuestieDB_Forever install on this
# Mac: the seed quests and every quest before them in their chains. Real
# Forever data for the tests (realquests.py), never typed in by hand.
#   python tests/fixtures/make_forever_quests.py 1160 1113 96984 2841
# Needs cbor2 (pip install cbor2).
import base64, collections, io, json, os, re, sys
import cbor2

TOC = "/Applications/World of Warcraft/_forever_/Interface/AddOns/QuestieDB/QuestieDB_Forever.toc"
meta, fields = {}, collections.defaultdict(list)
for line in open(TOC, encoding="utf-8", errors="replace"):
    if line.startswith("## X-"):
        k, _, v = line[3:].partition(": ")
        meta[k] = v.rstrip("\n")
        m = re.match(r"X-(Quest|Npc|Object|Item)-(\d+)-(S|\d+)$", k)
        if m: fields[(m.group(1), int(m.group(2)))].append(m.group(3))

def raw(key):
    v = meta.get(key)
    if v is None: return None
    m = re.match(r"~(\d+)~", v)
    if m: v = "".join(meta.get(f"{key}-{i}", "") for i in range(1, int(m.group(1)) + 1))
    return cbor2.CBORDecoder(io.BytesIO(base64.b64decode(v + "=" * (-len(v) % 4)))).decode()

def dec(x):
    if isinstance(x, bytes): return x.decode("utf-8", "replace")
    if isinstance(x, list): return [dec(i) for i in x]
    if isinstance(x, dict): return {dec(k): dec(v) for k, v in x.items()}
    return x

def row(kind, i):
    out = {}
    for f in fields.get((kind, i), []):
        v = dec(raw(f"X-{kind}-{i}-{f}"))
        if f == "S":
            if isinstance(v, dict): out.update(v)
            elif isinstance(v, list): out.update({j + 1: x for j, x in enumerate(v)})
        else: out[int(f)] = v
    return out

out = {}
def walk(q):
    if q in out: return
    r = row("Quest", q)
    if not r: return
    # QuestieDB fields: 1 name, 2 starts, 3 finishes, 4 required level,
    # 5 quest level, 12 preQuestGroup, 13 preQuestSingle, 17 zone.
    out[q] = {"name": r.get(1), "level": r.get(5), "req": r.get(4), "zone": r.get(17),
              "preGroup": r.get(12), "preSingle": r.get(13), "start": r.get(2), "finish": r.get(3)}
    for p in (r.get(12) or []) + (r.get(13) or []): walk(p)

for s in (int(a) for a in sys.argv[1:] or ["1160", "1113", "96984", "2841"]): walk(s)
dest = os.path.join(os.path.dirname(os.path.abspath(__file__)), "forever_quests.json")
json.dump({str(k): v for k, v in out.items()}, open(dest, "w"), indent=1, sort_keys=True)
print(len(out), "quests ->", dest)
