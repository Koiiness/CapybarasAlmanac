# Data freshness plan

When each piece of data goes stale, what refreshes it, and what we save between sessions. The goal: work things out once, keep the answer until something it depends on really changes, and never recompute just because a page is drawn.

Written 2026-12-01 from a full inventory of the addon (about 30 files). It replaces the ad-hoc mix of timers, wipes and "recompute on every render" we have now.

## Why things feel slow today

The cost isn't one slow calculation. It's doing everything far more often than anything changes.

- **Pages redraw on events they don't use.**
  - The Gear page docked to the Character window redrew 398 times in one session: on every loot, vendor sale, weapon skill-up, and every 3 seconds while item details load.
  - The Overview redraws on every bit of XP, and each redraw rebuilds the money plan, the research plan and the quest triage.
- **Every open draws the page two or three times.**
- **"Something changed" messages fire when nothing did.** Profession and bag messages fire on every skill line or bag event, even when ranks and contents are the same, and each one sets off a chain of rebuilds.
- **Pages compute while drawing:**
  - the leveling path, for every profession;
  - the money plan, for every character;
  - class training, which reads the whole spellbook;
  - every gear comparison.

  Then they throw it away.
- **Facts that never change are worked out again every session:** item basics, Encounter Journal loot, skill thresholds and Questie lookups.

## The rules

1. **Static facts: gather once, save for the account.** Things the game never changes, like an item's level or slot, or a dungeon's loot, are saved with a version key and only redone when the game data or our parser changes.
2. **Derived results: keep until a real input changes.** Each result names its inputs. It's thrown away only when one of them actually changes. Never by time, never by "something happened".
3. **One "changed" message per input, fired only on a real change.** Each input keeps a small fingerprint, like the equipped item links or the bag contents. The message fires only when the fingerprint is different.
4. **Pages only draw.** They read results that are already worked out. Heavy work runs in the background, a little per frame, and only when its inputs changed *and* someone will see it: the window is open, or a tooltip asked.
5. **One redraw per change.** Changes are gathered for a moment (0.1 s) and the visible page redraws once, and only if something it shows changed.

6. **Load late what isn't needed yet.** Big data tables, page frames, and work for tooltips and bag badges are loaded or built the first time something needs them, not at login. Candidates:
   - the talent builds and explanations, class training data and AtlasLoot-derived tables, possibly as a load-on-demand part of the addon;
   - each page's frames and lists;
   - Questie and AtlasLoot lookups.

   This rule applies only where measurement shows a real gain in login time, memory or smoothness.

## Budgets

"Lightweight" means these, checked with `/ca perf` (developer build) and a simulated session in the tests:

| What | Budget |
|---|---|
| Idle, window closed | no timers, scans or tickers; only cheap event bookkeeping |
| Login | under 50 ms of our own work before you open anything |
| Opening a page | drawn once, under 16 ms |
| Each game event (loot, bag change, XP) | under 1 ms, and only when it changes something shown |
| Saved file | grows only with real facts; each saved table has a size cap |
| Memory | every cache has a size limit or a clear end |

Every timer, background scan, event handler and cache must have a stated reason, its staleness trigger, and its fetch scope (e.g. only near your level, only what's shown), or it goes.

## The change messages

| Message | Fires only when | Fingerprint |
|---|---|---|
| `GEAR_CHANGED` | an equipped item changes | the 19 equipped links |
| `LEVEL_CHANGED` | you level up | the level |
| `SPEC_CHANGED` | the detected or chosen spec changes | spec name + role (fired today by nothing) |
| `BAGS_CHANGED` | bag or bank contents change | item ID × count per bag slot |
| `PRICES_CHANGED` | at least one price was recorded | count of prices recorded (AH close with nothing recorded = no message) |
| `SKILLS_CHANGED` | a profession rank changes | each profession's rank (not weapon skills) |
| `RECIPES_CHANGED` | a recipe is learned (any character) | learned count per profession |
| `QUESTS_CHANGED` | the quest log changes | quest IDs + completion |
| `TRAINING_CHANGED` | you visit a trainer or learn a spell | the spellbook signature |
| `SETTINGS_CHANGED` | a setting that changes advice is changed | (fired by the Settings page) |

## Each result, its inputs, and what refreshes it

| Result | Depends on | Refreshed by | Saved? |
|---|---|---|---|
| **Item basics:** level, slot, class, sell price, bind type | the item | never (static) | **yes**, by item ID |
| **Parsed item stats:** base stats, effect text, set, unique | the item | never (static) | **yes**, by item ID + parser version |
| **Effect values:** procs etc. | the item, class, spec, main hand | SPEC_CHANGED, main hand in GEAR_CHANGED | no (cheap from the saved stats) |
| **Gear comparison:** is it an upgrade | the item, gear, spec, level | GEAR, SPEC, LEVEL | no (cached per item until then) |
| **Research:** best to chase per slot | candidates, gear, spec, level, prices, recipes, quests | GEAR, SPEC, LEVEL, PRICES, RECIPES, QUESTS, new candidate items | the last finished answer, so it shows at login |
| **Bag advice:** sell, keep, disenchant | the item, prices, gear, spec, recipes, Enchanting skill, settings | PRICES, GEAR, SPEC, RECIPES, SKILLS, SETTINGS, BAGS (only items that changed) | no |
| **Leveling path:** per profession | rank, known recipes, colors, prices, what you hold | SKILLS, RECIPES, PRICES, BAGS | no (cached per profession) |
| **Recipes to get / profitable** | rank, level, learned, prices, gear | SKILLS, RECIPES, PRICES, GEAR, LEVEL, pattern sources ready | no (no more 60 s expiry) |
| **Money plan:** all characters | all characters' bags, bank, recipes, prices | BAGS, PRICES, RECIPES | no (cached) |
| **Class training** | the class price book, spellbook | TRAINING, LEVEL | the book per class, per session |
| **Quest triage and zones** | the quest log, QuestieDB | QUESTS, LEVEL | zone level bands: saved (already) |
| **Talent advice** | talents, build | talent events, SPEC, settings | no |
| **Encounter Journal loot** | the journal | never (static) | **yes, per class** (today one class only) |
| **Skill thresholds and pattern drops** | AtlasLoot | never (static) | **yes**, by AtlasLoot version |
| **Questie lookups:** pattern sources, material sources, quest info | QuestieDB | never (static) | **yes**, by QuestieDB size |
| **Market price** | recorded prices | when a price is recorded | **store the median** when recording |

Data that's stale by design: other characters' bags, gold and recipes, as of their last login. We say so on the page already.

## Order of work

**Phase 1: stop the repeats.** Biggest win, low risk, no save-format change.
1. Redraws: one per change, only the visible page, only if it uses what changed. No double draw on open.
2. The change messages above, each with its fingerprint. Wire every cache to the messages it depends on, starting with:
   - fire SPEC_CHANGED;
   - make PROFESSIONS/BAGS/PRICES fire only on real change;
   - stop wiping everything on each talent point.
3. Cache the heavy results until their inputs change:
   - gear comparisons;
   - the leveling path;
   - the money plan;
   - class training;
   - recipe lists (no 60 s expiry);
   - market medians.
4. Research builds only what's read (drop the unused short lists). It starts only on its own inputs.
5. Testing-only work (comparison diagnostics, dock geometry, color checks) runs only in developer builds.

**Phase 2: save static facts once.** New saved tables with version keys, which add a little to the save file in exchange for a much lighter login:
- item basics and parsed stats;
- Encounter Journal loot per class;
- AtlasLoot thresholds and pattern drops;
- Questie lookups.

**Phase 3: show the last answer instantly.** Save the last finished research per character, keyed by gear, spec and level. At login it shows at once, and it's refreshed in the background only if one of those changed.

**How we'll know it worked:** `/ca perf` on the Mac before and after each phase.
- Page draws should stay under 16 ms, which means no visible stutter.
- The Gear page should draw a handful of times per session, not hundreds.
- Login should do almost no work until a page is opened.
