# Forever Companion code review (2026-11-29)

Scope: all 22 Lua files, the TOC and Bindings.xml. I also checked the installed AtlasLoot and QuestieDB code, and the Mac copy of the saved data (444 KB, 37,010 lines, two characters).

## Summary

The code is well organized. The event bus and the Compat layer are clean, and QuestieDB is read only through its public API. The problems fall into four groups:

1. **One real bug hides a whole feature.** Compat.lua calls `splitTree` before it is declared, and a `pcall` swallows the error. Forever's single 53-node talent tree is never split into specs. The saved diagnostics confirm it: `tree 1 'Talents' ... 53 nodes`.
2. **Saved data is mostly recipe records copied from the game and AtlasLoot.** Recipes take up 69% of the file. Recipes you haven't learned take up 60% of the whole file.
3. **Rendering rebuilds the whole app.** Every refresh of a page re-runs bag evaluation, research, the money plan and quest triage. Refreshes fire on every kill, every quest-log event and every durability change. Several cache-invalidation bugs make it worse.
4. **Small duplicates across modules.** Trainer reading, tooltip parsing, item counts and "how to learn this recipe" text each exist two or three times, and the copies disagree in places.

## Findings

### High

**H1. The talent tree split never runs.** `Compat.lua:225` calls `splitTree`, which is declared as a local at `:244`. At line 225 the name resolves to a nil global, and `pcall(nil, ...)` fails silently. Spec detection, `ns:TalentTreeMap`, the Talents page and `Training.record`'s talent flags all fall back to name lists or guesses.
*Fix:* add `local splitTree` above `traitTalents` and assign the function later. Log the result when the `pcall` fails.

**H2. Recipe records bloat the saved data.** `Professions.lua:80-110` stores every unlearned recipe with its full materials, item, source text and spell. `Professions.lua:585` (`PR.Mats`) also writes AtlasLoot's materials back into the saved record. In the Mac file that comes to 1,480 recipe records and 305 KB. Of that, 1,271 unlearned recipes take 266 KB, and materials sub-tables make up about 20,000 of the 26,000 recipe lines. See "Saved data size" below.

**H3. Every page render recomputes everything.**
- The Overview page (`UI.lua:592-863`) runs `EvaluateBags`, `BagUpgrades` three times (once through `NextLevel`), `Spec.Report` twice, `Quests.Triage` three times (once into the unused `t` at `:804`), `Research.Plan` plus `ComingSoon`, and `MoneyPlan.Plan`. It does all of this whatever section is selected, because `P.Section` only skips drawing, not computing.
- `RenderUI` can run a page two or three times (`UI.lua:1801-1818`).
- Refreshes come from `PLAYER_XP_UPDATE` and `QUEST_LOG_UPDATE` (`UI.lua:1991-1992`). They also come from `GEAR_CHANGED` on every durability tick (`Gear.lua:649` → `Snapshot` → `Research.lua:582` wipes the index).
- On the Professions page, `PR.ToGet` (`Professions.lua:326`) runs `PR.Plan` → `Disposition.Evaluate` → `Gear.Compare`, and rebuilds `holdings()`, for every unlearned recipe of every profession.

*Fix:*
- Make sections lazy: `P.Section(name, label, order, fn)`, and run only the selected section's `fn`.
- Add a memo for each render, cleared at the start of `RenderUI`.
- Refresh on XP changes only when the Leveling or Quests sections are visible.
- Have `Gear.Snapshot` fire `GEAR_CHANGED` only when an equipped link changes.

**H4. Cache invalidation storms.**
- `Quests.lua:194`: setting `rewardTime = 0` makes every later `QUEST_LOG_UPDATE` pass the "older than 5 s" check, so the research index is wiped on nearly every quest-log event. *Fix:* keep a separate last-invalidated time.
- `Research.lua:274-283, 574-579`: `waiting` only drops on a rebuild. Items that never load, such as bad AtlasLoot IDs, keep it above zero. Every `GET_ITEM_INFO_RECEIVED`, from any addon, then wipes the index and schedules a full UI refresh. *Fix:* keep a set of the item IDs you requested, and invalidate only when the event's itemID is in it. Give up after N tries.
- `Research.lua:211`: `PatternDrop` drops the whole pattern index on any miss while a pattern name is unloaded. It then rebuilds over every AtlasLoot drop, once for each recipe that `ToGet` or `Describe` looks up. *Fix:* rebuild at most once per batch of item-info events.

### Medium

**M1. Prices grow without limit and clash with Auctionator.** `Prices.lua:99-111` prunes old days only when an item is recorded again, so items that leave the AH stay forever. `rec.p` duplicates `h[today]`. Separately, `Prices.lua:342` skips the automatic scan only for TSM. With Auctionator installed, both addons call `ReplicateItems` (the server allows one call per 15 minutes), and `P.Market` prefers Auctionator's price anyway. *Fix:* prune records older than 14 days at `READY`, drop `p`, and skip the scan when `Auctionator.API.v1` exists.

**M2. The full-scan handler reads incomplete data in one frame.** `Prices.lua:270-305` reads every replicate row synchronously, ignores the `hasAllInfo` return, and handles only the first event (`scanning = false`). Gear whose data hasn't loaded has nil usable and level values, so it gets dropped. *Fix:* process in batches on a ticker, and keep handling later `REPLICATE_ITEM_LIST_UPDATE` events until every row has its info.

**M3. The tooltip hook does heavy work.** `Tooltip.lua:17-73` runs a full `Evaluate`, `Compare` and `Why` on every tooltip refresh. Bag tooltips refresh repeatedly. `Evaluate` → `Crates.FillsHeldCrate` (`Crates.lua:118`) scans all bags, and `Crates.Advice` → `WantedRecipes` loops over all recipes with QuestieDB lookups every 10 s. *Fix:* cache results per link and a "data generation" counter, and bump the counter on `BAGS`/`GEAR`/`PRICES`/`KEEP_CHANGED`.

**M4. Each item's tooltip is parsed three or four times.** `Gear.lua:263` (`Stats`), `:324` (`SetInfo`), `:436` (`IsUnique`) and `Disposition.lua:134` each call `C.TooltipLines` → `C_TooltipInfo.GetHyperlink`. *Fix:* use one cached `C.ParseItemTooltip(link)` that returns stats, set, unique and flags.

**M5. Talent trees are re-read without a cache.** Six call sites call `C.GetTalentTrees()` (`Gear.lua:34,92`, `Spec.lua:38,116`, `Training.lua:129,213`), and each walks every trait node with four `C_Traits` calls per node. `SPELLS_CHANGED` fires often and invalidates the spec (`Gear.lua:198-202`). *Fix:* cache the trees in Compat and invalidate them on `TRAIT_CONFIG_UPDATED` and `CHARACTER_POINTS_CHANGED` only.

**M6. Trainer windows are read twice, then a third time.** `Professions.lua:449-488` and `Training.lua:75-187` both run on `TRAINER_SHOW` and both flip the trainer filters. Professions' flip fires `TRAINER_UPDATE` before `Training` sets `lastRecord`, which triggers another `Training.record`. *Fix:* use one `C.ReadTrainer()` that sends class rows to Training and recipe rows to Professions.

**M7. Diagnostics and logs persist by default.** `Spec.lua:151` saves talent diagnostics at every login, `Training.lua:76-83` writes `diag.trainer` on every trainer visit, `Research.lua:35` writes `diag.lfg`, and errors keep 8-frame stacks (`Core.lua:334`). *Fix:* save diagnostics only on `/fc talentdebug` or with debug on, and trim stacks to three lines.

**M8. Loot memory is unbounded.** `Research.lua:233-265` records every party member's gear drops (`CHAT_MSG_LOOT`) and kill counts by mob name, trash included. *Fix:* count only boss kills, and prune entries by `t` (for example 60 days or 500 entries).

**M9. Guild-shared training data is trusted as is.** `Training.lua:387-401` merges any upper-case "class" and any number of entries from any guildmate into the saved data. *Fix:* check the class against `RAID_CLASS_COLORS`, cap the entry count, and range-check level and cost.

**M10. Taint risk from `ShowUIPanel`.** `UI.lua:294` and `:1130` call `ShowUIPanel(ItemRefTooltip)` from addon code. That frame isn't a UI panel, and the call taints the panel manager, which can block actions later in combat. *Fix:* use `ItemRefTooltip:Show()`, or `SetItemRef(link, link, "LeftButton")`.

**M11. Fragile dependence on AtlasLoot internals.**
- `Research.lua:148-183` relies on `ItemDB:Get`, the content and boss table layout, and `Droprate:GetData`.
- `Professions.lua:491-560` reads positional `PROFESSION` rows (`d[3]`..`d[7]`) and repeats the `GetCraftSpellForCreatedItem` lookup in two places.

*Fix:* put all AtlasLoot access in one adapter file with named fields and a version check (AtlasLoot's TOC says v1.5.0). QuestieDB use is public API, which is good, but add `LibQuestieDB.RequireContract(n)` at `QuestDB.lua:17`.

**M12. "Have" counts disagree between modules.** `Professions.lua:217` counts this character's bags and bank, `Mats.lua:19` counts all characters, and `Crates.lua:85` counts bags only, matched by name. So the same recipe row can show red "(have 0)" in `MatsLine` and "have" in `Mats.Text`. *Fix:* use one `ns.Bags.Count(id, scope)`. For the current character, `C_Item.GetItemCount(id, true)` already does this.

### Low

- **L1. Dead code.** `G.KnowsProficiency` (`Gear.lua:383`), `PR.Recipe` (`Professions.lua:389`) and `ns.Color` (`Core.lua:115`) are never called. `specCacheTime` (`Gear.lua:23`), `indexTime` (`Research.lua:273`), `char.bankTime` and `char.trainedAt` are written but never read, and the `t` at `UI.lua:804` is unused. Every `Data.lua` table is read somewhere.
- **L2. Duplicated helpers.** `RECIPE_PREFIXES` (`Prices.lua:58`, `QuestDB.lua:283`); `firstWord` (`Gear.lua:13`, `Spec.lua:9`); action labels (`DS.Labels` vs `Professions.lua:307`); NPC lookups (`Mats.lua:61-82` vs QuestDB); Favor cost parsing with different patterns (`Professions.lua:360`, `Crates.lua:155`); "How to learn it" text built twice (`Professions.lua:351-371`, `Research.lua:507-520`).
- **L3. Errors swallowed silently.** `Tooltip.lua:78,82`, `Celebrate.lua:202`, `QuestDB.lua:102,177`, `Research.lua:57,223,229` and `Minimap.lua:19` use bare `pcall`. *Fix:* add `ns:SafeCall(where, fn, ...)` that logs once per call site.
- **L4. Memory churn.** The `C.GetItemInfo` (`Compat.lua:18`), `statCache`, `setCache` and `uniqueCache` caches are never trimmed. The QuestDB tickers create a closure per item (`QuestDB.lua:102,177`); hoist the function and call `pcall(fn, id)`.
- **L5. Redundant bag events.** `BAG_UPDATE` and `BAG_UPDATE_DELAYED` are both registered (`Bags.lua:47-48`). Keep only `BAG_UPDATE_DELAYED`.
- **L6. Small correctness and cost items.** Hovering the minimap button runs `Research.Plan` (`Minimap.lua:16-27`). `QuestDB.lua:71-75` treats `preQuestSingle` like a group, but completing any one single prerequisite is enough.
- **L7. Stale comments.** `Core.lua:20` describes the old price format. `Gear.lua:530` and `QuestDB.lua:129` are orphaned; the second promises a rescan when you finish a quest, which the code doesn't do. `Research.lua:118` says nothing is copied into saved data, but `PR.Mats` is. `Compat.lua:240` and `Data.lua:262` describe a split that never runs.
- **L8. Naming and long functions.** `ns.Money` is the money formatter, while Money.lua exports `ns.MoneyPlan`. `ns:Fn` and `ns.Fn` styles are mixed, and `celebrate`, `celebrateSound` and `knowWoW` are missing from the defaults. `pages.Quests` (338 lines), `pages.Overview` (273) and `QD.StartZoneScan` (140) should become one function per section, which also gives H3 its lazy sections.

## Saved data size

Mac copy, 444 KB:

| Key | Size | Share | Notes |
|---|---|---|---|
| `chars.*.recipes` | 305 KB | 69% | 1,480 records; 1,271 unlearned (266 KB); materials sub-tables are about 77% of recipe lines |
| `prices` | 101 KB | 23% | 1,198 items |
| `recipeItems` | 8.6 KB | | |
| `bags` | about 10 KB | | |
| `errors` and `diag` | 4.5 KB | | |

The Tailor/Enchanter's record is 15,900 lines, and 97% of it is recipes. That matches the 15,000 lines you see on the PC. Newer builds also store `source` text and `spell` for every unlearned recipe, so the PC copy grows faster.

What to do:
1. **Stop saving unlearned recipes.** Keep them in memory, rebuilt from `C_TradeSkillUI` when the window is open, or from AtlasLoot's `PROFESSION` table filtered by profession. If they must survive a reload, save only the spell IDs as one string per profession.
2. **Save learned recipes compactly.** Store `{spell, item, num}` or a packed string. Resolve materials at runtime from the game schematic or AtlasLoot. If materials must be saved, encode them as `"4339:28,8343:4"`. Remove the write-back at `Professions.lua:585` and use a session cache keyed by spell instead.
3. **Drop `source` text.** Rebuild it from QuestieDB and AtlasLoot when needed.
4. **Prices:** prune items not seen for 14 days at login, and drop `p`. When TSM or Auctionator is present, stop recording prices yourself.
5. **Bags and bank for other characters:** save `id`, `count`, and a link only for gear. Drop `bag`, `slot`, `quality` and `noValue`.
6. **Diagnostics and errors:** save diagnostics only on demand. Keep errors to 20 entries with 3-line stacks.
7. **Loot memory:** cap or prune `seenLoot` and `seenKills`.
8. **Schema version:** add `dbVersion` with a one-time migration that compacts existing characters.

Expected result: about 444 KB → 60-80 KB. Recipes would drop from 305 KB to about 25 KB, and prices from 101 KB to about 50 KB.

## Quick wins

1. Forward-declare `splitTree` (`Compat.lua:183`). This is a one-line fix for H1.
2. Fix the `rewardTime = 0` throttle (`Quests.lua:194`).
3. Remove `r.mats = mats` (`Professions.lua:585`).
4. Skip the automatic AH scan when Auctionator is loaded (`Prices.lua:342`).
5. Prune stale price records at `READY`, and drop `rec.p`.
6. Save talent diagnostics only from `/fc talentdebug` (`Spec.lua:151`).
7. Refresh on `PLAYER_XP_UPDATE` only when XP is visible (`UI.lua:1992`).
8. Fire `GEAR_CHANGED` only when equipped links change (`Gear.lua:508-528`).
9. Replace `ShowUIPanel(ItemRefTooltip)` with `ItemRefTooltip:Show()` (`UI.lua:294`, `:1130`).
10. Register only `BAG_UPDATE_DELAYED` (`Bags.lua:48`).
11. Delete the dead code in L1, and merge the duplicate `RECIPE_PREFIXES` and `firstWord`.
