-- Built-in class training data for WoW: Forever (looked up once, 2026-11-30):
-- every rank each class trainer teaches, with level, spell ID, talent/race
-- limits, and Forever's per-level base prices. See the source notes below.
local _, ns = ...
local D = ns.Data
-- WoW: Forever class trainer spells, gathered 2026-11-30.
--
-- SOURCES
--  * Spell list, rank, required level, spell ID: Wowhead Forever class ability lists
--    https://www.wowhead.com/forever/spells/abilities/<class>  (only spells whose source is
--    "Trainer"), checked against trainer NPC pages (e.g. /forever/npc=928, /forever/npc=376;
--    same spells). Hunter pet-trainer skills (Great Stamina, Natural Armor, resistances, Growl)
--    are left out.
--  * talent = true: the spell is on Wowhead's Forever talent list for the class
--    (/forever/spells/talents/<class>); the talent teaches rank 1, the trainer sells later ranks.
--  * races: Wowhead's required-race mask for the spell (priest racials, mage portals/teleports).
--  * Costs: Wowhead's per-spell trainingcost is mostly STALE CLASSIC data for spells that
--    existed in Classic (e.g. Holy Light r6 says 16000, the Forever trainer charges 13000 base).
--    Real Forever prices come from (a) our own in-game trainer scans (Paladin: SavedVariables
--    trainingDB, 147 ranks; Priest: Data.lua, 163 ranks) and (b) Wowhead values for spells that
--    are new or re-priced in Forever (Wowhead shows those either as-is or divided by 0.95;
--    e.g. 3263 = 3100 / 0.95).
--  * Forever prices are standard per level, but the table is DIFFERENT PER CLASS
--    (level 40: Paladin 15000, Priest 13000, Mage 13000, Warlock 14000, Hunter 16000).
--  * All costs here are BASE prices in copper. Prices seen in game were exactly 90% of these
--    for our honored-reputation characters (e.g. Priest level 34: 9000 base -> 8100 paid).
--  * PALADIN and PRIEST tables are complete for every even level 1-60 (in-game verified).
--    The other classes' tables only have the levels where a Forever price was found; blank
--    levels are unknown (Wowhead's Classic price would be wrong).
--  * A rank's own cost (4th value) is given only where it differs from its class table.
--  * Rank numbers are the real spell ranks. The in-game trainer shows no rank text, so a
--    scanner that numbers ranks by price will be one lower when rank 1 is a starting spell,
--    a quest reward or a talent (Holy Light, Smite, Fireball, Holy Shield, racials, ...).
--  * Unranked spells use rank 1.
--  * source = "classic-fallback": only the passive skills (Parry/Dual Wield/Mail/Plate Mail)
--    for Warrior, Hunter and Shaman; Wowhead Forever lists them on trainers without a level.

D.TrainingCost = {
  WARRIOR = { -- partial: Forever prices found on Wowhead only
    [14] = 1100, [20] = 3400,
  },
  PALADIN = { -- in-game trainer scan (Undead paladin) + Wowhead Forever
    [1] = 10, [4] = 100, [6] = 100, [8] = 100, [10] = 300, [12] = 800, [14] = 1400, [16] = 1500, [18] = 1600, [20] = 3100,
    [22] = 3400, [24] = 4800, [26] = 6100, [28] = 8000, [30] = 9000, [32] = 10000, [34] = 11000, [36] = 12000, [38] = 13000, [40] = 15000,
    [42] = 16000, [44] = 17000, [46] = 21000, [48] = 22000, [50] = 23000, [52] = 24000, [54] = 25000, [56] = 26000, [58] = 27000, [60] = 29000,
  },
  HUNTER = { -- partial: Forever prices found on Wowhead only
    [16] = 1500, [18] = 1600, [20] = 2100, [22] = 7000, [24] = 7200, [26] = 7400, [28] = 7500, [30] = 8000, [32] = 10000, [34] = 11000,
    [36] = 13000, [38] = 15000, [40] = 16000, [42] = 22000, [44] = 23000, [48] = 29000, [50] = 30000, [52] = 36000, [54] = 37000, [58] = 39000,
    [60] = 42000,
  },
  ROGUE = { -- partial: Forever prices found on Wowhead only
    [18] = 2200, [24] = 6000, [44] = 23000, [48] = 43000, [50] = 44000, [56] = 48000, [60] = 51000,
  },
  PRIEST = { -- in-game trainer scan (Undead priest, Data.lua) + Wowhead Forever
    [1] = 10, [4] = 100, [6] = 100, [8] = 200, [10] = 300, [12] = 800, [14] = 900, [16] = 1400, [18] = 1500, [20] = 2100,
    [22] = 3300, [24] = 5000, [26] = 5200, [28] = 5300, [30] = 5600, [32] = 8000, [34] = 9000, [36] = 10000, [38] = 12000, [40] = 13000,
    [42] = 14000, [44] = 16000, [46] = 17000, [48] = 18000, [50] = 20000, [52] = 24000, [54] = 25000, [56] = 26000, [58] = 27000, [60] = 28000,
  },
  SHAMAN = { -- partial: Forever prices found on Wowhead only
    [20] = 2300, [22] = 3300, [30] = 5700, [40] = 12000, [50] = 25000, [58] = 32000, [60] = 33000,
  },
  MAGE = { -- partial: Forever prices found on Wowhead only
    [28] = 5500, [30] = 6200, [34] = 9000, [36] = 11000, [40] = 13000, [42] = 14000, [48] = 22000, [50] = 23000, [56] = 28000, [60] = 30000,
  },
  WARLOCK = { -- partial: Forever prices found on Wowhead only
    [20] = 2500, [30] = 7000, [32] = 8000, [40] = 14000, [50] = 22000, [60] = 27000,
  },
  DRUID = { -- partial: Forever prices found on Wowhead only
    [24] = 4300, [32] = 6000, [34] = 7000, [36] = 8000, [48] = 17000, [50] = 18000, [58] = 26000, [60] = 28000,
  },
}

D.TrainingSpells = {
  WARRIOR = {
    { "Battle Shout", { { 1, 1, 6673 }, { 2, 12, 5242 }, { 3, 22, 6192 }, { 4, 32, 11549 }, { 5, 42, 11550 }, { 6, 52, 11551 } }, source = "forever" },
    { "Berserker Rage", { { 1, 30, 18499 } }, source = "forever" },
    { "Bloodrage", { { 1, 10, 2687 } }, source = "forever" },
    { "Bloodthirst", { { 2, 48, 23892 }, { 3, 54, 23893 }, { 4, 60, 23894 } }, talent = true, source = "forever" },
    { "Challenging Shout", { { 1, 26, 1161 } }, source = "forever" },
    { "Charge", { { 1, 4, 100 }, { 2, 26, 6178 }, { 3, 46, 11578 } }, source = "forever" },
    { "Cleave", { { 1, 20, 845 }, { 2, 30, 7369 }, { 3, 40, 11608 }, { 4, 50, 11609 }, { 5, 60, 20569 } }, source = "forever" },
    { "Demoralizing Shout", { { 1, 14, 1160 }, { 2, 24, 6190 }, { 3, 34, 11554 }, { 4, 44, 11555 }, { 5, 54, 11556 } }, source = "forever" },
    { "Disarm", { { 1, 18, 676 } }, source = "forever" },
    { "Execute", { { 1, 24, 5308 }, { 2, 32, 20658 }, { 3, 40, 20660 }, { 4, 48, 20661 }, { 5, 56, 20662 } }, source = "forever" },
    { "Hamstring", { { 1, 8, 1715 }, { 2, 32, 7372 }, { 3, 54, 7373 } }, source = "forever" },
    { "Heroic Strike", { { 2, 8, 284 }, { 3, 16, 285 }, { 4, 24, 1608 }, { 5, 32, 11564 }, { 6, 40, 11565 }, { 7, 48, 11566 }, { 8, 56, 11567 } }, source = "forever" }, -- rank 1 is known from the start
    { "Intercept", { { 2, 42, 20616 }, { 3, 52, 20617 } }, source = "forever" }, -- rank 1 (20252, level 30) is in Forever but not sold by trainers on Wowhead (and not a talent)
    { "Intimidating Shout", { { 1, 22, 5246 } }, source = "forever" },
    { "Mocking Blow", { { 1, 16, 694 }, { 2, 26, 7400 }, { 3, 36, 7402 }, { 4, 46, 20559 }, { 5, 56, 20560 } }, source = "forever" },
    { "Mortal Strike", { { 2, 48, 21551 }, { 3, 54, 21552 }, { 4, 60, 21553 } }, talent = true, source = "forever" },
    { "Overpower", { { 1, 12, 7384 }, { 2, 28, 7887 }, { 3, 44, 11584 }, { 4, 60, 11585 } }, source = "forever" },
    { "Pummel", { { 1, 38, 6552 }, { 2, 58, 6554 } }, source = "forever" },
    { "Recklessness", { { 1, 50, 1719 } }, source = "forever" },
    { "Rend", { { 1, 4, 772 }, { 2, 10, 6546 }, { 3, 20, 6547 }, { 4, 30, 6548 }, { 5, 40, 11572 }, { 6, 50, 11573 }, { 7, 60, 11574 } }, source = "forever" },
    { "Retaliation", { { 1, 20, 20230 } }, source = "forever" },
    { "Revenge", { { 1, 14, 6572 }, { 2, 24, 6574 }, { 3, 34, 7379 }, { 4, 44, 11600 }, { 5, 54, 11601 } }, source = "forever" },
    { "Shield Bash", { { 1, 12, 72 }, { 2, 32, 1671 }, { 3, 52, 1672 } }, source = "forever" },
    { "Shield Block", { { 1, 16, 2565 } }, source = "forever" },
    { "Shield Slam", { { 2, 48, 23923 }, { 3, 54, 23924 }, { 4, 60, 23925 } }, talent = true, source = "forever" },
    { "Shield Wall", { { 1, 28, 871 } }, source = "forever" },
    { "Slam", { { 1, 20, 1240193 }, { 2, 30, 1464 }, { 3, 38, 8820 }, { 4, 46, 11604 }, { 5, 54, 11605 } }, source = "forever" },
    { "Sunder Armor", { { 2, 22, 7405 }, { 3, 34, 8380 }, { 4, 46, 11596 }, { 5, 58, 11597 } }, source = "forever" }, -- rank 1 (7386, level 10) is in Forever but not sold by trainers on Wowhead (and not a talent)
    { "Tactical Mastery", { { 1, 14, 1310185 } }, source = "forever" },
    { "Thunder Clap", { { 1, 6, 6343 }, { 2, 18, 8198 }, { 3, 28, 8204 }, { 4, 38, 8205 }, { 5, 48, 11580 }, { 6, 58, 11581 } }, source = "forever" },
    { "Victory Rush", { { 1, 20, 402927 } }, source = "forever" },
    { "Whirlwind", { { 1, 36, 1680 } }, source = "forever" },
    { "Parry", { { 1, 6, 3127 } }, source = "classic-fallback" }, -- passive skill
    { "Dual Wield", { { 1, 20, 674 } }, source = "classic-fallback" }, -- passive skill
    { "Plate Mail", { { 1, 40, 750 } }, source = "classic-fallback" }, -- passive skill
  },
  PALADIN = {
    { "Blessing of Freedom", { { 1, 18, 1044 } }, source = "forever" },
    { "Blessing of Kings", { { 1, 20, 20217 } }, source = "forever" },
    { "Blessing of Might", { { 1, 4, 19740 }, { 2, 12, 19834 }, { 3, 22, 19835 }, { 4, 32, 19836 }, { 5, 42, 19837 }, { 6, 52, 19838 } }, source = "forever" },
    { "Blessing of Protection", { { 1, 10, 1022 }, { 2, 24, 5599 }, { 3, 38, 10278 } }, source = "forever" },
    { "Blessing of Sacrifice", { { 1, 46, 6940 }, { 2, 54, 20729 } }, source = "forever" },
    { "Blessing of Wisdom", { { 1, 14, 19742 }, { 2, 24, 19850 }, { 3, 34, 19852 }, { 4, 44, 19853 }, { 5, 54, 19854 } }, source = "forever" },
    { "Cleanse", { { 1, 42, 4987 } }, source = "forever" },
    { "Concentration Aura", { { 1, 22, 19746 } }, source = "forever" },
    { "Consecration", { { 1, 20, 26573 }, { 2, 30, 20116 }, { 3, 40, 20922 }, { 4, 50, 20923 }, { 5, 60, 20924 } }, source = "forever" },
    { "Devotion Aura", { { 1, 1, 465 }, { 2, 10, 10290 }, { 3, 20, 643 }, { 4, 30, 10291 }, { 5, 40, 1032 }, { 6, 50, 10292 }, { 7, 60, 10293 } }, source = "forever" },
    { "Divine Intervention", { { 1, 30, 19752 } }, source = "forever" },
    { "Divine Protection", { { 1, 6, 498 }, { 2, 18, 5573 } }, source = "forever" },
    { "Divine Shield", { { 1, 34, 642 }, { 2, 50, 1020 } }, source = "forever" },
    { "Exorcism", { { 1, 20, 879 }, { 2, 28, 5614 }, { 3, 36, 5615 }, { 4, 44, 10312 }, { 5, 52, 10313 }, { 6, 60, 10314 } }, source = "forever" },
    { "Fire Resistance Aura", { { 1, 36, 19891 }, { 2, 48, 19899 }, { 3, 60, 19900 } }, source = "forever" },
    { "Flash of Light", { { 1, 20, 19750 }, { 2, 26, 19939 }, { 3, 34, 19940 }, { 4, 42, 19941 }, { 5, 50, 19942 }, { 6, 58, 19943 } }, source = "forever" },
    { "Frost Resistance Aura", { { 1, 32, 19888 }, { 2, 44, 19897 }, { 3, 56, 19898 } }, source = "forever" },
    { "Greater Blessing of Kings", { { 1, 60, 25898 } }, source = "forever" },
    { "Greater Blessing of Might", { { 1, 52, 25782 }, { 2, 60, 25916 } }, source = "forever" },
    { "Greater Blessing of Wisdom", { { 1, 54, 25894 }, { 2, 60, 25918 } }, source = "forever" },
    { "Hammer of Justice", { { 1, 8, 853 }, { 2, 24, 5588 }, { 3, 40, 5589 }, { 4, 54, 10308 } }, source = "forever" },
    { "Hammer of Wrath", { { 1, 44, 24275 }, { 2, 52, 24274 }, { 3, 60, 24239 } }, source = "forever" },
    { "Holy Light", { { 2, 6, 639 }, { 3, 14, 647 }, { 4, 22, 1026 }, { 5, 30, 1042 }, { 6, 38, 3472 }, { 7, 46, 10328 }, { 8, 54, 10329 } }, source = "forever" }, -- rank 1 comes from a quest
    { "Holy Shield", { { 2, 40, 20927 }, { 3, 50, 20928 }, { 4, 60, 1239570 } }, talent = true, source = "forever" },
    { "Holy Shock", { { 2, 40, 20473 }, { 3, 48, 20929 }, { 4, 56, 20930 } }, talent = true, source = "forever" },
    { "Holy Strike", { { 1, 6, 679 }, { 2, 12, 678 }, { 3, 20, 1866 }, { 4, 28, 680 }, { 5, 36, 2495 }, { 6, 44, 5569 }, { 7, 52, 10332 }, { 8, 60, 10333 } }, source = "forever" },
    { "Holy Wrath", { { 1, 50, 2812 }, { 2, 60, 10318 } }, source = "forever" },
    { "Judgement", { { 1, 4, 20271 } }, source = "forever" },
    { "Lay on Hands", { { 1, 10, 633 }, { 2, 30, 2800 }, { 3, 50, 10310 } }, source = "forever" },
    { "Light's Vigil", { { 2, 50, 1311590 }, { 3, 60, 1311595 } }, talent = true, source = "forever" },
    { "Purify", { { 1, 8, 1152 } }, source = "forever" },
    { "Redemption", { { 2, 24, 10322 }, { 3, 36, 10324 }, { 4, 48, 20772, 21000 }, { 5, 60, 20773 } }, source = "forever" }, -- rank 1 comes from a quest
    { "Retribution Aura", { { 1, 16, 7294 }, { 2, 26, 10298 }, { 3, 36, 10299 }, { 4, 46, 10300 }, { 5, 56, 10301 } }, source = "forever" },
    { "Righteous Fury", { { 1, 10, 25780 } }, source = "forever" },
    { "Seal of Command", { { 2, 30, 20915 }, { 3, 40, 20918 }, { 4, 50, 20919 }, { 5, 60, 20920 } }, talent = true, source = "forever" },
    { "Seal of Fury", { { 1, 10, 1311649 }, { 2, 18, 1311656 }, { 3, 26, 20163 }, { 4, 34, 20419 }, { 5, 42, 20421 }, { 6, 50, 20422 }, { 7, 58, 20423 } }, source = "forever" },
    { "Seal of Justice", { { 1, 22, 20164 } }, source = "forever" },
    { "Seal of Light", { { 1, 30, 20165 }, { 2, 40, 20347 }, { 3, 50, 20348 }, { 4, 60, 20349 } }, source = "forever" },
    { "Seal of Righteousness", { { 2, 10, 20287 }, { 3, 18, 20288 }, { 4, 26, 20289 }, { 5, 34, 20290 }, { 6, 42, 20291 }, { 7, 50, 20292 }, { 8, 58, 20293 } }, source = "forever" }, -- rank 1 is known from the start
    { "Seal of Wisdom", { { 1, 38, 20166 }, { 2, 48, 20356 }, { 3, 58, 20357 } }, source = "forever" },
    { "Seal of the Crusader", { { 1, 6, 21082 }, { 2, 12, 20162 }, { 3, 22, 20305 }, { 4, 32, 20306 }, { 5, 42, 20307 }, { 6, 52, 20308 } }, source = "forever" },
    { "Shadow Resistance Aura", { { 1, 28, 19876 }, { 2, 40, 19895 }, { 3, 52, 19896 } }, source = "forever" },
    { "Turn Undead", { { 1, 24, 2878 }, { 2, 38, 5627 }, { 3, 52, 10326 } }, source = "forever" },
    { "Parry", { { 1, 8, 3127 } }, source = "forever" }, -- passive skill
    { "Plate Mail", { { 1, 40, 750 } }, source = "forever" }, -- passive skill
  },
  HUNTER = {
    { "Aimed Shot", { { 1, 20, 19434 }, { 2, 28, 20900 }, { 3, 36, 20901 }, { 4, 44, 20902 }, { 5, 52, 20903 }, { 6, 60, 20904 } }, source = "forever" },
    { "Arcane Shot", { { 1, 6, 3044 }, { 2, 12, 14281 }, { 3, 20, 14282 }, { 4, 28, 14283 }, { 5, 36, 14284 }, { 6, 44, 14285 }, { 7, 52, 14286 }, { 8, 60, 14287 } }, source = "forever" },
    { "Aspect of the Beast", { { 1, 30, 13161 }, { 2, 40, 1299445 }, { 3, 50, 1299446 }, { 4, 60, 1299447 } }, source = "forever" },
    { "Aspect of the Cheetah", { { 1, 20, 5118 } }, source = "forever" },
    { "Aspect of the Hawk", { { 1, 10, 13165 }, { 2, 18, 14318 }, { 3, 28, 14319 }, { 4, 38, 14320 }, { 5, 48, 14321 }, { 6, 58, 14322 } }, source = "forever" },
    { "Aspect of the Monkey", { { 1, 4, 13163 } }, source = "forever" },
    { "Aspect of the Pack", { { 1, 40, 13159 } }, source = "forever" },
    { "Aspect of the Wild", { { 1, 46, 20043 }, { 2, 56, 20190 } }, source = "forever" },
    { "Beast Lore", { { 1, 24, 1462 } }, source = "forever" },
    { "Concussive Shot", { { 1, 8, 5116 } }, source = "forever" },
    { "Counterattack", { { 2, 30, 1242634 }, { 3, 42, 20909 }, { 4, 54, 20910 } }, talent = true, source = "forever" },
    { "Disengage", { { 1, 20, 781 }, { 2, 34, 14272 }, { 3, 48, 14273 } }, source = "forever" },
    { "Distracting Shot", { { 1, 12, 20736 }, { 2, 20, 14274 }, { 3, 30, 15629 }, { 4, 40, 15630 }, { 5, 50, 15631 }, { 6, 60, 15632 } }, source = "forever" },
    { "Eagle Eye", { { 1, 14, 6197 } }, source = "forever" },
    { "Explosive Trap", { { 1, 34, 13813 }, { 2, 44, 14316 }, { 3, 54, 14317 } }, source = "forever" },
    { "Eyes of the Beast", { { 1, 14, 1002 } }, source = "forever" },
    { "Feign Death", { { 1, 30, 5384 } }, source = "forever" },
    { "Flare", { { 1, 32, 1543 } }, source = "forever" },
    { "Freezing Trap", { { 1, 20, 1499 }, { 2, 40, 14310 }, { 3, 60, 14311 } }, source = "forever" },
    { "Frost Trap", { { 1, 28, 13809 } }, source = "forever" },
    { "Hunter's Mark", { { 1, 6, 1130 }, { 2, 22, 14323 }, { 3, 40, 14324 }, { 4, 58, 14325 } }, source = "forever" },
    { "Immolation Trap", { { 1, 16, 13795 }, { 2, 26, 14302 }, { 3, 36, 14303 }, { 4, 46, 14304 }, { 5, 56, 14305 } }, source = "forever" },
    { "Mend Pet", { { 1, 12, 136 }, { 2, 20, 3111 }, { 3, 28, 3661 }, { 4, 36, 3662 }, { 5, 44, 13542 }, { 6, 52, 13543 }, { 7, 60, 13544 } }, source = "forever" },
    { "Mongoose Bite", { { 1, 16, 1495 }, { 2, 30, 14269 }, { 3, 44, 14270 }, { 4, 58, 14271 } }, source = "forever" },
    { "Multi-Shot", { { 1, 18, 2643 } }, source = "forever" },
    { "Rapid Fire", { { 1, 26, 3045 } }, source = "forever" },
    { "Raptor Strike", { { 2, 8, 14260 }, { 3, 16, 14261 }, { 4, 24, 14262 }, { 5, 32, 14263 }, { 6, 40, 14264 }, { 7, 48, 14265 }, { 8, 56, 14266 } }, source = "forever" }, -- rank 1 is known from the start
    { "Scare Beast", { { 1, 14, 1513 }, { 2, 30, 14326 }, { 3, 46, 14327 } }, source = "forever" },
    { "Scorpid Sting", { { 1, 22, 3043 } }, source = "forever" },
    { "Serpent Sting", { { 1, 4, 1978 }, { 2, 10, 13549 }, { 3, 18, 13550 }, { 4, 26, 13551 }, { 5, 34, 13552 }, { 6, 42, 13553 }, { 7, 50, 13554 }, { 8, 58, 13555 } }, source = "forever" },
    { "Sniper Shot", { { 2, 48, 1310785 }, { 3, 58, 1310786 } }, talent = true, source = "forever" },
    { "Summon Hawk", { { 2, 36, 1293525 }, { 3, 48, 1293526 }, { 4, 60, 1293527 } }, talent = true, source = "forever" },
    { "Track Beasts", { { 1, 1, 1494 } }, source = "forever" },
    { "Track Demons", { { 1, 32, 19878 } }, source = "forever" },
    { "Track Dragonkin", { { 1, 50, 19879 } }, source = "forever" },
    { "Track Elementals", { { 1, 26, 19880 } }, source = "forever" },
    { "Track Giants", { { 1, 40, 19882 } }, source = "forever" },
    { "Track Hidden", { { 1, 24, 19885 } }, source = "forever" },
    { "Track Humanoids", { { 1, 10, 19883 } }, source = "forever" },
    { "Track Undead", { { 1, 18, 19884 } }, source = "forever" },
    { "Trueshot Aura", { { 2, 32, 1299348 }, { 3, 40, 19506 }, { 4, 50, 20905 }, { 5, 60, 20906 } }, talent = true, source = "forever" },
    { "Viper Sting", { { 1, 36, 3034 }, { 2, 46, 14279 }, { 3, 56, 14280 } }, source = "forever" },
    { "Volley", { { 1, 40, 1510 }, { 2, 50, 14294 }, { 3, 58, 14295 } }, source = "forever" },
    { "Wing Clip", { { 1, 12, 2974 }, { 2, 38, 14267 }, { 3, 60, 14268 } }, source = "forever" },
    { "Parry", { { 1, 8, 3127 } }, source = "classic-fallback" }, -- passive skill
    { "Dual Wield", { { 1, 20, 674 } }, source = "classic-fallback" }, -- passive skill
    { "Mail", { { 1, 40, 8737 } }, source = "classic-fallback" }, -- passive skill
  },
  ROGUE = {
    { "Ambush", { { 1, 18, 8676 }, { 2, 26, 8724 }, { 3, 34, 8725 }, { 4, 42, 11267 }, { 5, 50, 11268 }, { 6, 58, 11269 } }, source = "forever" },
    { "Backstab", { { 1, 4, 53 }, { 2, 12, 2589 }, { 3, 20, 2590 }, { 4, 28, 2591 }, { 5, 36, 8721 }, { 6, 44, 11279 }, { 7, 52, 11280 }, { 8, 60, 11281 } }, source = "forever" },
    { "Blind", { { 1, 34, 2094 } }, source = "forever" },
    { "Cheap Shot", { { 1, 26, 1833 } }, source = "forever" },
    { "Death Mark", { { 2, 48, 1325756 }, { 3, 56, 1325757 }, { 4, 60, 1325758 } }, talent = true, source = "forever" },
    { "Detect Traps", { { 1, 24, 2836 } }, source = "forever" },
    { "Disarm Trap", { { 1, 30, 1842 } }, source = "forever" },
    { "Distract", { { 1, 22, 1725 } }, source = "forever" },
    { "Evasion", { { 1, 8, 5277 } }, source = "forever" },
    { "Eviscerate", { { 2, 8, 6760 }, { 3, 16, 6761 }, { 4, 24, 6762 }, { 5, 32, 8623 }, { 6, 40, 8624 }, { 7, 48, 11299 }, { 8, 56, 11300 } }, source = "forever" }, -- rank 1 is known from the start
    { "Expose Armor", { { 1, 14, 8647 }, { 2, 26, 8649 }, { 3, 36, 8650 }, { 4, 46, 11197 }, { 5, 56, 11198 } }, source = "forever" },
    { "Feint", { { 1, 16, 1966 }, { 2, 28, 6768 }, { 3, 40, 8637 }, { 4, 52, 11303 } }, source = "forever" },
    { "Garrote", { { 1, 14, 703 }, { 2, 22, 8631 }, { 3, 30, 8632 }, { 4, 38, 8633 }, { 5, 46, 11289 }, { 6, 54, 11290 } }, source = "forever" },
    { "Gouge", { { 1, 6, 1776 }, { 2, 18, 1777 }, { 3, 32, 8629 }, { 4, 46, 11285 }, { 5, 60, 11286 } }, source = "forever" },
    { "Kick", { { 1, 12, 1766 }, { 2, 26, 1767 }, { 3, 42, 1768 }, { 4, 58, 1769 } }, source = "forever" },
    { "Kidney Shot", { { 1, 30, 408 }, { 2, 50, 8643 } }, source = "forever" },
    { "Mutilate", { { 2, 50, 1241582 }, { 3, 60, 1241584 } }, talent = true, source = "forever" },
    { "Pick Pocket", { { 1, 4, 921 } }, source = "forever" },
    { "Poised", { { 1, 18, 1328825 } }, source = "forever" },
    { "Rupture", { { 1, 20, 1943 }, { 2, 28, 8639 }, { 3, 36, 8640 }, { 4, 44, 11273 }, { 5, 52, 11274 }, { 6, 60, 11275 } }, source = "forever" },
    { "Safe Fall", { { 1, 40, 1860 } }, source = "forever" },
    { "Sap", { { 1, 10, 6770 }, { 2, 28, 2070 }, { 3, 48, 11297 } }, source = "forever" },
    { "Shank", { { 1, 24, 1329283 }, { 2, 44, 1329549 } }, source = "forever" },
    { "Sinister Strike", { { 2, 6, 1757 }, { 3, 14, 1758 }, { 4, 22, 1759 }, { 5, 30, 1760 }, { 6, 38, 8621 }, { 7, 46, 11293 }, { 8, 54, 11294 } }, source = "forever" }, -- rank 1 is known from the start
    { "Slice and Dice", { { 1, 10, 5171 }, { 2, 42, 6774 } }, source = "forever" },
    { "Sprint", { { 1, 10, 2983 }, { 2, 34, 8696 }, { 3, 58, 11305 } }, source = "forever" },
    { "Stealth", { { 1, 1, 1784 }, { 2, 20, 1785 }, { 3, 40, 1786 }, { 4, 60, 1787 } }, source = "forever" },
    { "Vanish", { { 1, 22, 1856 }, { 2, 42, 1857 } }, source = "forever" },
  },
  PRIEST = {
    { "Abolish Disease", { { 1, 32, 552 } }, source = "forever" },
    { "Chastise", { { 2, 30, 1277332 }, { 3, 40, 1277333 }, { 4, 50, 1277334 }, { 5, 60, 1277335 } }, races = { "Dwarf" }, source = "forever" }, -- rank 1 comes from a quest
    { "Contingency Plan", { { 2, 30, 1277634, 13000 }, { 3, 40, 1277638, 27000 }, { 4, 50, 1277639, 40000 }, { 5, 60, 1277640, 60000 } }, races = { "Gnome" }, source = "forever" }, -- rank 1 comes from a quest
    { "Cure Disease", { { 1, 14, 528 } }, source = "forever" },
    { "Dark Sacrifice", { { 2, 30, 1277325, 6000 }, { 3, 40, 1277326 }, { 4, 50, 1277327 }, { 5, 60, 1277328, 29000 } }, races = { "Scourge" }, source = "forever" }, -- rank 1 comes from a quest
    { "Desperate Prayer", { { 2, 18, 19236 }, { 3, 26, 19238 }, { 4, 34, 19240 }, { 5, 42, 19241 }, { 6, 50, 19242 }, { 7, 58, 19243 } }, races = { "Dwarf" }, source = "forever" }, -- rank 1 comes from a quest
    { "Devouring Plague", { { 1, 20, 2944 }, { 2, 28, 19276 }, { 3, 36, 19277 }, { 4, 44, 19278 }, { 5, 52, 19279 }, { 6, 60, 19280 } }, source = "forever" },
    { "Dispel Magic", { { 1, 18, 527 }, { 2, 36, 988 } }, source = "forever" },
    { "Divine Grace", { { 2, 18, 1277371 }, { 3, 26, 1277372 }, { 4, 34, 1277374 }, { 5, 42, 1277376 }, { 6, 50, 1277377 }, { 7, 58, 1277378 } }, races = { "Human" }, source = "forever" }, -- rank 1 comes from a quest
    { "Divine Spirit", { { 1, 30, 14752 }, { 2, 40, 14818 }, { 3, 50, 14819 }, { 4, 60, 27841 } }, source = "forever" },
    { "Fade", { { 1, 8, 586 }, { 2, 20, 9578 }, { 3, 30, 9579 }, { 4, 40, 9592 }, { 5, 50, 10941 }, { 6, 60, 10942 } }, source = "forever" },
    { "Fear Ward", { { 1, 20, 6346 } }, source = "forever" },
    { "Feedback", { { 2, 30, 19271 }, { 3, 40, 19273 }, { 4, 50, 19274 }, { 5, 60, 19275 } }, races = { "Human" }, source = "forever" }, -- rank 1 comes from a quest
    { "Flash Heal", { { 1, 20, 2061 }, { 2, 26, 9472 }, { 3, 32, 9473 }, { 4, 38, 9474 }, { 5, 44, 10915 }, { 6, 50, 10916 }, { 7, 56, 10917 } }, source = "forever" },
    { "Greater Heal", { { 1, 40, 2060 }, { 2, 46, 10963 }, { 3, 52, 10964 }, { 4, 58, 10965 } }, source = "forever" },
    { "Heal", { { 1, 16, 2054 }, { 2, 22, 2055 }, { 3, 28, 6063 }, { 4, 34, 6064 } }, source = "forever" },
    { "Hex of Weakness", { { 2, 20, 19281 }, { 3, 30, 19282 }, { 4, 40, 19283 }, { 5, 50, 19284 }, { 6, 60, 19285 } }, races = { "Troll" }, source = "forever" }, -- rank 1 comes from a quest
    { "Holy Fire", { { 1, 20, 14914 }, { 2, 24, 15262 }, { 3, 30, 15263 }, { 4, 36, 15264 }, { 5, 42, 15265 }, { 6, 48, 15266 }, { 7, 54, 15267 }, { 8, 60, 15261 } }, source = "forever" },
    { "Holy Nova", { { 2, 28, 15430 }, { 3, 36, 15431 }, { 4, 44, 27799 }, { 5, 52, 27800 }, { 6, 60, 27801 } }, talent = true, source = "forever" },
    { "Inner Fire", { { 1, 12, 588 }, { 2, 20, 7128 }, { 3, 30, 602 }, { 4, 40, 1006 }, { 5, 50, 10951 }, { 6, 60, 10952 } }, source = "forever" },
    { "Lesser Heal", { { 2, 4, 2052 }, { 3, 10, 2053 } }, source = "forever" }, -- rank 1 is known from the start
    { "Levitate", { { 1, 34, 1706 } }, source = "forever" },
    { "Lightwell", { { 2, 50, 27870 }, { 3, 60, 27871 } }, source = "forever" }, -- rank 1 (724, level 40) is in Forever but not sold by trainers on Wowhead (and not a talent)
    { "Mana Burn", { { 1, 24, 8129 }, { 2, 32, 8131 }, { 3, 40, 10874 }, { 4, 48, 10875 }, { 5, 56, 10876 } }, source = "forever" },
    { "Mind Blast", { { 1, 10, 8092 }, { 2, 16, 8102 }, { 3, 22, 8103 }, { 4, 28, 8104 }, { 5, 34, 8105 }, { 6, 40, 8106 }, { 7, 46, 10945 }, { 8, 52, 10946 }, { 9, 58, 10947 } }, source = "forever" },
    { "Mind Control", { { 1, 30, 605 }, { 2, 44, 10911 }, { 3, 58, 10912 } }, source = "forever" },
    { "Mind Flay", { { 2, 28, 17311 }, { 3, 36, 17312 }, { 4, 44, 17313 }, { 5, 52, 17314 }, { 6, 60, 18807 } }, talent = true, source = "forever" },
    { "Mind Soothe", { { 1, 20, 453 }, { 2, 36, 8192 }, { 3, 52, 10953 } }, source = "forever" },
    { "Mind Vision", { { 1, 22, 2096 }, { 2, 44, 10909 } }, source = "forever" },
    { "Penance", { { 2, 40, 1240720 }, { 3, 50, 1240721 }, { 4, 60, 1316995 } }, talent = true, source = "forever" },
    { "Power Word: Fortitude", { { 1, 1, 1243 }, { 2, 12, 1244 }, { 3, 24, 1245 }, { 4, 36, 2791 }, { 5, 48, 10937 }, { 6, 60, 10938 } }, source = "forever" },
    { "Power Word: Shield", { { 1, 6, 17 }, { 2, 12, 592 }, { 3, 18, 600 }, { 4, 24, 3747 }, { 5, 30, 6065 }, { 6, 36, 6066 }, { 7, 42, 10898 }, { 8, 48, 10899 }, { 9, 54, 10900 }, { 10, 60, 10901 } }, source = "forever" },
    { "Prayer of Healing", { { 1, 30, 596 }, { 2, 40, 996 }, { 3, 50, 10960 }, { 4, 60, 10961 } }, source = "forever" },
    { "Prayer of Mending", { { 2, 50, 1240826 }, { 3, 60, 1240827 } }, talent = true, source = "forever" },
    { "Prayer of Spirit", { { 1, 60, 27681 } }, source = "forever" },
    { "Psychic Scream", { { 1, 14, 8122 }, { 2, 28, 8124 }, { 3, 42, 10888 }, { 4, 56, 10890 } }, source = "forever" },
    { "Renew", { { 1, 8, 139 }, { 2, 14, 6074 }, { 3, 20, 6075 }, { 4, 26, 6076 }, { 5, 32, 6077 }, { 6, 38, 6078 }, { 7, 44, 10927 }, { 8, 50, 10928 }, { 9, 56, 10929 } }, source = "forever" },
    { "Resurrection", { { 1, 10, 2006 }, { 2, 22, 2010 }, { 3, 34, 10880 }, { 4, 46, 10881 }, { 5, 58, 20770 } }, source = "forever" },
    { "Shackle Undead", { { 1, 20, 9484 }, { 2, 40, 9485 }, { 3, 60, 10955 } }, source = "forever" },
    { "Shadow Protection", { { 1, 30, 976 }, { 2, 42, 10957 }, { 3, 56, 10958 } }, source = "forever" },
    { "Shadow Word: Death", { { 1, 32, 1309595 }, { 2, 40, 1309633 }, { 3, 48, 1309635 }, { 4, 56, 1309636 } }, source = "forever" },
    { "Shadow Word: Pain", { { 1, 4, 589 }, { 2, 10, 594 }, { 3, 18, 970 }, { 4, 26, 992 }, { 5, 34, 2767 }, { 6, 42, 10892 }, { 7, 50, 10893 }, { 8, 58, 10894 } }, source = "forever" },
    { "Shadowguard", { { 2, 28, 19308 }, { 3, 36, 19309 }, { 4, 44, 19310 }, { 5, 52, 19311 }, { 6, 60, 19312 } }, races = { "Troll" }, source = "forever" }, -- rank 1 comes from a quest
    { "Smite", { { 2, 6, 591 }, { 3, 14, 598 }, { 4, 22, 984 }, { 5, 30, 1004 }, { 6, 38, 6060 }, { 7, 46, 10933 }, { 8, 54, 10934 } }, source = "forever" }, -- rank 1 is known from the start
    { "Starshards", { { 2, 18, 19296 }, { 3, 26, 19299 }, { 4, 34, 19302 }, { 5, 42, 19303 }, { 6, 50, 19304 }, { 7, 58, 19305 } }, races = { "NightElf" }, source = "forever" }, -- rank 1 comes from a quest
    { "Touch of Weakness", { { 2, 20, 19261, 2000 }, { 3, 30, 19262, 6000 }, { 4, 40, 19264 }, { 5, 50, 19265 }, { 6, 60, 19266, 29000 } }, races = { "Scourge" }, source = "forever" }, -- rank 1 comes from a quest
  },
  SHAMAN = {
    { "Ancestral Spirit", { { 1, 12, 2008 }, { 2, 24, 20609 }, { 3, 36, 20610 }, { 4, 48, 20776 }, { 5, 60, 20777 } }, source = "forever" },
    { "Astral Recall", { { 1, 30, 556 } }, source = "forever" },
    { "Call of the Ancestors", { { 1, 30, 66843 } }, source = "forever" },
    { "Call of the Elements", { { 1, 20, 66842 } }, source = "forever" },
    { "Call of the Spirits", { { 1, 40, 66844 } }, source = "forever" },
    { "Chain Heal", { { 1, 40, 1064 }, { 2, 46, 10622 }, { 3, 54, 10623 } }, source = "forever" },
    { "Chain Lightning", { { 1, 32, 421 }, { 2, 40, 930 }, { 3, 48, 2860 }, { 4, 56, 10605 } }, source = "forever" },
    { "Cure Disease", { { 1, 22, 2870 } }, source = "forever" },
    { "Cure Poison", { { 1, 16, 526 } }, source = "forever" },
    { "Disease Cleansing Totem", { { 1, 38, 8170 } }, source = "forever" },
    { "Earth Shock", { { 1, 4, 8042 }, { 2, 8, 8044 }, { 3, 14, 8045 }, { 4, 24, 8046 }, { 5, 36, 10412 }, { 6, 48, 10413 }, { 7, 60, 10414 } }, source = "forever" },
    { "Earthbind Totem", { { 1, 6, 2484 } }, source = "forever" },
    { "Far Sight", { { 1, 26, 6196 } }, source = "forever" },
    { "Fire Nova", { { 1, 12, 408341 }, { 2, 22, 408342 }, { 3, 32, 408343 }, { 4, 42, 408344 }, { 5, 52, 408345 } }, source = "forever" },
    { "Fire Resistance Totem", { { 1, 28, 8184 }, { 2, 42, 10537 }, { 3, 58, 10538 } }, source = "forever" },
    { "Flame Shock", { { 1, 10, 8050 }, { 2, 18, 8052 }, { 3, 28, 8053 }, { 4, 40, 10447 }, { 5, 52, 10448 } }, source = "forever" },
    { "Flametongue Totem", { { 1, 28, 8227 }, { 2, 38, 8249 }, { 3, 48, 10526 }, { 4, 58, 16387 } }, source = "forever" },
    { "Flametongue Weapon", { { 1, 10, 8024 }, { 2, 18, 8027 }, { 3, 26, 8030 }, { 4, 36, 16339 }, { 5, 46, 16341 }, { 6, 56, 16342 } }, source = "forever" },
    { "Frost Resistance Totem", { { 1, 24, 8181 }, { 2, 38, 10478 }, { 3, 54, 10479 } }, source = "forever" },
    { "Frost Shock", { { 1, 20, 8056 }, { 2, 34, 8058 }, { 3, 46, 10472 }, { 4, 58, 10473 } }, source = "forever" },
    { "Frostbrand Weapon", { { 1, 20, 8033 }, { 2, 28, 8038 }, { 3, 38, 10456 }, { 4, 48, 16355 }, { 5, 58, 16356 } }, source = "forever" },
    { "Ghost Wolf", { { 1, 20, 2645 } }, source = "forever" },
    { "Grace of Air Totem", { { 1, 42, 8835 }, { 2, 56, 10627 } }, source = "forever" },
    { "Grounding Totem", { { 1, 30, 8177 } }, source = "forever" },
    { "Healing Stream Totem", { { 2, 30, 6375 }, { 3, 40, 6377 }, { 4, 50, 10462 }, { 5, 60, 10463 } }, source = "forever" }, -- rank 1 comes from a quest
    { "Healing Wave", { { 2, 6, 332 }, { 3, 12, 547 }, { 4, 18, 913 }, { 5, 24, 939 }, { 6, 32, 959 }, { 7, 40, 8005 }, { 8, 48, 10395 }, { 9, 56, 10396 } }, source = "forever" }, -- rank 1 is known from the start
    { "Lesser Healing Wave", { { 1, 20, 8004 }, { 2, 28, 8008 }, { 3, 36, 8010 }, { 4, 44, 10466 }, { 5, 52, 10467 }, { 6, 60, 10468 } }, source = "forever" },
    { "Lightning Bolt", { { 2, 8, 529 }, { 3, 14, 548 }, { 4, 20, 915 }, { 5, 26, 943 }, { 6, 32, 6041 }, { 7, 38, 10391 }, { 8, 44, 10392 }, { 9, 50, 15207 }, { 10, 56, 15208 } }, source = "forever" }, -- rank 1 is known from the start
    { "Lightning Shield", { { 1, 8, 324 }, { 2, 16, 325 }, { 3, 24, 905 }, { 4, 32, 945 }, { 5, 40, 8134 }, { 6, 48, 10431 }, { 7, 56, 10432 } }, source = "forever" },
    { "Magma Totem", { { 1, 26, 8190 }, { 2, 36, 10585 }, { 3, 46, 10586 }, { 4, 56, 10587 } }, source = "forever" },
    { "Mana Spring Totem", { { 1, 26, 5675 }, { 2, 36, 10495 }, { 3, 46, 10496 }, { 4, 56, 10497 } }, source = "forever" },
    { "Mana Tide Totem", { { 2, 38, 17354 }, { 3, 48, 17359 }, { 4, 58, 1325256 } }, talent = true, source = "forever" },
    { "Nature Resistance Totem", { { 1, 30, 10595 }, { 2, 44, 10600 }, { 3, 60, 10601 } }, source = "forever" },
    { "Poison Cleansing Totem", { { 1, 22, 8166 } }, source = "forever" },
    { "Purge", { { 1, 12, 370 }, { 2, 32, 8012 } }, source = "forever" },
    { "Reincarnation", { { 1, 30, 20608 } }, source = "forever" },
    { "Riptide", { { 2, 50, 1239242 }, { 3, 60, 1239243 } }, talent = true, source = "forever" },
    { "Rockbiter Weapon", { { 1, 1, 8017 }, { 2, 8, 8018 }, { 3, 16, 8019 }, { 4, 24, 10399 }, { 5, 34, 16314 }, { 6, 44, 16315 }, { 7, 54, 16316 } }, source = "forever" },
    { "Searing Totem", { { 2, 20, 6363 }, { 3, 30, 6364 }, { 4, 40, 6365 }, { 5, 50, 10437 }, { 6, 60, 10438 } }, source = "forever" }, -- rank 1 comes from a quest
    { "Sentry Totem", { { 1, 34, 6495 } }, source = "forever" },
    { "Stoneclaw Totem", { { 1, 8, 5730 }, { 2, 18, 6390 }, { 3, 28, 6391 }, { 4, 38, 6392 }, { 5, 48, 10427 }, { 6, 58, 10428 } }, source = "forever" },
    { "Stoneskin Totem", { { 2, 14, 8154 }, { 3, 24, 8155 }, { 4, 34, 10406 }, { 5, 44, 10407 }, { 6, 54, 10408 } }, source = "forever" }, -- rank 1 comes from a quest
    { "Strength of Earth Totem", { { 1, 10, 8075 }, { 2, 24, 8160 }, { 3, 38, 8161 }, { 4, 52, 10442 } }, source = "forever" },
    { "Totemic Call", { { 1, 22, 437009 } }, source = "forever" },
    { "Totemic Recall", { { 1, 20, 36936 } }, source = "forever" },
    { "Tremor Totem", { { 1, 18, 8143 } }, source = "forever" },
    { "Water Breathing", { { 1, 22, 131 } }, source = "forever" },
    { "Water Walking", { { 1, 28, 546 } }, source = "forever" },
    { "Windfury Totem", { { 1, 32, 8512 }, { 2, 42, 10613 }, { 3, 52, 10614 } }, source = "forever" },
    { "Windfury Weapon", { { 1, 30, 8232 }, { 2, 40, 8235 }, { 3, 50, 10486 }, { 4, 60, 16362 } }, source = "forever" },
    { "Windwall Totem", { { 1, 36, 15107 }, { 2, 46, 15111 }, { 3, 56, 15112 } }, source = "forever" },
    { "Mail", { { 1, 40, 8737 } }, source = "classic-fallback" }, -- passive skill
  },
  MAGE = {
    { "Amplify Magic", { { 1, 18, 1008 }, { 2, 30, 8455 }, { 3, 42, 10169 }, { 4, 54, 10170 } }, source = "forever" },
    { "Arcane Blast", { { 2, 30, 1239696 }, { 3, 40, 1239697 }, { 4, 50, 1239699 }, { 5, 60, 1239700 } }, talent = true, source = "forever" },
    { "Arcane Explosion", { { 1, 14, 1449 }, { 2, 22, 8437 }, { 3, 30, 8438 }, { 4, 38, 8439 }, { 5, 46, 10201 }, { 6, 54, 10202 } }, source = "forever" },
    { "Arcane Intellect", { { 1, 1, 1459 }, { 2, 14, 1460 }, { 3, 28, 1461 }, { 4, 42, 10156 }, { 5, 56, 10157 } }, source = "forever" },
    { "Arcane Missiles", { { 1, 8, 5143 }, { 2, 16, 5144 }, { 3, 24, 5145 }, { 4, 32, 8416 }, { 5, 40, 8417 }, { 6, 48, 10211 }, { 7, 56, 10212 } }, source = "forever" },
    { "Arcane Wrath", { { 2, 36, 1326080 }, { 3, 48, 1326081 }, { 4, 60, 1326082 } }, talent = true, source = "forever" },
    { "Blast Wave", { { 2, 36, 13018 }, { 3, 44, 13019 }, { 4, 52, 13020 }, { 5, 60, 13021 } }, talent = true, source = "forever" },
    { "Blink", { { 1, 20, 1953 } }, source = "forever" },
    { "Blizzard", { { 1, 20, 10 }, { 2, 28, 6141 }, { 3, 36, 8427 }, { 4, 44, 10185 }, { 5, 52, 10186 }, { 6, 60, 10187 } }, source = "forever" },
    { "Cone of Cold", { { 1, 26, 120 }, { 2, 34, 8492 }, { 3, 42, 10159 }, { 4, 50, 10160 }, { 5, 58, 10161 } }, source = "forever" },
    { "Conjure Food", { { 1, 6, 587 }, { 2, 12, 597 }, { 3, 22, 990 }, { 4, 32, 6129 }, { 5, 42, 10144 }, { 6, 52, 10145 } }, source = "forever" },
    { "Conjure Mana Agate", { { 1, 28, 759 } }, source = "forever" },
    { "Conjure Mana Citrine", { { 1, 48, 10053 } }, source = "forever" },
    { "Conjure Mana Jade", { { 1, 38, 3552 } }, source = "forever" },
    { "Conjure Mana Ruby", { { 1, 58, 10054 } }, source = "forever" },
    { "Conjure Water", { { 1, 4, 5504 }, { 2, 10, 5505 }, { 3, 20, 5506 }, { 4, 30, 6127 }, { 5, 40, 10138 }, { 6, 50, 10139 } }, source = "forever" },
    { "Counterspell", { { 1, 24, 2139 } }, source = "forever" },
    { "Dampen Magic", { { 1, 12, 604 }, { 2, 24, 8450 }, { 3, 36, 8451 }, { 4, 48, 10173 }, { 5, 60, 10174 } }, source = "forever" },
    { "Evocation", { { 1, 20, 12051 } }, source = "forever" },
    { "Fire Blast", { { 1, 6, 2136 }, { 2, 14, 2137 }, { 3, 22, 2138 }, { 4, 30, 8412 }, { 5, 38, 8413 }, { 6, 46, 10197 }, { 7, 54, 10199 } }, source = "forever" },
    { "Fire Ward", { { 1, 20, 543 }, { 2, 30, 8457 }, { 3, 40, 8458 }, { 4, 50, 10223 }, { 5, 60, 10225 } }, source = "forever" },
    { "Fireball", { { 2, 6, 143 }, { 3, 12, 145 }, { 4, 18, 3140 }, { 5, 24, 8400 }, { 6, 30, 8401 }, { 7, 36, 8402 }, { 8, 42, 10148 }, { 9, 48, 10149 }, { 10, 54, 10150 }, { 11, 60, 10151 } }, source = "forever" }, -- rank 1 is known from the start
    { "Flamestrike", { { 1, 16, 2120 }, { 2, 24, 2121 }, { 3, 32, 8422 }, { 4, 40, 8423 }, { 5, 48, 10215 }, { 6, 56, 10216 } }, source = "forever" },
    { "Frost Armor", { { 2, 10, 7300 }, { 3, 20, 7301 } }, source = "forever" }, -- rank 1 is known from the start
    { "Frost Nova", { { 1, 10, 122 }, { 2, 26, 865 }, { 3, 40, 6131 }, { 4, 54, 10230 } }, source = "forever" },
    { "Frost Ward", { { 1, 22, 6143 }, { 2, 32, 8461 }, { 3, 42, 8462 }, { 4, 52, 10177 } }, source = "forever" },
    { "Frostbolt", { { 1, 4, 116 }, { 2, 8, 205 }, { 3, 14, 837 }, { 4, 20, 7322 }, { 5, 26, 8406 }, { 6, 32, 8407 }, { 7, 38, 8408 }, { 8, 44, 10179 }, { 9, 50, 10180 }, { 10, 56, 10181 } }, source = "forever" },
    { "Frostfire Bolt", { { 1, 40, 401502 }, { 2, 50, 1237312 }, { 3, 60, 1237313 } }, source = "forever" },
    { "Ice Armor", { { 1, 30, 7302 }, { 2, 40, 7320 }, { 3, 50, 10219 }, { 4, 60, 10220 } }, source = "forever" },
    { "Ice Barrier", { { 2, 46, 13031 }, { 3, 52, 13032 }, { 4, 58, 13033 } }, talent = true, source = "forever" },
    { "Ice Lance", { { 2, 28, 400640 }, { 3, 34, 1240044 }, { 4, 42, 1240045 }, { 5, 48, 1240046, 21000 }, { 6, 56, 1240047 } }, talent = true, source = "forever" },
    { "Mage Armor", { { 1, 34, 6117 }, { 2, 46, 22782 }, { 3, 58, 22783 } }, source = "forever" },
    { "Mana Shield", { { 1, 20, 1463 }, { 2, 28, 8494 }, { 3, 36, 8495 }, { 4, 44, 10191 }, { 5, 52, 10192 }, { 6, 60, 10193 } }, source = "forever" },
    { "Polymorph", { { 1, 8, 118 }, { 2, 20, 12824 }, { 3, 40, 12825 }, { 4, 60, 12826 } }, source = "forever" },
    { "Portal: Darnassus", { { 1, 50, 11419 } }, races = { "Dwarf", "Gnome", "Human", "NightElf" }, source = "forever" },
    { "Portal: Ironforge", { { 1, 40, 11416 } }, races = { "Dwarf", "Gnome", "Human", "NightElf" }, source = "forever" },
    { "Portal: Orgrimmar", { { 1, 40, 11417 } }, races = { "Orc", "Scourge", "Tauren", "Troll" }, source = "forever" },
    { "Portal: Stormwind", { { 1, 40, 10059 } }, races = { "Dwarf", "Gnome", "Human", "NightElf" }, source = "forever" },
    { "Portal: Thunder Bluff", { { 1, 50, 11420 } }, races = { "Orc", "Scourge", "Tauren", "Troll" }, source = "forever" },
    { "Portal: Undercity", { { 1, 40, 11418 } }, races = { "Orc", "Scourge", "Tauren", "Troll" }, source = "forever" },
    { "Pyroblast", { { 2, 24, 12505 }, { 3, 30, 12522 }, { 4, 36, 12523 }, { 5, 42, 12524 }, { 6, 48, 12525 }, { 7, 54, 12526 }, { 8, 60, 18809 } }, talent = true, source = "forever" },
    { "Remove Lesser Curse", { { 1, 18, 475 } }, source = "forever" },
    { "Scorch", { { 1, 22, 2948 }, { 2, 28, 8444 }, { 3, 34, 8445 }, { 4, 40, 8446 }, { 5, 46, 10205 }, { 6, 52, 10206 }, { 7, 58, 10207 } }, source = "forever" },
    { "Slow Fall", { { 1, 12, 130 } }, source = "forever" },
    { "Teleport: Darnassus", { { 1, 30, 3565 } }, races = { "Dwarf", "Gnome", "Human", "NightElf" }, source = "forever" },
    { "Teleport: Ironforge", { { 1, 20, 3562 } }, races = { "Dwarf", "Gnome", "Human", "NightElf" }, source = "forever" },
    { "Teleport: Orgrimmar", { { 1, 20, 3567 } }, races = { "Orc", "Scourge", "Tauren", "Troll" }, source = "forever" },
    { "Teleport: Stormwind", { { 1, 20, 3561 } }, races = { "Dwarf", "Gnome", "Human", "NightElf" }, source = "forever" },
    { "Teleport: Thunder Bluff", { { 1, 30, 3566 } }, races = { "Orc", "Scourge", "Tauren", "Troll" }, source = "forever" },
    { "Teleport: Undercity", { { 1, 20, 3563 } }, races = { "Orc", "Scourge", "Tauren", "Troll" }, source = "forever" },
  },
  WARLOCK = {
    { "Bane of Agony", { { 1, 8, 980 }, { 2, 18, 1014 }, { 3, 28, 6217 }, { 4, 38, 11711 }, { 5, 48, 11712 }, { 6, 58, 11713 } }, source = "forever" },
    { "Bane of Doom", { { 1, 60, 603 } }, source = "forever" },
    { "Banish", { { 1, 28, 710 }, { 2, 48, 18647 } }, source = "forever" },
    { "Conflagrate", { { 2, 32, 1293818 }, { 3, 40, 17962 }, { 4, 48, 18930 }, { 5, 54, 18931 }, { 6, 60, 18932 } }, talent = true, source = "forever" },
    { "Corruption", { { 1, 4, 172 }, { 2, 14, 6222 }, { 3, 24, 6223 }, { 4, 34, 7648 }, { 5, 44, 11671 }, { 6, 54, 11672 } }, source = "forever" },
    { "Create Firestone", { { 1, 28, 6366 }, { 2, 36, 17951 }, { 3, 46, 17952 }, { 4, 56, 17953 } }, source = "forever" },
    { "Create Healthstone", { { 1, 10, 6201 }, { 2, 22, 6202 }, { 3, 34, 5699 }, { 4, 46, 11729 }, { 5, 58, 11730 } }, source = "forever" },
    { "Create Soulstone", { { 1, 18, 693 }, { 2, 30, 20752 }, { 3, 40, 20755 }, { 4, 50, 20756 }, { 5, 60, 20757 } }, source = "forever" },
    { "Create Spellstone", { { 1, 36, 2362 }, { 2, 48, 17727 }, { 3, 60, 17728 } }, source = "forever" },
    { "Curse of Recklessness", { { 1, 14, 704 }, { 2, 28, 7658 }, { 3, 42, 7659 }, { 4, 56, 11717 } }, source = "forever" },
    { "Curse of Tongues", { { 1, 26, 1714 }, { 2, 50, 11719 } }, source = "forever" },
    { "Curse of Weakness", { { 1, 4, 702 }, { 2, 12, 1108 }, { 3, 22, 6205 }, { 4, 32, 7646 }, { 5, 42, 11707 }, { 6, 52, 11708 } }, source = "forever" },
    { "Curse of the Elements", { { 1, 20, 440892 }, { 2, 30, 1311676 }, { 3, 40, 1311677 }, { 4, 50, 1311680 } }, source = "forever" },
    { "Death Coil", { { 1, 42, 6789 }, { 2, 50, 17925 }, { 3, 58, 17926 } }, source = "forever" },
    { "Demon Armor", { { 1, 20, 706 }, { 2, 30, 1086 }, { 3, 40, 11733 }, { 4, 50, 11734 }, { 5, 60, 11735 } }, source = "forever" },
    { "Demon Skin", { { 2, 10, 696 } }, source = "forever" }, -- rank 1 is known from the start
    { "Detect Invisibility", { { 1, 26, 132 }, { 2, 38, 2970 }, { 3, 50, 11743 } }, source = "forever" },
    { "Drain Life", { { 1, 14, 689 }, { 2, 22, 699 }, { 3, 30, 709 }, { 4, 38, 7651 }, { 5, 46, 11699 }, { 6, 54, 11700 } }, source = "forever" },
    { "Drain Mana", { { 1, 24, 5138 }, { 2, 34, 6226 }, { 3, 44, 11703 }, { 4, 54, 11704 } }, source = "forever" },
    { "Drain Soul", { { 1, 10, 1120 }, { 2, 24, 8288 }, { 3, 38, 8289 }, { 4, 52, 11675 } }, source = "forever" },
    { "Eye of Kilrogg", { { 1, 22, 126 } }, source = "forever" },
    { "Fear", { { 1, 8, 5782 }, { 2, 32, 6213 }, { 3, 56, 6215 } }, source = "forever" },
    { "Health Funnel", { { 1, 12, 755 }, { 2, 20, 3698 }, { 3, 28, 3699 }, { 4, 36, 3700 }, { 5, 44, 11693 }, { 6, 52, 11694 }, { 7, 60, 11695 } }, source = "forever" },
    { "Hellfire", { { 1, 30, 1949 }, { 2, 42, 11683 }, { 3, 54, 11684 } }, source = "forever" },
    { "Howl of Terror", { { 1, 40, 5484 }, { 2, 54, 17928 } }, source = "forever" },
    { "Immolate", { { 1, 1, 348 }, { 2, 10, 707 }, { 3, 20, 1094 }, { 4, 30, 2941 }, { 5, 40, 11665 }, { 6, 50, 11667 }, { 7, 60, 11668 } }, source = "forever" },
    { "Incinerate", { { 2, 50, 1293812 }, { 3, 60, 1293813 } }, talent = true, source = "forever" },
    { "Life Tap", { { 1, 6, 1454 }, { 2, 16, 1455 }, { 3, 26, 1456 }, { 4, 36, 11687 }, { 5, 46, 11688 }, { 6, 56, 11689 } }, source = "forever" },
    { "Rain of Fire", { { 1, 20, 5740 }, { 2, 34, 6219 }, { 3, 46, 11677 }, { 4, 58, 11678 } }, source = "forever" },
    { "Ritual of Summoning", { { 1, 20, 698 } }, source = "forever" },
    { "Searing Pain", { { 1, 18, 5676 }, { 2, 26, 17919 }, { 3, 34, 17920 }, { 4, 42, 17921 }, { 5, 50, 17922 }, { 6, 58, 17923 } }, source = "forever" },
    { "Sense Demons", { { 1, 24, 5500 } }, source = "forever" },
    { "Shadow Bolt", { { 2, 6, 695 }, { 3, 12, 705 }, { 4, 20, 1088 }, { 5, 28, 1106 }, { 6, 36, 7641 }, { 7, 44, 11659 }, { 8, 52, 11660 }, { 9, 60, 11661 } }, source = "forever" }, -- rank 1 is known from the start
    { "Shadow Ward", { { 1, 32, 6229 }, { 2, 42, 11739 }, { 3, 52, 11740 } }, source = "forever" },
    { "Shadowburn", { { 2, 24, 18867 }, { 3, 32, 18868 }, { 4, 40, 18869 }, { 5, 48, 18870 }, { 6, 56, 18871 } }, talent = true, source = "forever" },
    { "Siphon Life", { { 2, 38, 18879 }, { 3, 48, 18880 }, { 4, 58, 18881 } }, talent = true, source = "forever" },
    { "Soul Fire", { { 1, 48, 6353 }, { 2, 56, 17924 } }, source = "forever" },
    { "Subjugate Demon", { { 1, 30, 1098 }, { 2, 44, 11725 }, { 3, 58, 11726 } }, source = "forever" },
    { "Unending Breath", { { 1, 16, 5697 } }, source = "forever" },
  },
  DRUID = {
    { "Abolish Poison", { { 1, 26, 2893 } }, source = "forever" },
    { "Barkskin", { { 1, 44, 22812 } }, source = "forever" },
    { "Bash", { { 1, 14, 5211 }, { 2, 30, 6798 }, { 3, 46, 8983 } }, source = "forever" },
    { "Cat Form", { { 1, 20, 768 } }, source = "forever" },
    { "Challenging Roar", { { 1, 28, 5209 } }, source = "forever" },
    { "Claw", { { 1, 20, 1082 }, { 2, 28, 3029 }, { 3, 38, 5201 }, { 4, 48, 9849 }, { 5, 58, 9850 } }, source = "forever" },
    { "Cower", { { 1, 28, 8998 }, { 2, 40, 9000 }, { 3, 52, 9892 } }, source = "forever" },
    { "Dash", { { 1, 26, 1850 }, { 2, 46, 9821 } }, source = "forever" },
    { "Demoralizing Roar", { { 1, 10, 99 }, { 2, 20, 1735 }, { 3, 32, 9490 }, { 4, 42, 9747 }, { 5, 52, 9898 } }, source = "forever" },
    { "Dire Bear Form", { { 1, 40, 9634 } }, source = "forever" },
    { "Enrage", { { 1, 12, 5229 } }, source = "forever" },
    { "Entangling Roots", { { 1, 8, 339 }, { 2, 18, 1062 }, { 3, 28, 5195 }, { 4, 38, 5196 }, { 5, 48, 9852 }, { 6, 58, 9853 } }, source = "forever" },
    { "Faerie Fire", { { 1, 18, 770 }, { 2, 30, 778 }, { 3, 42, 9749 }, { 4, 54, 9907 } }, source = "forever" },
    { "Feline Grace", { { 1, 40, 20719 } }, source = "forever" },
    { "Ferocious Bite", { { 1, 24, 1328618 }, { 2, 32, 22568 }, { 3, 40, 22827 }, { 4, 48, 22828 }, { 5, 56, 22829 } }, source = "forever" },
    { "Frenzied Regeneration", { { 1, 36, 22842 } }, source = "forever" },
    { "Healing Touch", { { 2, 8, 5186 }, { 3, 14, 5187 }, { 4, 20, 5188 }, { 5, 26, 5189 }, { 6, 32, 6778 }, { 7, 38, 8903 }, { 8, 44, 9758 }, { 9, 50, 9888 }, { 10, 56, 9889 } }, source = "forever" }, -- rank 1 is known from the start
    { "Hibernate", { { 1, 18, 2637 }, { 2, 38, 18657 }, { 3, 58, 18658 } }, source = "forever" },
    { "Hurricane", { { 1, 40, 16914 }, { 2, 50, 17401 }, { 3, 60, 17402 } }, source = "forever" },
    { "Innervate", { { 1, 40, 29166 } }, source = "forever" },
    { "Insect Swarm", { { 2, 30, 24974 }, { 3, 40, 24975 }, { 4, 50, 24976 }, { 5, 60, 24977 } }, talent = true, source = "forever" },
    { "Lacerate", { { 2, 34, 1328616 }, { 3, 42, 414644 }, { 4, 50, 1235826 }, { 5, 58, 1235827 } }, talent = true, source = "forever" },
    { "Mark of the Wild", { { 1, 1, 1126 }, { 2, 10, 5232 }, { 3, 20, 6756 }, { 4, 30, 5234 }, { 5, 40, 8907 }, { 6, 50, 9884 }, { 7, 60, 9885 } }, source = "forever" },
    { "Maul", { { 2, 18, 6808 }, { 3, 26, 6809 }, { 4, 34, 8972 }, { 5, 42, 9745 }, { 6, 50, 9880 }, { 7, 58, 9881 } }, source = "forever" }, -- rank 1 (6807, level 10) is in Forever but not sold by trainers on Wowhead (and not a talent)
    { "Moonfire", { { 1, 4, 8921 }, { 2, 10, 8924 }, { 3, 16, 8925 }, { 4, 22, 8926 }, { 5, 28, 8927 }, { 6, 34, 8928 }, { 7, 40, 8929 }, { 8, 46, 9833 }, { 9, 52, 9834 }, { 10, 58, 9835 } }, source = "forever" },
    { "Nature's Grasp", { { 1, 10, 16689 }, { 2, 18, 16810 }, { 3, 28, 16811 }, { 4, 38, 16812 }, { 5, 48, 16813 }, { 6, 58, 17329 } }, source = "forever" },
    { "Omen of Clarity", { { 1, 20, 16864 } }, source = "forever" },
    { "Poised", { { 1, 32, 1328829 } }, source = "forever" },
    { "Pounce", { { 1, 36, 9005 }, { 2, 46, 9823 }, { 3, 56, 9827 } }, source = "forever" },
    { "Primal Bite", { { 2, 50, 1238069 }, { 3, 60, 1238070 } }, talent = true, source = "forever" },
    { "Prowl", { { 1, 20, 5215 }, { 2, 40, 6783 }, { 3, 60, 9913 } }, source = "forever" },
    { "Rake", { { 1, 24, 1822 }, { 2, 34, 1823 }, { 3, 44, 1824 }, { 4, 54, 9904 } }, source = "forever" },
    { "Ravage", { { 1, 32, 6785 }, { 2, 42, 6787 }, { 3, 50, 9866 }, { 4, 58, 9867 } }, source = "forever" },
    { "Rebirth", { { 1, 20, 20484 }, { 2, 30, 20739 }, { 3, 40, 20742 }, { 4, 50, 20747 }, { 5, 60, 20748 } }, source = "forever" },
    { "Regrowth", { { 1, 12, 8936 }, { 2, 18, 8938 }, { 3, 24, 8939 }, { 4, 30, 8940 }, { 5, 36, 8941 }, { 6, 42, 9750 }, { 7, 48, 9856 }, { 8, 54, 9857 }, { 9, 60, 9858 } }, source = "forever" },
    { "Rejuvenation", { { 1, 4, 774 }, { 2, 10, 1058 }, { 3, 16, 1430 }, { 4, 22, 2090 }, { 5, 28, 2091 }, { 6, 34, 3627 }, { 7, 40, 8910 }, { 8, 46, 9839 }, { 9, 52, 9840 }, { 10, 58, 9841 } }, source = "forever" },
    { "Remove Curse", { { 1, 24, 2782 } }, source = "forever" },
    { "Revive", { { 1, 12, 437138 }, { 2, 24, 1237948 }, { 3, 36, 1237949 }, { 4, 48, 1237950 }, { 5, 60, 1237951 } }, source = "forever" },
    { "Rip", { { 1, 20, 1079 }, { 2, 28, 9492 }, { 3, 36, 9493 }, { 4, 44, 9752 }, { 5, 52, 9894 }, { 6, 60, 9896 } }, source = "forever" },
    { "Shred", { { 1, 20, 5221 }, { 2, 30, 6800 }, { 3, 38, 8992 }, { 4, 46, 9829 }, { 5, 54, 9830 } }, source = "forever" },
    { "Soothe Animal", { { 1, 22, 2908 }, { 2, 38, 8955 }, { 3, 54, 9901 } }, source = "forever" },
    { "Starfire", { { 1, 20, 2912 }, { 2, 26, 8949 }, { 3, 34, 8950 }, { 4, 42, 8951 }, { 5, 50, 9875 }, { 6, 58, 9876 } }, source = "forever" },
    { "Swipe", { { 1, 16, 779 }, { 2, 24, 780 }, { 3, 34, 769 }, { 4, 44, 9754 }, { 5, 54, 9908 } }, source = "forever" },
    { "Thorns", { { 1, 6, 467 }, { 2, 14, 782 }, { 3, 24, 1075 }, { 4, 34, 8914 }, { 5, 44, 9756 }, { 6, 54, 9910 } }, source = "forever" },
    { "Track Humanoids", { { 1, 32, 5225 } }, source = "forever" },
    { "Tranquility", { { 1, 30, 740 }, { 2, 40, 8918 }, { 3, 50, 9862 }, { 4, 60, 9863 } }, source = "forever" },
    { "Travel Form", { { 1, 30, 783 } }, source = "forever" },
    { "Wild Growth", { { 2, 50, 1238214 }, { 3, 60, 1238215 } }, talent = true, source = "forever" },
    { "Wrath", { { 2, 6, 5177 }, { 3, 14, 5178 }, { 4, 22, 5179 }, { 5, 30, 5180 }, { 6, 38, 6780 }, { 7, 46, 8905 }, { 8, 54, 9912 } }, source = "forever" }, -- rank 1 is known from the start
  },
}
