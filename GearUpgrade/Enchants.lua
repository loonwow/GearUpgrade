-- Enchants and armor kits for the Plan view, scored with your stat weights.
--
-- HOW FAR TO TRUST THIS: WoW Forever changed many enchants and no complete list with exact numbers was found.
--   src "F"  value as published in a WoW Forever guide (zockify.com / rankedboost.com), not checked in game
--   src "C"  classic value; Forever may differ
-- Check the tooltip in game before spending materials. Effects that can't be scored (procs, run speed) are only noted.
local _, R = ...

local STR, AGI, STA, INT, SPI, ARM = "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
    "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "RESISTANCE0_NAME"
local SPD, HEAL, MP5, DMG = "STAT_SPELLDAMAGE", "ITEM_MOD_SPELL_HEALING_DONE", "ITEM_MOD_POWER_REGEN0_SHORT", "WEAPON_DAMAGE"

-- { slot kind, name, { stat = amount }, src, lowest item level it can go on (nil: any) }
local E = {
    { "chest", "Lesser Stats (+2 all)", { [STR] = 2, [AGI] = 2, [STA] = 2, [INT] = 2, [SPI] = 2 }, "C" },
    { "chest", "Stats (+3 all)", { [STR] = 3, [AGI] = 3, [STA] = 3, [INT] = 3, [SPI] = 3 }, "C" },
    { "chest", "Greater Stats (+4 all)", { [STR] = 4, [AGI] = 4, [STA] = 4, [INT] = 4, [SPI] = 4 }, "C" },
    { "wrist", "Superior Stamina (+9)", { [STA] = 9 }, "C" },
    { "wrist", "Superior Strength (+9)", { [STR] = 9 }, "F" },
    { "wrist", "Superior Agility (+9)", { [AGI] = 9 }, "F" },
    { "wrist", "Greater Intellect (+7)", { [INT] = 7 }, "C" },
    { "wrist", "Healing Power (+24 healing, +8 spell)", { [HEAL] = 24, [SPD] = 8 }, "F" },
    { "wrist", "Greater Spellpower (+16)", { [SPD] = 16, [HEAL] = 16 }, "F" },
    { "feet", "Greater Stamina (+7)", { [STA] = 7 }, "C" },
    { "feet", "Greater Agility (+7)", { [AGI] = 7 }, "C" },
    { "hands", "Greater Strength (+7)", { [STR] = 7 }, "C" },
    { "hands", "Greater Agility (+7)", { [AGI] = 7 }, "C" },
    { "back", "Superior Defense (+70 armor)", { [ARM] = 70 }, "C" },
    { "back", "Lesser Agility (+3)", { [AGI] = 3 }, "C" },
    { "shield", "Greater Stamina (+7)", { [STA] = 7 }, "C" },
    { "neck", "Strength (+5)", { [STR] = 5 }, "F" },
    { "neck", "Agility (+5)", { [AGI] = 5 }, "F" },
    { "neck", "Spell Power (+6)", { [SPD] = 6, [HEAL] = 6 }, "F" },
    { "neck", "Healing Power (+11 healing, +4 spell)", { [HEAL] = 11, [SPD] = 4 }, "F" },
    { "offhand", "Wisdom (+6 Int, +5 Spi)", { [INT] = 6, [SPI] = 5 }, "F" },
    { "offhand", "Superior Intellect (+9)", { [INT] = 9 }, "F" },
    { "weapon", "Superior Striking (+5 damage)", { [DMG] = 5 }, "C" },
    { "weapon", "Agility (+15)", { [AGI] = 15 }, "F" },
    { "weapon", "Strength (+15)", { [STR] = 15 }, "C" },
    { "weapon", "Healing Power (+55 healing, +19 spell)", { [HEAL] = 55, [SPD] = 19 }, "F" },
    { "weapon", "Spell Power (+30)", { [SPD] = 30, [HEAL] = 30 }, "C" },
    { "2h", "Superior Impact (+9 damage)", { [DMG] = 9 }, "C" },
    { "2h", "Lesser Agility (+15)", { [AGI] = 15 }, "F" },
    { "2h", "Lesser Strength (+15)", { [STR] = 15 }, "F" },
    { "2h", "Strength (+25)", { [STR] = 25 }, "F" },
    { "2h", "Mighty Healing Power (+100 healing, +34 spell)", { [HEAL] = 100, [SPD] = 34 }, "F" },
    { "2h", "Spellblasting (+65)", { [SPD] = 65, [HEAL] = 65 }, "F" },
    { "kit", "Light Armor Kit (+1 Sta, +8 armor)", { [STA] = 1, [ARM] = 8 }, "F" },
    { "kit", "Medium Armor Kit (+2 Sta, +16 armor)", { [STA] = 2, [ARM] = 16 }, "F", 15 },
    { "kit", "Heavy Armor Kit (+3 Sta, +24 armor)", { [STA] = 3, [ARM] = 24 }, "F", 25 },
    { "kit", "Thick Armor Kit (+4 Sta, +32 armor)", { [STA] = 4, [ARM] = 32 }, "F", 35 },
    { "kit", "Rugged Armor Kit (+5 Sta, +40 armor)", { [STA] = 5, [ARM] = 40 }, "F", 35 },
}
R.ENCHANTS = E

-- which kinds of enchant a paper-doll slot takes
local SLOT_KINDS = { [2] = { "neck" }, [5] = { "chest", "kit" }, [7] = { "kit" }, [8] = { "feet", "kit" },
    [9] = { "wrist" }, [10] = { "hands", "kit" }, [15] = { "back" } }
local NOTES = { [8] = "Minor Speed (run speed) isn't scored", [16] = "Crusader and other procs aren't scored" }

local function kindsFor(slot, equipLoc)
    if slot == 16 then return { equipLoc == "INVTYPE_2HWEAPON" and "2h" or "weapon" } end
    if slot == 17 then
        if equipLoc == "INVTYPE_SHIELD" then return { "shield" } end
        if equipLoc == "INVTYPE_HOLDABLE" then return { "offhand" } end
        return { "weapon" }
    end
    return SLOT_KINDS[slot]
end

local function worth(stats, w, equipLoc)
    local total = 0
    for k, v in pairs(stats) do
        if k == DMG then
            -- flat weapon damage, turned into damage per second with a typical swing time
            total = total + v / (equipLoc == "INVTYPE_2HWEAPON" and 3.4 or 2.6) * (w.ITEM_MOD_DAMAGE_PER_SECOND_SHORT or 0)
        else
            local wt = w[k]
            if not wt and k == SPD then wt = w.ITEM_MOD_SPELL_POWER_SHORT end
            total = total + v * (wt or 0)
        end
    end
    return total
end

--- the best enchants for a slot: { { name, points, src }, ... } best first, and a note about unscored effects
function R.BestEnchants(slot, itemLevel, equipLoc, w)
    local kinds = kindsFor(slot, equipLoc)
    if not kinds or not w then return {}, nil end
    local want = {}
    for _, k in ipairs(kinds) do want[k] = true end
    local out = {}
    for _, e in ipairs(E) do
        if want[e[1]] and (not e[5] or (itemLevel or 0) >= e[5]) then
            local points = worth(e[3], w, equipLoc)
            if points > 0 then out[#out + 1] = { name = e[2], points = points, src = e[4] } end
        end
    end
    table.sort(out, function(a, b) return a.points > b.points end)
    return out, NOTES[slot]
end
