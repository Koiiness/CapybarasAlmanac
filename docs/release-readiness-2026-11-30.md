# Release readiness report (2026-11-30)

This report brings together four expert reviews of the addon: licensing and data rights, CurseForge publishing, security of guild sharing, and performance and footprint. Each was a read-only review of the code on `main` at 40ba48c, and nothing was changed. It is not legal advice.

## The short version

| Goal | Ready? | What stands in the way |
|---|---|---|
| Keep sharing with the guild through GitHub | **Yes** | Nothing blocks it. A credits file and the security fixes are worth doing first. |
| Publish on CurseForge | **Not yet** | 1. A new name (in progress). 2. The Icy Veins talent builds need permission, or our own builds. 3. Packaging setup. |
| A light, efficient addon | **Mostly** | Saved data keeps growing (recipes per character, unfiltered prices), and some background work runs with the window closed. |

> **Update (2026-11-30):** Done since this report:
> - the rename to Capybaras' Almanac;
> - the guild-sharing security fixes;
> - the Icy Veins talent builds are replaced by our own (one per spec and play style), so Icy Veins' permission is no longer needed. The Ret stat priority comment still names Icy Veins as where that ordering was checked.

## 1. Name and branding

- "Forever Companion" is **already taken on CurseForge** by another WoW Forever addon ([forever-companion](https://www.curseforge.com/wow/addons/forever-companion), All Rights Reserved). CurseForge also asks that names not include the game's name.
- The candidates are **Capybara's Almanac** and **Peaches' Almanac**. Searches found no WoW addon with either name. A WoW Forever quest addon called [Almanac](https://www.curseforge.com/wow/addons/almanac) exists, but the prefix sets ours apart.
- Once the name is chosen, these change:
  - the TOC `Title`;
  - the addon folder and SavedVariables names (this needs a one-time migration of existing saved data);
  - the slash command (keep `/fc` as an alias for now);
  - the GitHub repo name (GitHub redirects the old URL, and the updater script's URLs get updated);
  - the README and the release zip name.

## 2. Licensing and data rights

You assumed other addons are fine with us using their data as long as we credit them and make clear the player needs their addon installed.

That holds for data we **read at runtime** from the player's installed addon. It doesn't hold for data we **copied into our own files**.

| Source | How we use it | Is "credit + require it" enough? | Action |
|---|---|---|---|
| AtlasLoot Classic / Forever (GPL-2.0) | Read at runtime, plus we load its Crafting module | Yes. Calling another addon puts no conditions on us | List it as an optional dependency and credit it |
| AtlasLoot Forever's `forever.lua` (GPL-2.0) | About 40 boss and item IDs **copied** into `Data.lua` (Hall of Thanes, Ruins of Lordaeron) | No. Copied GPL parts stay GPL | Rebuild them from in-game recordings (preferred, and Forever data anyway), or move them to a GPL-labelled file and add a NOTICE line |
| Questie / QuestieDB (GPL-3.0; Questie says "all rights reserved when in doubt") | Read at runtime through LibQuestieDB, its public API for other addons | Yes. Don't use the Questie name or logo as branding | `Quests.lua` also uses Questie's internal `QuestieLoader` module, which isn't a licence problem but may break someday |
| Icy Veins talent builds | **Copied** into `Data.lua` (every spec) | Probably fine for a non-commercial guild share, if the guide link is visible. For CurseForge, which pays authors, ask first | Show the guide link in game. Email Icy Veins (VEDATIS SAS) for written permission, or replace the builds with our own or the guild's |
| Forever AH (forever-ah.com) | Not used; nothing bundled | n/a. Addons can't fetch from the web, so using it would mean bundling, which needs the operator's permission (and maybe Blizzard API terms) | Keep it out |

Also to do:
- Add a **NOTICE / Credits** file:
  - Icy Veins, with link and permission date;
  - AtlasLoot, if the copied table stays;
  - "Optional addons, read at runtime, not included: AtlasLoot Classic Forever, Questie/QuestieDB, TradeSkillMaster, Auctionator."
- Say what's shared with the guild, and how to turn it off, on the CurseForge page.

Blizzard's add-on policy is met: the addon is free, readable, has no ads, and uses chat lightly.

## 3. CurseForge publishing

There are no hard blockers. CurseForge already lists **WoW: Forever as its own flavor** (game version 1.60.1). The standard BigWigs packager supports Forever too: it recognises TOC 16xxx and also uploads to WoWInterface.

**Steps only you can do:**
1. Create the CurseForge project: WoW → Addons, flavor Forever, MIT licence. Categories: Bags & Inventory, Professions, Quests & Leveling, Auction & Economy.
2. Write the page:
   - summary and description;
   - "first five minutes";
   - optional addons, commands and an issues link;
   - 4–6 screenshots and a logo. Don't use `screenshots/guild-safe-word.png`.
3. Create a CurseForge API token and add it to the GitHub repo as the secret `CF_API_TOKEN`.
4. Send me the project ID.

**Steps I can do in the repo:**
1. TOC:
   - add `X-Curse-Project-ID`, `Category`, `X-License: MIT` and an `AddonCompartmentFunc` (the minimap button in WoW's addon menu);
   - add LibDBIcon to `OptionalDeps`;
   - keep `Version` written out, not a placeholder (the guild updater relies on it).
2. Add `.pkgmeta`:
   - package only the addon folder;
   - **leave out `tools/`** (the updater downloads code, so CurseForge moderators would reject it), and also `scripts/`, `docs/` and `screenshots/`;
   - add a changelog.
3. Add a GitHub Actions workflow that runs the BigWigs packager on a `v*` tag. It builds the zip, uploads to CurseForge and makes the GitHub Release. The asset must still be named `ForeverCompanion.zip`, or the new name, so the guild updater keeps working.
4. Shrink `scripts/release.sh` to: check the version, write the changelog, then tag and push. I'll still ask you before every release.
5. Test once with no optional addons installed, and confirm `/fc errors` stays empty.

## 4. Security of guild sharing

The only thing that travels between players is **class training prices** (prefix `FCTrain`, guild channel). Nothing about gold, items or bags is sent, and there's no `loadstring` or anything else that runs code from text.

| Risk | What could happen | Fix |
|---|---|---|
| **High** | A guildmate's addon (buggy or malicious) sends wrong prices. They're kept forever, outrank the built-in Forever prices, and your own trainer visit can't fix them. They could even get copied into a release. | Your own data always wins. Shared data only fills gaps. Reject prices that don't match the normal Forever cost for that level. Review guild-sourced entries before shipping them. |
| **High** | Shared "talent" or "racial" flags can hide real spells, so your safety net comes out too low and you spend gold you need. | Never let shared data add flags to existing entries, and only accept real race names. |
| Medium | Anyone in the guild can make your addon resend its whole price book over and over (a message flood). | A cooldown per class, one global send queue at about 1 message a second, and only reply when the asker has fewer prices than you. |
| Medium | Made-up class names cause lag and grow saved data; repeated messages can add junk race keys. | Accept real classes only, cap tokens per message, rate-limit per sender, and enforce the size cap per entry. |
| Low | Received spell names can contain WoW formatting codes (colours, links). | Reject entries containing `\|` or control characters. |
| Low | The share-notes text includes character name, realm, level and zone (shared by you, for Discord). | Add a one-line note saying so. |

## 5. Performance and footprint

Your saved data is **395 KB** after about two days with two characters, roughly 1.5–2 MB in game memory.

| Where the space goes | Size | Problem |
|---|---|---|
| Recipes per character | 190 KB (49%) | Every recipe in each profession window is stored for each character, about 85% of them not learned. Cooking is stored twice. Each new crafter adds 80–120 KB. |
| Auction prices | 89 KB, 1,296 items | 92% have just one day of data, 929 are worth under 1g, and none came from a finished full scan. Browsing records everything with no filter. On track to reach 2–3k items. |
| Training prices | 24 KB | One class so far; up to about 220 KB once guild sharing fills all 9. |
| Developer diagnostics | 23.5 KB | Bounded, but written for every user. |

Not addon data, but worth knowing: **your screenshot folder is 520 MB** (433 files) from the automatic shots. You might want to clear old ones.

**What runs when it doesn't need to:**
- The gear-research rebuild runs even with the window closed: after every auction house visit, gear change or burst of item loading.
- A dock check runs every 0.5 s forever, even when not docked.
- A timer starts on every tooltip of any kind, for the talent hover.
- Quest scans run after every level-up.
- QuestieDB's item-name index is built 30 s after every login, even if you never look at pattern sources.
- An automatic full auction house scan can run every 15 minutes, and its main step freezes the game for a moment.

**Recommended changes, in your "patterns, not precision" spirit (biggest first):**
1. **Store recipe data once per account.** Keep each recipe's details once, plus a short "known recipes" list per character. Recipes: 190 KB → about 110 KB, plus about 3 KB per character.
2. **Track prices only for items worth it:**
   - materials, disenchant results, gathered goods, and gear worth about 20s or more with several listings;
   - store a smoothed price and a recent low instead of 14 daily points;
   - prune gear far from your level.

   Roughly 70–80% fewer entries, each about 4x smaller.
3. **Research only when asked.** Mark it out of date, and rebuild when a page or tooltip needs it.
4. **Narrower research candidates.** Skip raids, dungeons well above your level and items far below it before loading them.
5. **Automatic AH scan at most every 12–24 hours** (stale is fine for patterns), and split the scan over several frames so there's no freeze.
6. **Smaller fixes:**
   - cache market prices;
   - build the QuestieDB name index on first use;
   - only run the dock ticker while docked;
   - drop the per-tooltip timers;
   - compact the trainer and training tables;
   - age out old errors;
   - write diagnostics only in debug mode;
   - cap the gear caches;
   - add the background workers and memory use to `/fc perf`.

## Suggested order

1. **Pick the name** (you), then the rename and branding (me).
2. **The security fixes** for guild sharing (S–M). Do these before anything else goes to the guild.
3. **The performance pass:** items 1–5 above (M). Includes a one-time slim-down of existing saved data.
4. **Licensing housekeeping:** NOTICE/credits, show the Icy Veins link in game, rebuild or label the copied AtlasLoot table (S). Plus **you email Icy Veins**.
5. **CurseForge setup:** your account, project and token; then my `.pkgmeta`, workflow and TOC work (S–M).
6. **Guild release** of all of the above, when you say so.
7. **CurseForge release** once Icy Veins answers, or once our own builds replace theirs.
