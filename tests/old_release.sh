#!/bin/sh
# The tests for bugs a release had must fail on that release: proof they
# test something. Runs them against the addon as tagged and expects each to
# finish with "SOME FAILED" (not a crash, not a pass).
#   tests/old_release.sh [tag]        (default v0.6.0-beta.2)
# PYTHON picks the interpreter (default python3). Exit code 0 when every one failed as expected.
set -u
cd "$(dirname "$0")/.."
tag="${1:-v0.6.0-beta.2}"
PYTHON="${PYTHON:-python3}"
old=$(mktemp -d)
trap 'rm -rf "$old"' EXIT
git archive "$tag" CapybarasAlmanac | tar -x -C "$old" || { echo "no tag $tag (fetch tags first)"; exit 1; }
bad=0
# The guildmate's empty "Every slot is in good shape" list; sections that
# didn't name a missing AtlasLoot or Questie; no "Tab only" for the dock.
for suite in outside_player nodata docktest; do
    out=$(CA_ADDON_DIR="$old/CapybarasAlmanac" "$PYTHON" "tests/$suite.py" 2>&1)
    last=$(printf '%s\n' "$out" | grep -E '^(PASS|SOME FAILED) ' | tail -1)
    if printf '%s\n' "$out" | grep -q 'Traceback (most recent call last)'; then
        echo "FAIL $suite on $tag: crashed instead of failing its checks"; printf '%s\n' "$out" | tail -15; bad=1
    elif printf '%s' "$last" | grep -q '^SOME FAILED'; then
        echo "ok   $suite fails on $tag, as it should ($last; $(printf '%s\n' "$out" | grep -c '^FAIL ') checks)"
    else
        echo "FAIL $suite passes on $tag: it doesn't catch the bug it's for ($last)"; bad=1
    fi
done
exit $bad
