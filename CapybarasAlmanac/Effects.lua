-- Effects: what an item's special effect is worth, in the same stats the
-- gear score already weighs ("Chance on hit: Sends a shadowy bolt..." becomes
-- damage per second, "+18 Attack Power against Beasts" becomes part of 18
-- Attack Power, and so on).
--
-- Effects.Value(line, ctx) reads one tooltip line and returns:
--   contributions  a table of stat -> amount (may be empty), or nil
--   handled        true when a rule understood the line (so it isn't
--                  flagged "compare it yourself", even when it's worth 0)
--   exact          true when the line is a plain, always-on bonus that the
--                  item's stat list may also report (the tooltip wins then)
-- ctx: itemID, classID, subclassID, class, spec (name), role (weights key),
-- selfDps / selfSpeed (this item, when it's a weapon), mhDps / mhSpeed /
-- mhSub (your equipped main hand), cooldownLine (a "(2 Min Cooldown)" line).
--
-- Rough rules of thumb (WoW: Forever, from an expert's research): a proc
-- with no stated chance happens about once a minute; a stated chance is per
-- attack or spell, about one every 3 seconds while leveling.
local _, ns = ...
local E = {}
ns.Effects = E

local PER_MINUTE = 60        -- one proc a minute when the chance isn't stated
local PROC_INTERVAL = 3      -- one attack or spell every 3 seconds
local FALLBACK_DPS = 20      -- main hand DPS when we can't read yours
local FALLBACK_SPEED = 2.5   -- weapon speed when we can't read it

-- Internal cooldowns the game's tooltip may not show (item ID -> seconds).
E.KnownCooldowns = {
    [867] = 20,   -- Gloves of Holy Might
}

-- Spell schools each spec deals its damage with. School spell damage counts
-- in full for these, and a fifth of it otherwise.
local OFF_SCHOOL = 0.2
local SPEC_SCHOOLS = {
    MAGE    = { Arcane = { Arcane = true }, Fire = { Fire = true }, Frost = { Frost = true } },
    PRIEST  = { Shadow = { Shadow = true }, Holy = { Holy = true }, Discipline = { Holy = true } },
    WARLOCK = { Affliction = { Shadow = true }, Demonology = { Shadow = true },
                Destruction = { Shadow = true, Fire = true } },
    DRUID   = { Balance = { Nature = true, Arcane = true } },   -- Starfire and Moonfire are Arcane
    SHAMAN  = { Elemental = { Nature = true } },
    PALADIN = { Holy = { Holy = true }, Retribution = { Holy = true }, Protection = { Holy = true } },
}
local SCHOOLS = { Arcane = true, Fire = true, Frost = true, Holy = true, Nature = true, Shadow = true }

-- Bonuses against one creature type, by how often you fight them while leveling.
local CREATURE = { Beasts = 0.4, Humanoids = 0.4, Undead = 0.25 }
local OTHER_CREATURE = 0.1

-- Weapon skill names ("Increased Axes +1") -> item subclass. The game's own
-- names (Gear.WeaponTypes) are added the first time they're needed.
local SKILL_SUB = {
    ["Axes"] = 0, ["One-Handed Axes"] = 0, ["Two-Handed Axes"] = 1, ["Bows"] = 2, ["Guns"] = 3,
    ["Maces"] = 4, ["One-Handed Maces"] = 4, ["Two-Handed Maces"] = 5, ["Polearms"] = 6,
    ["Swords"] = 7, ["One-Handed Swords"] = 7, ["Two-Handed Swords"] = 8, ["Staves"] = 10,
    ["Fist Weapons"] = 13, ["Daggers"] = 15, ["Thrown"] = 16, ["Crossbows"] = 18, ["Wands"] = 19,
}
local gameNamesAdded
local function skillSub(name)
    if not gameNamesAdded and ns.Gear and ns.Gear.WeaponTypes then
        local names = ns.Gear.WeaponTypes()
        if next(names) then
            for sub, n in pairs(names) do SKILL_SUB[n] = SKILL_SUB[n] or sub end
            gameNamesAdded = true
        end
    end
    return SKILL_SUB[name]
end

-- Who gets something out of which procs: weapon procs need you to hit with
-- your weapon, spell procs need you to cast.
local CASTER_ROLE = { caster = true, heal = true }
local NO_SPELLS = { WARRIOR = true, ROGUE = true, HUNTER = true }
local function hitsWithWeapon(ctx) return not CASTER_ROLE[ctx.role] end

-- The weapon that swings: this item when it is one, else your main hand.
local function swing(ctx)
    if ctx.selfDps then return ctx.selfDps, ctx.selfSpeed or FALLBACK_SPEED end
    return ctx.mhDps or FALLBACK_DPS, ctx.mhSpeed or FALLBACK_SPEED
end

local function add(out, key, v)
    if v and v ~= 0 then out[key] = (out[key] or 0) + v end
end

-- An internal cooldown, in seconds: "(Proc chance: 15%, 20s cooldown)",
-- else the known-cooldown table. ("100ms cooldown" is too short to matter.)
local function procCooldown(line, ctx)
    local s = line:match("(%d+%.?%d*)s cooldown")
    return tonumber(s) or (ctx.itemID and E.KnownCooldowns[ctx.itemID])
end

-- A Use: cooldown in seconds: "(5 Min Cooldown)", "(1 Min, 30 Sec Cooldown)",
-- "(1 Hour Cooldown)", on the same line or a line of its own.
local UNIT_SECONDS = { hour = 3600, hours = 3600, min = 60, sec = 1 }
local function useCooldown(line, ctx)
    local text = line:match("%(([^()]-) Cooldown%)")
        or (ctx.cooldownLine and ctx.cooldownLine:match("%(([^()]-) Cooldown%)"))
    if not text then return end
    local total = 0
    for n, unit in text:gmatch("(%d+) (%a+)") do
        total = total + tonumber(n) * (UNIT_SECONDS[unit:lower()] or 0)
    end
    return total > 0 and total or nil
end

-- Average damage of one proc, from its wording: a hit ("161 to 301 Shadow
-- damage", "for 130 damage", "Steals 56 life"), plus damage over time
-- ("13 Nature damage every 5 sec for 25 sec") and "an additional N damage".
-- Zone or creature bonuses ("doubled in swamps", "3 times as much damage to
-- Undead") aren't counted: only the base number.
local function procAmount(s)
    if s:find("[Hh]eals") or s:find("absorb", 1, true) then return 0 end
    local total = 0
    -- Damage over time first, then take it out so it isn't read twice.
    local tick, every, dur = s:match("(%d+) %a* ?damage every (%d+) sec.-for (%d+) sec")
    if tick then
        total = total + tonumber(tick) * tonumber(dur) / tonumber(every)
        s = s:gsub("%d+ %a* ?damage every %d+ sec", "", 1)
    end
    local lo, hi = s:match("(%d+) to (%d+) %a* ?damage")
    local a, b = s:match("(%d+) %a+ and (%d+) %a+ damage")   -- "42 Fire and 14 Frost damage"
    if lo then
        total = total + (tonumber(lo) + tonumber(hi)) / 2
    elseif a then
        total = total + tonumber(a) + tonumber(b)
    else
        local n = s:match("(%d+) %a* ?damage") or s:match("[Ss]teals? (%d+) life")
        if n then total = total + tonumber(n) end
    end
    local more = s:match("additional (%d+) %a* ?damage")
    if more and lo then total = total + tonumber(more) end
    return total
end

-- Stat buffs ("Increases Strength by 200 for 12 sec"), worth the stat times
-- the share of the time it's up. Phrases are checked in this order.
local BUFF_WORDS = {
    { "attack speed", "speed", true }, { "power against", false },
    { "damage and healing", "both" }, { "healing", "heal" }, { "magical spells", "sp" },
    { "ranged attack power", "rap" }, { "attack power", "ap" },
    { "all your stats", "all" }, { "all stats", "all" },
    { "strength", "str" }, { "agility", "agi" }, { "stamina", "sta" }, { "intellect", "int" }, { "spirit", "spi" },
    { "armor", "armor" }, { "parry", "parry", true }, { "dodge", "dodge", true }, { "block", "block", true },
    { "critical strike", "crit", true }, { "spell hit", "hit", true }, { "chance to hit", "hit", true },
}
local function buffKey(phrase)
    phrase = phrase:lower()
    -- "increasing his damage by 10": extra damage on every swing.
    if phrase:find("damage$") and not phrase:find("taken", 1, true) and not phrase:find("spell", 1, true) then
        return "dmg"
    end
    for _, w in ipairs(BUFF_WORDS) do
        if phrase:find(w[1], 1, true) then return w[2], w[3] end
    end
end

-- Adds a buff's value for `uptime` (0-1). Returns true if anything counted.
local function buffs(line, ctx, out, uptimeFor)
    local at = line:find("[Ii]ncreas")
    if not at then return false end
    local s = line:sub(at):gsub("by up to", "by")
    local dur, unit = s:match(" for (%d+) (%a+)")
    if not dur then dur, unit = s:match("Lasts (%d+) (%a+)") end
    local secs = dur and tonumber(dur) * (UNIT_SECONDS[unit:lower()] or 0)
    if not secs or secs == 0 then return false end
    local uptime = uptimeFor(secs)
    if not uptime then return false end
    local found = false
    for phrase, n, pct in s:gmatch("(%a[%a ']-) by (%d+%.?%d*)(%%?)") do
        local key, wantsPct = buffKey(phrase)
        n = tonumber(n)
        if key and (wantsPct or false) == (pct == "%") then
            found = true
            if key == "speed" then
                -- Faster attacks: that share more weapon damage.
                if hitsWithWeapon(ctx) then add(out, "procdps", (swing(ctx)) * n / 100 * uptime) end
            elseif key == "dmg" then
                if hitsWithWeapon(ctx) then
                    local _, speed = swing(ctx)
                    add(out, "procdps", n / speed * uptime)
                end
            elseif key == "all" then
                for _, k in ipairs({ "str", "agi", "sta", "int", "spi" }) do add(out, k, n * uptime) end
            elseif key == "both" then
                add(out, "sp", n * uptime) add(out, "heal", n * uptime)
            else
                add(out, key, n * uptime)
            end
        end
    end
    return found
end

----------------------------------------------------------------------
-- Rules, cheapest and most common first. Each has a plain-text guard
-- (`find`) checked before any pattern, the kinds of line it reads (Equip:,
-- Chance on hit:, Use:), and fn(line, ctx, kind) -> contributions, exact.
-- A rule that returns nil passes the line on to the next one.
----------------------------------------------------------------------
local EQUIP = { equip = true }
local RULES = {
    -- "Increases damage done by Fire spells and effects by up to 43."
    { find = " spells and effects by up to", kinds = EQUIP, fn = function(line, ctx)
        local school, n = line:match("damage done by (%a+) spells and effects by up to (%d+)")
        if not (school and SCHOOLS[school]) then return end
        local mine = SPEC_SCHOOLS[ctx.class] and SPEC_SCHOOLS[ctx.class][ctx.spec]
        return { sp = tonumber(n) * ((mine and mine[school]) and 1 or OFF_SCHOOL) }, true
    end },
    -- "Increases damage done to Humanoids by magical spells and effects by up to 14."
    { find = "damage done to ", kinds = EQUIP, fn = function(line)
        local who, n = line:match("damage done to (%a+) by magical spells and effects by up to (%d+)")
        if not who then return end
        return { sp = tonumber(n) * (CREATURE[who] or OTHER_CREATURE) }, true
    end },
    -- "+18 Attack Power against Beasts."
    { find = "Attack Power against", kinds = EQUIP, fn = function(line)
        local n, who = line:match("%+(%d+) Attack Power against (%a+)")
        if not n then return end
        return { ap = tonumber(n) * (CREATURE[who] or OTHER_CREATURE) }, true
    end },
    -- "+30 Attack Power in Cat, Bear, and Dire Bear forms only." (druids only)
    { find = "forms only", kinds = EQUIP, fn = function(line, ctx)
        local n = line:match("%+(%d+) Attack Power in ")
        if not n then return end
        return { ap = ctx.class == "DRUID" and tonumber(n) or nil }, true
    end },
    -- Spell penetration: not worth anything while leveling, but understood.
    { find = "pierce", kinds = EQUIP, fn = function() return {} end },
    -- "Improves your chance to hit with ranged weapons by 3.0%." (hunters)
    { find = "hit with ranged weapons", kinds = EQUIP, fn = function(line, ctx)
        local n = line:match("by ([%d%.]+)%%")
        if not n then return end
        return { hit = ctx.role == "ranged" and tonumber(n) or nil }
    end },
    -- "Increased Axes +1.": a tenth of 1% hit per point, if it's the weapon
    -- you'd use it with. (Defense, Fishing and the like aren't weapon skills.)
    { find = "Increased ", kinds = EQUIP, fn = function(line, ctx)
        local name, n = line:match("^Equip: Increased ([%a%- ]+) %+(%d+)")
        if not name then return end
        local matches
        if name == "Feral Combat" then
            matches = ctx.class == "DRUID"
        else
            local sub = skillSub(name)
            if not sub then return end
            matches = (ctx.classID == 2 and ctx.subclassID == sub) or (ctx.classID ~= 2 and ctx.mhSub == sub)
        end
        return { hit = matches and tonumber(n) * 0.1 or nil }
    end },
    -- "Increases movement speed by 8% and restores 60 health every 5."
    { find = "health every 5", kinds = EQUIP, fn = function(line)
        local n = line:match("[Rr]estores (%d+) health every 5")
        if not n then return end
        return { sta = tonumber(n) * 0.5 }
    end },
    -- Extra attacks: "1% chance on Melee hit to gain 1 extra attack", "Attacks
    -- have a chance to grant 2 extra attacks", "Grants 1 extra attack on
    -- your next swing". Each is one more swing of your weapon.
    { find = "extra attack", kinds = { equip = true, hit = true }, fn = function(line, ctx)
        local n = line:match("(%d+) extra attack")
        if not n then return end
        if not hitsWithWeapon(ctx) then return {} end
        local dps, speed = swing(ctx)
        local chance = line:match("(%d+%.?%d*)%% chance") or line:match("Proc chance: (%d+%.?%d*)%%")
        local cd = procCooldown(line, ctx) or 0
        -- A cooldown adds to the wait for the next one.
        local procsPerSec = chance and (1 / (speed / (tonumber(chance) / 100) + cd)) or (1 / (PER_MINUTE + cd))
        return { procdps = dps * speed * tonumber(n) * procsPerSec }
    end },
    -- Damage on every swing: "Melee attacks with this weapon deal 22 to 33
    -- Frost damage", "All ranged auto-attacks ... inflicting 6 to 10 Frost damage".
    { find = "attack", kinds = EQUIP, fn = function(line, ctx)
        if not (line:find("with this weapon deal", 1, true) or line:find("auto-attacks", 1, true)) then return end
        local amount = procAmount(line)
        if amount <= 0 then return end
        if not hitsWithWeapon(ctx) then return {} end
        local _, speed = swing(ctx)
        return { procdps = amount / speed }
    end },
    -- Thorns: "When struck in combat inflicts 3 Arcane damage to the attacker"
    -- (each hit you take, about one every 3 seconds) and "Deals 13 to 15 Holy
    -- damage every time you block" (about once a minute).
    { find = " damage", kinds = EQUIP, fn = function(line)
        local perSec
        if line:find("every time you block", 1, true) then perSec = 1 / PER_MINUTE
        elseif line:find("^Equip: When struck in combat,? inflicts") then perSec = 1 / PROC_INTERVAL
        else return end
        local amount = procAmount(line)
        if amount <= 0 then return end
        return { procdps = amount * perSec }
    end },
}

-- Procs: damage and stat buffs from "Chance on hit:" and Equip chances.
-- A stated chance ("Has a 15% chance") is per attack or spell; otherwise
-- about once a minute. An internal cooldown caps how often it can happen.
local function procRule(line, ctx, kind)
    local out = {}
    local spellOnly = line:find("[Hh]armful spell") and not line:find("attack", 1, true)
    local weaponOnly = kind == "hit" or line:find("^Equip: Chance on hit") or line:find("ranged target", 1, true)
    local counts = true
    if spellOnly and NO_SPELLS[ctx.class] then counts = false end
    if weaponOnly and not hitsWithWeapon(ctx) then counts = false end
    local cd = procCooldown(line, ctx)

    local damage = procAmount(line)
    local chance = line:match("(%d+%.?%d*)%% chance") or line:match("Proc chance: (%d+%.?%d*)%%")
    if damage > 0 then
        -- Expected wait for a stated chance (one attack or spell every 3 s),
        -- plus any cooldown before it can happen again.
        local wait = chance and (PROC_INTERVAL / (tonumber(chance) / 100)) or PER_MINUTE
        local procdps = damage / (wait + (cd or 0))
        -- Some Forever procs show a high-level spell's numbers (thousands of
        -- damage): never let one count for more than 30% of a weapon's damage.
        procdps = math.min(procdps, 0.3 * (swing(ctx)))
        if counts then add(out, "procdps", procdps) end
    end
    -- Buffs: up for their duration once per cycle: the buff itself (or its
    -- cooldown, if longer) plus the wait for the next proc.
    local buffed = buffs(line, ctx, counts and out or {}, function(secs)
        local wait = chance and (PROC_INTERVAL / (tonumber(chance) / 100)) or PER_MINUTE
        return math.min(1, secs / (math.max(secs, cd or 0) + wait))
    end)
    if damage > 0 or buffed then return out end
end

-- On-use: "Use: Increases armor by 520 for 20 sec. (6 Min Cooldown)" is up
-- for 20 seconds out of every 6 minutes. No cooldown, no value (that's a
-- potion or scroll, not gear).
local function useRule(line, ctx)
    local cd = useCooldown(line, ctx)
    if not cd then return end
    local out = {}
    if buffs(line, ctx, out, function(secs) return math.min(1, secs / cd) end) then return out end
end

-- Lines that might be effects start with one of these.
local function kindOf(line)
    local b = line:byte(1)
    if b == 69 then return line:find("^Equip: ") and "equip"          -- E
    elseif b == 67 then return line:find("^Chance on hit: ") and "hit"  -- C
    elseif b == 85 then return line:find("^Use: ") and "use" end         -- U
end

function E.Value(line, ctx)
    local kind = kindOf(line)
    if not kind then return nil, false end
    for i = 1, #RULES do
        local r = RULES[i]
        if r.kinds[kind] and line:find(r.find, 1, true) then
            local out, exact = r.fn(line, ctx, kind)
            if out then return out, true, exact end
        end
    end
    if kind == "use" then
        local out = useRule(line, ctx)
        if out then return out, true end
    elseif kind == "hit" or line:find("hance", 1, true) or line:find("[Hh]armful spell")
        or line:find(" stacks ", 1, true) then
        local out = procRule(line, ctx, kind)
        if out then return out, true end
    end
    return nil, false
end
