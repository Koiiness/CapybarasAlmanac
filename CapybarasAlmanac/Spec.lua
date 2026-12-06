-- Spec: your talents as the game reports them (Forever's own trees), the
-- tree that belongs to your spec, what you can take next there, and a
-- reminder about unspent points.
local _, ns = ...
local C, D = ns.C, ns.Data
local S = {}
ns.Spec = S

local function firstWord(s) return s and s:lower():match("^(%a+)") end

-- Talent builds and the "why" for each talent are kept only for your class
-- (about 130 KB less in memory): a character's class never changes.
function S.TrimStatic(class)
    if not class then return end
    for _, t in ipairs({ D.ForeverBuilds, D.TalentWhy }) do
        if type(t) == "table" and t[class] then
            for c in pairs(t) do if c ~= class then t[c] = nil end end
        end
    end
end
ns:Listen("READY", function() S.TrimStatic(ns.char and ns.char.class) end)

-- Which of the game's trees belongs to this spec: by name, then by the
-- talents it contains, then by tab position.
local function treeForSpec(trees, spec, class)
    for i, t in ipairs(trees) do
        if t.name and firstWord(t.name) == firstWord(spec.name) then return i end
    end
    local lookup = ns:TalentTreeMap()
    local best, bestHits = nil, 0
    for i, t in ipairs(trees) do
        local hits = 0
        for _, tl in ipairs(t.talents) do
            if lookup[tl.name:lower()] == spec.tree then hits = hits + 1 end
        end
        if hits > bestHits then best, bestHits = i, hits end
    end
    if best then return best end
    if #trees == 3 then return spec.tree end
    if #trees == 1 then return 1 end
end

local applyGuide  -- defined below; declared here so S.Report can call it

-- Returns a report table used by the UI and /ca spec.
function S.Report()
    local class = ns.char.class
    local spec, manual, how, guess = ns:GetSpec()
    local r = { spec = spec, manual = manual, how = how, guess = guess, role = ns:SpecLabel() }
    local talents = C.GetTalentTrees()
    if not talents then
        r.modern = true
        r.specName = C.GetSpecialization()
        return r
    end
    r.trees = talents.trees
    r.unspent = talents.unspent or 0
    r.specTree = treeForSpec(talents.trees, spec, class)
    -- Next picks: talents in your spec's tree not yet maxed, top rows first.
    local tree = r.specTree and talents.trees[r.specTree]
    r.next = {}
    if tree then
        for _, t in ipairs(tree.talents) do
            if t.rank < t.max then
                -- Classic rule: each row needs 5 more points in the tree. Forever's
                -- modern trees report availability directly.
                local open
                if t.available ~= nil then open = t.available
                else open = tree.points >= (math.max(1, t.tier or 1) - 1) * 5 end
                r.next[#r.next + 1] = { name = t.name, rank = t.rank, max = t.max, tier = t.tier or 0, col = t.col or 0, open = open }
            end
        end
        table.sort(r.next, function(a, b)
            if a.open ~= b.open then return a.open end
            if a.tier ~= b.tier then return a.tier < b.tier end
            return a.col < b.col
        end)
    end
    applyGuide(r, class)
    return r
end

-- Our builds come in three play styles (Settings, per character: mostly
-- solo, mostly in groups, both). A style can say { same_as = "solo" } to share another's build.
local STYLE_LABEL = { solo = "mostly solo play", group = "mostly group play", both = "solo and group play" }
function S.BuildFor(class, specName)
    local all = D.ForeverBuilds[class] and D.ForeverBuilds[class][specName]
    if not all then return end
    if all.order then return all end   -- a single build for every style
    local style = ns:PlayStyle()
    local b = all[style]
    if not b then
        for _, other in ipairs({ "both", "solo", "group" }) do
            if all[other] then b, style = all[other], other break end
        end
    end
    -- "same_as" shares another style's build; the label stays the style
    -- you chose (the build is meant for it too).
    for _ = 1, 3 do
        if b and b.same_as then b = all[b.same_as] else break end
    end
    if b and b.order then return b, style end
end
function S.StyleLabel(style) return STYLE_LABEL[style or "both"] end

-- Walks the Forever build for your spec and finds where you are in it.
-- Fills r.guide = { build, steps = { {name, target, rank, max, open, found, tree} }, best, bestInTree }
function applyGuide(r, class)
    local build, style = S.BuildFor(class, r.spec.name)
    if not build then return end
    local have, rowOf, treeOf = {}, {}, {}
    for _, tree in ipairs(r.trees) do
        -- Rows: the game gives each talent's height; the distinct heights,
        -- top to bottom, are rows 1-7 (row N opens after (N-1) x 5 points).
        local ys, seen = {}, {}
        for _, t in ipairs(tree.talents) do
            if t.tier and not seen[t.tier] then seen[t.tier] = true ys[#ys + 1] = t.tier end
        end
        table.sort(ys)
        local rowIndex = {}
        for i, v in ipairs(ys) do rowIndex[v] = i end
        for _, t in ipairs(tree.talents) do
            have[t.name:lower()] = t
            rowOf[t], treeOf[t] = rowIndex[t.tier], tree
        end
    end
    local whyFor = D.TalentWhy and D.TalentWhy[class] or {}
    local lookup = ns:TalentTreeMap()
    local target, steps = {}, {}
    for entry in build.order:gmatch("[^,]+") do
        local name, pts = entry:match("^%s*(.-):(%d+)%s*$")
        if name then
            local key = name:lower()
            local from = (target[key] or 0) + 1
            target[key] = (target[key] or 0) + tonumber(pts)
            local t = have[key]
            local rank = t and t.rank or 0
            -- The guide's named alternative (e.g. Benediction for Deflection):
            -- points there count as this step done.
            local altName = build.alts and build.alts[name]
            local alt = altName and have[altName:lower()]
            local viaAlt = alt and alt.rank >= target[key] and rank < target[key]
            if viaAlt then rank = target[key] end
            -- Locked: how many more points that tree needs first (row N opens
            -- after (N-1) x 5 points in that tree).
            local needPts
            if t and rowOf[t] and treeOf[t] then
                needPts = (rowOf[t] - 1) * 5 - (treeOf[t].points or 0)
                if needPts <= 0 then needPts = nil end
            end
            local open
            if t == nil then open = true
            elseif t.available ~= nil then open = t.available
            else open = needPts == nil end   -- the game didn't say: use the row rule
            steps[#steps + 1] = { name = name, target = target[key], from = math.max(from, rank + 1), rank = rank, max = t and t.max or target[key],
                                  viaAlt = viaAlt and altName or nil, found = t ~= nil, open = open, tree = lookup[key],
                                  needPts = needPts, treeName = t and treeOf[t] and treeOf[t].name,
                                  note = (build.notes and build.notes[name]) or whyFor[name] }
        end
    end
    local g = { build = build, style = style, steps = steps, remaining = {} }
    -- "Filler" picks only open the next row. If you already have the points
    -- (you took things in another order), go straight to the next real pick.
    local function filler(st) return st.note and st.note:find("^Filler") ~= nil end
    for _, st in ipairs(steps) do
        if st.found and st.rank < st.target then g.remaining[#g.remaining + 1] = st end
    end
    -- The first open step in build order. A filler is skipped only when the
    -- real pick right after it (the one it was there to open) is open already.
    local function leadOf(inTree)
        local list = {}
        for _, st in ipairs(g.remaining) do
            if not inTree or st.tree == r.spec.tree then list[#list + 1] = st end
        end
        for i, st in ipairs(list) do
            if st.open then
                if filler(st) then
                    for j = i + 1, #list do
                        local nxt = list[j]
                        if not filler(nxt) then
                            if nxt.open then return nxt end
                            break
                        end
                    end
                end
                return st
            end
        end
    end
    g.best = leadOf(false)
    g.bestInTree = leadOf(true)
    -- You chose your spec yourself: lead with that tree's pick (the build's
    -- own pick is kept). Play style already picked the right build.
    local _, chosen = ns:GetSpec()
    local stay = chosen
    g.guidePick = g.best
    if stay and g.best and g.best.tree ~= r.spec.tree and g.bestInTree then g.best = g.bestInTree end
    r.guide = g
end

-- What the build says about one talent, for its tooltip in WoW's talent tree.
-- No Forever build for this spec: point to the deepest open talent in your
-- tree (the same pick the Talents page leads with).
local function noBuildAdvice(r, key)
    local specName = r.spec and r.spec.name or "spec"
    local pick
    for _, t in ipairs(r.next or {}) do
        if t.open and (not pick or (t.tier or 0) > (pick.tier or 0)) then pick = t end
    end
    if pick and pick.name:lower() == key then
        return "A good next point: the deepest talent open in your " .. specName .. " tree. (No Forever build for " .. specName .. " yet.)", 0.3, 1, 0.3
    end
    for _, t in ipairs(r.next or {}) do
        if t.name:lower() == key then
            if t.open then return "Open in your " .. specName .. " tree.", 0.85, 0.85, 0.85 end
            return "In your " .. specName .. " tree; opens after more points there.", 0.6, 0.6, 0.6
        end
    end
    for i, tree in ipairs(r.trees or {}) do
        for _, t in ipairs(tree.talents or {}) do
            if t.name:lower() == key then
                if i == r.specTree then return "Maxed.", 0.6, 0.6, 0.6 end
                return "Outside your " .. specName .. " tree.", 0.6, 0.6, 0.6
            end
        end
    end
end
local reportCache, reportAt = nil, 0
function S.TalentAdvice(name)
    if not name then return end
    if not reportCache or GetTime() - reportAt > 2 then
        local ok, r = pcall(S.Report)
        reportCache, reportAt = ok and r or nil, GetTime()
    end
    local r = reportCache
    if not r then return end
    local g = r.guide
    local key = name:lower()
    if not g then return noBuildAdvice(r, key) end
    if g.best and g.best.name:lower() == key then
        return "Take this next: it's your build's next pick (rank " .. (g.best.rank + 1) .. " of " .. g.best.max .. ").", 0.3, 1, 0.3
    end
    for i, s in ipairs(g.remaining) do
        if s.name:lower() == key then
            if g.guidePick == s and g.best ~= s then
                return "Your build's own next pick; you chose " .. r.spec.name .. ", so that tree's pick comes first.", 0.85, 0.85, 0.85
            end
            local why = s.note and (" " .. s.note .. ".") or ""
            return "Later in your build (" .. s.target .. " point" .. (s.target == 1 and "" or "s") .. " in it)." .. why, 0.85, 0.85, 0.85
        end
    end
    for _, s in ipairs(g.steps) do
        if s.name:lower() == key then return "Done: your build has what it needs here.", 0.6, 0.6, 0.6 end
    end
    for main, alt in pairs(g.build.alts or {}) do
        if alt:lower() == key then return "The guide's alternative to " .. main .. ": either one is fine.", 0.85, 0.85, 0.85 end
    end
    -- Only for real talents (spellbook spells share this window on the modern client).
    for _, tree in ipairs(r.trees or {}) do
        for _, t in ipairs(tree.talents or {}) do
            if t.name:lower() == key then return "Not part of your build (" .. g.build.name .. ").", 0.6, 0.6, 0.6 end
        end
    end
end

-- Add that line to talent tooltips in WoW's talent window.
-- Forever's talent window is the modern one (talent nodes, mostly unnamed
-- frames inside PlayerSpellsFrame), so we recognise its buttons by their node
-- methods, and read the talent's name from the tooltip's title line.
local done   -- the tooltip's title we already added a line for
local function talentLine(tooltip, name)
    if not name or done == name then return end
    done = name
    local text, r, g, b = S.TalentAdvice(name)
    ns.db.diag = ns.db.diag or {}
    local d = ns.db.diag.talentHover or {}
    ns.db.diag.talentHover = d
    d.name, d.advice, d.t = name, text or "(none)", date("%H:%M:%S")
    if text then
        tooltip:AddLine(" ")
        tooltip:AddLine("|cff7fd4ffAlmanac:|r " .. text, r, g, b, true)
        tooltip:Show()
    end
end
local function isTalentButton(f)
    if not f then return false end
    if f.GetNodeID or f.nodeID or f.GetNodeInfo or f.GetDefinitionID or f.GetEntryID then return true end
    -- The talent tree only (not the spellbook beside it in PlayerSpellsFrame).
    local talents = _G.PlayerSpellsFrame and _G.PlayerSpellsFrame.TalentsFrame
    for _ = 1, 8 do
        if not f then return false end
        if talents and f == talents then return true end
        local n = f.GetName and f:GetName()
        if n and (n:find("ClassTalentFrame") or n:find("PlayerTalentFrame")) then return true end
        f = f.GetParent and f:GetParent()
    end
    return false
end
local function ownerChain(f)
    local out = {}
    for _ = 1, 6 do
        if not f then break end
        out[#out + 1] = (f.GetName and f:GetName()) or (f.GetDebugName and f:GetDebugName()) or "?"
        f = f.GetParent and f:GetParent()
    end
    return table.concat(out, " < ")
end
local function titleOf(tooltip)
    local fs = _G[tooltip:GetName() .. "TextLeft1"]
    return fs and fs:GetText()
end
ns:Listen("READY", function()
    -- Classic-style talent frame.
    if GameTooltip.SetTalent then
        hooksecurefunc(GameTooltip, "SetTalent", function(self, tab, index)
            local name = GetTalentInfo and GetTalentInfo(tab, index)
            pcall(talentLine, self, name)
        end)
    end
    GameTooltip:HookScript("OnTooltipCleared", function() done = nil end)
    GameTooltip:HookScript("OnHide", function() done = nil end)
    -- Modern talent tree: whatever builds the tooltip, check once it shows.
    local function check(tooltip)
        local owner = tooltip.GetOwner and tooltip:GetOwner()
        if not isTalentButton(owner) then return end
        local ok, why = pcall(function()
            ns.db.diag = ns.db.diag or {}
            ns.db.diag.talentHover = ns.db.diag.talentHover or {}
            ns.db.diag.talentHover.owner = ownerChain(owner)
            talentLine(tooltip, titleOf(tooltip))
        end)
        if not ok then ns:LogError("talent tooltip", why) end
    end
    local function later(tooltip)
        if not isTalentButton(tooltip.GetOwner and tooltip:GetOwner()) then return end
        C_Timer.After(0, function() if tooltip:IsShown() then check(tooltip) end end)
    end
    GameTooltip:HookScript("OnShow", later)
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
        -- After the talent window finishes writing the tooltip (it adds the
        -- description after the title), so our line goes at the bottom.
        pcall(TooltipDataProcessor.AddTooltipPostCall, TooltipDataProcessor.AllTypes or "ALL", function(tooltip)
            if tooltip == GameTooltip then later(tooltip) end
        end)
    end
end)

-- The best talent to take next: from the Forever build when there is one,
-- otherwise the first open talent in your spec's tree.
function S.NextPick(r)
    if r.guide then return r.guide.best end
    for _, t in ipairs(r.next or {}) do
        if t.open then return t end
    end
end

-- Saved so the talent setup can be checked from outside the game.
function S.SaveDiagnostics()
    local lines = C.TalentDiagnostics()
    local talents = C.GetTalentTrees()
    for i, t in ipairs(talents and talents.trees or {}) do
        local names = {}
        for _, tl in ipairs(t.talents) do names[#names + 1] = string.format("%s %d/%d r%s c%s", tl.name, tl.rank, tl.max, tostring(tl.tier), tostring(tl.col)) end
        lines[#lines + 1] = string.format("tree %d '%s' points %d: %s", i, tostring(t.name), t.points, table.concat(names, ", "))
    end
    local spec, manual, how = ns:GetSpec()
    lines[#lines + 1] = "spec: " .. spec.name .. (manual and " (manual)" or "") .. ", " .. tostring(how)
    ns.db.diag = ns.db.diag or {}
    ns.db.diag.talents = { t = date("%Y-%m-%d %H:%M"), lines = lines }
    -- One tree per class too, kept across logins: the tests check our builds
    -- against Forever's real trees (tests/fixtures/forever_<class>_tree.txt),
    -- so logging in once on each class collects them all.
    local class = ns.char and ns.char.class
    if class and talents and talents.trees and #talents.trees > 0 then
        ns.db.diag.talentTrees = ns.db.diag.talentTrees or {}
        ns.db.diag.talentTrees[class] = { t = date("%Y-%m-%d %H:%M"), level = UnitLevel("player"), lines = lines }
    end
    return lines
end

ns:Command("talentdebug", "print (and save) what the game reports about your talents", function()
    ns:Print("talent check (also saved for troubleshooting):")
    for _, line in ipairs(S.SaveDiagnostics()) do print("  " .. line) end
end)

local function nag()
    if not ns.char then return end
    if ns.dev then pcall(S.SaveDiagnostics) end   -- (developer builds only; players' saves drop it)
    local r = S.Report()
    if r.unspent and r.unspent > 0 then
        local pick = S.NextPick(r)
        ns:Print(string.format("you have %d unspent talent point%s.%s", r.unspent, r.unspent > 1 and "s" or "",
            pick and (" Next in " .. r.spec.name .. ": |cffffff00" .. pick.name .. "|r.") or ""))
    end
end

-- The level-up card already suggests the next talent; chat only when cards are off.
ns:On("PLAYER_LEVEL_UP", function()
    if ns.db.settings.celebrate ~= false then return end
    C_Timer.After(2, nag)
end)
-- At login, just save the diagnostics quietly (no reminder in chat). Only in
-- developer builds: players' saves throw ns.db.diag away at logout.
ns:Listen("READY", function()
    if ns.dev then C_Timer.After(8, function() pcall(S.SaveDiagnostics) end) end
end)

ns:Command("spec", "show your spec, talents and what to take next", function()
    local r = S.Report()
    ns:Print("gear is scored for " .. r.role .. ", " .. tostring(r.how) .. ".")
    if r.modern then
        print("  The game didn't report talent trees. Run /ca talentdebug.")
        return
    end
    for i, tree in ipairs(r.trees) do
        print(string.format("  %s: %d%s", tree.name or ("Tree " .. i), tree.points, i == r.specTree and "  (your spec)" or ""))
    end
    for i = 1, math.min(5, #r.next) do
        local t = r.next[i]
        print(string.format("    %s %d/%d%s", t.name, t.rank, t.max, t.open and "" or " (locked)"))
    end
    if r.unspent > 0 then print("  Unspent points: " .. r.unspent) end
end)
