#!/bin/sh
# Publishes a Forever Companion release on GitHub.
#   scripts/release.sh 0.3.0 "What's new: ..."
# Uses the version in ForeverCompanion.toc, which must match. Builds:
#   ForeverCompanion.zip                       the addon, unzips straight into AddOns
#   Forever-Companion-Windows-Installer.zip    the one-click Windows installer/updater
set -e
cd "$(dirname "$0")/.."
version="$1"; notes="$2"
[ -n "$version" ] && [ -n "$notes" ] || { echo "usage: scripts/release.sh <version> <notes>"; exit 1; }
grep -q "^## Version: $version\$" ForeverCompanion/ForeverCompanion.toc || { echo "TOC version isn't $version"; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "commit your changes first"; exit 1; }
tag="v$version"
out="$(mktemp -d)"
git tag -a "$tag" -m "Forever Companion $version"
git archive --format=zip --prefix=ForeverCompanion/ -o "$out/ForeverCompanion.zip" "$tag:ForeverCompanion"
git archive --format=zip --prefix="Forever Companion Installer/" -o "$out/Forever-Companion-Windows-Installer.zip" "$tag:tools"
gh="${GH:-gh}"
git -c credential.helper= -c "credential.https://github.com.helper=!$HOME/.local/bin/gh auth git-credential" push -q origin "$tag"
"$gh" release create "$tag" "$out/ForeverCompanion.zip" "$out/Forever-Companion-Windows-Installer.zip" \
    --title "Forever Companion $version" --notes "$notes"
rm -rf "$out"
echo "Released $tag"
