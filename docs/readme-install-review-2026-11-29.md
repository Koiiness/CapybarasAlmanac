# README and install review (2026-11-29)

Reviewed: `README.md`, `ForeverCompanion/README.md`, `ForeverCompanion.toc`, `tools/Update-ForeverCompanion.ps1`, `tools/Update Forever Companion.bat`, repo layout. No files were changed.

## Scores

| Area | Score | Why |
|---|---|---|
| Clarity | 4/5 | Plain, friendly sentences; explicit "you know it's right when" check. |
| Completeness | 3.5/5 | No uninstall, no "which version do I have", thin Mac update, no FAQ. |
| First-timer friendliness | 2.5/5 | The Windows unzip trap, the Battle.net folder step and the hidden one-click path will all cause stuck guildies. No screenshots. |
| Install ease | 2.5/5 | "Code → Download ZIP" is the most error-prone download GitHub offers. Windows has an updater, but only the Updating section mentions it; Mac has nothing. |

## Ranked problems and fixes

**1. The easiest Windows path is hidden under "Updating".** A first-timer on Windows will do the manual copy (steps 1–2), which is exactly where people get stuck. The updater can already do a first install.
*Fix:* Put a per-OS "Quick install" at the top (wording below), and use the updater as the Windows install path.

**2. On Windows, the folder nesting the README describes is wrong.** Windows' **Extract All** creates a folder named after the zip, so the result is `ForeverCompanion-main\ForeverCompanion-main\ForeverCompanion`: three levels, not the two the README describes. Many people also double-click into the zip without extracting it, and then the copy or the `.bat` fails (see 6).
*Fix now:* replace step 1 with:
> Click the green **Code** button → **Download ZIP**. **Windows:** right-click the zip → **Extract All** → **Extract**. **Mac:** double-click the zip. Open folders until you see one called **`ForeverCompanion`** that contains `ForeverCompanion.toc`. That folder is the addon. Ignore the `-main` folders around it.

*Real fix:* a release zip (see Strategy), which makes the nesting problem go away.

**3. Finding the AddOns folder.** Battle.net's **Show in Explorer/Finder** opens `World of Warcraft`, not `_forever_`. The README doesn't say to go down three levels. It also doesn't mention that Windows may ask for administrator permission in Program Files, or that Mac users can't type a path into Finder unless they know about Go to Folder.
*Replacement for the "Can't find your WoW folder?" line:*
> In the Battle.net app, pick **World of Warcraft: Forever**, click the **gear** next to Play → **Show in Explorer** (Windows) or **Show in Finder** (Mac). Then open **`_forever_`** → **`Interface`** → **`AddOns`** (create `Interface` and `AddOns` if they're missing, spelled exactly like that). If Windows asks for administrator permission, click **Continue**. On Mac you can also press **Cmd+Shift+G** in Finder and paste the path above.

**4. No screenshots.** The four that matter: the Code → Download ZIP menu, the correct `AddOns/ForeverCompanion/ForeverCompanion.toc` folder view, the **AddOns** button on the character screen with the addon ticked, and the minimap book icon. Put them in `docs/img/` (excluded from the release zip).

**5. Optional add-ons sit in the middle of the install steps.** First-timers will think AtlasLoot, Questie and TSM are required and will repeat the manual install three more times. The Questie link goes to GitHub Releases, which is another manual install.
*Fix:* Move the section to after "Your first five minutes" and give it the heading **"Later: optional add-ons"**. Recommend the CurseForge app for these: "If you use the CurseForge app, pick your **Forever** installation and search for them there."

**6. Updater: running it from inside the zip fails confusingly.** If you double-click the `.bat` in Explorer's zip view, Windows extracts only that file to a temp folder, so the `.ps1` isn't found and you get a raw PowerShell error.
*Fix:* In the `.bat`, before calling PowerShell, add `if not exist "%~dp0Update-ForeverCompanion.ps1" (echo Please right-click the zip, choose Extract All, then run this file from the extracted folder. & pause & exit /b 1)`.

**7. Updater: no check that the picked folder is right, and the path is remembered for good.** If someone picks `World of Warcraft` or `_retail_`, it silently installs into the wrong place and remembers that in `wow-forever-path.txt`. The README doesn't explain how to reset the path.
*Fix:* Accept the picked folder only if its name is `_forever_`. If the user picks its parent and it contains `_forever_`, use that. Otherwise re-ask. Print the path it uses and say "Delete wow-forever-path.txt next to this file to choose again."

**8. Updater: when something fails, the user sees a red PowerShell stack trace.** With `$ErrorActionPreference = 'Stop'` and no `catch`, a failure while offline, while GitHub is down or while antivirus holds a file lock shows raw exception text.
*Fix:* Add a `catch { Write-Host "Couldn't update: $($_.Exception.Message)"; Write-Host 'Check your internet connection and run this again. Your old version is still installed.' ; exit 1 }`. For that last sentence to be true, also make the replacement safe: copy to `AddOns\ForeverCompanion.new` first, then remove the old folder and rename. Right now it deletes the old copy before copying, so a failed copy leaves no addon at all.

**9. Updater: the startup-folder suggestion.** Because the `.bat` ends with `pause`, a console window waits for a keypress at every Windows login. If the PC is offline at boot, the user gets a red error. Every push to `main`, including work in progress, reaches guildies automatically.
*Fix:* Cut the `shell:startup` paragraph. Suggest instead: "Double-click it before you play when the guild says there's an update."

**10. Updater: SmartScreen and antivirus friction.** Files from a downloaded zip carry the "Mark of the Web", so the `.bat` can trigger **Windows protected your PC** or a security warning. A `.bat` that runs `powershell -ExecutionPolicy Bypass` to download a zip also looks like a common malware pattern, so some antivirus products may quarantine it. `Bypass` itself works unless an administrator has set a Group Policy, which is rare at home.
*Fix:* Add to the README: "If Windows shows *Windows protected your PC*, click **More info → Run anyway**. The script is short: open it in Notepad to see what it does."

**11. Smaller updater issues.** Detection misses other drives and folders, such as `D:\Program Files (x86)\…`; loop over `Get-PSDrive -PSProvider FileSystem` to check each drive. Add `$ProgressPreference = 'SilentlyContinue'`, because the progress bar in Windows PowerShell 5.1 makes downloads slow. The updater never updates itself. Good as is: it only ever deletes `AddOns\ForeverCompanion`, never touches `WTF`, and cleans up its temp folder.

**12. Jargon.** Explain or cut: `/reload` ("type /reload in chat and press Enter"), `WTF` ("WoW's settings folder"), "Interface 16001", "spec", "Touch mode". Cut "more can be added in `Data.lua`".

**13. Order.** At about 1,250 words the length is fine. Suggested order: pitch → **Quick install** → turn it on → first five minutes → Updating → **Troubleshooting table** → **FAQ** → Feedback → optional add-ons → What it does → License. Add to Troubleshooting: "`.bat` can't find the script → extract the zip first" and "installed into the wrong game → delete `wow-forever-path.txt`". FAQ: Is it allowed? How do I uninstall (delete `AddOns\ForeverCompanion`)? Which version do I have? Is it on CurseForge?

**14. The TOC's author field is a placeholder.** It says `## Author: You`. Set it to `Koiiness`. Add `## X-Website: https://github.com/Koiiness/ForeverCompanion`, and later `## X-Curse-Project-ID`.

## Suggested TL;DR (top of README)

> **Quick install**
> - **Windows (easiest):** Download **[ForeverCompanion.zip](https://github.com/Koiiness/ForeverCompanion/releases/latest)**, right-click it → **Extract All**, then double-click **`Update Forever Companion.bat`**. It finds WoW: Forever and installs the addon. Run it again any time to update.
> - **Mac:** Download the zip from the same link, double-click it, and drag the **`ForeverCompanion`** folder into `World of Warcraft/_forever_/Interface/AddOns/`.
> - In game: on the character screen click **AddOns**, tick **Forever Companion**, log in, and type **/fc**.

## Install options, ranked

| Option | Author effort | Ease for guildies | Notes |
|---|---|---|---|
| Code → Download ZIP (current) | None | Poor | `-main` nesting trap, plus the extra level from Windows Extract All. Ships every commit. |
| **GitHub Release with a clean zip** | Low: one command per release | Good | The zip's top folder is `ForeverCompanion/`, so it unzips straight into AddOns. A stable link: `releases/latest/download/ForeverCompanion.zip`. |
| Release + Windows updater pointed at it | Low | Very good (Windows) | Change `$repoZip` to the release URL. Only tagged versions reach guildies. |
| Release + Mac Terminal one-liner | Low | Good (Mac) | Avoids Gatekeeper, which blocks a downloaded `.command` file. On recent macOS that means a trip to Privacy & Security → Open Anyway. |
| **CurseForge project** | Medium | Best (both OSes) | CurseForge supports the live Forever client and installs into `_forever_`. Your README already sends people to CurseForge for AtlasLoot. Costs: an account, manual moderation review (no published turnaround), and a public listing that brings support requests from strangers. |
| WoWUp (install from GitHub URL) | Low once Releases exist | Unknown | I found no evidence that WoWUp supports Forever. |
| Wago Addons | Medium | Unknown | Guides mention the Wago App for Forever, but I couldn't confirm Forever on Wago's addon side. |

How to build the release zip (no `.DS_Store` or `__MACOSX` files, nothing outside the addon folder):
```
git tag v0.2.0 && git archive --format=zip --prefix=ForeverCompanion/ -o ForeverCompanion.zip v0.2.0:ForeverCompanion
gh release create v0.2.0 ForeverCompanion.zip "tools/Update Forever Companion.bat" tools/Update-ForeverCompanion.ps1 --notes "What's new: …"
```
Keep the asset name fixed (`ForeverCompanion.zip`) so the `latest/download` link never changes. Don't use Finder's Compress: it adds `__MACOSX` folders that end up in Windows users' AddOns.

Mac one-liner (fails safely if WoW isn't in `/Applications`):
```
cd "/Applications/World of Warcraft/_forever_" && mkdir -p Interface/AddOns && cd Interface/AddOns && curl -fsSL -o /tmp/fc.zip https://github.com/Koiiness/ForeverCompanion/releases/latest/download/ForeverCompanion.zip && rm -rf ForeverCompanion && ditto -x -k /tmp/fc.zip . && echo "Installed. Type /reload in game."
```

## Recommendation

**Now:** Publish GitHub Releases with a clean `ForeverCompanion.zip`. Point the README's big download link and the updater's `$repoZip` at `releases/latest/download/ForeverCompanion.zip`. Make the updater the Windows *install* path, and add the Mac Terminal one-liner as the Mac updater. That's about an hour of work, and it removes the main way people get stuck (the folder nesting).

**Next:** When the addon is stable enough for strangers, list it on CurseForge under Forever. Publish with the BigWigs packager in a GitHub Action that runs when you push a tag; it also creates the GitHub Release. You'll need a `.pkgmeta` (with `move-folders` for the subfolder, and ignores for `docs/` and `tools/`), a `CF_API_KEY` secret and `## X-Curse-Project-ID`. I couldn't confirm that the packager maps 16001 to Forever, so check it on the first upload. Guildies then update from the CurseForge app, and the `.bat` becomes a fallback.

## Repo clutter

`docs/` and `tools/` sit next to the addon in "Download ZIP" and distract people looking for the right folder; release zips fix that. Add `.gitattributes` with `*.bat text eol=crlf` (CRLF is stored correctly today, but nothing protects it). `ForeverCompanion/README.md` is good as is.

## Quick wins (under 30 minutes each)

Fixes 2, 3, 5, 6, 9, 10 and 14 above, plus cutting the `Data.lua` mention.
