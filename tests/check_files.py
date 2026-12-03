#!/usr/bin/env python3
"""Static checks on the addon's files.

  - Every .lua file the TOC lists exists (WoW skips a missing one silently).
  - Every .lua file in CapybarasAlmanac/ is listed in the TOC (or it never loads).
  - No file is listed twice.
  - Every .lua file compiles under Lua 5.1, the Lua WoW runs: this catches
    Lua 5.2+ syntax such as goto, ::labels:: or // (luacheck accepts those).

    python tests/check_files.py
Exit code 0 when everything is fine, 1 otherwise.
"""
import os
import sys

from lupa import lua51

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(os.path.dirname(HERE), "CapybarasAlmanac")
TOC = os.path.join(ADDON, "CapybarasAlmanac.toc")


def toc_files():
    files = []
    for line in open(TOC, encoding="utf-8"):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        files.append(line.replace("\\", "/"))
    return files


def main():
    problems = []
    listed = toc_files()
    seen = set()
    for f in listed:
        if f in seen:
            problems.append("listed twice in the TOC: " + f)
        seen.add(f)
        if not os.path.isfile(os.path.join(ADDON, f)):
            problems.append("the TOC lists %s, but there is no such file" % f)
    on_disk = sorted(f for f in os.listdir(ADDON) if f.endswith(".lua"))
    for f in on_disk:
        if f not in seen:
            problems.append("%s isn't listed in the TOC, so WoW never loads it" % f)

    L = lua51.LuaRuntime()
    compile_ = L.eval("function(src, name) local f, err = loadstring(src, '@' .. name) return err end")
    for f in on_disk:
        with open(os.path.join(ADDON, f), encoding="utf-8") as fh:
            err = compile_(fh.read(), "CapybarasAlmanac/" + f)
        if err:
            problems.append("doesn't compile under Lua 5.1 (WoW's Lua): " + str(err))

    for p in problems:
        print("FAIL " + p)
        if os.environ.get("GITHUB_ACTIONS"):
            print("::error::" + p)
    print("%d TOC entries, %d .lua files, %d problem(s)" % (len(listed), len(on_disk), len(problems)))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
