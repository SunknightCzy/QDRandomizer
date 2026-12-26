-- QDRandomizer "Easier Experience" anti-softlock helpers.
--
-- These are optional overlays on the frozen randomizer layout:
--   * the Knifebelt always grants at least one original Throwing Dagger;
--   * the shop's Small Energy Cell unlocks after owning an energy weapon;
--   * one shop weapon slot is swapped with the regular Trident so exactly one
--     copy is available in the shop.
-- Base layouts remain untouched, so these runtime options can be turned off
-- again without re-rolling (or corrupting) the seeded item layout.

local M = {}

M.BELT_SLOT_ID = "M|100_GR|Knifebelt_Pickup"
M.BASIC_DAGGER_KEY = "trw_basic_dagger"

M.TRIDENT_KEY = "wep_tridentkeytrident"
M.TRIDENT_SHOP_SLOT_ID = "S|wep_tridentkeytrident_shop"

M.ENERGY_CELL_STOCK_KEY = "upgrade_energycap_half"
M.ENERGY_CELL_VANILLA_PROGRESSION = 3

-- Every item tagged ItemTags.EnergyWeapon in the game's item data. The
-- Explorer's Cudgel is fixed/outside the randomized catalogue, so its object
-- path is kept explicitly as a fallback for inventory checks.
M.ENERGY_WEAPON_KEYS = {
    "wep_cyberhammer",
    "wep_cybersword",
    "wep_elecgun",
    "wep_ow_orbiterhammer",
    "trw_energydagger",
    "wep_energyspear",
    "wep_energysword",
    "wep_heavyriflegun",
    "wep_plasmagun",
    "wep_rocketlauncher",
    "wep_wavegun",
    "wep_slashgun",
    "wep_snipergun",
}
M.ENERGY_WEAPON_PATHS = {
    wep_ow_orbiterhammer = "/Game/Items/Weapons/EnergyBallHammer/EnergyBallHammer_Item.EnergyBallHammer_Item",
}

M.OPTION_KEYS = {
    "EaseBeltBasicDagger",
    "EaseEnergyBatteryShop",
    "EaseShopTrident",
}

function M.countEnabled(options)
    local count = 0
    for _, key in ipairs(M.OPTION_KEYS) do
        if options and options[key] == true then count = count + 1 end
    end
    return count
end

function M.allEnabled(options)
    return M.countEnabled(options) == #M.OPTION_KEYS
end

function M.anyEnabled(options)
    return M.countEnabled(options) > 0
end

-- Return a copy of the frozen three-item grant plan. When enabled, keep the
-- primary target/first item intact and guarantee the original Throwing Dagger
-- in the remaining bundle slots. If one is already rolled, leave the plan as-is.
function M.beltGrantPlan(baseGrants, enabled)
    if type(baseGrants) ~= "table" then return nil end
    local plan = {}
    for i = 1, #baseGrants do plan[i] = baseGrants[i] end
    if not enabled or #plan == 0 then return plan end
    for _, item in ipairs(plan) do
        if item == M.BASIC_DAGGER_KEY then return plan end
    end
    -- The first entry is the pickup's primary target/visual. Replace the last
    -- bundle entry so the displayed primary weapon is still granted.
    plan[#plan] = M.BASIC_DAGGER_KEY
    return plan
end

local function sortedShopIds(shopSlots)
    local set = {}
    for _, slot in ipairs(shopSlots or {}) do set[slot.id] = true end
    return set
end

-- Compute the virtual slot swap used by EaseShopTrident. If the regular
-- Trident is already assigned to any shop slot, the option is already
-- satisfied and no swap is needed. Otherwise, move it into the shop's
-- original Sturdy Trident weapon slot and move that slot's weapon back to the
-- Trident's former slot. This preserves the Weapons multiset exactly.
function M.tridentSwapPlan(targets, shopSlots, enabled)
    if not enabled or type(targets) ~= "table" then return nil end
    local shopSet = sortedShopIds(shopSlots)
    local holders = {}
    for slotId, item in pairs(targets) do
        if item == M.TRIDENT_KEY then
            if shopSet[slotId] then return nil end
            holders[#holders + 1] = slotId
        end
    end
    if #holders == 0 then return nil end
    table.sort(holders)
    local shopSlot = M.TRIDENT_SHOP_SLOT_ID
    if not shopSet[shopSlot] then return nil end
    local displaced = targets[shopSlot]
    if displaced == nil or displaced == M.TRIDENT_KEY then return nil end
    return {
        shopSlot = shopSlot,
        holderSlot = holders[1],
        displaced = displaced,
        trident = M.TRIDENT_KEY,
    }
end

-- Resolve one effective slot after the optional virtual swap. All other slots
-- (and every slot when the option is off / already satisfied) are unchanged.
function M.swappedTarget(slotId, baseTarget, plan)
    if not plan or baseTarget == nil then return baseTarget end
    if slotId == plan.shopSlot then return M.TRIDENT_KEY end
    if slotId == plan.holderSlot then return plan.displaced end
    return baseTarget
end

return M
