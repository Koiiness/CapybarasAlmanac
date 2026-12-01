<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="branding/logo-horizontal-dark.svg">
    <img src="branding/logo-horizontal.svg" alt="Capybaras' Almanac" width="520">
  </picture>
</p>

<p align="center"><em>Your next step, without the grind.</em></p>

<p align="center">
  A free World of Warcraft: Forever addon by the Capybara Gang guild.<br>
  <a href="https://github.com/Koiiness/CapybarasAlmanac/releases/latest">Download</a> ·
  <a href="#your-first-five-minutes">First five minutes</a> ·
  <a href="https://github.com/Koiiness/CapybarasAlmanac/issues">Feedback</a>
</p>

*Formerly **Forever Companion**. If you had it installed, the Windows installer and the Mac line below move your settings over by themselves (quit the game first). `/fc` still works too, unless another addon uses it.*

A World of Warcraft: **Forever** addon that helps you enjoy the game without grinding past the fun. It tells you the next good thing to do, which gear is worth chasing and why, what to do with every item in your bags, and how to make gold without going broke. It also teaches newer players as they go.

## Quick install

- **Windows (easiest):** download **[the Windows installer](https://github.com/Koiiness/CapybarasAlmanac/releases/latest/download/Capybaras-Almanac-Windows-Installer.zip)**. Right-click it → **Extract All** → **Extract**, then double-click **`Update Capybaras Almanac.bat`** in the folder that opens. It finds WoW: Forever and installs the addon. Run it again any time to update.
- **Mac:** open **Terminal** (press Cmd+Space, type Terminal, press Enter), paste this line and press Enter:
  ```
  pgrep -qf "_forever_" && echo "Quit WoW first, then run this again." || sh -c 'cd "/Applications/World of Warcraft/_forever_" && mkdir -p Interface/AddOns && cd Interface/AddOns && curl -fsSL -o /tmp/fc.zip https://github.com/Koiiness/CapybarasAlmanac/releases/latest/download/CapybarasAlmanac.zip && rm -rf CapybarasAlmanac && { grep -qs "^## Author: Koiiness" ForeverCompanion/ForeverCompanion.toc && rm -rf ForeverCompanion; ditto -x -k /tmp/fc.zip .; } && for d in ../../WTF/Account/*/SavedVariables; do [ -f "$d/ForeverCompanion.lua" ] && [ ! -f "$d/CapybarasAlmanac.lua" ] && grep -q "dbVersion" "$d/ForeverCompanion.lua" && sed "s/^ForeverCompanionDB = /CapybarasAlmanacDB = /" "$d/ForeverCompanion.lua" > "$d/CapybarasAlmanac.lua"; done; echo "Installed. Start WoW: Forever."'
  ```
  Run the same line again any time to update.
- **By hand (any computer):** see [Install by hand](#install-by-hand) below.

Then **turn it on**: start the game. On the character screen, click **AddOns** (bottom left) and make sure **Capybaras' Almanac** is ticked. If it says "Out of date", tick **Load out of date AddOns**. Log in and type **/ca** in chat (or click the book icon on your minimap).

If the game was already running when you installed, quit it completely and start it again: a brand-new addon isn't picked up by `/reload` (updates are).

## Your first five minutes

1. **Open the addon** (`/ca` or the minimap button). The **Next up** card at the top suggests the one best thing to do right now.
2. **Open the auction house once.** A price scan runs by itself, and from then on the addon knows what your items are worth.
3. **Open each of your profession windows once**, and **visit your bank once**, so your recipes and stored items are included.
4. **Visit your class trainer once.** The addon then knows what training costs are coming, and keeps that gold aside in your safety net. Training prices never change, so one visit per class is enough for all your characters of that class, and the addon shares them with guildmates who also have it (turn this off in Settings → Gold).
5. **Check Settings** (gear icon at the bottom of the sidebar): solo or group leveling, tips on or off, Touch mode (bigger buttons for touch screens), and more.

Log in on each of your characters once, and the Money page can plan across all of them.

## Updating

Your settings, notes and saved data are always kept; they live in WoW's settings folder (`WTF`). Updating only copies them across once, from the old Forever Companion name.

- **Windows:** double-click **`Update Capybaras Almanac.bat`** again before you play when the guild says there's an update.
- **Mac:** run the Terminal line from Quick install again.
- **By hand:** download the zip again and replace the `CapybarasAlmanac` folder in your AddOns folder. Coming from Forever Companion? Also delete the old `ForeverCompanion` folder; the first time you log in, Capybaras' Almanac brings your data across if the old folder is still there, then asks you to delete it and restart.

Then type `/reload` in chat and press Enter (or restart the game).

## Troubleshooting

| What you see | What to do |
|---|---|
| It isn't in the AddOns list | The folder is probably one level too deep: you need `AddOns/CapybarasAlmanac/CapybarasAlmanac.toc`. If the game was running when you installed, quit and restart it. |
| "Out of date" on the AddOns screen | Tick **Load out of date AddOns**. |
| Windows says *Windows protected your PC* | Click **More info → Run anyway**. The script is short: open `Update-CapybarasAlmanac.ps1` in Notepad to see what it does. |
| The `.bat` says to extract the zip first | You ran it from inside the zip. Right-click the zip → **Extract All**, then run it from the extracted folder. |
| The installer put it in the wrong game | Delete `wow-forever-path.txt` next to the `.bat` and run it again; it asks for your **World of Warcraft** folder. |
| Mac: "No such file or directory" | WoW isn't in `/Applications`. [Install by hand](#install-by-hand) instead. |
| Prices are missing | Open the auction house once and wait a few seconds for the scan. |
| Dungeon drops or quest suggestions are missing | Install AtlasLoot Classic Forever and Questie (see [Later: optional add-ons](#later-optional-add-ons)). |
| The spec it uses is wrong | Pick yours on the Gear page under **Spec & stats**. |
| Something errors or looks wrong | Send your notes as below. They include the addon's recent errors. |

## FAQ

- **Is it allowed?** Yes. It's a normal addon: it reads game information and shows advice. It never plays for you.
- **How do I uninstall it?** Delete the `CapybarasAlmanac` folder from your AddOns folder.
- **Which version do I have?** On the character screen, click **AddOns** and hover Capybaras' Almanac.
- **Is it on CurseForge?** Not yet. Use the quick install above.

## Feedback: send notes to the author

1. In game, click **Leave a note** in the sidebar (or type `/ca note something looks off here`). Each note remembers which page you were on, your level and your zone.
2. When you're ready to send, open **Settings → Data → Share notes and errors** (or type `/ca share`). A window opens with your notes and any recent addon errors, already selected.
3. Press **Cmd+C** (Mac) or **Ctrl+C** (Windows), then paste it into Discord: in the guild channel for the addon, or as a direct message to its author.
4. Back in the window, click **Clear notes I've sent** so you don't send the same ones twice.

## Later: optional add-ons

Capybaras' Almanac works on its own. These free add-ons make it better. If you use the **CurseForge app**, pick your **Forever** installation and search for them there:

- **AtlasLoot Classic Forever** adds dungeon and raid drops, drop rates, and where crafting patterns drop.
- **Questie** adds quests you haven't picked up yet whose rewards are upgrades, good zones to quest in, and where to buy patterns and materials.
- **TradeSkillMaster** or **Auctionator** provide auction prices. Without them, Capybaras' Almanac scans the auction house itself whenever you open it (at most once every 15 minutes, the server's limit).

## What it does

- **Next up and your plan.** One clear suggestion at the top of Overview. Below it: turn-ins, the best zone to quest in at your level, quests and dungeons with upgrades for you, and what your next level brings.
- **Gear.** Upgrades in your bags (tap to equip), what to chase for your weakest slots (quest, dungeon with drop chance, crafting, or the auction house), gear coming in the next few levels, and why each item is better for your spec (e.g. "+12 Intellect, +6 Spirit"). Set bonuses and unique items are taken into account.
- **Bags.** For every item: auction it, disenchant it (with the odds for each material), sell it to a vendor, or keep it. Potions, buff food, profession tools and the materials you use are always kept, and you can tap any item to put it on your **keep list** so it's never suggested for selling (or type `/ca keep` and shift-click it). Handles Waylaid Crates and Merchant's Favor.
- **Money.** A **safety net** that keeps gold aside for training (real WoW: Forever trainer prices) and repairs, a savings goal, and gold ideas across your characters: what to sell, greens to mail to your enchanter, profitable crafts (with how you'd get the materials), and what your gatherers can farm. It skips grinding ideas unless you ask for them.
- **Professions.** A step-by-step path to your next 25 skill points ("Make 6 x Bolt of Silk Cloth, skill 145 to 151"), one shopping list for the whole path with where to get each material, recipes worth getting (upgrades you can wear soon first, then money makers), and trainer ranks.
- **Talents.** The best next talent from our own fun-first WoW Forever builds, one for each spec and play style (mostly solo, mostly in groups, or both), also shown when you hover talents in WoW's talent tree.
- **Quests.** XP per hour, time to level, your quest log sorted by how good it is for you, and Forever zones for your level and faction.
- **Wanted in this dungeon.** When you enter a dungeon, a small panel (and one chat line) lists what you'd want from it: upgrades for your spec and recipe patterns you haven't learned, with the boss and drop chance. Bosses' tooltips say what they drop for you. Drag the panel to move it; `/ca wanted` shows or hides it.
- **Map pins and directions.** Tap a quest, zone, dungeon or recipe seller and choose **Show on map**: it's pinned on your world map and minimap with the game's navigation arrow, and you get a line like "Fly to Thalon in Desolace, then head southeast about 600 yards" (needs Questie for locations).
- **Celebrations.** A card with a sound when you get a real upgrade (tap **Equip**) or level up. Small upgrades get a quiet chat line. Nothing pops up during combat.
- **Tips for newer players.** A short tip the first time something comes up. **Got it** hides it for good, and Settings has an **I know WoW** switch.

Type `/ca help` in game for every command.

## Install by hand

1. **Download** **[CapybarasAlmanac.zip](https://github.com/Koiiness/CapybarasAlmanac/releases/latest/download/CapybarasAlmanac.zip)**. **Windows:** right-click it → **Extract All** → **Extract**. **Mac:** double-click it. You get a folder called **`CapybarasAlmanac`** that contains `CapybarasAlmanac.toc`. That folder is the addon.
2. **Find your AddOns folder.** In the Battle.net app, pick **World of Warcraft: Forever**, click the **gear** next to Play → **Show in Explorer** (Windows) or **Show in Finder** (Mac). Then open **`_forever_`** → **`Interface`** → **`AddOns`** (create `Interface` and `AddOns` if they're missing, spelled exactly like that). If Windows asks for administrator permission, click **Continue**. Usually it's:
   - **Windows:** `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`
   - **Mac:** `/Applications/World of Warcraft/_forever_/Interface/AddOns/` (in Finder, press **Cmd+Shift+G** and paste this path)
3. **Copy** the `CapybarasAlmanac` folder into AddOns. You know it's right when this file exists: `.../_forever_/Interface/AddOns/CapybarasAlmanac/CapybarasAlmanac.toc`
4. **Turn it on** as described under Quick install.

## License

MIT. See [LICENSE](LICENSE).
