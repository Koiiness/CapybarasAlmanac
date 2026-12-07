# Tests

The addon's files run here under real Lua 5.1 (the Lua WoW uses), through
Python and [lupa](https://pypi.org/project/lupa/), with small stand-ins for
the WoW API and QuestieDB. GitHub runs all of this on every push and pull
request (`.github/workflows/test.yml`).

## Run them

Once, from the repository folder:

```sh
python3 -m venv .venv
.venv/bin/pip install -r tests/requirements.txt
```

Then:

```sh
.venv/bin/python tests/run_all.py          # every suite, with and without Dev.lua (add -v for full output)
.venv/bin/python tests/run_all.py --player # only as players get it (without Dev.lua)
.venv/bin/python tests/run_all.py libtest  # one suite
.venv/bin/python tests/check_files.py      # TOC entries and Lua 5.1 syntax
scripts/check-release.sh 0.6.0-beta.3      # is this commit ready to release?
```

`CA_ADDON_DIR=/path/to/CapybarasAlmanac` runs the suites against another copy of
the addon, an older release for example.

A suite passes when it ends with `PASS n / n` and prints no `FAIL` line and
no Python traceback. `run_all.py` checks exactly that for each one.

luacheck (optional locally; CI runs it):

```sh
.venv/bin/pip install hererocks
.venv/bin/hererocks .venv/lua51 --lua 5.1 --luarocks latest --no-readline
.venv/lua51/bin/luarocks install luacheck
.venv/lua51/bin/luacheck CapybarasAlmanac
```

Its settings are in `.luacheckrc`. When the addon starts using a WoW API
function luacheck doesn't know, add it to `read_globals` there.

## What's here

| File | What it is |
|---|---|
| `stubs.lua`, `profstubs2.lua` | Stand-ins for the WoW API (frames, timers, items, bags, the player) |
| `load.py`, `boot.py`, `boot3.py` | Load every file in `CapybarasAlmanac.toc` into a fresh Lua 5.1 runtime |
| `profhook.lua` | A call counter the suites can wrap around a step |
| `fixtures/saved_variables.lua` | A made-up save file (two characters, packed recipes, prices, old errors) |
| `savetest.py` | The save file loads, keeps its data and saves back the same way |
| `alttest.py` | Gear for your other characters ("mail it to …") |
| `libtest.py` | Library books and the librarian rewards |
| `questextras.py`, `questchain.py` | Quests worth doing, dungeon quests (in each dungeon's details, with how many you've done), Scarlet Monastery's quests for its wings, Next up and the zone row never the same zone, where a chain starts; a chain's track (a mark per step: done, to pick up, in your log, ready to hand in, to come), what to do now (hand in to whom, and who gives the next step), and its map pin |
| `test2.py`, `test3.py`, `test4.py` | Caches, saved data versions, gear research, pages drawing |
| `trainers.py` | Who teaches the next profession rank, and where |
| `outside_player.py`, `fixtures/outside_mage.lua` | A real level 34 Frost Mage who isn't ours (gear from the public armory) gets What to chase upgrades with AtlasLoot and Questie, and a "can't see dungeon drops or quest rewards" note without them |
| `nodata.py` | Without AtlasLoot or Questie (or with Questie only), every section that would use them names the missing add-on, even with tips hidden |
| `docktest.py` | The panel beside WoW's windows opens by itself only where you left it open, never with "Tab only"; Settings offers the three choices |
| `reporttest.py` | `/ca report` builds a report that fits one Discord message, with no gold or bags, isn't listed in `/ca help`, and opens without errors |
| `flighttest.py` | Flight paths you haven't learned: known ones from the flight map (both client APIs), grouped and nearest first, druid-only flights left out, Quests page and Overview rows |
| `patterntest.py` | A pattern another of your characters hasn't learned: mail it only when tradeable, with their skill; on loot or auctions who hasn't learned it; nothing claimed when their recipes were never read |
| `trainnow.py` | Training you can buy now: Overview says to go train, your spec's spells (by spellbook tab) and brand-new ones first; other specs' ranks never nag |
| `rewardrows.py` | Overview quest and dungeon rows show their reward items and why; 'Item details' opens the reward, not the Gear page's pick for that slot; a quest for later (its chain starts above your level) is under 'In a few levels' without 'Pick up' |
| `visibletab.py` | Drawing one Quests tab doesn't work out the others (Worth doing, Library, Flight paths, Zones) |
| `questrows_login.py` | Overview's quest rows right after a reload: the saved list keeps a quest reward that isn't the slot's best find, and a reward that loads late is looked at again within seconds |
| `matsources.py` | Where a material comes from (600 NPCs drop it): only the shown NPC's name is read, and the money plan reads it a piece per frame (no frame over 5 ms) |
| `crafthow.py` | Whether a recipe find is within reach reads only the skill gap, not the whole "how to get the pattern" sentence |
| `trainerfilters.py` | Reading a trainer switches only the filters that are off, and puts them back |
| `steadyresearch.py` | After a reload, saved finds stand in for items still loading (no row goes away), items are asked for by time, rows keep their order unless clearly overtaken, and an arriving item works out only its own slot |
| `npchints.py` | A quest giver whose map spot doesn't show how to reach them (Nalpak, above the Wailing Caverns entrance): their pin's directions say how |
| `trytest.py` | `ns.Try`: pcall for the addon's own code; the first failure of each label goes in the error list |
| `makeroom.py` | The Bags page's Make room tab: what to drop, cheapest per bag slot first (kept items left out); 'Pick up to delete' picks up one stack (WoW doesn't let addons destroy items), only if it's still in that slot |
| `deodds.py` | Disenchant odds: always Forever's (armor 75/20/5, weapons 20/75/5; green weapons of item level 16-30 give Greater Magic Essence, per Wowhead's Forever counts). Your recorded disenchants never move the odds; they only swap in a material the table doesn't list (3+ times, the listed one never seen); shown only when one of your characters enchants |
| `patternskill.py` | The skill a recipe needs: the pattern's own "Requires Blacksmithing (135)" (Forever's) before AtlasLoot's Classic number; a visited trainer still wins |
| `sizebutton.py` | The window's size switch: WoW's shrink/grow button next to the close button, arrows that match what a click does, and a tooltip |
| `zonepins.py` | A zone's pin stays in that zone (only givers standing there count); the Zones tab and the Overview's zone row (and Next up's See the quests) open each zone into its quests, each with its own map pin |
| `noteinsettings.py` | "Leave a note" is a row in Settings > Data (no tab of its own), and a note left there is filed under the page you were on before |
| `classreagents.py` | A class spell's reagent (Light Feather for Levitate) is kept on that class, or mailed to an alt of it; nobody who uses it gets the usual advice |
| `recipesnovendor.py` | Recipes never go to the vendor: the auction house, or kept for the guild bank when there's no price or it may not sell; meat still can when the AH pays little |
| `priceswing.py` | The market value is the median of the days, unless the newest day's price is under half or over double it (a crash or spike you just scanned) |
| `pinscombat.py` | A map waypoint the Almanac set is lifted as combat starts and put back after; one you set yourself is left alone |
| `talentrefresh.py` | Talent trees are read again a moment after a talent event, so a point you spend shows even when the game reports the old rank at first |
| `talentread.py` | Forever's talents as the trait API reports them (one tree split in three) for a Frost mage with Winter's Chill 5/5: read right even when a talent appears twice in the data or its rank fields disagree |
| `lockbox.py` | Lockboxes never go to the vendor or the AH (Forever's AH won't take a locked box): pick it, or a rogue opens it in the trade window; things to open (clams) say open it |
| `gearusable.py` | What a class can wear and when: armor types learned later (a hunter's mail at 40) count as later, weapons and shields by class |
| `nevervendor.py` | Items the bag advice must not sell or destroy: a hunter's ammo, quest starters, pets, mounts, a shaman's totems, a warlock's Soul Shards |
| `buildsvsforever.py` | Every Paladin, Priest and Druid talent build checked against Forever's real trees (fixtures/forever_<class>_tree.txt, recorded in game): names, max ranks, row order, 51 points |
| `realquests.py` | Quest chains on Forever's real QuestieDB data (fixtures/forever_quests.json, rebuilt by fixtures/make_forever_quests.py): Test of Lore's 8 steps and their names, Hearts of Zeal, Heart of Disruption |
| `savingsgoal.py` | The Money page's first tab: the safety net, then Saving for rows (riding and a mount at 40, dual spec with its Settings choice, riding and a fast mount at 60, your own goal): price on the right, "you'll need X in all" with the training at that level, "You have Y: Z to go"; riding prices you saw, else 'about' the guides' |
| `nomapbutton.py` | No Show on map buttons: rows with details get a map pin button, Next up cards about a place use the pin |
| `worlddrop.py` | AH gear that drops in the world (Forever's Kaleidoscope Chain data): where it drops first, open world before dungeons, chests/lockboxes, then or buy it |
| `dungeonpins.py` | Dungeon entrances from Forever's dungeon list: Scarlet Monastery's wings use its entrance; a dungeon the list doesn't have gets no pin |
| `turninrace.py` | Forever's Skyborne race bits (past 32) match race-limited quests (Hearts of Zeal); a quest just handed in counts as done before the game says so, and quest details are read again when the log changes |
| `craftpath.py` | The crafting path: an orange recipe that makes an upgrade for you comes first (make one, wear it); the path aims at the next skill where your trainer has a recipe you don't know, else 25 on |
| `factionloot.py` | AtlasLoot entries only the other faction can get ("Alliance Only", "(Alliance Quest)", the Deadmines for the Horde) are never suggested; AtlasLoot's paired Horde/Alliance items read as your side's version |
| `favorrecipes.py` | Merchant's Favor recipes show the skill and level they need, and are an upgrade only if you could make and wear them soon |
| `learnbadge.py` | A recipe of yours you haven't learned gets a book badge in your bags and bank: bright if you can learn it now, gray when your skill isn't there yet |
| `dungeonloot.py` | A dungeon whose loot list is known but has nothing for you says "no upgrades for you", not "loot not recorded yet" |
| `gearempty.py` | What to chase never says "Every slot is in good shape" when AtlasLoot or Questie is missing (even with tips hidden), names what's missing once, and says so plainly when both are there |
| `old_release.sh` | Runs `outside_player`, `nodata` and `docktest` against v0.6.0-beta.2 and expects them to fail (they test bugs that release had) |
| `run_all.py` | Runs every suite twice: as the developer build and as the player build (`--nodev`: without Dev.lua, the way CurseForge ships it) |
| `check_files.py` | Every `.lua` in the TOC exists, every `.lua` is in the TOC, all compile under Lua 5.1 |

## Rules

- **Never commit a real save file.** Saves hold character names, GUIDs and
  account data. Use or extend `fixtures/saved_variables.lua` with made-up data.
- **Count only errors raised during the test.** The fixture has two old
  errors on purpose. Note `#ns.db.errors` before the step and check only the
  ones after it; don't filter by date.
- **Lua 5.1 only** in the addon: no `goto`, no `//`. `check_files.py` fails
  on them.
