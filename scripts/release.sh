#!/bin/sh
# Publishes a Capybaras' Almanac release on GitHub.
#   scripts/release.sh 0.3.0 "What's new: ..."
# Uses the version in CapybarasAlmanac.toc, which must match, and runs
# scripts/check-release.sh first (tests, changelog section, zip). Builds:
#   CapybarasAlmanac.zip                       the addon, unzips straight into AddOns
#   Capybaras-Almanac-Windows-Installer.zip    the one-click Windows installer/updater
set -e
cd "$(dirname "$0")/.."
version="$1"; notes="$2"
[ -n "$version" ] && [ -n "$notes" ] || { echo "usage: scripts/release.sh <version> <notes>"; exit 1; }
grep -q "^## Version: $version\$" CapybarasAlmanac/CapybarasAlmanac.toc || { echo "TOC version isn't $version"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "commit your changes first"; exit 1; }
# Tests, changelog section, version and zip (scripts/check-release.sh).
scripts/check-release.sh "$version" || { echo "Not released: fix what check-release.sh lists first."; exit 1; }
tag="v$version"
out="$(mktemp -d)"
# If anything fails before the tag is pushed, take the local tag back (so
# a retry starts clean) and remove the temporary folder either way.
pushed=no
cleanup() {
    rm -rf "$out"
    if [ "$pushed" = no ] && git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
        git tag -d "$tag" >/dev/null && echo "Removed the local tag $tag (not pushed)."
    fi
}
trap cleanup EXIT
git tag -a "$tag" -m "Capybaras' Almanac $version"
# The addon without Dev.lua: the testing tools stay out of player builds.
scripts/build-zip.sh "$tag" "$out/CapybarasAlmanac.zip"
git archive --format=zip --prefix="Capybaras Almanac Installer/" -o "$out/Capybaras-Almanac-Windows-Installer.zip" "$tag:tools"
gh="${GH:-gh}"
git -c credential.helper= -c "credential.https://github.com.helper=!$gh auth git-credential" push -q origin "$tag"
pushed=yes
"$gh" release create "$tag" "$out/CapybarasAlmanac.zip" "$out/Capybaras-Almanac-Windows-Installer.zip" \
    --title "Capybaras' Almanac $version" --notes "$notes"
echo "Released $tag"
