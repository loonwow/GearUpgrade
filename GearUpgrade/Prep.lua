-- Level 60 prep: the best gear you can work toward for level 60, per slot, scored for your current spec at
-- level 60, from three sources:
--   dungeon drops and dungeon quest rewards (the Dungeon Journal addon's loot tables, if it's installed)
--   the auction house (the gear list's scan: anything up to level 60, at TSM's price)
-- Read-only: it reads other addons' tables and item stats, nothing else. Built in the background, a few items
-- a frame, out of combat only.
local ADDON, R = ...
local format, floor, min, max = string.format, math.floor, math.min, math.max

R.PREP_MIN_DUNGEON_LEVEL = 55      -- dungeons whose range reaches at least this level
R.BOSS_HIT_CAP = 8                 -- melee hit to stop missing level 63 bosses on Forever (one weapon; player guides
                                   -- method.gg, conquestcapped.com, destructoid agree on 8%, Nov-Dec 2026; Classic was 9%)
R.PREP_PER_SLOT = 3

--- the level the "target" view plans for: 60 by default; a twink sets its cap (GearUpgradeDB.targetLevel)
function R.TargetLevel()
    local t = tonumber(GearUpgradeDB and GearUpgradeDB.targetLevel)
    return (t and t >= 1 and t <= 80) and floor(t) or 60
end

local prep = { state = "idle", items = {}, done = 0, total = 0, results = {}, spec = nil }
R.Prep = prep

local SLOT_NAMES = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs",
    [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket",
    [15] = "Back", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged" }
R.SLOT_NAMES = SLOT_NAMES

local function journal()
    local ns = rawget(_G, "ForeverDungeonJournal_NS")
    return type(ns) == "table" and type(ns.DB) == "table" and ns.DB or nil
end

-- the quest list (QuestRewards.lua): every quest you could take by the target level whose reward you could wear then.
-- A quest's own level can be far above that (bring help); what matters is the level needed to take it and to equip it.
local ALLIANCE_MASK, HORDE_MASK = 77, 178          -- Human, Dwarf, Night Elf, Gnome / Orc, Undead, Tauren, Troll
local CLASS_BIT = { WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16, SHAMAN = 64, MAGE = 128, WARLOCK = 256, DRUID = 1024 }
local function shares(a, b)          -- do two bit masks have a bit in common?
    while a > 0 and b > 0 do
        if a % 2 == 1 and b % 2 == 1 then return true end
        a, b = floor(a / 2), floor(b / 2)
    end
    return false
end

local function questCandidates(add)
    local T = R.TargetLevel()
    local side = (UnitFactionGroup and UnitFactionGroup("player")) == "Alliance" and ALLIANCE_MASK or HORDE_MASK
    local _, class = UnitClass("player")
    local done = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    for _, q in ipairs(R.QUEST_REWARDS or {}) do
        local id, need, level, races, classes, skill, name, giver, items =
            q[1], q[2], q[3], q[4], q[5], q[6], q[7], q[8], q[9]
        if need <= T and (races == 0 or shares(races, side)) and (classes == 0 or shares(classes, CLASS_BIT[class] or 0))
           and not (done and done(id)) then
            local note = level > T + 2 and format("level %d quest, bring help", level) or format("level %d quest", max(level, need))
            if skill ~= 0 then note = note .. ", needs a profession" end
            local source = format("Quest: %s (%s%s)", name, note, giver ~= "" and (", from " .. giver) or "")
            for _, item in ipairs(items) do
                local m = R.QUEST_REWARD_ITEMS[item]
                -- weapons, shields and relics your class can never use aren't even looked up
                local never = m and R.CanUse and (m[1] == 2 or m[2] >= 6) and not R.CanUse(m[1], m[2])
                local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
                local exists = not instant or instant(item)          -- (not every classic reward is in this game)
                if m and m[3] <= T and not never and exists then add(item, source) end
            end
        end
    end
end

--- every candidate: { id, source } from dungeons near the target level (and their quests), and the quest list
local function candidates()
    local out, seen = {}, {}
    local function add(id, source)
        id = tonumber(id)
        if id and not seen[id] then seen[id] = true out[#out + 1] = { id = id, source = source } end
    end
    for dungeon, d in pairs(journal() or {}) do
        local lvl = type(d) == "table" and type(d.level) == "string" and d.level or ""
        local lo, hi = tonumber(lvl:match("^(%d+)")), tonumber(lvl:match("%-(%d+)"))
        local T = R.TargetLevel()
        -- a dungeon is worth a look when its top level is near the target and its entry level isn't far above it
        -- (a few levels above can be done with help)
        if hi and hi >= T - 5 and (lo or hi) <= T + 8 then
            for _, b in ipairs(d.bosses or {}) do
                for _, l in ipairs(b.loot or {}) do
                    if type(l) == "table" and (l[4] or 0) >= 3 then add(l[1], format("%s: %s", dungeon, b.name or "?")) end
                end
            end
            for _, q in ipairs(d.quests or {}) do
                for _, l in ipairs(q.rewardItems or {}) do
                    if type(l) == "table" then add(l[1], format("Quest: %s (%s)", q.name or "?", dungeon)) end
                end
            end
        end
    end
    questCandidates(add)
    return out
end

-- level-60 weights for your spec (RestedXP's 50-60 set, or the Holy set), used while scoring
local function weights60()
    local T = R.TargetLevel()
    local U = R.UserWeights and R.UserWeights()
    if U then return U end
    local spec = R.MySpec and R.MySpec()
    local _, class = UnitClass("player")
    if spec == "Holy" and class == "PALADIN" and R.HolyWeights then return R.HolyWeights() end
    local className = class and (class:sub(1, 1) .. class:sub(2):lower()) or ""
    return R.PickWeights(spec, className, T)
end

R.Weights60 = weights60

local runner = CreateFrame("Frame")
runner:Hide()
local retries, again, waitUntil = {}, {}, nil

local function step()
    for _ = 1, 15 do
        local c = table.remove(prep.items)
        if not c and #again > 0 then
            waitUntil = waitUntil or GetTime() + 1
            if GetTime() < waitUntil then return end
            waitUntil, prep.items, again = nil, again, {}
            return
        end
        if not c then
            prep.state = "done"
            if R.PrepChanged then R.PrepChanged() end
            return true
        end
        prep.done = prep.done + 1
        local link = "item:" .. c.id
        local ratio, slot, minLevel, gain, empty = R.WithWeights(prep.weights, R.At60, R.CompareToWorn, link)
        if ratio == nil and slot == "loading" then
            retries[c.id] = (retries[c.id] or 0) + 1
            if retries[c.id] <= 8 then
                if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, c.id) end
                again[#again + 1] = c                 -- (looked at again after a short wait: loading takes a moment)
                prep.done = prep.done - 1
            end
        elseif ratio and ratio > 1.0 and (minLevel or 0) <= R.TargetLevel() then
            -- hit against level 60 bosses: full value up to the boss cap, little past it (the plain score counts
            -- every point of hit the same). Base: your hit now, minus what the worn item in that slot gives.
            local W = prep.weights
            local wHit = W and W[R.HIT_KEY]
            if R.TargetLevel() >= 58 and wHit and wHit > 0 and R.HitValue and R.HitNow and R.ItemStats and type(slot) == "number" then
                local function hitOf(l) local t = l and R.ItemStats(l) return t and t[R.HIT_KEY] or 0 end
                local hNew, hOld = hitOf(link), hitOf(GetInventoryItemLink and GetInventoryItemLink("player", slot))
                if hNew ~= hOld then
                    local base = R.HitNow() - hOld
                    local cap = R.BOSS_HIT_CAP
                    local capped = R.HitValue(base + hNew, cap, wHit) - R.HitValue(base + hOld, cap, wHit)
                    gain = (gain or 0) + capped - wHit * (hNew - hOld)
                end
            end
        end
        if ratio and ratio > 1.0 and (minLevel or 0) <= R.TargetLevel() and (gain or 0) > 0 then
            local name, fullLink, _, _, _, _, _, _, _, icon = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link)
            prep.results[#prep.results + 1] = { id = c.id, link = fullLink or link, name = name, icon = icon, slot = slot,
                gain = gain or 0, ratio = ratio, empty = empty, source = c.source, minLevel = minLevel or 0, cost = c.cost }
        end
    end
end

R.PrepStep = step          -- (also used by the test harness)
runner:SetScript("OnUpdate", function(self)
    if InCombatLockdown() then return end
    local ok, finished = pcall(step)
    if not ok then
        prep.state, prep.why = "blocked", tostring(finished)
        self:Hide()
    elseif finished then
        self:Hide()
    end
end)

--- start (or restart) building the list
function R.PrepStart()
    prep.weights = weights60()
    if not prep.weights then prep.state, prep.why = "blocked", "no stat weights for your class at that level" return end
    prep.items = candidates()
    local listed = {}
    for _, c in ipairs(prep.items) do listed[c.id] = true end
    -- the auction house: what the gear scan found, any level up to 60
    -- (not looked through yet this session: do that now, and build this list again when it's there)
    local scan = R.GearScan
    if scan and scan.state == "idle" and R.GearStart then R.GearStart() end
    prep.auctions = scan and scan.at
    for _, r in ipairs(scan and scan.results or {}) do
        if (r.minLevel or 0) <= R.TargetLevel() and not listed[r.id] then prep.items[#prep.items + 1] = { id = r.id, source = "Auction house", cost = r.cost } end
    end
    prep.total, prep.done, prep.results, prep.spec = #prep.items, 0, {}, R.MySpec and R.MySpec()
    wipe(retries) again, waitUntil = {}, nil
    prep.state = (#prep.items > 0) and "scanning" or "done"
    if #prep.items == 0 and not journal() then
        prep.why = "install the Dungeon Journal addon for dungeon loot"
    end
    runner:Show()
end

function R.GearDone() if prep.state ~= "idle" and prep.auctions ~= R.GearScan.at then R.PrepStart() end end

--- the list: per slot, the best few (sorted by how much they add), slots in paper-doll order
function R.PrepPicks()
    local bySlot = {}
    for _, r in ipairs(prep.results) do
        local k = r.slot
        if k == 12 then k = 11 elseif k == 14 then k = 13 end        -- rings and trinkets share a list
        bySlot[k] = bySlot[k] or {}
        table.insert(bySlot[k], r)
    end
    local out = {}
    for _, slot in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 13, 16, 17, 18 }) do
        local t = bySlot[slot]
        if t then
            table.sort(t, function(a, b) return a.gain > b.gain end)
            out[#out + 1] = { slot = slot, name = SLOT_NAMES[slot], items = { unpack(t, 1, min(#t, R.PREP_PER_SLOT)) } }
        end
    end
    return out
end

-- rebuild when your spec changes (scores are per spec)
local ev = CreateFrame("Frame")
ev:RegisterEvent("CHARACTER_POINTS_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_TALENT_UPDATE")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:SetScript("OnEvent", function()
    if prep.state ~= "idle" then
        C_Timer.After(2, function() if prep.state ~= "idle" then R.PrepStart() end end)
    end
end)
