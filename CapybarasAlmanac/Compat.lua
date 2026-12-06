-- Compat: one place that hides API differences. WoW Forever runs on the
-- modern (Mainline) API with Classic-style content, so every call prefers the
-- C_* namespace and falls back to the old global function when it is missing.
local _, ns = ...
local C = {}
ns.C = C

local CC = C_Container

----------------------------------------------------------------------
-- Items
----------------------------------------------------------------------
-- name, link, quality, ilvl, reqLevel, class, subclass, maxStack, equipLoc,
-- texture, sellPrice, classID, subclassID, bindType
-- Item info is kept once seen: the game drops items from its cache and
-- reloads them later, which made upgrade lists flicker as items vanished
-- and came back. Kept by item (ns.ItemKey: not your level or spec in its
-- link), up to ns.ITEM_CACHE items (the least used go first).
local infoCache = ns.NewCache(ns.ITEM_CACHE)
C.InfoCache = infoCache
local function pack(...) return { n = select("#", ...), ... } end
-- A zone's or area's name from its ID (nil for none or 0).
function C.AreaName(id)
    if not id or id <= 0 then return nil end
    if C_Map and C_Map.GetAreaInfo then return C_Map.GetAreaInfo(id) end
end

function C.GetItemInfo(item)
    if not item then return end
    local key = ns.ItemKey(item)
    local hit = infoCache:Get(key)
    if hit then return unpack(hit, 1, hit.n) end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local res = pack(f(item))
    if res[1] then infoCache:Set(key, res) end
    return unpack(res, 1, res.n)
end

-- The skill a recipe needs, from its tooltip: "Requires Tailoring (125)",
-- matched through WoW's own wording (ITEM_MIN_SKILL), so other client
-- languages work too. prof: the profession's name as the client shows it.
local skillPatterns = {}
function C.RecipeSkill(link, prof)
    if not (link and prof) then return end
    local pat = skillPatterns[prof]
    if not pat then
        local fmt = ITEM_MIN_SKILL or "Requires %s (%d)"
        -- Escape everything, then put the profession and a number in.
        pat = "^" .. fmt:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
            :gsub("%%%%s", (prof:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub("%%", "%%%%")))
            :gsub("%%%%d", "(%%d+)")
        skillPatterns[prof] = pat
    end
    for _, line in ipairs((C.TooltipLines(link))) do
        local n = line:match(pat)
        if n then return tonumber(n) end
    end
end

function C.ItemID(link)
    if type(link) == "number" then return link end
    if not link then return end
    return tonumber(link:match("item:(%d+)"))
end

function C.EffectiveILvl(link)
    local f = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    if f then
        local v = f(link)
        if v and v > 0 then return v end
    end
    local _, _, _, ilvl = C.GetItemInfo(link)
    return ilvl
end

function C.GetItemStats(link)
    local f = (C_Item and C_Item.GetItemStats) or GetItemStats
    if not f or not link then return {} end
    return f(link) or {}
end

function C.RequestLoad(id)
    if id and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
end

-- Left-hand text lines of an item tooltip, without showing a tooltip.
local scanTip
-- Returns the lines and whether the tooltip was complete (item data loaded).
function C.TooltipLines(link)
    local out = {}
    if not link then return out, false end
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local data = C_TooltipInfo.GetHyperlink(link)
        if data and data.lines then
            for _, line in ipairs(data.lines) do
                if line.leftText then out[#out + 1] = line.leftText end
            end
        end
        local complete = #out > 1 and not (out[1] or ""):find(RETRIEVING_ITEM_INFO or "Retrieving item information", 1, true)
        return out, complete
    end
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "CapybarasAlmanacScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanTip:ClearLines()
    scanTip:SetHyperlink(link)
    for i = 1, scanTip:NumLines() do
        local fs = _G["CapybarasAlmanacScanTipTextLeft" .. i]
        local t = fs and fs:GetText()
        if t then out[#out + 1] = t end
    end
    local complete = #out > 1 and not (out[1] or ""):find(RETRIEVING_ITEM_INFO or "Retrieving item information", 1, true)
    return out, complete
end

function C.IsAddOnLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    return IsAddOnLoaded and IsAddOnLoaded(name)
end

----------------------------------------------------------------------
-- Containers
----------------------------------------------------------------------
function C.NumSlots(bag)
    if CC and CC.GetContainerNumSlots then return CC.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- Returns a table { id, link, count, quality, bound, noValue } or nil.
function C.SlotInfo(bag, slot)
    if CC and CC.GetContainerItemInfo then
        local i = CC.GetContainerItemInfo(bag, slot)
        if not i then return end
        return { id = i.itemID, link = i.hyperlink, count = i.stackCount or 1, quality = i.quality,
                 bound = i.isBound, noValue = i.hasNoValue }
    end
    if not GetContainerItemInfo then return end
    local tex, count, _, quality, _, _, link, _, noValue, id, bound = GetContainerItemInfo(bag, slot)
    if not tex then return end
    return { id = id, link = link, count = count or 1, quality = quality, bound = bound, noValue = noValue }
end

function C.UseContainerItem(bag, slot)
    if CC and CC.UseContainerItem then return CC.UseContainerItem(bag, slot) end
    return UseContainerItem(bag, slot)
end

-- Free slots in your bags (general bags only: not a quiver or soul bag).
function C.FreeSlots()
    local free = (CC and CC.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if not free then return nil end
    local n = 0
    for _, bag in ipairs(C.BagIDs()) do
        local f, kind = free(bag)
        if (kind or 0) == 0 then n = n + (f or 0) end
    end
    return n
end

-- Picks up what's in a bag slot onto the cursor, only if it's still that
-- item (it may have moved since the list was drawn). WoW doesn't let addons
-- destroy items (DeleteCursorItem is protected): the player drops it outside
-- their bags and WoW asks whether to destroy it.
function C.PickUpSlot(bag, slot, itemID)
    local cur = C.SlotInfo(bag, slot)
    if not (cur and cur.id == itemID) then return false end
    if ClearCursor then ClearCursor() end
    local pick = (CC and CC.PickupContainerItem) or PickupContainerItem
    if not pick then return false end
    pick(bag, slot)
    return not CursorHasItem or CursorHasItem() and true or false
end

function C.BagIDs()
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    local t = {}
    for i = 0, last do t[#t + 1] = i end
    return t
end

function C.BankBagIDs()
    local t = {}
    if Enum and Enum.BagIndex then
        for k, v in pairs(Enum.BagIndex) do
            if type(k) == "string" and k:find("Bank") and not k:find("Account") then
                t[#t + 1] = v
            end
        end
    end
    if #t == 0 then
        t[1] = BANK_CONTAINER or -1
        local first = (NUM_BAG_SLOTS or 4) + 1
        for i = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do t[#t + 1] = i end
    end
    table.sort(t)
    return t
end

----------------------------------------------------------------------
-- Professions (skill ranks)
----------------------------------------------------------------------
function C.GetProfessions()
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        for i = 1, 6 do
            local idx = list[i]
            if idx then
                local name, icon, rank, max = GetProfessionInfo(idx)
                if name then out[#out + 1] = { name = name, rank = rank, max = max, icon = icon } end
            end
        end
        if #out > 0 then return out end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local known = ns.Data.ProfessionNames
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
            if name and not isHeader and known[name] then
                out[#out + 1] = { name = name, rank = rank, max = max }
            end
        end
    end
    return out
end

----------------------------------------------------------------------
-- Talents
----------------------------------------------------------------------
local function spellName(spellID)
    if not spellID then return end
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    return GetSpellInfo and (GetSpellInfo(spellID))
end

-- Modern talent trees (C_ClassTalents / C_Traits). Each tree ID, or each
-- sub-tree inside one, becomes one entry in `trees`.
local splitTree  -- defined below; traitTalents uses it
local readTalentTrees  -- defined below; C.GetTalentTrees uses it

local function traitTalents()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo) then return end
    local configID = C_ClassTalents.GetActiveConfigID()
    if not configID then return end
    local config = C_Traits.GetConfigInfo(configID)
    if not (config and config.treeIDs and #config.treeIDs > 0) then return end
    local trees, byKey, unspent = {}, {}, 0
    -- (One entry per talent name: the game's data can hold the same talent
    -- twice; the one with the most ranks is yours. A guildmate's Winter's
    -- Chill 5/5 read as 1/5, 2026-12-06.)
    local byName = {}
    C.talentQuirks = {}
    for _, treeID in ipairs(config.treeIDs) do
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
            local node = C_Traits.GetNodeInfo(configID, nodeID)
            if node and node.ID and node.ID ~= 0 and node.isVisible ~= false then
                local entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1])
                local entry = entryID and C_Traits.GetEntryInfo(configID, entryID)
                local def = entry and entry.definitionID and C_Traits.GetDefinitionInfo(entry.definitionID)
                local name = def and (def.overrideName or spellName(def.spellID))
                if name then
                    local key = treeID .. ":" .. (node.subTreeID or 0)
                    local tree = byKey[key]
                    if not tree then
                        tree = { name = nil, points = 0, talents = {} }
                        if node.subTreeID and C_Traits.GetSubTreeInfo then
                            local sub = C_Traits.GetSubTreeInfo(configID, node.subTreeID)
                            tree.name = sub and sub.name
                        end
                        byKey[key] = tree
                        trees[#trees + 1] = tree
                    end
                    -- The most of the game's rank fields: ranks bought, ranks
                    -- you have (bought and granted), and ranks in effect can
                    -- differ; any of them means you have it.
                    local rank = math.max(node.ranksPurchased or 0, node.currentRank or 0, node.activeRank or 0)
                    local icon = def.spellID and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(def.spellID)
                    local had = byName[name]
                    -- (Developer builds: which of these quirks Forever's data has.)
                    if ns.dev then
                        local q = C.talentQuirks
                        if had then q[#q + 1] = "twice: " .. name .. " " .. had.rank .. "/" .. rank end
                        if (node.ranksPurchased or 0) ~= (node.currentRank or 0) or (node.activeRank and node.activeRank ~= (node.currentRank or 0)) then
                            q[#q + 1] = string.format("ranks differ: %s bought %s current %s active %s", name,
                                tostring(node.ranksPurchased), tostring(node.currentRank), tostring(node.activeRank))
                        end
                    end
                    if had then
                        if rank > had.rank then
                            had.rank, had.tier, had.col, had.available = rank, node.posY or had.tier, node.posX or had.col, node.isAvailable
                        end
                        had.max = math.max(had.max, node.maxRanks or 1)
                    else
                        local t = { name = name, rank = rank, max = node.maxRanks or 1, icon = icon,
                                    tier = node.posY or 0, col = node.posX or 0, available = node.isAvailable }
                        byName[name] = t
                        tree.talents[#tree.talents + 1] = t
                    end
                end
            end
        end
        if C_Traits.GetTreeCurrencyInfo then
            for _, cur in ipairs(C_Traits.GetTreeCurrencyInfo(configID, treeID, false) or {}) do
                unspent = unspent + (cur.quantity or 0)
            end
        end
    end
    if #trees == 0 then return end
    if ns.dev and ns.db then ns.db.diag = ns.db.diag or {} ns.db.diag.talentQuirks = { t = date("%H:%M:%S"), list = C.talentQuirks } end
    -- Points per tree from the talents kept (one entry per name).
    for _, t in ipairs(trees) do
        t.points = 0
        for _, tl in ipairs(t.talents) do t.points = t.points + tl.rank end
    end
    if #trees == 1 then
        local ok, parts = pcall(splitTree, trees[1])
        if ok and parts then trees = parts
        elseif not ok then ns:LogError("talent tree split", parts) end
    end
    for i, t in ipairs(trees) do t.name = t.name or ((#trees == 1) and "Talents" or ("Tree " .. i)) end
    return { trees = trees, unspent = unspent, modernTrees = true }
end

-- Trainer filters: Forever's client wants true/false; older clients 1/0.
function C.SetTrainerFilter(f, on)
    if not SetTrainerServiceTypeFilter then return end
    if not pcall(SetTrainerServiceTypeFilter, f, on and true or false) then
        pcall(SetTrainerServiceTypeFilter, f, on and 1 or 0)
    end
end

-- Runs fn with the trainer showing every service (available, not yet,
-- learned), then puts back the filters it switched. Only filters that are
-- off are switched: each switch makes the game rebuild the trainer's list.
-- Returns fn's result (errors are passed on after the filters are back).
function C.WithAllTrainerFilters(fn)
    local switched = {}
    if GetTrainerServiceTypeFilter and SetTrainerServiceTypeFilter then
        for _, f in ipairs({ "available", "unavailable", "used" }) do
            local on = GetTrainerServiceTypeFilter(f)
            if not on or on == 0 then
                switched[#switched + 1] = f
                C.SetTrainerFilter(f, true)
            end
        end
    end
    local ok, res = pcall(fn)
    for _, f in ipairs(switched) do C.SetTrainerFilter(f, false) end
    if not ok then error(res, 0) end
    return res
end

-- Forever shows all three talent trees as one big tree, side by side. Split
-- it back into three by column position (the two widest gaps between
-- columns), then name each part after the spec whose talents it holds
-- (Data.lua ForeverTalentTree), or by left-to-right order.
function splitTree(tree)
    -- Leave out stray nodes placed far outside the tree (Forever has one).
    local tiers = {}
    for _, t in ipairs(tree.talents) do tiers[#tiers + 1] = t.tier end
    table.sort(tiers)
    local median = tiers[math.max(1, math.floor(#tiers / 2))] or 0
    local talents = {}
    for _, t in ipairs(tree.talents) do
        if median <= 0 or t.tier <= median * 4 then talents[#talents + 1] = t end
    end
    local cols, seen = {}, {}
    for _, t in ipairs(talents) do
        if not seen[t.col] then seen[t.col] = true cols[#cols + 1] = t.col end
    end
    if #cols < 3 then return end
    table.sort(cols)
    local gaps = {}
    for i = 2, #cols do gaps[#gaps + 1] = { at = i, size = cols[i] - cols[i - 1] } end
    table.sort(gaps, function(a, b) return a.size > b.size end)
    local cut1, cut2 = math.min(gaps[1].at, gaps[2].at), math.max(gaps[1].at, gaps[2].at)
    -- The two cuts must clearly stand out from the spacing inside each tree.
    if gaps[3] and gaps[2].size < gaps[3].size * 1.5 then return end
    local function part(col)
        if col < cols[cut1] then return 1 elseif col < cols[cut2] then return 2 else return 3 end
    end
    local parts = { { points = 0, talents = {} }, { points = 0, talents = {} }, { points = 0, talents = {} } }
    for _, t in ipairs(talents) do
        local p = parts[part(t.col)]
        p.talents[#p.talents + 1] = t
        p.points = p.points + t.rank
    end
    for _, p in ipairs(parts) do if #p.talents < 5 then return end end
    local class = select(2, UnitClass("player"))
    local D = ns.Data
    local known = D and D.ForeverTalentTree and D.ForeverTalentTree[class] or {}
    local specs = D and D.Specs and D.Specs[class] or {}
    local function specName(idx)
        for _, sp in ipairs(specs) do if sp.tree == idx then return sp.name end end
    end
    local used = {}
    for i, p in ipairs(parts) do
        local votes = {}
        for _, t in ipairs(p.talents) do
            local idx = known[t.name:lower()]
            if idx then votes[idx] = (votes[idx] or 0) + 1 end
        end
        local best
        for idx, n in pairs(votes) do if not used[idx] and (not best or n > votes[best]) then best = idx end end
        p.index = best
        if best then used[best] = true end
    end
    for i, p in ipairs(parts) do
        if not p.index then
            p.index = (not used[i]) and i or nil
            for j = 1, 3 do if not p.index and not used[j] then p.index = j end end
            used[p.index] = true
        end
    end
    table.sort(parts, function(a, b) return a.index < b.index end)
    for _, p in ipairs(parts) do p.name = specName(p.index) or ("Tree " .. p.index) end
    return parts
end

-- Returns { trees = { {name, points, talents = { {name, rank, max} } } }, unspent }
-- or nil when no talent trees can be read on this client.
-- Talent trees are cached: reading Forever's 53-node tree takes four API
-- calls per node. Cleared when talents change.
local talentCache
-- Every event that can mean a talent changed. The game can still report the
-- old ranks for a moment after them (in game, 2026-12-06: a point spent and
-- applied didn't show), so the trees are read again a little later too, and
-- TALENTS_READ tells the pages.
C.TalentEvents = { "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED",
    "TRAIT_CONFIG_LIST_UPDATED", "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_LEVEL_UP",
    "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_SPECIALIZATION_CHANGED" }
for _, ev in ipairs(C.TalentEvents) do
    ns:On(ev, function()
        talentCache = nil
        -- (Developer builds: which of these this client sends, newest first.)
        if ns.dev and ns.db then
            ns.db.diag = ns.db.diag or {}
            local l = ns.db.diag.talentEvents or {}
            table.insert(l, 1, date("%H:%M:%S") .. " " .. ev)
            for i = #l, 16, -1 do l[i] = nil end
            ns.db.diag.talentEvents = l
        end
        ns:Debounce("talents-recheck", 1.5, function()
            talentCache = nil
            ns:Fire("TALENTS_READ")
        end)
    end)
end
function C.GetTalentTrees()
    -- Not cached while empty: talent data can arrive a moment after login.
    if not talentCache then talentCache = readTalentTrees() end
    return talentCache
end

local function readTalentTreesImpl()
    local modern = traitTalents()
    if modern then return modern end
    if not (GetNumTalentTabs and GetTalentTabInfo) then return end
    local n = GetNumTalentTabs()
    if not n or n == 0 then return end
    local trees = {}
    for t = 1, n do
        local a, b, c, _, e = GetTalentTabInfo(t)
        local name, points
        if type(a) == "number" then  -- (id, name, description, icon, pointsSpent, ...)
            name, points = b, e
        else                         -- (name, icon, pointsSpent, ...)
            name, points = a, c
        end
        local tree = { name = name, points = tonumber(points) or 0, talents = {} }
        if GetNumTalents and GetTalentInfo then
            for i = 1, (GetNumTalents(t) or 0) do
                local tname, icon, tier, col, rank, max = GetTalentInfo(t, i)
                if tname then tree.talents[#tree.talents + 1] = { name = tname, icon = icon, rank = rank or 0, max = max or 0, tier = tier or 0, col = col or 0 } end
            end
            local sum = 0
            for _, tl in ipairs(tree.talents) do sum = sum + tl.rank end
            if sum > tree.points then tree.points = sum end
        end
        trees[t] = tree
    end
    local unspent
    if UnitCharacterPoints then unspent = UnitCharacterPoints("player")
    elseif GetUnspentTalentPoints then unspent = GetUnspentTalentPoints() end
    local total = 0
    for _, t in ipairs(trees) do total = total + #t.talents end
    if total == 0 then return end  -- functions exist but return nothing on this client
    return { trees = trees, unspent = unspent }
end
readTalentTrees = readTalentTreesImpl

-- What talent APIs this client has, for /ca talentdebug.
function C.TalentDiagnostics()
    local out = {}
    local function add(k, v) out[#out + 1] = k .. ": " .. tostring(v) end
    add("GetNumTalentTabs", GetNumTalentTabs and (GetNumTalentTabs() or "nil") or "missing")
    add("UnitCharacterPoints", UnitCharacterPoints and UnitCharacterPoints("player") or "missing")
    add("C_ClassTalents", C_ClassTalents and "yes" or "missing")
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
        local id = C_ClassTalents.GetActiveConfigID()
        add("active config", id)
        local cfg = id and C_Traits and C_Traits.GetConfigInfo(id)
        if cfg and cfg.treeIDs then
            for _, t in ipairs(cfg.treeIDs) do add("  tree " .. t .. " nodes", #(C_Traits.GetTreeNodes(t) or {})) end
        end
    end
    local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
    add("specialization", getSpec and (getSpec() or "nil") or "missing")
    return out
end

-- Modern specialization fallback: returns name, role ("TANK"/"HEALER"/"DAMAGER").
function C.GetSpecialization()
    local getSpec = (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization) or GetSpecialization
    local getInfo = (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo) or GetSpecializationInfo
    if not (getSpec and getInfo) then return end
    local idx = getSpec()
    if not idx or idx == 0 then return end
    local _, name, _, _, role = getInfo(idx)
    return name, role, idx
end

----------------------------------------------------------------------
-- Quest log
----------------------------------------------------------------------
-- Returns a list of { title, level, questID, complete, header }
function C.GetQuests()
    local out = {}
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local n = C_QuestLog.GetNumQuestLogEntries()
        local zone   -- the quest log's heading above each quest (its zone)
        for i = 1, n do
            local q = C_QuestLog.GetInfo(i)
            if q and not q.isHidden then
                local complete = false
                if not q.isHeader and q.questID and C_QuestLog.IsComplete then
                    complete = C_QuestLog.IsComplete(q.questID)
                end
                if q.isHeader then zone = q.title end
                out[#out + 1] = { title = q.title, level = q.level, questID = q.questID, zone = not q.isHeader and zone or nil,
                                  header = q.isHeader, complete = complete, group = q.suggestedGroup }
            end
        end
        return out
    end
    if GetNumQuestLogEntries and GetQuestLogTitle then
        local zone
        for i = 1, GetNumQuestLogEntries() do
            local title, level, group, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
            if title then
                if isHeader then zone = title end
                out[#out + 1] = { title = title, level = level, questID = questID, header = isHeader, zone = not isHeader and zone or nil,
                                  complete = (isComplete == 1 or isComplete == true), group = group }
            end
        end
    end
    return out
end

function C.QuestRewardXP(questID)
    -- The old API only reports the selected quest, so only trust the modern one.
    if not (C_QuestLog and C_QuestLog.GetInfo) or not GetQuestLogRewardXP or not questID then return 0 end
    local ok, xp = pcall(GetQuestLogRewardXP, questID)
    return ok and xp or 0
end
