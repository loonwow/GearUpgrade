-- Your talents and the Legacy trees, the way this client keeps them: as "traits" (one tree with three columns), not as the old talent
-- tabs. Read only, and only what the game's own talent window reads. (GetTalentTabInfo doesn't exist on this client.)
local ADDON, R = ...

local function call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f, ...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end

--- the name of a talent or Legacy perk, from its definition
function R.TraitName(def)
    if type(def) ~= "table" then return nil end
    local name = def.overrideName
    if issecretvalue and issecretvalue(name) then name = nil end
    if type(name) == "string" and name ~= "" then return name end
    local id = def.overriddenSpellID or def.spellID
    if not id then return nil end
    name = call(C_Spell and C_Spell.GetSpellName, id)
    if type(name) ~= "string" or name == "" then name = call(GetSpellInfo, id) end
    if type(name) == "table" then name = name.name end
    if type(name) == "string" and name ~= "" then return name end
end

-- the talents in use now: with two sets of talents, the active one
local function config()
    local S = C_SpecializationInfo
    local group = call(S and S.GetActiveSpecGroup) or call(GetActiveTalentGroup)
    local cfg = group and call(S and S.GetCombatConfigIDForSpecGroup, group)
    return cfg or call(C_ClassTalents and C_ClassTalents.GetActiveConfigID)
end

local function read()
    local T = C_Traits
    local cfg = T and config()
    local info = cfg and call(T.GetConfigInfo, cfg)
    for _, tree in ipairs(type(info) == "table" and info.treeIDs or {}) do
        -- the three columns, left to right
        local cols, byId = {}, {}
        for k, d in pairs(call(T.GetGroupDisplayInfoByTreeID, tree) or {}) do
            local id = type(d) == "table" and (d.groupID or d.traitGroupID or d.ID or d.id or type(k) == "number" and k)
            if id and type(d.orderIndex) == "number" then cols[#cols + 1] = { id = id, order = d.orderIndex, n = 0 } byId[id] = cols[#cols] end
        end
        if #cols == 3 then
            table.sort(cols, function(a, b) return a.order < b.order end)
            for _, node in ipairs(call(T.GetTreeNodes, tree) or {}) do
                local n = call(T.GetNodeInfo, cfg, node)
                local pts = type(n) == "table" and (n.ranksPurchased or n.currentRank) or 0
                if type(pts) == "number" and pts > 0 then
                    for _, g in ipairs(n.groupIDs or {}) do if byId[g] then byId[g].n = byId[g].n + pts break end end
                end
            end
            return { cols[1].n, cols[2].n, cols[3].n }
        end
    end
end

local cache, at = nil, -1e9
--- points in each of your three talent trees, left to right: { 0, 11, 32 }; nil when the game doesn't say
function R.TalentPoints()
    if GetTime() - at > 30 then
        local ok, v = pcall(read)
        cache, at = ok and v or nil, GetTime()
    end
    return cache
end

-- your talents changed, or you switched to your other set: score gear for the new spec (unless you picked one yourself)
local f = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
local last, waiting
f:SetScript("OnEvent", function()
    at = -1e9
    if waiting then return end
    waiting = true
    C_Timer.After(1.5, function()                     -- (the new talents take a moment to show)
        waiting, at = nil, -1e9
        local now = R.MySpec and R.MySpec()
        if now == last then return end
        local first = last == nil
        last = now
        if R.SpecChanged then R.SpecChanged() end
        if first then return end
        if R.GearScan and R.GearScan.state ~= "idle" and R.GearStart then R.GearStart() end
        if R.GearChanged then R.GearChanged() end
        if R.RoadLater then R.RoadLater(5) end
    end)
end)
