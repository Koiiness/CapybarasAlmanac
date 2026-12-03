#!/bin/sh
# Builds the player zip: the CapybarasAlmanac folder as committed at a git
# ref, without Dev.lua (the testing tools stay out of player builds).
#   scripts/build-zip.sh <git ref> <out.zip>
# Used by scripts/release.sh, scripts/check-release.sh and the CurseForge
# workflow, so all three ship the same thing. Works on macOS and Linux.
set -eu
ref="${1:?usage: scripts/build-zip.sh <git ref> <out.zip>}"
out="${2:?usage: scripts/build-zip.sh <git ref> <out.zip>}"
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
cd "$(dirname "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git archive --format=tar --prefix=CapybarasAlmanac/ "$ref:CapybarasAlmanac" | tar -x -C "$work"
toc="$work/CapybarasAlmanac/CapybarasAlmanac.toc"
rm -f "$work/CapybarasAlmanac/Dev.lua"
grep -v '^Dev\.lua[[:space:]]*$' "$toc" > "$work/toc" || true
mv "$work/toc" "$toc"
if grep -q 'Dev\.lua' "$toc"; then echo "Dev.lua still in the TOC" >&2; exit 1; fi
rm -f "$out"
(cd "$work" && zip -qr "$out" CapybarasAlmanac)
echo "Built $out"
