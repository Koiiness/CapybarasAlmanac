#!/usr/bin/env python3
"""Runs every test suite and says whether they all passed.

    python tests/run_all.py            all suites
    python tests/run_all.py libtest    just these (names without .py)
    python tests/run_all.py -v         print each suite's full output
    python tests/run_all.py --dev      only the developer build (with Dev.lua)
    python tests/run_all.py --player   only the player build (without Dev.lua)

A suite fails if it exits with an error, prints a Python traceback or a
line starting with FAIL, or doesn't end with "PASS n / n".
Exit code 0 when everything passed, 1 otherwise.
"""
import os
import re
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))

# Every suite runs twice: as the developer build (with Dev.lua) and as the
# player build (--nodev: without Dev.lua, the way CurseForge ships it), so
# code that only works with the testing tools can't slip through.
NAMES = ["savetest", "alttest", "libtest", "questextras", "questchain", "test2", "test3", "test4",
         "trainers", "outside_player", "nodata", "docktest", "reporttest", "gearempty", "flighttest", "patterntest", "trainnow", "rewardrows", "visibletab", "questrows_login", "matsources", "crafthow", "trainerfilters", "steadyresearch", "npchints", "trytest", "makeroom", "deodds", "patternskill", "sizebutton", "dungeonloot", "zonepins", "noteinsettings", "classreagents", "factionloot", "favorrecipes", "learnbadge", "recipesnovendor", "priceswing", "pinscombat", "talentrefresh", "talentread", "lockbox", "gearusable", "nevervendor", "buildsvsforever", "realquests", "savingsgoal", "nomapbutton", "worlddrop", "dungeonpins", "turninrace", "craftpath"]
SUITES = [(n, []) for n in NAMES] + [(n, ["--nodev"]) for n in NAMES]

PASS_RE = re.compile(r"^PASS (\d+) / (\d+)\s*$")


def problems(output, code):
    found = []
    if code != 0:
        found.append("exited with code %d" % code)
    if "Traceback (most recent call last)" in output:
        found.append("Python traceback")
    fails = [l for l in output.splitlines() if l.startswith("FAIL")]
    found += ["failed: " + l[4:].strip() for l in fails]
    passes = [PASS_RE.match(l) for l in output.splitlines()]
    passes = [m for m in passes if m]
    if not passes:
        found.append("no 'PASS n / n' line")
    elif passes[-1].group(1) != passes[-1].group(2) or passes[-1].group(2) == "0":
        found.append("PASS line is %s / %s" % passes[-1].groups())
    return found


def main(argv):
    verbose = "-v" in argv
    only = [a for a in argv if not a.startswith("-")]
    suites = [s for s in SUITES if not only or s[0] in only]
    if "--dev" in argv: suites = [s for s in suites if "--nodev" not in s[1]]
    if "--player" in argv: suites = [s for s in suites if "--nodev" in s[1]]
    unknown = set(only) - {s[0] for s in SUITES}
    if unknown:
        print("unknown suite(s): " + ", ".join(sorted(unknown)))
        return 1
    bad = 0
    for name, args in suites:
        label = " ".join([name] + args)
        t0 = time.time()
        try:
            r = subprocess.run([sys.executable, os.path.join(HERE, name + ".py")] + args,
                               cwd=HERE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                               universal_newlines=True, timeout=600)
            out, code = r.stdout, r.returncode
        except subprocess.TimeoutExpired as e:
            out, code = (e.stdout or "") if isinstance(e.stdout, str) else "", -1
            out += "\n(timed out after 600 s)"
        found = problems(out, code)
        last = [l for l in out.splitlines() if PASS_RE.match(l)]
        summary = last[-1] if last else ""
        print("%-4s %-24s %-14s %5.1fs" % ("ok" if not found else "FAIL", label, summary, time.time() - t0))
        if found:
            bad += 1
            for p in found:
                print("       " + p)
            # GitHub Actions: an annotation on the run's summary page.
            if os.environ.get("GITHUB_ACTIONS"):
                print("::error title=%s::%s" % (label, "; ".join(found)[:900]))
        if verbose or found:
            print("------ output of " + label)
            print(out.rstrip())
            print("------")
    print()
    print("%d of %d suite runs passed" % (len(suites) - bad, len(suites)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
