-- Gear: item scoring with class/role stat weights, upgrade checks and a
-- snapshot of what is equipped.
local _, ns = ...
local C, D, E = ns.C, ns.Data, ns.Effects
local G = {}
ns.Gear = G

----------------------------------------------------------------------
-- Spec and role. Roles are Tank, Healer or DPS; the spec (Shadow, Fire,
-- Feral (Bear)...) decides which stat weights apply.
----------------------------------------------------------------------
local function myClass() return ns.char and ns.char.class or select(2, UnitClass("player")) end
-- How much a point of wand DPS is worth to classes that wand while leveling.
local WAND = { PRIEST = 0.6, MAGE = 0.6, WARLOCK = 0.6 }
local function firstWord(s) return s and s:lower():match("^(%a+)") end

local function matchSpec(specs, name)
    local w = firstWord(name)
    if not w then return end
    for _, s in ipairs(specs) do
        if firstWord(s.name) == w then return s end
    end
end

local specCache, specCacheTime

-- Talent name (lowercase) -> spec tree index (1-3), read from the game's own
-- WoW: Forever talent trees, plus Data.lua ForeverTalentTree for talents the
-- game didn't report. Cached once the game has reported its trees.
local talentMapCache
function ns:TalentTreeMap()
    if talentMapCache then return talentMapCache end
    local class = myClass()
    local specs = D.Specs[class] or {}
    local map = {}
    local talents = C.GetTalentTrees()
    for i, tree in ipairs(talents and talents.trees or {}) do
        local s = matchSpec(specs, tree.name)
        local idx = (s and s.tree) or (#talents.trees == 3 and i) or nil
        if idx then
            for _, t in ipairs(tree.talents) do map[t.name:lower()] = idx end
        end
    end
    for name, idx in pairs(D.ForeverTalentTree[class] or {}) do
        if not map[name] then map[name] = idx end
    end
    if talents then talentMapCache = map end
    return map
end

local function specForTree(specs, tree)
    for _, sp in ipairs(specs) do if sp.tree == tree then return sp end end
end

-- Spell names in your spellbook (talents that give abilities show up here).
local function spellbookNames()
    local names = {}
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemName then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line then
                for j = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local n = C_SpellBook.GetSpellBookItemName(j, bank)
                    if n then names[#names + 1] = n end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo then
        local getName = GetSpellBookItemName or GetSpellName
        for i = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(i)
            for j = offset + 1, offset + num do
                local n = getName and getName(j, BOOKTYPE_SPELL or "spell")
                if n then names[#names + 1] = n end
            end
        end
    end
    return names
end

G.SpellbookNames = spellbookNames

-- Which spellbook tab each spell is on: { [name] = "Retribution" }. A class's
-- spells sit on its talent trees' tabs, so this says which tree a spell is.
local tabsCache, generalTab
-- The spellbook's first tab (General: not a talent tree), by position so it
-- works in any language.
function G.SpellbookGeneralTab() G.SpellbookTabs() return generalTab end
function G.SpellbookTabs()
    if tabsCache then return tabsCache end
    local tabs = {}
    generalTab = nil
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemName then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo and C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line and line.name then
                if i == 1 then generalTab = line.name end
                for j = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local n = C_SpellBook.GetSpellBookItemName(j, bank)
                    if n then tabs[n] = line.name end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo then
        local getName = GetSpellBookItemName or GetSpellName
        for i = 1, GetNumSpellTabs() do
            local tabName, _, offset, num = GetSpellTabInfo(i)
            if i == 1 then generalTab = tabName end
            for j = offset + 1, offset + num do
                local n = getName and getName(j, BOOKTYPE_SPELL or "spell")
                if n and tabName then tabs[n] = tabName end
            end
        end
    end
    tabsCache = tabs
    return tabs
end
ns:Listen("SPELLBOOK_CHANGED", function() tabsCache = nil end)
ns:On("LEARNED_SPELL_IN_TAB", function() tabsCache = nil end)

-- What's in your spellbook right now: the highest rank of each spell
-- ("Rank 3" under its name) and every spell ID. Lets training advice skip
-- what you already have without a trainer visit.
function G.SpellbookRanks()
    local ranks, ids, sawRanks = {}, {}, false
    local function add(name, sub, id)
        if not name then return end
        local r = tonumber(sub and tostring(sub):match("(%d+)"))
        if r then sawRanks = true end
        r = r or 1
        if not ranks[name] or r > ranks[name] then ranks[name] = r end
        if id then ids[id] = true end
    end
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemName then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
            if line then
                for j = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local n, sub = C_SpellBook.GetSpellBookItemName(j, bank)
                    local info = C_SpellBook.GetSpellBookItemInfo and C_SpellBook.GetSpellBookItemInfo(j, bank)
                    add(n, sub, info and (info.spellID or info.actionID))
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo then
        local getName = GetSpellBookItemName or GetSpellName
        for i = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(i)
            for j = offset + 1, offset + num do
                local n, sub = getName(j, BOOKTYPE_SPELL or "spell")
                -- (spellType, spellID: an "X and X()" would keep only the first.)
                local id = GetSpellBookItemInfo and select(2, GetSpellBookItemInfo(j, BOOKTYPE_SPELL or "spell"))
                add(n, sub, id)
            end
        end
    end
    -- sawRanks: the spellbook shows "Rank N" (some clients don't; then only
    -- spell IDs can tell which rank you have).
    return ranks, ids, sawRanks
end

-- Returns spec, explanation of how it was found, and whether it's a guess.
local function detectSpec()
    local class = myClass()
    local specs = D.Specs[class]
    if not specs then return { name = "Unknown", role = "DPS", w = "dps" }, "unknown class", true end
    local lookup = ns:TalentTreeMap()
    local treeNames = {}
    for _, sp in ipairs(specs) do treeNames[sp.tree] = treeNames[sp.tree] or sp.name end

    -- 1. Talents you've taken, matched to their tree in Forever's own talent trees.
    local talents = C.GetTalentTrees()
    if talents then
        local votes, total = { 0, 0, 0 }, 0
        for _, tree in ipairs(talents.trees) do
            for _, t in ipairs(tree.talents) do
                local idx = t.rank > 0 and lookup[t.name:lower()]
                if idx then votes[idx] = votes[idx] + t.rank total = total + t.rank end
            end
        end
        if total > 0 then
            local best = 1
            for i = 2, 3 do if votes[i] > votes[best] then best = i end end
            return specForTree(specs, best), string.format("from your talents (%d of %d points in %s)",
                votes[best], total, treeNames[best] or "?"), false
        end
        -- 2. Talents with points, but names we don't know: use the tree they're in.
        local bestTree, bestIdx, bestPts = nil, nil, 0
        for i, tree in ipairs(talents.trees) do
            if tree.points > bestPts then bestTree, bestIdx, bestPts = tree, i, tree.points end
        end
        if bestTree then
            local s = matchSpec(specs, bestTree.name)
            if s then return s, "from your talent tree (" .. bestPts .. " points in " .. bestTree.name .. ")", false end
            if #talents.trees == 3 then return specForTree(specs, bestIdx), "from your talent tree layout", false end
        end
    end

    -- 3. Talent abilities in your spellbook (Inner Focus, Power Infusion...).
    local ok, names = pcall(spellbookNames)
    if ok then
        local votes, total = { 0, 0, 0 }, 0
        for _, n in ipairs(names) do
            local idx = lookup[n:lower()]
            if idx then votes[idx] = votes[idx] + 1 total = total + 1 end
        end
        if total > 0 then
            local best = 1
            for i = 2, 3 do if votes[i] > votes[best] then best = i end end
            return specForTree(specs, best), "from talent abilities in your spellbook", false
        end
    end

    -- 4. The game's specialization, if it has one.
    local specName = C.GetSpecialization()
    local s = matchSpec(specs, specName)
    if s then return s, "from your specialization", false end

    -- 5. Nothing found: assume the recommended leveling spec, and say so.
    local build = D.LevelingBuilds[class]
    return (build and specForTree(specs, build.tree)) or specs[1],
        "guessed: no talent points could be read. Pick your spec on the Gear page", true
end

-- The spec everything was worked out for, as a key: its name and role (and
-- whether it's a guess, which the pages show). SPEC_CHANGED fires only when
-- this key changes: a talent point in the same tree, or picking the spec you
-- already have, doesn't.
local specKey
local function keyOf(s, guess)
    return tostring(s and s.name) .. "|" .. tostring(s and s.role) .. "|" .. tostring(s and s.w) .. (guess and "?" or "")
end

-- Returns spec, chosen-by-hand flag, how it was detected, guessed flag.
local specHow, specGuess
function ns:GetSpec()
    local specs = D.Specs[myClass()] or {}
    local override = ns.char and ns.char.specOverride
    if override then
        for _, s in ipairs(specs) do
            if s.name == override then
                if not specKey then specKey = keyOf(s, false) end
                return s, true, "chosen by you", false
            end
        end
    end
    if not specCache then
        specCache, specHow, specGuess = detectSpec()
        ns.lastSpecName = specCache.name
        specCacheTime = GetTime()
        -- Detected differently than before: tell everyone, a moment later
        -- (this can be in the middle of working something out).
        local key = keyOf(specCache, specGuess)
        if not specKey then specKey = key
        elseif key ~= specKey then ns:Debounce("spec-check", 0.1, function() ns:CheckSpec() end) end
    end
    return specCache, false, specHow, specGuess
end
function ns:InvalidateSpec() specCache = nil end

-- Looks at the spec now and fires SPEC_CHANGED if its key changed. Called
-- after talent changes, a spec picked by hand (Gear page, /ca role), and
-- when detection notices a change.
function ns:CheckSpec()
    if not ns.char then return end
    local s, _, _, guess = ns:GetSpec()
    local key = keyOf(s, guess)
    if key == specKey then return end
    local had = specKey ~= nil
    specKey = key
    if had then ns:Fire("SPEC_CHANGED") end
end

-- Internal stat-weight key for the current spec.
function ns:GetRole() return (ns:GetSpec()).w end
function ns:SpecLabel()
    local s, _, _, guess = ns:GetSpec()
    return s.name .. " (" .. s.role .. ")" .. (guess and "?" or "")
end

-- arg: "tank", "healer", "dps", a spec name ("fire", "bear"), or "auto".
function ns:SetSpec(arg)
    arg = (arg or ""):lower()
    local specs = D.Specs[myClass()] or {}
    if arg == "" or arg == "auto" then ns.char.specOverride = nil ns:CheckSpec() return true end
    local want = ({ tank = "Tank", healer = "Healer", heal = "Healer", dps = "DPS" })[arg]
    local pick
    if want then
        ns.char.specOverride = nil
        local auto = ns:GetSpec()
        if auto.role == want then pick = auto end
        if not pick then
            local build = D.LevelingBuilds[myClass()]
            for _, s in ipairs(specs) do
                if s.role == want and (not pick or (build and s.tree == build.tree)) then pick = s end
            end
        end
    else
        for _, s in ipairs(specs) do
            if s.name:lower():find(arg, 1, true) then pick = s break end
        end
    end
    if not pick then ns:CheckSpec() return false end   -- (a role pick may have cleared it)
    ns.char.specOverride = pick.name
    ns:CheckSpec()
    return true
end

-- Talents (or the spellbook) changed: detect the spec again, and say so
-- only if it's a different spec.
local function checkSpecSoon() ns:Debounce("spec-check", 0.5, function() ns:CheckSpec() end) end
for _, ev in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED",
                      "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED",
                      "PLAYER_ENTERING_WORLD" }) do
    ns:On(ev, function() ns:InvalidateSpec() checkSpecSoon() end)
end
-- (The spellbook changing for real, not a stance or form: see SPELLBOOK_CHANGED below.)
ns:Listen("SPELLBOOK_CHANGED", function() ns:InvalidateSpec() checkSpecSoon() end)

function G.Weights()
    local class = myClass()
    local role = ns:GetRole()
    local byClass = D.Weights[class]
    return (byClass and byClass[role]) or D.Weights.GENERIC[role] or D.Weights.GENERIC.dps, role
end

----------------------------------------------------------------------
-- Stats
----------------------------------------------------------------------
local STAT_KEYS = {
    ITEM_MOD_STRENGTH_SHORT = "str", ITEM_MOD_AGILITY_SHORT = "agi", ITEM_MOD_STAMINA_SHORT = "sta",
    ITEM_MOD_INTELLECT_SHORT = "int", ITEM_MOD_SPIRIT_SHORT = "spi",
    ITEM_MOD_ATTACK_POWER_SHORT = "ap", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap",
    ITEM_MOD_SPELL_POWER_SHORT = "both", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "heal",
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sp",
    ITEM_MOD_CRIT_RATING_SHORT = "critRating", ITEM_MOD_HIT_RATING_SHORT = "hitRating",
    ITEM_MOD_HASTE_RATING_SHORT = "haste", ITEM_MOD_MASTERY_RATING_SHORT = "mastery",
    ITEM_MOD_VERSATILITY = "vers", RESISTANCE0_NAME = "armor",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "def", ITEM_MOD_DODGE_RATING_SHORT = "dodgeRating",
    ITEM_MOD_PARRY_RATING_SHORT = "parryRating", ITEM_MOD_BLOCK_RATING_SHORT = "blockRating",
    ITEM_MOD_MANA_REGENERATION_SHORT = "mp5", ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
    ITEM_MOD_EXPERTISE_RATING_SHORT = "expertiseRating",
}
-- Classic-style "Equip:" effects that are not reported as item stats.
-- Forever words them with capitals and decimals ("Increases your chance to
-- Dodge an attack by 1.5%"). A zone bonus after the base ("Restores an
-- additional 6 Mana per 5 sec in Forest...") isn't counted: the first number wins.
local TEXT_PATTERNS = {
    { "[Cc]ritical [Ss]trike with [Ss]pells by ([%d%.]+)%%", "crit" },
    { "[Cc]ritical [Ss]trike with [Mm]elee and [Rr]anged attacks by ([%d%.]+)%%", "crit" },
    { "chance to get a [Cc]ritical [Ss]trike by ([%d%.]+)%%", "crit" },
    { "chance to hit with [Ss]pells by ([%d%.]+)%%", "hit" },
    { "chance to hit by ([%d%.]+)%%", "hit" },
    { "[Ee]xpertise by ([%d%.]+)%%", "expertise" },
    { "chance to be [Dd]odged or [Pp]arried by ([%d%.]+)%%", "expertise" },
    { "^Equip: %+(%d+) [Rr]anged Attack Power", "rap" },
    { "^Equip: %+(%d+) Attack Power", "ap" },
    { "[Rr]estores (%d+) [Mm]ana per 5 sec", "mp5" },
    { "Increased Defense %+(%d+)", "def" },
    { "chance to [Dd]odge an attack by ([%d%.]+)%%", "dodge" },
    { "chance to [Pp]arry an attack by ([%d%.]+)%%", "parry" },
    { "chance to [Bb]lock attacks with a shield by ([%d%.]+)%%", "block" },
}
-- Spell bonuses, read the way WoW's own item comparison counts them: healing
-- and spell damage separately, and "damage and healing" toward both.
local SPELL_PATTERNS = {
    { "healing done by up to (%d+) and damage done by up to (%d+)", "heal", "sp" },
    { "damage and healing done by magical spells and effects by up to (%d+)", "both" },
    { "healing done by spells and effects by up to (%d+)", "heal" },
    { "healing done by magical spells and effects by up to (%d+)", "heal" },
    { "damage done by magical spells and effects by up to (%d+)", "sp" },
}
local function spellBonus(line, into)
    for _, p in ipairs(SPELL_PATTERNS) do
        local a, b = line:match(p[1])
        if a then
            a = tonumber(a)
            if p[2] == "both" then
                into.heal = (into.heal or 0) + a
                into.sp = (into.sp or 0) + a
            else
                into[p[2]] = (into[p[2]] or 0) + a
                if b and p[3] then into[p[3]] = (into[p[3]] or 0) + tonumber(b) end
            end
            return true
        end
    end
end

-- Special effects the score can't value (a proc that isn't damage or a
-- stat, an on-use without a stat, ...). Effects.lua values the ones it
-- understands; for the rest, the item is flagged
-- "compare it yourself" instead of its effect silently counting as zero.
-- Plain stat lines ("Improves critical strike rating by 14") are already in
-- the item's stats, so only these words mark a special effect.
local EFFECT_WORDS = { "chance", "when fighting", "attack speed", "extra attack", "health every",
    "Skill", "Swords", "Axes", "Maces", "Daggers", "Staves", "Polearms", "Bows", "Guns",
    "[Rr]esistance", "speed by", "Holy", "Fire", "Frost", "Shadow", "Nature", "Arcane", "Undead",
    "Demons", "Beasts", "Dragonkin", "[Ss]ummon", "[Ss]tun", "[Ss]low" }
-- (Item caches here are kept by item, not by the full link, which carries
-- your level and spec: see ns.ItemKey. Each holds up to ns.ITEM_CACHE items.)
local effectCache = ns.NewCache(ns.ITEM_CACHE)
local function specialEffect(line)
    if line:find("^Use:") then return true end
    if not (line:find("^Equip:") or line:find("^Chance on hit:")) then return false end
    -- Lines the score already reads ("chance to get a critical strike by 1%").
    for _, pat in ipairs(TEXT_PATTERNS) do
        if line:match(pat[1]) then return false end
    end
    for _, w in ipairs(EFFECT_WORDS) do
        if line:find(w) then return true end
    end
    return false
end
-- The first effect on this item the score doesn't count, shortened, or nil.
function G.EffectText(link)
    if not link then return end
    local k = ns.ItemKey(link)
    if effectCache:Get(k) == nil then G.Stats(link) end
    return effectCache:Get(k) or nil
end

-- Main stats as the tooltip words them ("+6 Spirit").
local PRIMARY = { Strength = "str", Agility = "agi", Stamina = "sta", Intellect = "int", Spirit = "spi" }

-- Ratings converted to percent with a rough level-60 conversion.
local RATING_PER_PCT = { critRating = { "crit", 14 }, hitRating = { "hit", 10 }, expertiseRating = { "expertise", 10 },
                         dodgeRating = { "dodge", 12 }, parryRating = { "parry", 20 }, blockRating = { "block", 5 } }

-- Returns stats and whether they're complete. Items whose data hasn't
-- loaded yet aren't cached, so they get re-read instead of keeping a
-- half-finished score (which made recommendations flicker).
local statCache = ns.NewCache(ns.ITEM_CACHE)
-- Items whose data is still loading are re-read at most every few seconds,
-- so a page full of them can't stall the game ("script ran too long").
local partialCache = ns.NewCache(500)
-- Items with a "Chance on hit:" effect the score couldn't value.
local openProcCache = ns.NewCache(ns.ITEM_CACHE)
-- Finished comparisons, by item link (see G.Compare). Everything a comparison
-- reads (your gear, spec, level, known weapon skills, item stats) empties it.
-- The generation number stops a comparison that was underway when it was
-- emptied from being kept.
local compareCache, compareGen = ns.NewCache(ns.ITEM_CACHE), 0
-- Upgrades for your other characters (G.AltUpgrade), by item: emptied with
-- the comparisons (item stats are read at your level and spec).
local altCache = ns.NewCache(200)
local function forgetComparisons(why)
    if ns.dev then ns.Trace("comparisons wiped", type(why) == "string" and why or "") end
    compareCache:Wipe()
    altCache:Wipe()
    compareGen = compareGen + 1
end

-- What Effects.lua needs to value an effect: your class and spec, and your
-- main hand (an extra attack is one more swing of it). Effect values depend
-- on these, so the caches start over when either changes.
local ctx, ctxSpec, ctxMH = {}, nil, nil
local function weaponSpeed(lines, dps)
    for _, l in ipairs(lines) do
        local lo, hi = l:match("^(%d+) %- (%d+) Damage")
        if lo then return (tonumber(lo) + tonumber(hi)) / 2 / dps end
    end
end
-- Checked only after your spec or gear changes (not on every item read:
-- research reads thousands), and the caches are only emptied when the spec
-- or main hand really changed.
local ctxDirty = true
ns:Listen("SPEC_CHANGED", function() ctxDirty = true end)
ns:Listen("GEAR_CHANGED", function() ctxDirty = true end)
-- (Item stats are kept by item, not by the link with your level in it; an
-- item that scales with level reads differently after a level-up.)
ns:Listen("LEVEL_CHANGED", function() statCache:Wipe() partialCache:Wipe() end)
ns:On("PLAYER_EQUIPMENT_CHANGED", function() ctxDirty = true end)
local ctxChecked = 0
local function effectContext()
    -- (Also every few seconds, for spec changes made in Settings.)
    local now = GetTime()
    if not ctxDirty and now - ctxChecked < 3 then return end
    ctxDirty, ctxChecked = false, now
    local spec = ns:GetSpec()
    local mh = GetInventoryItemLink("player", 16)
    local key = tostring(spec and spec.name) .. "|" .. tostring(spec and spec.w)
    -- The weapon by item, not by its link: the game sometimes hands back the
    -- same weapon's link without its name for a moment, and that wiped every
    -- item's stats twice.
    local mhKey = mh and ns.ItemKey(mh)
    if key == ctxSpec and mhKey == ctxMH then return end
    ctxSpec, ctxMH = key, mhKey
    if ns.dev then ns.Trace("item stats wiped", key, mh) end
    statCache:Wipe() partialCache:Wipe() effectCache:Wipe() openProcCache:Wipe()
    forgetComparisons("context")
    ctx.class, ctx.spec, ctx.role = myClass(), spec.name, spec.w
    ctx.mhDps, ctx.mhSpeed, ctx.mhSub = nil, nil, nil
    if mh then
        local _, _, _, _, _, _, _, _, _, _, _, classID, sub = C.GetItemInfo(mh)
        local dps = C.GetItemStats(mh).ITEM_MOD_DAMAGE_PER_SECOND_SHORT
        if classID == 2 and dps and dps > 0 then
            ctx.mhDps, ctx.mhSub = dps, sub
            ctx.mhSpeed = weaponSpeed((C.TooltipLines(mh)), dps)
        end
    end
end

function G.Stats(link)
    if not link then return {}, true end
    effectContext()
    local key = ns.ItemKey(link)
    local hit = statCache:Get(key)
    if hit then return hit, true end
    local p = partialCache:Get(key)
    if p and GetTime() - p.t < 5 then return p.out, false end
    local out = {}
    for k, v in pairs(C.GetItemStats(link)) do
        local key = STAT_KEYS[k]
        if key then out[key] = (out[key] or 0) + v end
    end
    -- A wand's damage is what a caster uses it for while leveling.
    local _, _, _, _, _, _, _, _, _, _, _, classID, subclassID = C.GetItemInfo(link)
    local lines, tipComplete = C.TooltipLines(link)
    ctx.itemID, ctx.classID, ctx.subclassID = C.ItemID(link), classID, subclassID
    ctx.selfDps = classID == 2 and subclassID ~= 19 and out.dps or nil
    ctx.selfSpeed = ctx.selfDps and weaponSpeed(lines, ctx.selfDps) or nil
    -- A Use: cooldown can be a line of its own ("(2 Min Cooldown)").
    ctx.cooldownLine = nil
    for _, line in ipairs(lines) do
        if line:byte(1) == 40 and line:find(" Cooldown)", 1, true) then ctx.cooldownLine = line end
    end
    if classID == 2 and subclassID == 19 and out.dps then out.wand, out.dps = out.dps, nil end
    for key, conv in pairs(RATING_PER_PCT) do
        if out[key] then out[conv[1]] = (out[conv[1]] or 0) + out[key] / conv[2]; out[key] = nil end
    end
    -- "Spell power" counts toward healing and spell damage alike.
    if out.both then
        out.heal = (out.heal or 0) + out.both
        out.sp = (out.sp or 0) + out.both
        out.both = nil
    end
    -- effectText: what special effects are worth (added on top); apText:
    -- always-on Attack Power bonuses only the tooltip words exactly.
    local fromText, spellText, primaryText, effectText, apText = {}, {}, {}, {}, nil
    local effect, openProc
    for _, line in ipairs(lines) do
        local value, handled, exact = E.Value(line, ctx)
        if handled then
            -- "Sends a shadowy bolt...", "+18 Attack Power against Beasts":
            -- valued by Effects.lua.
            for k, v in pairs(value) do
                local into = effectText
                if exact and (k == "sp" or k == "heal") then into = spellText
                elseif exact and k == "ap" then apText = apText or {} into = apText end
                into[k] = (into[k] or 0) + v
            end
        else
            if not effect and specialEffect(line) then
                effect = line:gsub("^Equip: ", ""):gsub("^Use: ", "Use: ")
                if #effect > 70 then effect = effect:sub(1, 67):gsub("%s+%S*$", "") .. "..." end
            end
            if line:find("^Chance on hit:") then openProc = true end
            -- Only lines with a number can hold a stat; set bonuses aren't the item's own.
            local pn, pw = line:match("^%+(%d+) (%a+)$")
            if line:find("^Use:") then
                -- On-use effects Effects.lua can't value (a heal, a stun) aren't stats.
            elseif pn and PRIMARY[pw] then
                primaryText[PRIMARY[pw]] = (primaryText[PRIMARY[pw]] or 0) + tonumber(pn)
            elseif line:find("%d") and not line:find("^%(%d") and not line:find("^Set:") and not spellBonus(line, spellText) then
                for _, pat in ipairs(TEXT_PATTERNS) do
                    local n = line:match(pat[1])
                    if n then fromText[pat[2]] = (fromText[pat[2]] or 0) + tonumber(n); break end
                end
            end
        end
    end
    for k, v in pairs(fromText) do
        if not out[k] then out[k] = v end
    end
    -- The tooltip's wording is exact; it wins over the item's stat list
    -- (which reads bonus-stat items like "of Spirit" a point high on Forever,
    -- and may count "+18 Attack Power against Beasts" as plain Attack Power).
    if next(spellText) then out.heal, out.sp = spellText.heal, spellText.sp end
    if apText then out.ap = (fromText.ap or 0) + apText.ap end
    for k, v in pairs(primaryText) do out[k] = v end
    -- Effects come on top ("Chance on hit: Increases Strength by 200").
    for k, v in pairs(effectText) do out[k] = (out[k] or 0) + v end
    openProcCache:Set(key, openProc or false)
    local complete = tipComplete and C.GetItemInfo(link) ~= nil
    if complete then statCache:Set(key, out) partialCache:Set(key, nil) effectCache:Set(key, effect or false)
    else partialCache:Set(key, { out = out, t = GetTime() }) end
    return out, complete
end

-- Returns score and whether the item data was complete.
-- class: whose wand use counts (default: yours; another character's for G.AltUpgrade).
function G.Score(link, weights, class)
    if not link then return 0, true end
    weights = weights or G.Weights()
    local stats, complete = G.Stats(link)
    local total = 0
    for stat, value in pairs(stats) do
        local w = weights[stat] or (stat == "wand" and WAND[class or myClass()])
        -- A damage effect counts like weapon damage for those who hit things,
        -- and like spell damage for casters (about 3 spell damage per point).
        if stat == "procdps" and not w then
            w = (weights.dps or 0) > 0 and weights.dps or (weights.sp or 0) * 3
        end
        total = total + value * (w or 0)
    end
    return total, complete
end

----------------------------------------------------------------------
-- Set bonuses
----------------------------------------------------------------------
local STAT_WORDS = { strength = "str", agility = "agi", stamina = "sta", intellect = "int", spirit = "spi",
    armor = "armor", ["attack power"] = "ap", ["ranged attack power"] = "rap", ["spell power"] = "sp",
    defense = "def", ["all stats"] = "all" }

-- Stats described in an effect line such as "Set: +8 Spirit." or
-- "Set: Increases healing done by spells and effects by up to 22."
function G.EffectStats(text)
    local out = {}
    spellBonus(text, out)
    for _, p in ipairs(TEXT_PATTERNS) do
        if p[1]:sub(1, 1) ~= "^" then
            local n = text:match(p[1])
            if n then out[p[2]] = (out[p[2]] or 0) + tonumber(n) end
        end
    end
    for n, word in text:gmatch("%+(%d+) ([%a ]+)") do
        local key = STAT_WORDS[word:lower():gsub("%s+$", "")]
        if key == "all" then
            for _, k in ipairs({ "str", "agi", "sta", "int", "spi" }) do out[k] = (out[k] or 0) + tonumber(n) end
        elseif key then
            out[key] = (out[key] or 0) + tonumber(n)
        end
    end
    return out
end

-- Set name, pieces equipped, total pieces and bonuses from an item's tooltip.
local setCache = ns.NewCache(500)
function G.SetInfo(link)
    if not link then return end
    local key = ns.ItemKey(link)
    local cached = setCache:Get(key)
    if cached ~= nil then return cached or nil end
    local lines, complete = C.TooltipLines(link)
    local info = { bonuses = {} }
    for _, l in ipairs(lines) do
        local n, have, total = l:match("^(.-) %((%d+)/(%d+)%)$")
        if n and not info.name then info.name, info.have, info.total = n, tonumber(have), tonumber(total) end
        local need, txt = l:match("^%((%d+)%) Set: (.+)$")
        if need then info.bonuses[#info.bonuses + 1] = { need = tonumber(need), text = txt } end
    end
    if not info.name then info = false end
    if complete then setCache:Set(key, info) end
    return info or nil
end

-- Value of a set bonus for your spec. Effects that aren't plain stats
-- (procs, cooldown changes) count as a quarter of an average equipped item.
function G.BonusValue(text, weights)
    local total = 0
    for stat, v in pairs(G.EffectStats(text)) do total = total + v * (weights[stat] or 0) end
    if total > 0 then return total, true end
    local sum, n = 0, 0
    for _, g in pairs(ns.char and ns.char.gear or {}) do sum, n = sum + (g.score or 0), n + 1 end
    return n > 0 and (sum / n) * 0.25 or 3, false
end

-- What you'd lose by unequipping the item in `slot`: value, set name, bonus text.
function G.SetLoss(slot, weights, replacementLink)
    local link = GetInventoryItemLink("player", slot)
    local info = G.SetInfo(link)
    if not info or not info.have then return 0 end
    local rep = replacementLink and G.SetInfo(replacementLink)
    if rep and rep.name == info.name then return 0 end  -- swapping within the same set
    local loss, lost = 0, {}
    for _, b in ipairs(info.bonuses) do
        if b.need == info.have then
            loss = loss + G.BonusValue(b.text, weights)
            lost[#lost + 1] = b.text
        end
    end
    return loss, info.name, info.have, table.concat(lost, "; ")
end

ns:On("PLAYER_EQUIPMENT_CHANGED", function() setCache:Wipe() end)

----------------------------------------------------------------------
-- Can the player use it?
----------------------------------------------------------------------
-- Armor and weapon skills come from the game first: the proficiency spells
-- your character knows. Data.lua's class lists only cover skills you haven't
-- learned yet (weapon masters, plate/mail at 40).
local PROF_ARMOR = { [1] = 9078, [2] = 9077, [3] = 8737, [4] = 750 }   -- cloth, leather, mail, plate
local PROF_WEAPON = { [0] = 196, [1] = 197, [2] = 264, [3] = 266, [4] = 198, [5] = 199, [6] = 200, [7] = 201,
                      [8] = 202, [10] = 227, [13] = 15590, [15] = 1180, [16] = 2567, [18] = 5011, [19] = 5009 }
local PROF_SHIELD = 9116
local function knows(spell)
    if not spell then return false end
    if IsPlayerSpell then return IsPlayerSpell(spell) end
    if IsSpellKnown then return IsSpellKnown(spell) end
    return false
end
G.KnowsProficiency = knows
-- Weapon skill names as the game shows them ("Two-Handed Axes"), by item subclass.
local weaponNames
function G.WeaponTypes()
    if not weaponNames then
        weaponNames = {}
        for sub in pairs(PROF_WEAPON) do
            local n = (C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(2, sub))
                or (GetItemSubClassInfo and GetItemSubClassInfo(2, sub))
            if n then weaponNames[sub] = n end
        end
    end
    return weaponNames
end
function G.KnowsWeapon(sub) return knows(PROF_WEAPON[sub]) end

-- Weapon masters: who teaches which weapon skill, where, from what level and
-- for how much. Recorded once at any weapon master (account-wide; the same
-- for everyone, so it never needs refreshing).
--   ns.db.weaponMasters[npc] = { zone, faction, x, y, skills = { [sub] = { cost, level } } }
function G.RecordWeaponSkill(npc, zone, name, cost, level)
    if not (npc and name) then return end
    local sub
    for s, n in pairs(G.WeaponTypes()) do if n == name then sub = s break end end
    if not sub then return end
    ns.db.weaponMasters = ns.db.weaponMasters or {}
    local m = ns.db.weaponMasters[npc]
    if not m then
        m = { zone = zone, faction = UnitFactionGroup("player"), skills = {} }
        local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
        if pos then m.map, m.x, m.y = map, math.floor(pos.x * 1000 + 0.5) / 10, math.floor(pos.y * 1000 + 0.5) / 10 end
        ns.db.weaponMasters[npc] = m
    end
    m.skills[sub] = { cost = cost or 0, level = level or 0 }
end
-- Where your faction can learn a weapon skill: { { npc, zone, x, y, cost, level } }.
-- Forever's weapon masters (Data.lua), with what you've seen in game winning.
function G.WeaponMastersFor(sub)
    local out, faction, seen = {}, UnitFactionGroup("player"), {}
    for npc, m in pairs(ns.db.weaponMasters or {}) do
        seen[npc] = true
        local sk = m.skills and m.skills[sub]
        if sk and (not m.faction or m.faction == faction) then
            out[#out + 1] = { npc = npc, zone = m.zone, x = m.x, y = m.y, cost = sk.cost, level = sk.level }
        end
    end
    for npc, m in pairs(D.WeaponMasterData or {}) do
        if not seen[npc] and (m.faction == faction or m.faction == "Both") then
            for _, skill in ipairs(m.teaches) do
                if D.WeaponSkillSub[skill] == sub then
                    local c = D.WeaponSkillCost[skill] or D.WeaponSkillCost.default
                    out[#out + 1] = { npc = npc, zone = m.city, x = m.x, y = m.y, cost = c.cost, level = c.level }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) < (b.cost or 0) end
        return a.npc < b.npc
    end)
    return out
end

-- Where to learn a weapon skill, as one line, plus the cost if known.
-- 1. A weapon master you've visited teaches it: "Sayoc in Orgrimmar (81, 19)".
-- 2. Otherwise the cities whose weapon masters you haven't asked yet (from
--    Forever's Questie data): "a weapon master in Thunder Bluff or Undercity".
function G.WeaponWhere(sub)
    local m = G.WeaponMastersFor(sub)[1]
    if m then
        return m.npc .. (m.zone and (" in " .. m.zone) or "") .. (m.x and string.format(" (%.0f, %.0f)", m.x, m.y) or ""), m.cost, m.level
    end
    local known = ns.db.weaponMasterList and ns.db.weaponMasterList[UnitFactionGroup("player")]
    local visited = ns.db.weaponMasters or {}
    local cities, order = {}, {}
    for _, w in ipairs(known and known.list or {}) do
        if not visited[w.name] then
            local city = (C_Map and C_Map.GetAreaInfo and w.area and C_Map.GetAreaInfo(w.area)) or "?"
            if not cities[city] then cities[city] = {} order[#order + 1] = city end
            table.insert(cities[city], w.name)
        end
    end
    if #order == 0 then return nil end
    table.sort(order)
    local parts = {}
    for _, city in ipairs(order) do parts[#parts + 1] = city .. " (" .. table.concat(cities[city], ", ") .. ")" end
    local lead = next(visited) and "a weapon master you haven't asked yet: " or "a weapon master: "
    return lead .. table.concat(parts, ", ")
end

-- A weapon your class can use but you haven't trained yet: its type name
-- ("Two-Handed Axes"), or nil. Weapon masters in capital cities teach them.
function G.NeedsWeaponTraining(link)
    local _, _, _, _, _, _, _, _, _, _, _, classID, subclassID = C.GetItemInfo(link)
    if classID ~= 2 or not PROF_WEAPON[subclassID] or knows(PROF_WEAPON[subclassID]) then return end
    local class = ns.char and ns.char.class or select(2, UnitClass("player"))
    if not (D.WeaponSkills[class] and D.WeaponSkills[class][subclassID]) then return end
    local name = (C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(2, subclassID))
        or (GetItemSubClassInfo and GetItemSubClassInfo(2, subclassID))
    return name or "this weapon type"
end

local function maxArmorType(class, level)
    local best = 1
    for sub, spell in pairs(PROF_ARMOR) do
        if sub > best and knows(spell) then best = sub end
    end
    for sub, lvl in pairs(D.ArmorBest[class] or {}) do
        if level >= lvl and sub > best then best = sub end
    end
    return best
end

-- The armor type you should be wearing now: the best one your character has
-- learned. Right after you learn a new type (plate at 40) the one below still
-- counts for 10 levels, while gear of the new type is scarce.
local ARMOR_FALLBACK = { [1] = 1, [2] = 1, [3] = 1, [4] = 1 }
local function armorNow(class, level)
    local best
    if knows(PROF_ARMOR[1]) then
        best = 1
        for sub, spell in pairs(PROF_ARMOR) do
            if sub > best and knows(spell) then best = sub end
        end
    else
        best = maxArmorType(class, level)
    end
    local got = (D.ArmorBest[class] or ARMOR_FALLBACK)[best]
    local floor = best
    if best > 1 and got and got > 1 and level < got + 10 then floor = best - 1 end
    return best, floor
end

local function armorName(sub)
    return (C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(4, sub))
        or (GetItemSubClassInfo and GetItemSubClassInfo(4, sub))
        or ({ "Cloth", "Leather", "Mail", "Plate" })[sub]
end

-- For armor below the type you should wear: its type name and yours, else nil.
function G.OffArmorType(link)
    local _, _, _, _, _, _, _, _, equipLoc, _, _, classID, subclassID = C.GetItemInfo(link)
    if classID ~= 4 or not subclassID or subclassID < 1 or subclassID > 4 or equipLoc == "INVTYPE_CLOAK" then return end
    local class = ns.char and ns.char.class or select(2, UnitClass("player"))
    local level = UnitLevel("player")
    if level < 10 then return end   -- early on, anything that fits is fine
    local best, floor = armorNow(class, level)
    if subclassID < floor then return armorName(subclassID), armorName(best) end
end

-- Returns usable (bool), reason (string or nil), levelRequired
function G.CanUse(link)
    local _, _, _, _, reqLevel, _, _, _, equipLoc, _, _, classID, subclassID = C.GetItemInfo(link)
    if not equipLoc or equipLoc == "" then return false, "not equippable" end
    local class = ns.char and ns.char.class or select(2, UnitClass("player"))
    local level = UnitLevel("player")
    if classID == 4 and subclassID and subclassID >= 1 and subclassID <= 4 and equipLoc ~= "INVTYPE_CLOAK" then
        if subclassID > maxArmorType(class, 999) then return false, "wrong armor type" end
    end
    if classID == 2 and not knows(PROF_WEAPON[subclassID]) then
        local learnable = D.WeaponSkills[class] and D.WeaponSkills[class][subclassID]
        if PROF_WEAPON[subclassID] and not learnable then
            return false, "your class can't use this weapon type"
        end
    end
    if equipLoc == "INVTYPE_SHIELD" and not knows(PROF_SHIELD)
        and not (class == "WARRIOR" or class == "PALADIN" or class == "SHAMAN") then
        return false, "your class can't use shields"
    end
    if reqLevel and reqLevel > level then return true, "requires level " .. reqLevel, reqLevel end
    return true
end

local function canDualWield()
    if CanDualWield then return CanDualWield() end
    local class = ns.char and ns.char.class
    local lvl = D.DualWield[class]
    return lvl and UnitLevel("player") >= lvl
end

----------------------------------------------------------------------
-- Compare against what is equipped
----------------------------------------------------------------------
local function equippedLink(slot) return GetInventoryItemLink("player", slot) end

-- True for items you can only equip one of ("Unique", "Unique-Equipped").
local uniqueCache = ns.NewCache(500)
function G.IsUnique(link)
    if not link then return false end
    local key = ns.ItemKey(link)
    local hit = uniqueCache:Get(key)
    if hit ~= nil then return hit end
    local lines, complete = C.TooltipLines(link)
    local unique = false
    for _, l in ipairs(lines) do
        if l == (ITEM_UNIQUE or "Unique") or l:find("^Unique%-Equipped") or l:find("^Unique %(") then unique = true break end
    end
    if complete then uniqueCache:Set(key, unique) end
    return unique
end

-- Returns { delta, pct, slot, current = link or nil, note } or nil when the
-- item isn't gear for this character.
-- Your average equipped slot's score (for sizing upgrades).
local avgCache, avgKey
ns:Listen("GEAR_CHANGED", function() avgCache = nil end)
local enchCache = {}   -- equipped link + spec -> { enchant loss, enchant text, has Use }
ns:Listen("GEAR_CHANGED", function() wipe(enchCache) end)
ns:Listen("SPEC_CHANGED", function() wipe(enchCache) end)
function G.AverageSlotScore()
    -- Armor slots only: a weapon's DPS weighs so much it would make every
    -- armor upgrade look small. Recomputed when your spec (weights) changes.
    local key = ns:SpecLabel()
    if avgCache and avgKey ~= key then avgCache = nil end
    if avgCache then return avgCache end
    local total, n = 0, 0
    local weights = G.Weights()
    for slot, g in pairs(ns.char and ns.char.gear or {}) do
        if slot ~= 16 and slot ~= 17 and slot ~= 18 and g.link then
            local sc = G.Score(g.link, weights)
            if sc and sc > 0 then total, n = total + sc, n + 1 end
        end
    end
    avgCache, avgKey = n > 0 and total / n or nil, key
    return avgCache
end

-- Does this item have a "Chance on hit:" effect the score can't value?
-- (A valued one, like a shadow bolt, is already in its score.)
-- Returns has, tooltipComplete.
local function hasProc(link)
    if not link then return false, true end
    local _, complete = G.Stats(link)
    return openProcCache:Get(ns.ItemKey(link)) == true, complete
end

-- A slot's name for an item: "Two-hand" for a two-handed weapon (it takes
-- the main hand and off hand), else the slot's own name.
function G.SlotLabel(slot, link)
    if slot == 16 and link and select(9, C.GetItemInfo(link)) == "INVTYPE_2HWEAPON" then return "Two-hand" end
    -- An item fits either ring or trinket slot: just "Ring" / "Trinket".
    if slot == 11 or slot == 12 then return "Ring" end
    if slot == 13 or slot == 14 then return "Trinket" end
    return D.SlotNames[slot]
end

-- How full the item caches are (for checking the addon).
function G.CacheCounts()
    return { stat = statCache:Count(), partial = partialCache:Count(), effect = effectCache:Count(), proc = openProcCache:Count(),
             compare = compareCache:Count(), unique = uniqueCache:Count(), set = setCache:Count(), info = C.InfoCache:Count() }
end

local compare
-- Is it an upgrade? Worked out once per item link, then kept until your
-- gear, spec, level or known weapon skills change. Unfinished answers (item
-- details still loading) aren't kept, so they're looked at again.
function G.Compare(link)
    if not link then return end
    local key = ns.ItemKey(link)
    local hit = compareCache:Get(key)
    if hit ~= nil then return hit or nil end
    local gen = compareGen
    local cmp = compare(link)
    -- (Only once the item's own details are in: before that it reads as
    -- "not equippable".)
    if gen == compareGen and not (cmp and cmp.partial) and C.GetItemInfo(link) then
        compareCache:Set(key, cmp or false)
    end
    return cmp
end
ns:Listen("GEAR_CHANGED", function() forgetComparisons("GEAR_CHANGED") end)
ns:Listen("SPEC_CHANGED", function() forgetComparisons("SPEC_CHANGED") end)
ns:Listen("LEVEL_CHANGED", function() forgetComparisons("LEVEL_CHANGED") end)
-- Right away when you swap an item (GEAR_CHANGED follows half a second later).
ns:On("PLAYER_EQUIPMENT_CHANGED", function() forgetComparisons("PLAYER_EQUIPMENT_CHANGED") end)
-- A weapon skill or armor proficiency learned changes what you can use.
ns:On("LEARNED_SPELL_IN_TAB", function() forgetComparisons("LEARNED_SPELL_IN_TAB") end)
ns:On("LEARNED_SPELL_IN_SKILL_LINE", function() forgetComparisons("LEARNED_SPELL_IN_SKILL_LINE") end)
ns:Listen("SPELLBOOK_CHANGED", function() forgetComparisons("SPELLBOOK_CHANGED") end)

-- SPELLS_CHANGED fires on every stance, form or stealth change. What it can
-- really change: which armor and weapon skills you know, and the spells in
-- your spellbook. They're kept as a fingerprint, and SPELLBOOK_CHANGED fires
-- only when it's different; the comparisons, class training and the bag
-- advice (which reads the comparisons) start over together then.
-- (Learning a new rank fires LEARNED_SPELL_IN_TAB, handled on its own.)
local PROF_LIST
local function spellFingerprint()
    if not PROF_LIST then
        PROF_LIST = { PROF_SHIELD }
        for _, sp in pairs(PROF_ARMOR) do PROF_LIST[#PROF_LIST + 1] = sp end
        for _, sp in pairs(PROF_WEAPON) do PROF_LIST[#PROF_LIST + 1] = sp end
        table.sort(PROF_LIST)
    end
    local parts = {}
    for i, sp in ipairs(PROF_LIST) do parts[i] = knows(sp) and "1" or "0" end
    -- The spellbook's shape: how many spells on each of its tabs.
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
        for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
            parts[#parts + 1] = line and tostring(line.numSpellBookItems) or "?"
        end
    elseif GetNumSpellTabs and GetSpellTabInfo then
        for i = 1, GetNumSpellTabs() do parts[#parts + 1] = tostring((select(4, GetSpellTabInfo(i)))) end
    end
    return table.concat(parts, ",")
end
G.SpellFingerprint = spellFingerprint
local lastSpellFP
ns:On("SPELLS_CHANGED", function()
    local ok, fp = pcall(spellFingerprint)
    if ok and fp == lastSpellFP then return end
    lastSpellFP = ok and fp or nil
    ns:Fire("SPELLBOOK_CHANGED")
end)

compare = function(link)
    local usable, reason = G.CanUse(link)
    if not usable then return { delta = 0, note = reason, unusable = true } end
    local equipLoc = select(9, C.GetItemInfo(link))
    local slots = D.EquipSlots[equipLoc]
    if not slots then return end
    local weights = G.Weights()
    local newScore, complete = G.Score(link, weights)
    local cur, slot, curLink

    if equipLoc == "INVTYPE_2HWEAPON" then
        cur = G.Score(equippedLink(16), weights) + G.Score(equippedLink(17), weights)
        slot, curLink = 16, equippedLink(16)
    else
        local mh = equippedLink(16)
        local mhIs2H = mh and select(9, C.GetItemInfo(mh)) == "INVTYPE_2HWEAPON"
        if mhIs2H and (equipLoc == "INVTYPE_WEAPONOFFHAND" or equipLoc == "INVTYPE_SHIELD" or equipLoc == "INVTYPE_HOLDABLE") then
            return { delta = 0, note = "you use a two-hander" }
        end
        -- Unique / Unique-Equipped: if you already wear one, the new copy can
        -- only replace that one (not your other ring or trinket).
        local forced
        if #slots > 1 and G.IsUnique(link) then
            local id = C.ItemID(link)
            for _, s in ipairs(slots) do
                local l = equippedLink(s)
                if l and C.ItemID(l) == id then forced = s end
            end
        end
        for _, s in ipairs(slots) do
            if (not forced or s == forced) and not (s == 17 and equipLoc == "INVTYPE_WEAPON" and not canDualWield()) then
                local l = equippedLink(s)
                local sc = G.Score(l, weights)
                if not l then sc = 0 end
                if cur == nil or sc < cur then cur, slot, curLink = sc, s, l end
            end
        end
    end
    if not slot then return end
    if curLink == link then return { delta = 0, slot = slot, current = curLink, note = "equipped" } end
    -- Losing a set bonus counts against the replacement.
    local loss, setName, setHave, lostText = G.SetLoss(slot, weights, link)
    if equipLoc == "INVTYPE_2HWEAPON" then
        local l2 = G.SetLoss(17, weights, link)
        loss = loss + l2
    end
    local delta = newScore - (cur or 0) - loss
    -- Replacing your item loses its enchant: count that against the new one.
    -- (Read once per equipped item and spec; research compares thousands of items.)
    local enchLoss, enchText, curUse, curProc = 0, nil, false, false
    local ek = curLink and (curLink .. "|" .. ns:SpecLabel())
    local ec = ek and enchCache[ek]
    if ec then
        enchLoss, enchText, curUse, curProc = ec[1], ec[2], ec[3], ec[4]
    elseif curLink then
        for _, line in ipairs((C.TooltipLines(curLink))) do
            local e = line:match("^Enchanted: (.+)$")
            if e then
                enchText = e
                local found = {}
                for w, n in e:gmatch("([%a ]+) %+(%d+)") do found[#found + 1] = { w, n } end
                for n, w in e:gmatch("%+(%d+) ([%a ]+)") do found[#found + 1] = { w, n } end
                for _, f in ipairs(found) do
                    local word = f[1]:gsub("^%s*and%s+", ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
                    local key = STAT_WORDS[word]
                    if key and key ~= "all" then enchLoss = enchLoss + tonumber(f[2]) * (weights[key] or 0) end
                end
            end
            if line:find("^Use:") then curUse = true end
        end
        curProc = (hasProc(curLink))
        enchCache[ek] = { enchLoss, enchText, curUse, curProc }
    end
    delta = delta - enchLoss
    local pct = (cur and cur > 0) and (delta / cur * 100) or nil
    -- How big, for Big / Good / Small: against the larger of your current
    -- item and your average slot, so a weak ring's small swap isn't "Big".
    local isWeapon = slot == 16 or slot == 17 or slot == 18
    local avg = not isWeapon and G.AverageSlotScore() or nil
    local base = math.max(cur or 0, avg or 0)
    local size = base > 0 and (delta / base * 100) or pct
    local note = reason
    -- Cloth or leather for a class that wears mail: fine to fill an empty
    -- slot, but never more than a small upgrade, and not worth hunting for.
    local offType, yourType = G.OffArmorType(link)
    -- Unless its effect is the point (a damage proc worth wearing it for).
    if offType and (G.Stats(link).procdps or 0) > 0 then offType = nil end
    -- An effect the score can't value, on either item: say so, and don't
    -- claim a size (it could be worth much more, or less).
    local effect, curEffect = G.EffectText(link), curLink and G.EffectText(curLink)
    if curUse and not effect then curEffect = nil end   -- (its Use note below says it)
    if effect or curEffect then
        local t = effect and ("its effect isn't counted (" .. effect .. "); compare it yourself")
            or "yours has an effect that isn't counted; compare it yourself"
        note = note and (note .. "; " .. t) or t
        pct, size = nil, nil
    end
    if offType and delta > 0 then
        local t = offType .. ": look for " .. yourType .. " instead"
        note = note and (note .. "; " .. t) or t
    end
    if enchLoss > 0 and enchText then
        local t = "you'd lose its enchant (" .. enchText .. ")"
        note = note and (note .. "; " .. t) or t
    end
    -- Your item's strength is a Use effect the score can't measure: don't
    -- claim a size for the gain.
    if curUse and (cur or 0) < 1 then
        pct, size = nil, nil
        local t = "yours has a Use effect; compare it yourself"
        note = note and (note .. "; " .. t) or t
    end
    -- Your weapon's chance-on-hit effect (one the score can't value) may be
    -- worth more than its stats show:
    -- for a spec that hits with its weapon, a new one without one only
    -- counts when it hits harder. (A two-hander also replaces your off-hand.)
    -- A two-hander replacing a main hand plus off-hand is a judgement call;
    -- against your two-hander it's a straight damage comparison.
    local pairOut = equipLoc == "INVTYPE_2HWEAPON" and equippedLink(17) ~= nil
    if pairOut and not curProc then
        local has, done = hasProc(equippedLink(17))
        curProc = has
        if not done then complete = false end
    end
    if curProc and isWeapon and delta > 0 then
        local newProc, done = hasProc(link)
        if not done then complete = false end
        if not newProc then
            local function dps(l) local s = G.Stats(l) return s.dps or s.wand or 0 end
            local t = "yours has a chance-on-hit effect; compare it yourself"
            if (weights.dps or 0) > 0 and not pairOut and dps(link) <= dps(curLink) then
                delta, pct, size = -1, nil, nil
            else
                pct, size = nil, nil
            end
            note = note and (note .. "; " .. t) or t
        end
    end
    if loss > 0 and setName then
        local breaks = string.format("breaks %s %d-piece bonus (-%.1f)", setName, setHave, loss)
        note = note and (note .. "; " .. breaks) or breaks
    end
    -- Your equipped item still loading (no name yet): don't compare against nothing.
    if curLink and (curLink:find("%[%]") or not C.GetItemInfo(curLink)) then
        complete = false
        C.RequestLoad(C.ItemID(curLink))
    else
        local _, curDone = G.Stats(curLink)
        if curLink and not curDone then complete = false end
    end
    -- An empty slot is sized against your average slot too.
    return { delta = delta, pct = pct, size = (base > 0) and size or nil, slot = slot, current = curLink, note = note, partial = not complete,
             setLoss = loss, setName = setName, lostBonus = lostText, offType = offType, effect = effect }
end

----------------------------------------------------------------------
-- Snapshot of equipped gear
----------------------------------------------------------------------
local lastGearSig
local lastDuraBucket, lastLevel
function G.Snapshot()
    local char = ns.char
    if not char then return end
    local weights, role = G.Weights()
    char.gear = {}
    -- What another character needs to judge an item for this one
    -- (G.AltUpgrade): role, armor types, weapon skills, shield, dual wield.
    char.role = role
    char.armorBest, char.armorFloor = armorNow(char.class or myClass(), UnitLevel("player"))
    char.weapons = {}
    for sub, spell in pairs(PROF_WEAPON) do if knows(spell) then char.weapons[sub] = true end end
    char.shield = knows(PROF_SHIELD) or nil
    char.dualWield = canDualWield() and true or nil
    local sum, n = 0, 0
    for _, slot in ipairs(D.SlotOrder) do
        local link = equippedLink(slot)
        if link and link:find("%[%]") then C_Timer.After(2, function() ns:Debounce("gear", 0.5, G.Snapshot) end) end
        if link then
            local ilvl = C.EffectiveILvl(link) or 0
            local cur, max = GetInventoryItemDurability(slot)
            char.gear[slot] = { link = link, ilvl = ilvl, score = G.Score(link, weights),
                                dura = (cur and max and max > 0) and (cur / max) or nil }
            sum, n = sum + ilvl, n + 1
        end
    end
    char.avgIlvl = n > 0 and (sum / n) or 0
    char.level = UnitLevel("player")
    -- Only tell the rest of the addon when what you wear (or your level) changed,
    -- not on every durability tick.
    local sig = { tostring(char.level) }
    for _, slot in ipairs(D.SlotOrder) do sig[#sig + 1] = char.gear[slot] and char.gear[slot].link or "" end
    sig = table.concat(sig, "|")
    if sig ~= lastGearSig then
        -- A new level: LEVEL_CHANGED for what depends only on your level (class
        -- training, quest colors), then GEAR_CHANGED as well, since every
        -- comparison depends on your level too (the signature includes it).
        if lastLevel and lastLevel ~= char.level then ns:Fire("LEVEL_CHANGED") end
        lastLevel = char.level
        lastGearSig = sig
        ns:Fire("GEAR_CHANGED")
    end
    -- Repairs and wear don't change any advice but the repair reminder:
    -- redraw (only) when the lowest durability crosses a quarter, or you repair.
    local low = 1
    for _, g in pairs(char.gear) do if g.dura and g.dura < low then low = g.dura end end
    local bucket = low < 0.25 and "low" or (low < 0.999 and "worn" or "full")
    if bucket ~= lastDuraBucket then
        lastDuraBucket = bucket
        if ns.RefreshUI then ns.RefreshUI("DURABILITY") end
    end
end

----------------------------------------------------------------------
-- Upgrades for your other characters
----------------------------------------------------------------------
-- Gear you can trade (not soulbound) that one of your other characters on
-- this realm and faction would wear: worth mailing rather than selling.
-- Judged against what they wore at their last login, with their role, armor
-- type and weapon skills (saved by G.Snapshot). A character who hasn't
-- logged in since then has none saved yet and isn't checked.
-- Only gear they can wear now or within ALT_AHEAD levels; armor below
-- their type, or a weapon they haven't trained, never counts.
-- Returns the best { char, key, label, slot, delta, pct, size, req } or nil.
local ALT_AHEAD = 3
local RELIC_CLASS = { [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN" }   -- libram, idol, totem
local OFFHANDS = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
local function altWears(c, classID, sub, equipLoc)
    if classID == 4 then
        if sub >= 1 and sub <= 4 and equipLoc ~= "INVTYPE_CLOAK" then
            return sub <= (c.armorBest or 1) and sub >= (c.armorFloor or 1)
        end
        if sub == 6 then return c.shield == true end
        if RELIC_CLASS[sub] then return RELIC_CLASS[sub] == c.class end
        return true
    end
    return classID == 2 and c.weapons ~= nil and c.weapons[sub] == true
end
-- "Classes: Priest, Mage" on the tooltip: who may wear it (nil: anyone).
local function classLine(link)
    for _, l in ipairs((C.TooltipLines(link))) do
        local who = l:match("^Classes: (.+)$")
        if who then return who end
    end
end
-- How much better the item is for one character: { delta, pct, size, slot },
-- or nil; plus whether its details had loaded.
local function altGain(c, link, equipLoc, slots, id)
    local function at(s) local g = c.gear[s] return g and g.score or 0, g and g.link end
    local cur, slot
    if equipLoc == "INVTYPE_2HWEAPON" then
        cur, slot = at(16) + at(17), 16
    else
        local _, mh = at(16)
        if mh and OFFHANDS[equipLoc] and select(9, C.GetItemInfo(mh)) == "INVTYPE_2HWEAPON" then return nil, true end
        for _, s in ipairs(slots) do
            if not (s == 17 and equipLoc == "INVTYPE_WEAPON" and not c.dualWield) then
                local sc, l = at(s)
                if l and C.ItemID(l) == id then return nil, true end   -- they wear one already
                if cur == nil or sc < cur then cur, slot = sc, s end
            end
        end
    end
    if not slot then return nil, true end
    local weights = (D.Weights[c.class] and D.Weights[c.class][c.role]) or D.Weights.GENERIC[c.role] or D.Weights.GENERIC.dps
    local new, complete = G.Score(link, weights, c.class)
    local delta = new - cur
    local pct = cur > 0 and (delta / cur * 100) or nil
    -- Sized like your own upgrades: against the larger of their item and
    -- their average armor slot.
    local total, n = 0, 0
    for s, g in pairs(c.gear) do
        if s ~= 16 and s ~= 17 and s ~= 18 and (g.score or 0) > 0 then total, n = total + g.score, n + 1 end
    end
    local base = math.max(cur, n > 0 and total / n or 0)
    local size = base > 0 and (delta / base * 100) or nil
    if G.EffectText(link) then pct, size = nil, nil end   -- an effect the score can't value
    if delta <= G.UPGRADE_MIN or (pct and pct < 1) then return nil, complete end
    return { delta = delta, pct = pct, size = size, slot = slot }, complete
end

local function altCheck(link)
    local _, _, _, _, req, _, _, _, equipLoc, _, _, classID, sub = C.GetItemInfo(link)
    local slots = equipLoc and D.EquipSlots[equipLoc]
    if not (slots and (classID == 2 or classID == 4)) then return nil, true end
    local me, id = ns.char, C.ItemID(link)
    local classes   -- "Classes: ..." (read once, only if someone could wear it)
    local best, done = nil, true
    for key, c in pairs(ns.db.chars or {}) do
        if type(c) == "table" and c ~= me and c.role and c.class and c.gear
            and (not (me.realm and c.realm) or c.realm == me.realm)
            and (not (me.faction and c.faction) or c.faction == me.faction)
            and (req or 0) <= (c.level or 0) + ALT_AHEAD
            and altWears(c, classID, sub or 0, equipLoc) then
            if classes == nil then classes = classLine(link) or false end
            local className = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c.class] or c.class
            if not classes or classes:find(className, 1, true) then
                local gain, complete = altGain(c, link, equipLoc, slots, id)
                if not complete then done = false end
                if gain and (not best or (gain.size or 0) > (best.size or 0)
                             or (gain.size == best.size and gain.delta > best.delta)) then
                    gain.char, gain.key, gain.label = c, key, ns.CharLabel(c, key)
                    gain.req = (req or 0) > (c.level or 0) and req or nil
                    best = gain
                end
            end
        end
    end
    return best, done
end
function G.AltUpgrade(link)
    if not (link and ns.char and ns.db and ns.db.chars) then return end
    local k = ns.ItemKey(link)
    local hit = altCache:Get(k)
    if hit ~= nil then return hit or nil end
    local best, done = altCheck(link)
    if done and C.GetItemInfo(link) then altCache:Set(k, best or false) end
    return best
end

-- Upgrades sitting in your bags (from the bag snapshot).
----------------------------------------------------------------------
-- Why: the stat changes behind a comparison, biggest impact first.
-- e.g. "+12 Intellect, +6 Spirit, -4 Stamina, loses Rotmender's 4-piece bonus"
----------------------------------------------------------------------
local function fmtStat(key, d)
    local name = D.StatNames[key] or key
    if D.PercentStats[key] then return string.format("%+.1f%% %s", d, name):gsub("%.0%%", "%%") end
    if key == "dps" then return string.format("%+.1f %s", d, name) end
    if key == "procdps" then return string.format("%+.1f %s", d, name) end
    return string.format("%+d %s", math.floor(d + (d >= 0 and 0.5 or -0.5)), name)
end

-- Is it an upgrade? The one answer every page, tooltip, badge and card gives
-- (the size of it, Big / Good / Small, is G.SizeWord's).
-- An upgrade is gear you can use, that isn't what you wear, whose details
-- have loaded, better by more than G.UPGRADE_MIN, and not a token gain from
-- stats your spec barely uses (under 1%).
-- Armor below the type you should wear (cloth for a mail wearer) is fine to
-- fill an empty slot with, but never worth going out to get:
--   G.IsUpgrade(cmp)        an item you have (bags, a loot roll): counts
--                           only when it fills an empty slot
--   G.IsUpgrade(cmp, true)  worth chasing (research, recipes to learn,
--                           crates, a tooltip for an item you don't have): never
-- Returns true, or false and a short reason.
G.UPGRADE_MIN = 0.5
function G.IsUpgrade(cmp, chase)
    if not cmp then return false, "not gear" end
    if cmp.unusable then return false, "unusable" end
    if not cmp.slot then return false, "not gear" end
    if cmp.note == "equipped" then return false, "equipped" end
    if cmp.partial then return false, "loading" end
    if (cmp.delta or 0) <= G.UPGRADE_MIN then return false, "not better" end
    if cmp.pct and cmp.pct < 1 then return false, "tiny" end
    if cmp.offType and (chase or cmp.current) then return false, "off type" end
    return true
end

-- How much better, for display: "+8%" when there's something to compare
-- against, "Upgrade" (empty slot) otherwise. The raw score stays in tooltips.
-- How big an upgrade is, in a word, as on the Gear page.
function G.SizeWord(cmp)
    local p = cmp and (cmp.size or cmp.pct)
    if not p or p <= 0 then return nil end
    if cmp.offType then return "Small" end
    return (p >= 60 and "Big") or (p >= 20 and "Good") or "Small"
end

-- "a big upgrade" style phrase: "big upgrade", or just "upgrade" when unmeasured.
function G.UpPhrase(cmp)
    local w = G.SizeWord(cmp)
    return w and (w:lower() .. " upgrade") or "upgrade"
end

function G.UpText(cmp)
    -- One scale everywhere: Big, Good or Small (exact stats on hover).
    if not cmp then return "" end
    return G.SizeWord(cmp) or "Upgrade"
end

-- Returns a colored, comma-separated explanation (or nil), and a plain list.
local whySeen = {}
function G.Why(link, cmp, limit)
    if not (link and cmp and cmp.slot) or cmp.unusable then return end
    limit = limit or 4
    local weights = G.Weights()
    local new = G.Stats(link)
    local old = {}
    local function addFrom(l)
        if not l then return end
        for k, v in pairs(G.Stats(l)) do old[k] = (old[k] or 0) + v end
    end
    if select(9, C.GetItemInfo(link)) == "INVTYPE_2HWEAPON" then
        addFrom(GetInventoryItemLink("player", 16))
        addFrom(GetInventoryItemLink("player", 17))
    else
        addFrom(cmp.current)
    end
    -- For checking against WoW's comparison: what we read for the equipped item.
    -- (Developer builds only: it reads tooltips, and players' saves drop it anyway.)
    if ns.dev and cmp.current and ns.db and not whySeen[link .. cmp.current] then
        whySeen[link .. cmp.current] = true
        ns.db.diag = ns.db.diag or {}
        local lines = {}
        for _, l in ipairs((C.TooltipLines(cmp.current))) do
            if l:find("%d") and #lines < 12 then lines[#lines + 1] = l end
        end
        local tipLines = {}
        local slotID = cmp.slot
        if slotID and C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
            local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slotID)
            for _, ln in ipairs(ok and data and data.lines or {}) do
                if ln.leftText and ln.leftText:find("%d") and #tipLines < 12 then tipLines[#tipLines + 1] = ln.leftText end
            end
        end
        local function flat(t) local o = {} for k, v in pairs(t) do o[#o + 1] = k .. "=" .. v end table.sort(o) return table.concat(o, " ") end
        if type(ns.db.diag.why) ~= "table" or ns.db.diag.why.t then ns.db.diag.why = {} end
        table.insert(ns.db.diag.why, 1, { t = date("%H:%M:%S"), item = link, current = cmp.current, newStats = flat(new), oldStats = flat(old),
                                          oldFromLink = lines, oldFromSlot = tipLines })
        for i = #ns.db.diag.why, 9, -1 do ns.db.diag.why[i] = nil end
    end
    local diffs, keys = {}, {}
    for k in pairs(new) do keys[k] = true end
    for k in pairs(old) do keys[k] = true end
    for k in pairs(keys) do
        local d = (new[k] or 0) - (old[k] or 0)
        local w = d * (weights[k] or (k == "wand" and WAND[myClass()]) or 0)
        if math.abs(d) > 0.05 and w ~= 0 then diffs[#diffs + 1] = { k = k, d = d, w = w } end
    end
    table.sort(diffs, function(a, b)
        if math.abs(a.w) ~= math.abs(b.w) then return math.abs(a.w) > math.abs(b.w) end
        return a.k < b.k
    end)
    local parts, plain = {}, {}
    if not cmp.current then
        parts[#parts + 1] = "|cff4cff4cfills an empty slot|r"
        plain[#plain + 1] = "fills an empty slot"
    end
    for i = 1, math.min(limit, #diffs) do
        local x = diffs[i]
        local s = fmtStat(x.k, x.d)
        parts[#parts + 1] = (x.w > 0 and "|cff4cff4c" or "|cffff6060") .. s .. "|r"
        plain[#plain + 1] = s
    end
    if (cmp.setLoss or 0) > 0 and cmp.setName then
        local s = "loses " .. cmp.setName .. " set bonus"
        parts[#parts + 1] = "|cffff6060" .. s .. "|r"
        plain[#plain + 1] = s
    end
    -- (Item level isn't shown: it's not a stat you see on this client.)
    if #parts == 0 then return end
    return table.concat(parts, ", "), plain
end

function G.BagUpgrades()
    local out = {}
    local seen = {}
    for _, item in ipairs(ns.char and ns.char.bags or {}) do
        if item.link and not seen[item.link] then
            seen[item.link] = true
            local cmp = G.Compare(item.link)
            if G.IsUpgrade(cmp) then
                out[#out + 1] = { link = item.link, cmp = cmp }
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.cmp.offType ~= nil) ~= (b.cmp.offType ~= nil) then return b.cmp.offType ~= nil end
        if a.cmp.delta ~= b.cmp.delta then return a.cmp.delta > b.cmp.delta end
        return a.link < b.link
    end)
    return out
end

-- Slots whose item level lags your level (or are empty).
function G.WeakSlots()
    local level = UnitLevel("player")
    local out = {}
    for _, slot in ipairs(D.SlotOrder) do
        local g = ns.char.gear[slot]
        local relicClass = ns.char.class == "PALADIN" or ns.char.class == "SHAMAN" or ns.char.class == "DRUID"
        if slot ~= 18 or not relicClass then
            if not g then
                if slot ~= 17 or canDualWield() or ns.char.class == "PALADIN" or ns.char.class == "SHAMAN"
                    or ns.char.class == "WARRIOR" or ns.char.class == "PRIEST" or ns.char.class == "MAGE"
                    or ns.char.class == "WARLOCK" or ns.char.class == "DRUID" then
                    local mh = ns.char.gear[16]
                    local mhIs2H = mh and select(9, C.GetItemInfo(mh.link)) == "INVTYPE_2HWEAPON"
                    if not (slot == 17 and mhIs2H) then out[#out + 1] = { slot = slot, gap = level } end
                end
            elseif g.ilvl < level - 5 then
                out[#out + 1] = { slot = slot, gap = level - g.ilvl, link = g.link, ilvl = g.ilvl }
            end
        end
    end
    table.sort(out, function(a, b) return a.gap > b.gap end)
    return out
end

ns:Listen("READY", function() ns:Debounce("gear", 2, G.Snapshot) end)
ns:On("PLAYER_EQUIPMENT_CHANGED", function() ns:Debounce("gear", 0.5, G.Snapshot) end)
ns:On("UPDATE_INVENTORY_DURABILITY", function() ns:Debounce("gear", 1, G.Snapshot) end)
-- (Its own timer: a durability tick's pending snapshot could run before
-- UnitLevel shows the new level and swallow this one.)
ns:On("PLAYER_LEVEL_UP", function() C_Timer.After(1, G.Snapshot) C_Timer.After(3, G.Snapshot) end)
-- Talent points don't change your gear: the spec is detected again (see
-- checkSpecSoon above) and SPEC_CHANGED fires only if it's a different spec.
-- A different spec scores your equipped items differently: refresh their
-- scores (GEAR_CHANGED doesn't fire; what you wear is the same).
ns:Listen("SPEC_CHANGED", function() G.Snapshot() end)

ns:Command("gear", "list gear upgrades in your bags and weakest slots", function()
    G.Snapshot()
    local ups = G.BagUpgrades()
    ns:Print(string.format("scoring for %s, average item level %.1f", ns:SpecLabel(), ns.char.avgIlvl or 0))
    if #ups == 0 then print("  No upgrades in your bags.") end
    for _, u in ipairs(ups) do
        print(string.format("  %s  +%.1f%s in %s", u.link, u.cmp.delta,
            u.cmp.pct and string.format(" (%.0f%%)", u.cmp.pct) or "", D.SlotNames[u.cmp.slot] or "?"))
    end
end)
