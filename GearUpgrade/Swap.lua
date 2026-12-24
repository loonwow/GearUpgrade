-- Spec swap checklist: the best gear you already own (worn, bags, bank) for each of your specs, and what to change.
-- Bank contents: GearUpgrade's own copy from the last time you opened the bank (else Bagnon's saved copy).
-- Lists only: it never moves or equips anything.
local ADDON, R = ...
local format = string.format

local SPECS = { PALADIN = { "Retribution", "Holy" } }
local GEAR_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local SLOT_FOR = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
    INVTYPE_RELIC = { 18 }, INVTYPE_THROWN = { 18 },
}
local function GetInfo(l) return ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(l) end

-- ------------------------------------------------------------------ what you own ---
-- GearUpgrade's own copy of your bank: saved each time you have the bank open (no other addon needed)
local function saveBank()
    if not GearUpgradeCharDB then return end
    local nslots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local link = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
    if not (nslots and link) then return end
    local items = {}
    local bags = { BANK_CONTAINER or -1 }
    local first = (NUM_BAG_SLOTS or 4) + 1
    for b = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do bags[#bags + 1] = b end
    for _, bag in ipairs(bags) do
        for slot = 1, (nslots(bag) or 0) do
            local l = link(bag, slot)
            if l then items[#items + 1] = l end
        end
    end
    GearUpgradeCharDB.bank = { t = time(), items = items }
end
local bankOpen = false
local bev = CreateFrame("Frame")
bev:RegisterEvent("BANKFRAME_OPENED")
bev:RegisterEvent("BANKFRAME_CLOSED")
bev:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
bev:RegisterEvent("BAG_UPDATE_DELAYED")
bev:SetScript("OnEvent", function(_, e)
    if e == "BANKFRAME_OPENED" then bankOpen = true saveBank()
    elseif e == "BANKFRAME_CLOSED" then bankOpen = false
    elseif bankOpen then saveBank() end
end)

--- your bank: GearUpgrade's own copy, else Bagnon's saved copy: { link, where = "bank" }, and whether there is a copy
local function bankItems()
    local out = {}
    local own = GearUpgradeCharDB and GearUpgradeCharDB.bank
    if type(own) == "table" and type(own.items) == "table" then
        for _, l in ipairs(own.items) do out[#out + 1] = { link = l, where = "bank" } end
        return out, true
    end
    local B = rawget(_G, "BrotherBags")
    if type(B) ~= "table" then return out, nil end
    local me = UnitName("player")
    local _, class = UnitClass("player")
    local mine
    for realm, chars in pairs(B) do
        if type(chars) == "table" and realm ~= "account" then
            for id, cache in pairs(chars) do
                if type(id) == "string" and type(cache) == "table" and (id == me or id:sub(1, #me + 1) == me .. " ")
                   and (not cache.class or cache.class == class) then
                    mine = cache
                end
            end
        end
    end
    if not mine then return out, nil end
    local found = false
    for bag, data in pairs(mine) do
        -- bags 0-4 (and the keyring) are your own bags, which the game tells us directly; the rest is bank
        if type(bag) == "number" and (bag < 0 and bag ~= -2 or bag > 4) and type(data) == "table" and type(data.items) == "table" then
            found = true
            for _, v in pairs(data.items) do
                if type(v) == "string" then
                    local payload = v:match("^([%d:]+)")
                    if payload then out[#out + 1] = { link = "item:" .. payload, where = "bank" } end
                end
            end
        end
    end
    return out, found
end

--- everything you could wear: worn, in your bags, in your bank
function R.OwnedGear()
    local out = {}
    for _, slot in ipairs(GEAR_SLOTS) do
        local l = GetInventoryItemLink("player", slot)
        if l then out[#out + 1] = { link = l, where = "worn", slot = slot } end
    end
    local nslots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local info = C_Container and C_Container.GetContainerItemInfo
    for bag = 0, 4 do
        for slot = 1, (nslots and nslots(bag) or 0) do
            local i = info and info(bag, slot)
            local l = i and i.hyperlink
            if l then out[#out + 1] = { link = l, where = "bags", bag = bag, bagSlot = slot } end
        end
    end
    local bank, hasBank = bankItems()
    for _, b in ipairs(bank) do out[#out + 1] = b end
    return out, hasBank
end

-- ------------------------------------------------------------------ the best set ---
local wanted, waiting = {}, false          -- items the game hasn't loaded: one shared timer, a few looks each, then left alone
local WANT_TRIES = 5
--- ask for an item and look again in a moment; true while there is still a reason to wait for it
local function wait(link)
    wanted[link] = (wanted[link] or 0) + 1
    if wanted[link] > WANT_TRIES then return false end
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, tonumber(link:match("item:(%d+)")) or link)
    end
    if not waiting then
        waiting = true
        C_Timer.After(2, function()
            waiting = false
            if R.GearChanged then R.GearChanged() end
        end)
    end
    return true
end

--- is o worth changing to from what is there now? What you wear wins ties and near-ties.
local function better(o, now)
    if not o or o.score <= 0 then return false end
    if not now or now.score <= 0 then return true end
    return o.score >= now.score * (R.GEAR_MIN_UPGRADE or 1.03)
end
local function fits(o, slot)
    for _, s in ipairs(SLOT_FOR[o.equipLoc]) do if s == slot then return true end end
    return false
end

--- the best set of what you own for a spec: { [slot] = owned entry with .score }, the weights, whether something is still
--- loading, and { [slot] = true } for worn items that couldn't be scored yet (no advice for those slots)
function R.BestOwnedSet(spec)
    -- your own spec: the same weights as the Buy list (armor setting, spell damage, measured stats)
    local w = R.MySpec and R.MySpec() == spec and R.Weights and R.Weights() or R.SpecWeights and R.SpecWeights(spec)
    if not w then return nil end
    local cands, worn, unknown, loading = {}, {}, {}, false
    for _, o in ipairs((R.OwnedGear())) do
        local name, _, _, _, minLevel, _, _, _, equipLoc, _, _, classID, subClassID = GetInfo(o.link)
        local slots = equipLoc and SLOT_FOR[equipLoc]
        local score
        -- what you wear always counts, also when it is lighter armor than this spec looks for
        if slots and (o.where == "worn" or ((minLevel or 0) <= UnitLevel("player")
           and R.WithWeights(w, R.CanUse, classID, subClassID, equipLoc))) then
            score = R.WithWeights(w, R.ItemScore, o.link)
            if score then
                o.score, o.equipLoc = score, equipLoc
                cands[#cands + 1] = o
                if o.where == "worn" then worn[o.slot] = o end
            end
        end
        if not name or (slots and o.where == "worn" and not score) then
            if wait(o.link) then loading = true end
            if o.where == "worn" then unknown[o.slot] = true end
        else wanted[o.link] = nil end
    end
    -- best first; on a tie, what you wear
    for i, o in ipairs(cands) do o.order = i end
    table.sort(cands, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.order < b.order
    end)
    local set, used = {}, {}
    for slot, o in pairs(worn) do if slot ~= 16 and slot ~= 17 then set[slot] = o used[o] = true end end
    for _, slot in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18, 11, 13 }) do
        local twin = (slot == 11 or slot == 13) and slot + 1 or nil
        for _, o in ipairs(cands) do
            if not used[o] and o.where ~= "worn" and fits(o, slot) then
                -- rings and trinkets: in place of the weaker of the two
                local at = not unknown[slot] and slot or nil
                if twin and not unknown[twin] and (not at or (set[at] and set[at].score or 0) > (set[twin] and set[twin].score or 0)) then at = twin end
                if not at or not better(o, set[at]) then break end
                set[at] = o used[o] = true
                if not twin then break end
            end
        end
    end
    -- hands: a two-hander, or the best main hand plus off hand, whichever adds up to more
    if unknown[16] or unknown[17] then
        set[16], set[17] = worn[16], worn[17]
        return set, w, loading, unknown
    end
    local function offScore(o)       -- (a weapon here does half its damage, so it is scored again for this hand)
        o.offScore = o.offScore or R.WithWeights(w, R.ItemScore, o.link, true) or o.score
        return o.offScore
    end
    local w16, w17 = worn[16], worn[17]
    local worn2h = w16 and w16.equipLoc == "INVTYPE_2HWEAPON"
    local best2h, bestOH = worn2h and w16 or nil, w17
    local bestMH = w16 and not worn2h and w16 or nil
    for _, o in ipairs(cands) do
        if o.equipLoc == "INVTYPE_2HWEAPON" then
            if better(o, best2h) then best2h = o end
        elseif (o.equipLoc == "INVTYPE_WEAPON" or o.equipLoc == "INVTYPE_WEAPONMAINHAND") and better(o, bestMH) then bestMH = o end
    end
    if bestOH == bestMH then bestOH = nil end
    for _, o in ipairs(cands) do
        if o ~= bestMH and o ~= bestOH and (o.equipLoc == "INVTYPE_SHIELD" or o.equipLoc == "INVTYPE_HOLDABLE"
           or o.equipLoc == "INVTYPE_WEAPONOFFHAND" or (o.equipLoc == "INVTYPE_WEAPON" and R.CanDual()))
           and better({ score = offScore(o) }, bestOH and { score = offScore(bestOH) }) then bestOH = o end
    end
    local pair = (bestMH and bestMH.score or 0) + (bestOH and offScore(bestOH) or 0)
    local two = best2h and best2h.score or 0
    -- changing between the two styles needs a real gain as well
    local use2h
    if worn2h then use2h = not better({ score = pair }, { score = two })
    elseif w16 or w17 then use2h = better({ score = two }, { score = pair })
    else use2h = best2h ~= nil and two >= pair end
    if use2h then set[16] = best2h
    else
        set[16] = bestMH
        if bestOH then bestOH.score = offScore(bestOH) set[17] = bestOH end
    end
    return set, w, loading, unknown
end

--- what to change for a spec: { slot, item = owned entry, worn = link or nil }, plus whether a bank copy exists,
--- the weights, and whether some of your items are still loading
function R.SwapList(spec)
    local set, w, loading = R.BestOwnedSet(spec)
    if not set then return {}, nil end
    local out = {}
    for _, slot in ipairs(GEAR_SLOTS) do
        local o = set[slot]
        if o and o.where ~= "worn" then
            out[#out + 1] = { slot = slot, item = o, worn = GetInventoryItemLink("player", slot) }
        elseif o and o.where == "worn" and o.slot ~= slot then
            out[#out + 1] = { slot = slot, item = o, worn = GetInventoryItemLink("player", slot), moved = true }
        end
    end
    local _, hasBank = bankItems()
    return out, hasBank, w, loading
end

--- your other spec (Ret <-> Holy), or nil
function R.OtherSpec()
    local _, class = UnitClass("player")
    local specs = SPECS[class]
    local mine = R.MySpec and R.MySpec()
    if not (specs and mine) then return nil end
    for _, s in ipairs(specs) do if s ~= mine then return s end end
end

-- after a respec, say once in chat how many swaps there are
local lastSpec
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("CHARACTER_POINTS_CHANGED")
pcall(ev.RegisterEvent, ev, "PLAYER_TALENT_UPDATE")
ev:SetScript("OnEvent", function(_, event)
    C_Timer.After(2, function()
        local spec = R.MySpec and R.MySpec()
        if event == "PLAYER_ENTERING_WORLD" or not lastSpec then lastSpec = spec return end
        if spec and spec ~= lastSpec then
            lastSpec = spec
            local ok, list = pcall(R.SwapList, spec)
            if ok and list and #list > 0 then
                print(format("|cfff2c14eGearUpgrade:|r now %s. %d gear swap%s from your bags and bank: /gearup, then Swap",
                    spec, #list, #list > 1 and "s" or ""))
            end
        end
    end)
end)
