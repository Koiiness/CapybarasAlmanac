# Performance and consistency audit (2026-12-01)

A critical read of the whole addon at 3059506 (after data-freshness Phases 1–3), measured against the budgets in [data-freshness.md](data-freshness.md). Call counts and memory were measured in the test harness on a copy of a real save; times are rough.

## Biggest problems, in order

1. **Hovering starts the full gear research, even with the window closed.** A slot hover, an item tooltip or entering a dungeon each start it:
   - it walks ~1.3k prices, ~1.5k recipe rows and ~3.8k AtlasLoot entries;
   - it asks the game for up to 1,500 items;
   - its first run reads AtlasLoot's 1.1 MB dungeon data in a single frame, which causes a hitch.

   Fix: hovers and tooltips only read the last answer; research runs while the window is open; the AtlasLoot read is done in slices.
2. **Every bag change costs ~2.8 ms with the window closed** (612 item-count calls to see what you own). Fix: skip it while closed; keep one list of the items found; check only the items that changed.
3. **AtlasLoot's crafting data is loaded at every login.** Fix: load it on first use, or save the skill thresholds.
4. **The item-info and item-stat caches have no limit.** Item links contain your level, so every level-up adds new entries: ~4.5 MB for 5,000 items. Fix: key by the item, not the full link, and cap the size.
5. **Questie scans run 10–20 s after login and after every level-up, with the window closed.** They also asked the game for every reward item: 8,166 item loads in one session. Fix: run them when first needed; on a level-up, only mark the data out of date.
6. **Login work that can wait:**
   - the main window is built 1.2 s after login;
   - talent diagnostics are saved for every player and then thrown away.

   Fix: build the window on first open; diagnostics only in developer builds.
7. **A timer runs every 0.5 s for the whole session** (the dock check). Fix: run it only while docked.
8. **"Is it an upgrade?" is answered in nine places.** For example, cloth gear for a Paladin can show a green arrow on the bag badge, "Upgrade" in the tooltip and "keep: upgrade" on the Bags page, while the Gear page's research leaves it out. Fix: one function that answers it.
9. **"Where to get it" has three different wordings, and the tooltip picks its source differently.** For example, the tooltip says a dungeon while the Gear page says the auction house. Also, on your first dungeon after login, "Nothing in X is an upgrade" is announced before the research has run, and is never corrected.
10. **Money's "Cash in" repeats the sell rules without the Bags page's checks.** So it can count an auction sale that Bags says to vendor.
11. **Pattern sources:**
    - the "directions to the seller" never show (a bug);
    - one place hides a Deadmines drop for Horde while another shows it.
12. **A weapon-skill check reruns on every stance, form or stealth change.** It clears every gear comparison each time.
13. **Redraws are coarser than they need to be.**
    - Each XP tick or gold change redraws the whole Overview (about 5 ms, worst 24 ms).
    - The Professions page works out the leveling path while drawing (worst 70 ms), and throws it away on every bag change.
14. **About 620 KB of fixed data in memory** for all classes: training (267 KB), builds and talent explanations (146 KB), and old Forever training data (78 KB). Your characters need a fraction of it.
15. **Save file:**
    - prices have no cap on how many items;
    - notes have no limit;
    - the pattern-price name sweep reads every priced item once a minute while recipe lists are built.

## One answer for each question

| Question | Should be answered only by | Today also answered by |
|---|---|---|
| Is it an upgrade, and how big | one new upgrade check (size word already shared) | tooltip, bag badges, bag upgrades, Bags advice, celebrations, crates, recipe lists, research |
| Best to chase for a slot | `Research.BestNow` | item tooltip ("Get it from"), the Dungeon panel |
| Where to get it | `Research.Describe` | the Gear page's own wording, `WhereFor`, the Dungeon panel rows |
| Sell, keep or disenchant | the Bags advice (`Disposition.Evaluate`) | Money's "Cash in" |
| What to craft next | the leveling path (`PR.Path`) | `/ca prof`; four separate material-cost calculations |
| Where to get a pattern | `Research.PatternWay` (+ one long form) | Describe, Recipes to get, the seller directions |
| Gold safety net | already one source | (Money keeps a "pricey" flag that doesn't refresh on gold changes) |

## Lazy loading: what to do

| Candidate | Gain | Do it? |
|---|---|---|
| Keep only your class's builds and talent explanations | ~130 KB memory | yes |
| Keep only your class's training data, plus names for guild sharing | ~230 KB | yes |
| Remove the old Forever training data (move its few flags) | 78 KB | yes |
| Build the main window on first open | 1–3 ms at login, plus its memory | yes |
| Questie scans only when first needed | 10–50 ms after login, and no item-load flood | yes |
| AtlasLoot crafting data on demand, or saved thresholds | removes a hitch and its memory | yes |
| AtlasLoot dungeon read in slices | removes a one-frame hitch | yes |
| A separate load-on-demand data addon | same memory gain, but only ~0.4 ms of loading saved | no (the same savings come from keeping only your class) |
| Unpacking alts' recipes later | ~0.2 ms per alt | no |

## Already within budget

- Redraws are gathered and limited to the page you're looking at.
- "Changed" messages fire only on real change.
- Measured event handlers take 0.5 ms or less, except bag changes (item 2).
- Research, recipe lists, bag badges and the AH scan all work in small slices.
- Saved caches are versioned.
- Several things already have limits: the error log, recipe history, price history, loot history, the guild send queue, and the tooltip cache.
