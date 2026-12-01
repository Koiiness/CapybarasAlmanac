#!/bin/sh
# Publishes a Capybaras' Almanac release on GitHub.
#   scripts/release.sh 0.3.0 "What's new: ..."
# Uses the version in CapybarasAlmanac.toc, which must match. Builds:
#   CapybarasAlmanac.zip                       the addon, unzips straight into AddOns
#   Capybaras-Almanac-Windows-Installer.zip    the one-click Windows installer/updater
#   ForeverCompanion.zip                       bridge for guildmates on the old installer:
#                                              the last Forever Companion (v0.4.2) plus a
#                                              notice with the new installer's link
set -e
cd "$(dirname "$0")/.."
version="$1"; notes="$2"
[ -n "$version" ] && [ -n "$notes" ] || { echo "usage: scripts/release.sh <version> <notes>"; exit 1; }
grep -q "^## Version: $version\$" CapybarasAlmanac/CapybarasAlmanac.toc || { echo "TOC version isn't $version"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "commit your changes first"; exit 1; }
tag="v$version"
out="$(mktemp -d)"
git tag -a "$tag" -m "Capybaras' Almanac $version"
# The addon without Dev.lua: the testing tools stay out of player builds.
mkdir -p "$out/addon"
git archive --format=tar --prefix=CapybarasAlmanac/ "$tag:CapybarasAlmanac" | tar -x -C "$out/addon"
rm -f "$out/addon/CapybarasAlmanac/Dev.lua"
sed -i '' '/^Dev\.lua$/d' "$out/addon/CapybarasAlmanac/CapybarasAlmanac.toc"
if grep -q 'Dev\.lua' "$out/addon/CapybarasAlmanac/CapybarasAlmanac.toc"; then echo "Dev.lua still in the TOC"; exit 1; fi
(cd "$out/addon" && zip -qr "$out/CapybarasAlmanac.zip" CapybarasAlmanac)
git archive --format=zip --prefix="Capybaras Almanac Installer/" -o "$out/Capybaras-Almanac-Windows-Installer.zip" "$tag:tools"
# Bridge: the old updater still downloads "ForeverCompanion.zip". Give it the
# last Forever Companion plus a notice pointing to the new installer.
mkdir -p "$out/legacy"
git archive --format=tar --prefix=ForeverCompanion/ v0.4.2:ForeverCompanion | tar -x -C "$out/legacy"
cp legacy/RenameNotice.lua "$out/legacy/ForeverCompanion/"
printf '\nRenameNotice.lua\n' >> "$out/legacy/ForeverCompanion/ForeverCompanion.toc"
(cd "$out/legacy" && zip -qr "$out/ForeverCompanion.zip" ForeverCompanion)
gh="${GH:-gh}"
git -c credential.helper= -c "credential.https://github.com.helper=!$HOME/.local/bin/gh auth git-credential" push -q origin "$tag"
"$gh" release create "$tag" "$out/CapybarasAlmanac.zip" "$out/Capybaras-Almanac-Windows-Installer.zip" "$out/ForeverCompanion.zip" \
    --title "Capybaras' Almanac $version" --notes "$notes"
rm -rf "$out"
echo "Released $tag"
