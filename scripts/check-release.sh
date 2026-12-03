#!/bin/sh
# Is this commit ready to release as <version>? Checks, and says what's missing:
#   1. ## Version in CapybarasAlmanac.toc is <version>
#   2. CHANGELOG.md has a "## <version>" section (not only "## Unreleased")
#   3. the addon's files are fine (TOC entries, Lua 5.1 syntax) and every
#      test suite passes, as the developer build and as players get it
#      (without Dev.lua)
#   4. the player zip built from the commit has no Dev.lua
#
#   scripts/check-release.sh 0.6.0-beta.3       (a leading v is fine too)
#   REF=v0.6.0-beta.3 scripts/check-release.sh v0.6.0-beta.3
#
# REF is the commit to package (default HEAD). The tests need Python with
# lupa (see tests/README.md); PYTHON picks the interpreter (default: .venv
# in the repo if there is one, else python3). Exit code 0 means ready.
set -u
cd "$(dirname "$0")/.."
version="${1:?usage: scripts/check-release.sh <version>}"
version="${version#v}"
ref="${REF:-HEAD}"
if [ -z "${PYTHON:-}" ]; then
    if [ -x .venv/bin/python ]; then PYTHON=.venv/bin/python; else PYTHON=python3; fi
fi
failed=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "NOT READY: $*"; [ -n "${GITHUB_ACTIONS:-}" ] && echo "::error::$*"; failed=1; }
ok() { echo "ok   $*"; }

# 1. Version in the TOC (as committed at REF).
toc_version=$(git show "$ref:CapybarasAlmanac/CapybarasAlmanac.toc" | sed -n 's/^## Version:[[:space:]]*//p' | tr -d '\r')
if [ "$toc_version" = "$version" ]; then
    ok "TOC version is $version"
else
    fail "## Version in CapybarasAlmanac.toc is '$toc_version', not '$version'"
fi

# 2. A changelog section for this version, with something in it.
section=$(git show "$ref:CHANGELOG.md" | awk -v v="$version" '
    /^## / { if (found) exit; if ($2 == v) { found = 1; next } }
    found && NF { print }')
if [ -n "$section" ]; then
    ok "CHANGELOG.md has a '## $version' section"
else
    fail "CHANGELOG.md has no '## $version' section (rename '## Unreleased' to '## $version' for the release)"
fi

# 3. Files and tests (on the working tree, which should be REF).
if [ "$ref" = "HEAD" ] && [ -n "$(git status --porcelain -- CapybarasAlmanac tests)" ]; then
    fail "uncommitted changes in CapybarasAlmanac/ or tests/: the tests wouldn't be testing the commit"
fi
if ! "$PYTHON" -c "import lupa" 2>/dev/null; then
    fail "can't run the tests: $PYTHON has no lupa (python3 -m venv .venv && .venv/bin/pip install -r tests/requirements.txt)"
else
    if "$PYTHON" tests/check_files.py > "$tmp/files.txt" 2>&1; then
        ok "addon files: TOC entries match, Lua 5.1 syntax"
    else
        cat "$tmp/files.txt"; fail "addon file checks failed"
    fi
    if "$PYTHON" tests/run_all.py > "$tmp/tests.txt" 2>&1; then
        ok "tests, with and without Dev.lua: $(tail -1 "$tmp/tests.txt")"
    else
        cat "$tmp/tests.txt"; fail "tests failed"
    fi
fi

# 4. The zip players get.
zip="$tmp/CapybarasAlmanac-$version.zip"
if scripts/build-zip.sh "$ref" "$zip" > /dev/null; then
    listing=$(unzip -Z1 "$zip")
    if echo "$listing" | grep -q 'Dev\.lua$'; then
        fail "the zip contains Dev.lua"
    elif unzip -p "$zip" CapybarasAlmanac/CapybarasAlmanac.toc | grep -q 'Dev\.lua'; then
        fail "the zip's TOC still lists Dev.lua"
    elif ! echo "$listing" | grep -q '^CapybarasAlmanac/CapybarasAlmanac\.toc$'; then
        fail "the zip has no CapybarasAlmanac/CapybarasAlmanac.toc"
    else
        ok "zip has no Dev.lua ($(echo "$listing" | grep -c '\.lua$') .lua files)"
    fi
else
    fail "couldn't build the zip"
fi

echo
if [ "$failed" = 0 ]; then
    echo "READY to release $version"
else
    echo "NOT READY to release $version"
fi
exit "$failed"
