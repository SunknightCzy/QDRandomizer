-- Critical progression items stay vanilla unless the player explicitly opts in.
-- This module contains only pure planning helpers; it never mutates its inputs.
local M = {}
-- These three are present in the legacy shuffle catalog. With the option off
-- they are restored to their original slots by swapping with the item that
-- landed there. This preserves the exact target multiset of the frozen layout.
M.PROTECTED_KEYS = { "wep_elecgun", "wep_spectralsword", "item_mementomirror" }
M.PROTECTED_SET = {}
for _, key in ipairs(M.PROTECTED_KEYS) do M.PROTECTED_SET[key] = true end
-- Always vanilla, regardless of the opt-in switch.
M.ALWAYS_FIXED_KEYS = { "wep_flyingsword", "wep_flyingsword_evo", "upgrade_dashes", "upgrade_dashes2" }
M.ALWAYS_FIXED_SET = {}
for _, key in ipairs(M.ALWAYS_FIXED_KEYS) do M.ALWAYS_FIXED_SET[key] = true end
-- Extra items which join ordinary pools only when the option is enabled.
-- They are appended to a private copy of the runtime catalog at load time.
M.OPT_IN_META = {
    wep_magictorch = { name = "Azure Torch", category = "Weapons",
        path = "/Game/Items/Weapons/Torch/Torch_Weapon_Item.Torch_Weapon_Item",
        pickupClass = "/Game/Items/Weapons/Torch/COL_1Ruin_Torch_Blueprint.COL_1Ruin_Torch_Blueprint_C" },
    wep_flyingsword_secret = { name = "True Holy Sword Akunra", category = "Weapons",
        path = "/Game/Items/Weapons/FlyingSwordTrue/SecretSword.SecretSword",
        pickupClass = "/Game/Items/Weapons/FlyingSwordTrue/SecretSword_ItemPickup.SecretSword_ItemPickup_C" },
    kingsword_remnant = { name = "Unok's Remains", category = "Consumables",
        path = "/Game/Items/KeyItems/KingSword_Remnant/KingSword_Remnant_Item.KingSword_Remnant_Item",
        pickupClass = "/Game/Items/KeyItems/KingSword_Remnant/KingSword_Remnant_BP.KingSword_Remnant_BP_C" },
}
M.OPT_IN_SLOTS = {
    { id = "M|310_LIB_exterior|COL_1Ruin_Torch_Blueprint", map = "310_LIB_exterior", actor = "COL_1Ruin_Torch_Blueprint", actorClass = "COL_1Ruin_Torch_Blueprint_C", item = "wep_magictorch" },
    { id = "M|780_SZ_Depths|SecretSword_ItemPickup", map = "780_SZ_Depths", actor = "SecretSword_ItemPickup", actorClass = "SecretSword_ItemPickup_C", item = "wep_flyingsword_secret" },
    { id = "M|450_MAUS_darkmaze|KingSword_Remnant_BP", map = "450_MAUS_darkmaze", actor = "KingSword_Remnant_BP", actorClass = "KingSword_Remnant_BP_C", item = "kingsword_remnant" },
}
function M.augmentData(data)
    if type(data) ~= "table" then return end
    data.items = data.items or {}
    data.mapSlots = data.mapSlots or {}
    for key, meta in pairs(M.OPT_IN_META) do
        if data.items[key] == nil then
            data.items[key] = { name = meta.name, category = meta.category, path = meta.path,
                pickupClass = meta.pickupClass, pickupWhy = "critical-item-opt-in" }
        end
    end
    local have = {}
    for _, slot in ipairs(data.mapSlots) do have[slot.id] = true end
    for _, slot in ipairs(M.OPT_IN_SLOTS) do
        if not have[slot.id] then
            local copy = {}
            for k, v in pairs(slot) do copy[k] = v end
            data.mapSlots[#data.mapSlots + 1] = copy
        end
    end
    table.sort(data.mapSlots, function(a, b) return tostring(a.id) < tostring(b.id) end)
end
-- Plan of changed slot targets needed to return protected items to vanilla.
-- `targets` is the frozen seed layout; `originals` is slot-id -> vanilla item.
-- Returns a new table containing only changed slots; {} means already safe or
-- the player enabled critical-item randomization.
function M.protectionPlan(targets, originals, enabled)
    local plan = {}
    if enabled or type(targets) ~= "table" or type(originals) ~= "table" then return plan end
    local work = {}
    for slotId, item in pairs(targets) do work[slotId] = item end
    -- Stable slot order makes ties deterministic across restarts.
    local function sortedSlots(filter)
        local list = {}
        for slotId, item in pairs(work) do
            if not filter or filter(slotId, item) then list[#list + 1] = slotId end
        end
        table.sort(list)
        return list
    end
    for _, key in ipairs(M.PROTECTED_KEYS) do
        local vanillaSlots = sortedSlots(function(slotId, item) return originals[slotId] == key end)
        for _, vanillaSlot in ipairs(vanillaSlots) do
            if work[vanillaSlot] ~= key then
                local holders = sortedSlots(function(slotId, item)
                    return item == key and slotId ~= vanillaSlot
                end)
                local holder = holders[1]
                if holder then
                    work[vanillaSlot], work[holder] = work[holder], work[vanillaSlot]
                    plan[vanillaSlot] = work[vanillaSlot]
                    plan[holder] = work[holder]
                end
            end
        end
    end
    return plan
end
function M.applyPlan(targets, plan)
    local out = {}
    for slotId, item in pairs(targets or {}) do out[slotId] = item end
    for slotId, item in pairs(plan or {}) do out[slotId] = item end
    return out
end
function M.appliedTarget(slotId, base, plan)
    if plan and plan[slotId] ~= nil then return plan[slotId] end
    return base
end
return M
