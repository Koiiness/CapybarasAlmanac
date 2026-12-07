# Changelog

## Unreleased

**Cleaner rows everywhere (a layout pass over every page)**
- Right-hand labels end at the same edge on every row, with or without an arrow. Numbers have thousands separators everywhere ("8,200 XP").
- "Bring a group" is a small group icon after the title instead of orange words on every dungeon item and quest row (the words stay in chat and shared notes).
- Dungeon and zone rows look like the Dungeons tab everywhere (Overview, Coming up, Zones): the level range on the right, quests as quest icons with counts, named on hover.
- No repeated prefixes: "Library book:" on the Library tab, "Flight path:" on Flights, "Turn in to" on Turn in. No "yellow" / "orange" after a recipe already in that color.
- A quest chain's next step is one short line: "Next: hand in Test of Lore to Braug Dimspirit in Stonetalon Mountains (79, 46)". Coming up says which dungeon a quest is for, without repeating the level.
- Overview: a quest's reward without brackets; "Sell what's in your bags" says the amount once, with where it goes underneath; a craft to sell shows its profit on the right.
- Gear: where an item comes from is brief on the row ("Scarlet Monastery - Armory", "Blacksmithing 165"); the boss, drop chance, levels and where a pattern drops are in its details.
- Money: saving goals read "At level 40: ~116g in all", prices marked "~" when they're estimates; characters on Make money show what they could sell, and another character's craft names them on the second line.
- Professions: Favor rewards use the Big / Good / Small label column, as on Gear. Bags: "mail to Peaches Inacastle: they use it".
- Beside a WoW window (narrow), Gear's Big / Good / Small moves to the start of the second line, so item names aren't squeezed onto a word per line. Active quests put the level under the title with the zone ("Lvl 33 · Hillsbrad Foothills"); beside the map it wrapped "Lvl / 33". "Your weakest gear" just says "nothing better found yet".
- Every row's label, map pin and arrow sit on the title line, level with each other (on two-line rows the pin and arrow sat between the lines). The page uses the full width: the hidden scrollbar's empty gutter on the right is gone.
- The group icon stays with the dungeon's name instead of wrapping onto a line of its own. Beside the Character window, Upgrades rows show Big / Good / Small again.
- Make money's characters show their amount once (on the right), with how underneath ("auction 6 items"). Library and Flights show levels like Dungeons and Zones ("35–43").
- Quests: Rewards shows a chain on one line ("Blacksmithing 155 recipe · +2 rewards"), and a quest in your log doesn't say "in your quest log" under "Finish". The XP rate shows once there is one. Library and Flights keep their top row to one line; the rest is in its details or hover.

**Shorter tabs, fewer of them**
- Every tab name is a word or two now, and four tabs folded into others: Gear's "In your bags" is the top of **Upgrades**; Bags' "Keep list" is part of **Keep**, and "Make room" is a "Bags almost full" card at the top of Bags when you're low on space; Money's "Cash in", "Mail to enchanter" and "Make money" are one **Make money** tab (sell what you have, mail to your enchanter, craft and gather to sell).
- Renamed: Gear's **Stats** and **Soon**; Money's **Gold**; Professions' **Favor** and **Alts**; Quests' **Active**, **Rewards** (was Worth doing) and **Flights**; Settings' **Play** and **Display**. The Overview's "See all quests for you" opens the Zones tab.
- The counts on the map's side tabs are bigger, outlined and on a dark badge, so they're easy to read.
- Flight paths and library books show how far away they are (or "other continent") on a line of their own, under where they are.
- Map pins and arrows line up down every list: two columns at the right, the pin then the arrow, the same on every row, with the labels beside them ending at the same spot. Gear's Big / Good / Small labels line up too, their arrows in one column.
- No more "Item details" buttons: hovering a row shows the item with the compare, its details say why, and Shift-click links it. Next up's map pin is just the pin, not a big dark button.
- After the map closed, the full window's Quests page had no tabs (it still thought it was beside the map). Fixed.

**Overview**
- Less text: each row is a title and one short line, and the rest is a tap away. Dungeons show their top two upgrades, level and quest count on one line, with drop rates and the level an item needs moved into the row's details; "bring a group" is gone. A quest shows its best reward, or its next step when there's one to do first. Class training names two spells and counts the rest. Next up, repairs, weapon training and the setup steps are a few words each.
- A dungeon with quests to pick up has a Quests button beside Gear. It opens the Quests page's Dungeons tab with that dungeon's quests showing (Hearts of Zeal for Scarlet Monastery, for one). The gear button is just "Gear" now.

**Bags**
- A guild tabard (or any tabard) is never suggested for the vendor: it's kept.

**Professions**
- An upgrade you can make comes first: when a recipe gives a point now (orange) and makes something better than you wear, Next up says to make one and equip it, then goes on with the cheapest way (Crimson Silk Pantaloons before 10 Crimson Silk Vests).
- The path aims at the next skill where your trainer has a recipe you don't know yet ("Then, to 165: learn Long Silken Cloak"), not a flat 25 points; with none known, about 25 on at a multiple of 5 (185 from 161, not 186).

**Gear**
- What to chase is now called Upgrades, and the tab for gear already in your bags is In your bags.
- Without AtlasLoot, Upgrades says so in one line at the top: it only knows gear you've come across (what you and your alts can craft, the auction house, drops you've seen), so it's mostly your weakest gear; AtlasLoot knows every item in the game. Your own gear sits under "Your weakest gear", so it no longer reads like something to go get.
- Next up cards with an item (the top upgrade on the Gear page and beside the Character window, the Overview's "Upgrade in your bags", a profession's next craft) show the item on hover, with the compare to what you wear (no Shift needed) and why it's better. Tap to pin it.

**Quests**
- A dungeon with no quests near your level says why: "no quests known for it" (none in Questie's data, like Forever's new dungeons), "quests from level 44", or "its quests are below your level", instead of "no quests left for your level".
- A quest whose reward is a recipe says the profession and the skill it needs, green when you're there and red when not yet ("Blacksmithing 155"), instead of "a Blacksmithing recipe (needs 155, you're 166)".
- The world map has side tabs down its right edge, like modern WoW's: Turn in, In progress, Zones, Dungeons, Worth doing, Library and Flight paths (Turn in and In progress show their counts). Tapping one slides the Quests page out beside the map on that tab, with the tabs on its outer edge; tapping the one showing puts it away. WoW's own quest list is never covered, and the page has no tab bar of its own there. The full-screen map keeps the capybara button on top.
- The Dungeons tab reads at a glance: "For your level" first, then "In a few levels"; each dungeon's level range sits in the right-hand column, and its quests show as WoW's quest icons with counts (! to pick up, ? in your log, a check for done), named on hover.
- A quest chain with more rewards along it says just "+2 rewards" (the tooltip names them).
- Dungeons have their own tab on the Quests page. Each dungeon for your level (or a few levels ahead) shows its level range and how many quests are to pick up, in your log and done, with a map pin to its entrance. Tap it for its quests, each with its own map pin. A dungeon's wings are one row (Scarlet Monastery, with Hearts of Zeal). Worth doing no longer lists dungeons or library books (the Library tab has them), and the Overview's link to it is "See all quests for you".
- The Quests page's tabs are in a clearer order: your quest log (Turn in, In progress), where to go next (Zones, Dungeons), then the extras (Worth doing, Library, Flight paths).
- Skyborne characters now see quests open to their race. Quests open to several races (Hearts of Zeal for Scarlet Monastery, for one) were left out for Skyborne Horde and Alliance: their race is past what WoW's bit math can hold.
- A quest chain moves on as soon as you hand a step in. Before, the step you'd just handed in could stay as the one to do, with its old location, until you picked up another quest (Test of Lore).

## 0.6.0-beta.6

**Money**
- The Money page's first tab is one simple page, "Your gold": your safety net (class training now and the next levels, plus repairs), what's yours to spend, then what you're saving for. Each goal says what it costs, where you're at, and what you'll need in all at that level. For example, riding and a mount reads "about 100g", then "At level 40: you'll need ~116g in all (with class training)", then "You have 30g: 86g to go". The goals are riding and a mount (level 40), dual spec (50g at 40; Settings → Gold hides it if you don't want it), riding and a fast mount (level 60) and your own goal. Tap one for the breakdown. The old Settings → Gold "Savings goal" choice is gone; add your own goal on the Money page. Riding prices are the ones you saw at a riding trainer and mount vendor, else about the guides' amounts. Each goes away once you have it.

**Bags**
- A hunter's ammo, items that start a quest, pets and mounts are no longer sold to a vendor, and a shaman's totems and a warlock's Soul Shards are kept for their class instead of "keep it or destroy it".
- Lockboxes never go to the vendor or the auction house (it won't take a locked one on Forever): pick it if you're a rogue, or have a rogue (yours or anyone's) open it through the trade window's "Will not be traded" slot. Things you open (clams, satchels: "Right Click to Open") say to open them.

**Quests**
- Every quest row works the same way now: one tap shows it on the map, with the map pin, no dropdown. That's Worth doing, Coming up, the Overview's quests, a zone's quests and library books. A quest reward is the row's own icon and tooltip; a chain's later rewards are named in its tooltip.
- A zone's quests (Zones tab, and a zone opened on the Overview) also show on the map with one tap and the map pin, instead of opening into a Show on map button. Their chain track and next step stay on the row.
- Quest rows that open the map on a tap show a small map pin instead of the arrow other rows use to open or expand. Tapping the same quest again re-pins it without printing its directions in chat again (for a minute).
- Chain steps that share a name are numbered: Test of Lore's five quests named "Test of Lore" read "(part 1 of 5)" to "(part 5 of 5)". Before, they all read "(first part)".
- Tapping a quest in your log (In progress, Turn in, and a zone's "in your log" rows) opens the map at it, as clicking a quest in WoW's quest log does. It opened into a Show on map button first.

**Map pins everywhere**
- No more "Show on map" buttons anywhere. Flight paths you haven't learned and your next profession trainer show on the map with one tap and the map pin, like quests. Rows with more to see (dungeons, gear to chase, mats to buy, library books) still open their details, and have a small map pin at the top right that shows the place. A Next up card about a place (turning in finished quests, the gear to chase) has the pin as its button.
- Scarlet Monastery's wings (Armory, Graveyard, Library, Cathedral) have a map pin to its entrance, like every other dungeon. They had none: Forever's dungeon list has one Scarlet Monastery.

**Gear**
- Gear you can buy on the auction house that also drops out in the world says where it drops first, then "or buy" with the price. For example: "Drops: Bloodscalp Shaman in Stranglethorn Vale and others · or buy about 12g". The details name the enemies nearest your level (out in the world before dungeons), how many more, and chests or lockboxes. It used to say only "Auction house".
- Armor your class learns later counts as later: a hunter or shaman isn't offered mail before 40 (a level-25 mail vest showed as an upgrade to wear now at level 30). It says "requires level 40" and shows under that level instead.

**Talents**
- Priest builds no longer use Holy Specialization, which isn't in Forever's Holy tree (its points could never be spent, so later Holy picks never had enough points to open). Holy builds take Improved Renew, Twilight Focus or Spell Warding there instead, checked against Forever's real Priest tree.
- A talent you have is no longer suggested again. A guildmate's mage with Winter's Chill was told to take "ranks 2-5": the game's data can list a talent twice, or its rank fields can disagree, and the Almanac took the lower rank. It now takes the highest.
- A talent point you spend shows on the Talents page (and in the talent tree's advice) right away. The game can report the old rank for a moment after you apply, and that stale read stayed until a reload; the trees are now read again a moment later.

**Dungeons**
- Loot AtlasLoot lists in a Horde and an Alliance version (raid items like Seafury / Peacekeeper Gauntlets) is suggested in your faction's version; it was skipped for both. An item AtlasLoot marks for one faction only isn't offered to the other.
- A dungeon's quests are found again when AtlasLoot's dungeon list arrives while the zone scan is running. The scan kept the game's shorter list, and Scarlet Monastery and Razorfen Kraul lost their quests ("no quests left for your level").

## 0.6.0-beta.5

**Zones**
- Zone rows say "N to pick up" and "N in your log", and a zone with nothing new but quests of yours there opens into them (Hillsbrad said "fits your level" and didn't open).
- Searing Gorge and Burning Steppes aren't taken for Alliance land any more (their neutral quests count), and dungeons like Gnomeregan and Uldaman aren't taken for questing zones (zone levels wait for AtlasLoot's dungeon list). Zone levels are worked out once more.
- The Zones tab (Quests): each zone is a row that opens, like the others, into its quests, each with its own Show on map, instead of one pin for the whole zone. A chain shows once (Thousand Needles files four Test of Lore steps under itself). On the Overview, "Quest in Thousand Needles" opens into the same quests right there (one tap, no trip to the Quests page), and Next up's "Good place to quest" card has a See the quests button that does the same.
- A zone's pin stays in that zone. It went to whoever gives the most of its quests, and Forever files some quests under a zone they don't start in: Thousand Needles' pin landed in Stonetalon (two Test of Lore steps).

**Where to go**
- Flight paths in zones with only a few quests for you (Searing Gorge, Burning Steppes) have a level now, so they're under "Later", not "Safe to reach".
- Who gives a quest, or takes it in, comes with WoW map coordinates: "from Dorn Plainstalker in Thousand Needles (54, 41)". It named only the zone, which doesn't help when you're already in it.

**Speed**
- The Gear research no longer asks the game for the same items over and over. An item whose details arrived but still read as unknown was asked for again at once, in a loop (about 74 arrivals a second on the Mac), so the Gear page and Overview sat on "Checking" for a whole minute after logging in. Now it waits 30 seconds before trying such an item again, and doesn't count it as still loading.

**Dungeons**
- Dungeon rows count quests in your log (also straight from the quest log), apart from the ones to pick up, and say "no quests left for your level" instead of "no quests known". Gnomeregan said "no quests known" with Rig Wars in the log.
- Rewards only the other faction can get ("Quest Rewards - Alliance Only", "Horde Only Quest Rewards") aren't suggested. A Horde paladin was shown Sword of Serenity.
- A dungeon for your level whose loot is known but has nothing better than what you wear says "no upgrades for you". It said "loot not recorded yet" (Shadowfang Keep at level 32), which read as if the Almanac didn't know.

**Window**
- Settings labels wrap instead of running off the page (three in Look and alerts were cut off mid-word), and they're shorter.
- Dragging the page away from a WoW window it was docked beside now brings back the full window: its close and size buttons and page tabs. It kept the narrow docked look, with no way to close or resize it.
- Folding sections ("Make money", "Trainer", "Recipes to get", "Get set up") look like the other rows: the title, a count, and the arrow that turns when open. No more "+"/"-" bars.
- Money shows no copper on a silver or more ("+6s", not "+5s 61c"). Make money shows a character's name only for your other characters.
- Icons: each talent's own on the Talents page, each alt's class on Other characters, and a profession icon for "material for your ..." on the Bags page.
- Settings > Look and alerts: one header, not "Alerts" over "Upgrades and level-ups".
- The window's size switch is WoW's own shrink/grow button (the world map's), next to the close button, with a tooltip. It was a small gray "Compact" text link that was easy to miss. It uses the same red-button art as the close button on this client (the older arrow files aren't in it, which made the first version invisible), and falls back to the text if neither exists. It's drawn above the window's title art (the second version was found but drawn under it).
- "Leave a note" moved from the tabs to Settings > Data, next to Share notes. A note left there is still filed under the page you were on before Settings. Right-clicking the minimap button and `/ca note` work as before.

**Quest chains**
- A chain of more than 5 steps folds runs into one icon and a count (two checks, then ?, then five dots), so its track stays on one line.
- The Quests page docks beside the world map and its quest log (M or L), with a capybara button on top of the map, like your bags', so the page sits right against it. It opens the first time you open the map; after that, as you left it. Over a full-screen map it opens only when you tap the tab.
- A chain row whose next step is the quest in its title doesn't say it again ("Finish On Iron Pauldrons" twice).
- "Start early" on Overview > Coming up is the dungeon quest with its chain's track, "For Scarlet Monastery, in 3 levels", and the next step in orange. It said "Start early for Scarlet Monastery - Cathedral: Going, Going, Guano!" with "in 3 levels", though that step was in the log and doable now (and its quest is any wing's).
- A quest you can't pick up yet shows its chain as a track you fill in, one mark per step with WoW's own icons: a green check for each step done, a yellow ! for one to pick up, a gray ? for one in your log, a yellow ? for one ready to hand in, and a gray dot for steps still to come.
- Under it, what to do now: "Step 4 of 5: Hand in Blood in the Streets to Image of Archmage Modera (Silverpine Forest), who then gives you Heart of Disruption." Before, a finished step still said "finish Blood in the Streets".
- Show on map goes to whoever you need next: the person you hand in to, the one who gives the next step, or where the current step's objectives are.
- It's worked out as the page draws, so it's right the moment you hand something in (the Gear page's quest sources too). The row's details list every step with how far you are.
- Rewards worth having (Quests, Worth doing) shows a chain's track once: after the title, with what the reward is worth and the next step under it (the track showed twice). Quests you can pick up straight away come before ones behind a chain.
- Rewards worth having: one row per chain. Rewards further along the same chain go under the earlier step's row ("+4 more rewards along this chain"; its details name them), instead of a row each all waiting on the same step (Barbaric Battlements, then four more Blacksmithing plans, had five rows). That row shows the whole chain's track, to its last reward, with where you are on it. A quest behind an unfinished step no longer says "Pick up".

**Professions**
- Merchant's Favor rows show what each recipe costs, read from the Favor vendor's window the first time you open it.
- Merchant's Favor recipes show the skill and level each needs (orange until you have it) and are an upgrade only if you could make and wear them within about 5 levels; the rest say "for later". All five Thorium recipes said "Makes a big upgrade for you" at level 32.
- Beside the profession window, the selected recipe is three short lines: name and skill chance, what to do with it, and the missing materials as icons with counts (it was a paragraph).
- The Mining card shows the pick, not the anvil.
- The skill a recipe needs comes from its pattern ("Requires Blacksmithing (135)", Forever's own number) before AtlasLoot's, which is Classic's. Plans: Barbaric Iron Shoulders said 135 while the Almanac said 160 ("you're 159"), so it looked out of reach when it wasn't. A trainer you've visited still wins.

**Bags**
- The badges show on your bank's items too (WoW's tabbed bank and the older bank window), while the bank is open.
- A book badge on recipes of yours you haven't learned: bright when you can learn it now, gray when your skill isn't there yet (its tooltip says the skill it needs).
- Class spell reagents are kept on the class that uses them (Light Feathers on a priest for Levitate, Symbols of Divinity on a paladin, and the rest), or marked to mail to an alt who is that class. It said to sell a priest's Light Feathers.
- Recipes never go to the vendor. You learn one you don't know, or mail it to an alt who needs it. Otherwise it goes on the auction house, or into your guild bank when it has no price yet or may not sell.
- Make room (Bags page tab): what to drop when your bags fill up, cheapest per bag slot first; its tab says how many slots are free once it's 3 or fewer. Ranked from the same advice as the rest of the page (anything it says to keep is left out). Each row has "Pick up to delete": it puts one stack on your cursor (only if it's still in that slot); click outside your bags and WoW asks before destroying it. (WoW doesn't let addons destroy items; a first version's Delete button was blocked.)
- Food, drink and potions more than 15 levels below you no longer say "vendor": they say to use them up (a vendor pays a fraction of their price), and Make room lists them first when your bags are full. One for a higher level says to keep it for then.

**Disenchanting**
- Green weapons of item level 21-30 now show Greater Magic Essence, which is what they give in Forever (Wowhead's Forever disenchant counts, and your own results). The addon expected Lesser or Greater Astral Essence, so it overvalued them. Armor was already right.
- The odds are always Forever's (from the Forever disenchanting guide: armor 75% dust, 20% essence, 5% shard; weapons the other way round), whatever your own rolls were: a few dozen disenchants only add luck (2 shards in 7 had shown as a 29% shard chance). Your disenchants are still recorded, as a check on which material a level band gives: if yours give one the table doesn't list 3 or more times, and never the listed one, it's swapped in and the odds note says so.
- The odds ("Disenchants into", with Shift in tooltips and in a Bags row's details) only show when one of your characters enchants; otherwise they're just noise. The disenchant value still shows.

**Tooltips**
- A recipe's line about your other characters now has two colors: green when one of them hasn't learned it (worth getting for them), gray when they already know it. Both were the same purple.

**Under the hood**
- A map waypoint the Almanac set is lifted while you're in combat and put back after. Opening the map in combat with it on made WoW block its own map ("Interface action failed").
- Prices follow a big move: when your newest scan is under half or over double the usual, that's the price shown. Pattern: Green Silk Armor fell from about 63s to 8s in a day, and the Almanac kept saying 63s.
- Errors in the addon's own code that were caught and dropped silently now go in its error list (Settings, Data, Show errors), the first of each kind per session, so "Share notes and errors" includes them. The first one found: the dungeon "start early" row looked up a quest's chain step even when there wasn't one.
- Code tidy-up: unused code removed (and checked for from now on), and one copy of each shared helper.

## 0.6.0-beta.4

**Dungeons and Adventure**
- Nalpak (Deviate Hides) and Ebru (Deviate Eradication): their pin's directions say how to reach the cave high above the Wailing Caverns entrance. The pin sat on the entrance, where there's nobody.
- A low-level quest (gray for you) says its "!" is hidden unless low-level quests are turned on (minimap tracking, and Questie's options). Deviate Hides at level 30: the pin was right, but Nalpak showed nothing to pick up.
- Scarlet Monastery's quests (Vorrel's Revenge, Hearts of Zeal and the rest) show for its wings. They were never found: QuestieDB files them under "Scarlet Monastery", and only the wings' names counted as dungeons.
- Dungeons for your level (Quests, Worth doing): each dungeon's quests are in its details (tap the row), and it says how many you've done ("2 to pick up · 3 done", or "you've done its 3 quests") instead of "no quests known".
- Next up and Adventure's zone row use the same zone list, so they never show the same zone, and Adventure's rows don't jump when the two lists disagreed (dungeon rows were pushed off the bottom).

**Quests for later**
- A quest you can't take yet (it, or the first step of its chain, needs a higher level) no longer says "Pick up": it shows its name with "at level 32" on the right. Worth doing lists those under "In a few levels", after the ones you can take now.
- A quest whose chain starts with a step above your level (On Iron Pauldrons: Barbaric Battlements at 32) counts as one for later everywhere, Overview and What to chase included.

**Steadier pages after a reload**
- Overview, What to chase and Coming up no longer flicker or lose rows while WoW loads items after a reload. Quest chains (Heart of Disruption, for one) used to vanish a few seconds after login and come back later.
- The list saved for next login keeps each slot's best find of every kind, and those finds stand in for items still loading, so a row only goes away for a real reason (you did the quest, equipped the item, outgrew it).
- Rows keep their order unless one is clearly better (15%): small changes no longer swap them around.
- Items still loading are asked for every 2 seconds, 3 times, instead of being given up on within 2 seconds of login.
- Once the lists have settled, an item that arrives later only works out its own slot again (not all 19), within about a second.

**Safety**
- "Show on map" during combat waits until combat ends before pinning, so it can't set off WoW's "Interface action failed" on its own map.
- The Windows updater only ever installs a release: if the download fails it tries once more, then stops with your current version still installed (it used to fall back to the unreleased work-in-progress copy, testing tools included).
- The Mac install command uses a private temporary folder.

**Fixes from the code review**
- Library books are recorded only when you loot them. Taking a book's quest from the librarian could have recorded the librarian's spot as the book's.
- The training reminder shows the cost of your spec's spells only, finds the General tab in any language, and doesn't call everything "(new)" if the spellbook can't be read.
- Recipe skill ("Requires Tailoring (125)") is read through WoW's own wording, so non-English clients work too.
- A pattern linked in chat no longer counts as "at a vendor".
- A flight master the addon can't place on the map isn't counted as missing.

**Lighter**
- The money plan no longer stalls a frame on a common material: where cloth or leather drops (hundreds of NPCs) is read a piece per frame, and only the NPC that's shown has its name and zone looked up (one 50 ms frame became pieces of 3–5 ms).
- Whether a recipe is within reach is worked out from the skill it needs alone, not the whole "how to get the pattern" line; saving the gear answer and drawing Overview do less.
- Trainers: reading a trainer switches only the filters you have off (each switch makes the game rebuild its list), so visiting a trainer and buying spells is smoother.
- The Quests and Professions pages work out only the tab you're looking at. They used to work out every tab on every redraw, about 5 of the 6 ms each Quests redraw took.
- Library books and flight paths work out each map position once instead of on every redraw; Worth doing reads each reward's tooltip once.
- Item advice keeps more answers (600–1,200), so the money plan and tooltips don't keep redoing each other's work.
- A library book's "N more for Friend of the Library" updates as soon as you hand one in.

**Quests**
- A quest with a long chain before it now says what you actually do next, not just the quest right before it. Heart of Disruption used to say "do Blood in the Streets first", but Magus Wordeen doesn't offer that until Prison Break In, Key to the City and Dalaran Patrols are done. It now says "finish Prison Break In and Key to the City first" when they're in your log, "get … first" when they aren't, and "get … first, at level 30" when you're too low. The details list the whole chain: "finish Prison Break In and Key to the City (in your quest log), then Dalaran Patrols, then Blood in the Streets".

**Class training**
- Guild sharing of training prices is gone, along with its setting. Every class's WoW: Forever trainer prices are built in, so there was nothing real left to share, and a guildmate could have pushed made-up spells into everyone's training list. Prices guildmates sent before are removed at login; your own trainer visits stay.

**Overview**
- A quest row's details now show its reward itself and why it's better ("[Battle Shoulders] good upgrade for your shoulder: +8 Strength, +5 Stamina"), and its button is "Item details", which opens that reward. It used to say "Gear details" and open the Gear page, which showed a different item for that slot. Dungeon rows list their upgrades the same way; their button now says "All upgrades (Gear page)".

**Class training**
- Overview now says "Train at your class trainer" when there are spells you can train at your level and haven't, for your spec first ("For Retribution: Seal of Command (Rank 3)"), with the total cost. Which talent tree a spell belongs to comes from your spellbook's tabs; brand-new spells are marked "(new)". Ranks only for your other specs are counted but never trigger the reminder on their own.

**Bags and tooltips**
- A recipe pattern another of your characters hasn't learned says so, with their skill against what it needs: "a pattern Peaches Inacastle (Priest 34) hasn't learned: mail it to them (Tailoring 125; they have 151)". Only when it can be mailed (not soulbound); on loot or an auction it says who hasn't learned it, without "mail it"; at a vendor, a pattern that binds when bought says to buy it on them. On a recipe's tooltip (which shows the item it makes) there's one line on whether your other characters know it, above the usual comparison. Patterns to mail get the mailbox bag badge. Settings, Look and alerts can turn this off ("On recipe patterns, whether your other characters know them").

**Quests**
- New "Flight paths" tab on the Quests page: the flight paths this character hasn't learned yet, in this zone, safe to reach at your level, and later, nearest first, each with a map pin. Which you have comes from the game when you open a flight map; a flight map shows only its own continent, so talk to a flight master once on each continent (until then that continent's paths are "unchecked", not missing). Overview mentions an unlearned flight path in the zone you're in. Druid-only flights (Moonglade) only count for druids.
- Library books: where you really find a book is recorded when you loot it (once for your account), and its row and map pin use that spot from then on. Questie's spot can be a hill above a cave: Secrets of the Dreamers is in the cave at the Wailing Caverns entrance (46, 36), not on the hill at (49, 33); its pin now goes there.
- A library book's tooltip and bag advice say what it's for: "a library book: bring it to Owen Thadd in Undercity (6 more for Friend of the Library, a neck)", instead of just "quest item".
- The Library tab lists each group's books nearest first, from where you're standing, and each row says how far it is ("~600 yd away"); books on another continent come last.
- Library books that are in a cave, a tower or outside a dungeon say so on their row ("in the Dawning Wood Catacombs", "up on Darkcloud Pinnacle"), from warcraft.wiki.gg's Library book page and what we've checked in game.

## 0.6.0-beta.3

**Professions**
- When you're ready for the next rank, the trainer reminder names who teaches it and where, nearest first, with a "Show on map" pin. This covers every profession. For Cooking, Fishing and First Aid it names the Expert book's seller and the Artisan quest giver. The data comes from WoW: Forever's own trainer lists, so the Undercity blacksmith, who stops at 150, is no longer where you get sent for Expert.
- Mining, Herbalism and Skinning no longer say a rank "unlocks at level 20/35": in Forever they have no level limit. Cooking, Fishing and First Aid Artisan now say they need skill 225.

**Gear**
- Fixed: "What to chase" no longer says "Every slot is in good shape" when it simply can't see dungeon drops or quest rewards. Without AtlasLoot Classic Forever or Questie it now says which is missing and to install it; if one is installed but not working (AtlasLoot's Dungeons and Raids module turned off, QuestieDB unreadable), it says that instead. An empty list is no longer saved and shown at your next login before the addon has looked again. Overview's setup steps now start with installing AtlasLoot Classic Forever and Questie when either is missing, saying what each adds. Gear's What to chase and Coming soon, Quests' Worth doing, Library and Zones, and Overview (when its setup steps are hidden) now say which of the two they're missing and how to get it, instead of quietly showing less. Worth doing no longer says a dungeon has "no quests known" when Questie is missing, after installing AtlasLoot or Questie, What to chase starts over instead of showing last session's list worked out without them, and a recipe whose pattern source isn't known no longer guesses "probably taught by your trainer" when the real reason is a missing add-on. The "install AtlasLoot / Questie" notes can no longer be dismissed or hidden by "I know WoW", since they're about what the list can't see, not tutorial tips.
- Tradeable gear (not soulbound) that you can't use, or that isn't better for you, is now checked against your other characters on the same realm and faction. If one of them would wear it, the bags, the item's tooltip and its bag badge (a mailbox) say to mail it to them, for example "Mail it to Peaches Foryouandme (Paladin 29): a big upgrade for their hands". It only counts gear they can wear now or within 3 levels, of their armor type, in a weapon type they've trained, using what they wore at their last login. Log each character in once so the addon learns their role and skills.
- Lighter: when the game briefly forgets your weapon's name (it does after loading screens), the addon no longer re-reads every item's stats.
- The Gear page works out an upgrade's stat details when you open its row, not for every row while drawing.
- No stutter on the Gear page right after logging in or switching characters: "What to chase" shows last session's list with the numbers saved with it, instead of re-reading every item's tooltip (up to 160 ms in one frame).

**Professions**
- No stutter the first time a recipe's skill level is needed (a profession's section, a "craft it" find in What to chase, the money plan): AtlasLoot's crafting data now loads during the loading screen when any of your characters has a crafting profession, instead of in the middle of drawing a page (about 100 ms).
- Lighter Professions page: which recipes Merchant's Favor vendors sell is now a quick vendor check, saved for good, instead of a full "where to get it" lookup for every recipe you haven't learned (up to 80 ms on the first draw of a session).

**Settings**
- The Capybaras' Almanac tab on WoW's windows (Settings, Look and alerts) now has three choices: "Opens where I left it open" (as before: beside a window where you left it open last time), "Tab only: opens when I tap it" (it never opens by itself), or "Hide".
- Look and alerts also shows your keyboard shortcut for the window (WoW's Key Bindings, "Toggle window" under AddOns), or says none is set, with a button that opens Key Bindings.

**Testing**
- `/ca report` (not listed in /ca help) opens a short report, already selected, to copy into Discord when the author asks: your class and spec, which data sources the addon has (AtlasLoot, Questie, prices), what the gear research found, What to chase's picks and recent errors. No gold, bags or other characters.

**Quests**
- Library books: a new Library tab on the Quests page tracks the 40 library books hidden around the world. It shows how many you've handed in and how many more the next reward needs (10 books for Friend of the Library, 20, 25 and 35 for the next steps), any book in your bags to bring to your librarian (Owen Thadd in Undercity, Garion Wendell in Stormwind), and where the next ones lie, in your zone and zones at your level first, each with a map pin. Books in enemy capitals are left out; ones in enemy territory are marked. Books are grouped: to hand in, in this zone, zones for your level, elsewhere; the summary row's details name the ones you've handed in. Worth doing has one line for it, and Overview mentions a book in your bags or in the zone you're in. Where each book lies comes from WoW: Forever's quest data. On the Gear page, a librarian reward says how many more books it needs instead of where to pick up its quest.
- Gear advice no longer sends you to Owen Thadd in Undercity for Friend of the Library (Scholarly Pendant, Erudite's Amulet) or Greater Friend of the Library. Librarians only offer those once you've handed in a library book, and books are found out in the world. They come back once you've handed one in.
- A quest you can't pick up yet now says where its chain really starts. For example, Earthen Echo used to send you to Bashana Runetotem in Thunder Bluff, who has nothing for you until you've done Elder Knowledge. Now it says to loot a Titan Relic from the Relic Guardian in Excavation Site: Wetlands, which starts Elder Knowledge. The map pin no longer points at a quest giver who has nothing for you yet.
- New "Worth doing" tab on the Quests page, and the best one on Overview: quests whose reward isn't gear but is worth having. That means a bag bigger than your smallest one, a recipe for a profession you have and haven't learned (within reach of your skill), or a handy item like the Cozy Sleeping Bag, each with where its chain starts. The list of bag and recipe rewards comes from WoW: Forever's own quest data.
- Overview's "See all quests and dungeons for you" now opens the Quests page's Worth doing tab. That tab lists every dungeon for your level (each with its quests, or "no quests known") and links to the gear you can get from quests and dungeons. It used to open the Gear page.
- A quest whose first part has the same name (An Unholy Alliance) now says "do its first part first" and where that starts: a Small Scroll from Charlga Razorflank in Razorfen Kraul. It used to say "do An Unholy Alliance first".
- A dungeon's quests are listed once each. Some quests exist once per place you can take them, like The Sparklematic 5200! at three machines (you can only do one). Repeatable turn-ins like More Sparklematic Action are left out.
- Dungeon suggestions now say how many of the dungeon's quests you can pick up first, and their details list each one and where to get it. The Quests page lists the quests for dungeons at your level and a little above.
- When a dungeon is a few levels away and one of its quests is a chain, Overview's "Coming up" says to start the chain now, naming its first step and where it starts, with a map pin.
- Fixed: a quest that needs any one of several earlier quests no longer says you still have to do the first of them when you've done another.

**Overview and Money**
- No stutter when Overview first opens: the "Craft to sell" and "Mail to your enchanter" rows are worked out in the background and appear a moment later (it used to take up to 130 ms in one frame).
- Lighter: your other characters' gear is no longer compared with what you're wearing. Upgrades only count for the character you're on, so those tooltip reads were wasted.

## 0.6.0-beta.2

Fixes from the first beta.

**Gear**
- "What to chase" and "Coming soon" no longer flicker. Before, they could briefly drop every dungeon drop and quest reward and show only auction-house items, then put them back.
- Lighter while the window is open: items that don't exist in WoW: Forever are no longer asked for again and again. The research used to start over every 5 seconds because of them.

## 0.6.0-beta.1

The first public beta of Capybaras' Almanac (`/ca`). Everything is built on WoW: Forever's own data.

**Talents**
- Our own leveling builds for every spec, for playing mostly solo, mostly in groups or both, chosen for fun.
- Every pick explains itself in plain words. "Next up" names the rank you take now.
- Hover a talent in WoW's talent window to see the advice there too.

**Per character.** Play style, training gold to keep, gear spec and savings goal are now set per character.

**Gear**
- Cloth or leather for a class that wears mail (or mail once you wear plate) is at most a small upgrade, and never something to go and get.
- Weapons with a chance-on-hit effect are respected: a plain weapon has to hit harder to count as an upgrade.
- The "Equipped" comparison never covers the item's tooltip.
- The bag upgrade badge is WoW's green up arrow.

- Special effects count: weapon procs, Holy or Fire spell damage, attack power against Beasts or Undead, buffs on hit, extra attacks and more are turned into the same stats the score uses. The few it can't value say "compare it yourself".
- One "best to chase" everywhere (the Gear page and the slot's hover agree), and making it with your own profession beats buying it.
- Two-handed weapons say "Two-hand"; rare-spawn bosses say "(rare spawn)".
- World-drop patterns say where to try: the zone with the most droppers near your level, and the auction house price.

**Bags and money**
- Gear one of your other characters can disenchant for clearly more says "mail it to them". Bags and Money now agree, counting the 5% auction cut.
- Disenchanting needs no skill level in Forever. The disenchant table is checked against Forever loot, and your own disenchants replace the guess after 5 of a kind.
- Patterns one of your characters can still learn are kept, not sold.
- Items that bind on pickup never get mail or auction advice.

**Materials**
- Stones are a mining by-product: a miner is told to mine.
- Rare spawns are never suggested for farming.
- Vendors in your zone or a capital come first.

**Look and feel**
- /ca and the minimap button open on the Overview page.
- Bag badges are a touch smaller and centered; the vendor badge is WoW's gold coin.
- Lists fade at the bottom when there's more below. Sell buttons are dimmed when there's nothing to sell. Touch taps don't leave a second choice lit.
- One wording for group quests everywhere.

**Gear that sends you to play**
- Suggestions come from what you can actually do: dungeons you can run now (and the next two coming up), quests near your level, and recipes you know or can learn. Each slot shows the best dungeon, quest and crafting option.
- The auction house is the exception: only when nothing else is within reach for the slot, or it's clearly better and affordable without touching your safety net.
- "What to chase" shows your last list at once when you log in, and only checks again when your gear, spec or level changed.
- One answer everywhere: the Gear page, the slot hovers, tooltips, bag badges and the Bags and Money pages agree on what's an upgrade, where to get it and what to sell.

**Lighter and calmer**
- Nothing runs in the background while you just play: the gear check runs while the window is open, and tooltips use its last answer.
- Login does almost no work: the window is built when you first open it, Questie and AtlasLoot are read when first needed, and only your class's talent and training data is kept in memory.
- Item caches have size limits, prices keep at most 1,500 items, and notes keep the newest 200.
- Recipes are saved once for your account, so each new crafter adds a few KB instead of about 100.
- Browsing the auction house only keeps prices for items that matter to you. Full scans no longer freeze the game, and the automatic scan runs at most twice a day.
- The gear lists wait until item details have loaded, so nothing reshuffles while you read.
- After updating, don't go back to an older version: it can't read the new recipe format until you reopen each profession window.

**Guild sharing** (class training prices only) is safer: your own data always wins, shared prices must look like real Forever prices, and requests are rate-limited.
