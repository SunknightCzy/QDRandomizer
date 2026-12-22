-- Pure layout generation/validation/serialisation for QDRandomizer.
-- This module has no UE4SS dependencies and can be exercised by a Lua test
-- runner with the generated qdr_data.lua table.
local Layout = {}

local function slotQuantity(slot)
    local quantity = math.floor(tonumber(slot and slot.quantity) or 1)
    if quantity < 1 then quantity = 1 end
    return quantity
end

local function assertItem(data, key, context)
    local item = data.items[key]
    if not item then
        error(string.format("%s references unknown item %q", context, tostring(key)), 2)
    end
    return item
end

local function appendSlots(data, output, list, sourceName)
    for i, slot in ipairs(list) do
        local meta = assertItem(data, slot.item, sourceName .. "[" .. i .. "]")
        local category = meta.category
        if not output.byCategory[category] then
            output.byCategory[category] = {}
            output.tokens[category] = {}
        end
        table.insert(output.byCategory[category], slot)
        for _ = 1, slotQuantity(slot) do
            table.insert(output.tokens[category], slot.item)
        end
        output.allSlots[#output.allSlots + 1] = slot
    end
end

local function collectItemSlots(data)
    local output = {
        byCategory = {},
        tokens = {},
        allSlots = {},
    }
    appendSlots(data, output, data.mapSlots or {}, "mapSlots")
    appendSlots(data, output, data.shopSlots or {}, "shopSlots")
    appendSlots(data, output, data.dropSlots or {}, "dropSlots")
    appendSlots(data, output, data.questSlots or {}, "questSlots")
    return output
end

local function removeOne(tokens, value)
    for i = 1, #tokens do
        if tokens[i] == value then
            table.remove(tokens, i)
            return true
        end
    end
    return false
end

local function countsOf(items)
    local counts = {}
    for _, value in ipairs(items) do
        counts[value] = (counts[value] or 0) + 1
    end
    return counts
end

local function enemyMovement(slot)
    return slot.aquatic and "A" or (slot.flying and "F" or "N")
end

-- Enemy pools in data version 12:
--   regular: cross-map, grouped by rank band (1..3) and movement type;
--            100_GR has its own "starter" group so the first map only
--            permutes its own ordinary enemies (movement types still split)
--   elite:   one global pool, still split by movement type so flying/aquatic
--            enemies never have to spawn in an incompatible slot
--   eye:     all Looker-family eye enemies (including Rotting Eye from the old
--            elite pool), one cross-map pool; all current members are ground
--   barnacle: all ordinary barnacles, one cross-map pool (all ground)
--   royal:   the three Royal Orbewa Guards permute only among their own slots
-- Bosses, fixed guards, and spawners activated by boss controllers are
-- intentionally absent from every randomized pool and therefore remain vanilla.
--
-- Optional player settings SplitElitePools / SplitEyePools replace the single
-- elite or eye pool with the same four bands as ordinary monsters: the
-- 100_GR "starter" band and ordinary rank bands 1..3. Movement isolation is
-- kept inside each band. The two elite maps that have no ordinary spawner
-- table of their own are assigned by location/progression:
--   120_GR_goldenroom -> starter (first-area bonus room)
--   310_LIB_exterior  -> 3       (exterior of the Library, like 300_LIB)
local ELITE_ONLY_MAP_RANK = {
    ["120_GR_goldenroom"] = "starter",
    ["310_LIB_exterior"] = 3,
}

local function collectEnemyPools(data, options)
    options = options or {}
    local splitElite = options.SplitElitePools == true
    local splitEye = options.SplitEyePools == true
    local groups = {}
    local function add(key, slot)
        local group = groups[key]
        if not group then
            group = { slots = {}, tokens = {} }
            groups[key] = group
        end
        group.slots[#group.slots + 1] = slot
        group.tokens[#group.tokens + 1] = slot.enemyData
    end
    local mapRank
    if splitElite or splitEye then
        -- Use the same map -> difficulty band table as ordinary monsters.
        -- Deriving it from data.spawners keeps the band definition in one
        -- place even if a future data refresh adds or renames a map.
        mapRank = {}
        for _, slot in ipairs(data.spawners or {}) do
            local previous = mapRank[slot.map]
            if previous ~= nil and tostring(previous) ~= tostring(slot.rankGroup) then
                error("map has multiple ordinary rank groups: " .. tostring(slot.map), 2)
            end
            mapRank[slot.map] = slot.rankGroup
        end
    end
    local function rankOf(slot, category)
        local rank = slot.rankGroup
        if rank == nil then rank = mapRank and mapRank[slot.map] end
        if rank == nil and category == "elite" then rank = ELITE_ONLY_MAP_RANK[slot.map] end
        if rank == nil then
            error("cannot assign " .. tostring(category) .. " slot to a rank band: " .. tostring(slot.id), 2)
        end
        return tostring(rank)
    end
    for _, slot in ipairs(data.spawners or {}) do
        if slot.rankGroup == nil then
            error("regular spawner has no rankGroup: " .. tostring(slot.id), 2)
        end
        add("R" .. tostring(slot.rankGroup) .. "|" .. enemyMovement(slot), slot)
    end
    for _, slot in ipairs(data.eliteSpawners or {}) do
        if splitElite then
            add("E|" .. rankOf(slot, "elite") .. "|" .. enemyMovement(slot), slot)
        else
            add("E|" .. enemyMovement(slot), slot)
        end
    end
    for _, slot in ipairs(data.eyeSpawners or {}) do
        if splitEye then
            add("Y|" .. rankOf(slot, "eye") .. "|" .. enemyMovement(slot), slot)
        else
            add("Y|" .. enemyMovement(slot), slot)
        end
    end
    for _, slot in ipairs(data.barnacleSpawners or {}) do
        add("B|" .. enemyMovement(slot), slot)
    end
    for _, slot in ipairs(data.royalGuardSpawners or {}) do
        add("G|royal", slot)
    end
    return groups
end

local function assignEnemyPools(data, layout, rng)
    local groups = collectEnemyPools(data, {
        SplitElitePools = layout.splitElitePools == true,
        SplitEyePools = layout.splitEyePools == true,
    })
    local keys = {}
    for key in pairs(groups) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local group = groups[key]
        if #group.slots ~= #group.tokens then
            error("enemy pool token/slot mismatch for " .. key, 2)
        end
        rng:shuffle(group.tokens)
        for i, slot in ipairs(group.slots) do
            layout.spawnerTargets[slot.id] = group.tokens[i]
        end
    end
    return true
end

local ENEMY_SLOT_LISTS = {
    "spawners", "eliteSpawners", "eyeSpawners", "barnacleSpawners", "royalGuardSpawners",
}

local function normalizeMonsterRandomMode(options)
    local raw = options and (options.MonsterRandomMode or options.monsterRandomMode)
    local mode = tonumber(raw) or 1
    if mode == 2 then return 2 end
    if mode == 3 then return 3 end
    return 1
end

local FULL_RANDOM_CLASSES = { "ground", "flying", "aquatic", "eye", "barnacle" }

-- Isolation classes for the full-random modes. Ordinary and elite slots of
-- the same movement type share one class; eyes and barnacles remain separate
-- classes of their own. Royal Orbewa Guards are deliberately excluded from
-- full-random mode and stay at their original vanilla slots.
local function fullRandomClassForSlot(listName, slot)
    if listName == "royalGuardSpawners" then return nil end
    if listName == "eyeSpawners" then return "eye" end
    if listName == "barnacleSpawners" then return "barnacle" end
    if slot.flying then return "flying" end
    if slot.aquatic then return "aquatic" end
    return "ground"
end

local function collectFullRandomPools(data)
    local seen, speciesByClass = {}, {}
    for _, class in ipairs(FULL_RANDOM_CLASSES) do
        seen[class] = {}
        speciesByClass[class] = {}
    end
    for _, listName in ipairs(ENEMY_SLOT_LISTS) do
        for _, slot in ipairs(data[listName] or {}) do
            local class = fullRandomClassForSlot(listName, slot)
            if class and not seen[class][slot.enemyData] then
                seen[class][slot.enemyData] = true
                speciesByClass[class][#speciesByClass[class] + 1] = slot.enemyData
            end
        end
    end
    for _, class in ipairs(FULL_RANDOM_CLASSES) do table.sort(speciesByClass[class]) end
    return speciesByClass
end

-- MonsterRandomMode 2/3: each eligible randomizable slot draws independently
-- WITH replacement from the unique species of its own isolation class.
--   ground   = ordinary ground + elite ground species      (117 species)
--   flying   = ordinary flying + elite flying species      ( 13 species)
--   aquatic  = ordinary aquatic + elite aquatic species    (  6 species)
--   eye      = all Looker-family eye species               (  7 species)
--   barnacle = barnacle species                            (  2 species)
-- Royal guards are excluded and remain vanilla. Boss-only guards/adds and
-- test/non-spawning EnemyData are not present in any randomizable pool.
local function assignFullRandomEnemies(data, layout, rng)
    local speciesByClass = collectFullRandomPools(data)
    local slots = {}
    for _, listName in ipairs(ENEMY_SLOT_LISTS) do
        for _, slot in ipairs(data[listName] or {}) do slots[#slots + 1] = { listName = listName, slot = slot } end
    end
    table.sort(slots, function(a, b) return tostring(a.slot.id) < tostring(b.slot.id) end)
    local drawn, keptRoyal = 0, 0
    for _, entry in ipairs(slots) do
        local class = fullRandomClassForSlot(entry.listName, entry.slot)
        if class then
            local species = speciesByClass[class]
            if #species == 0 then error("full-random species pool is empty for class " .. class, 2) end
            layout.spawnerTargets[entry.slot.id] = species[rng:int(#species)]
            drawn = drawn + 1
        else
            layout.spawnerTargets[entry.slot.id] = entry.slot.enemyData
            keptRoyal = keptRoyal + 1
        end
    end
    return drawn, keptRoyal
end

function Layout.generate(data, seed, RNG, options)
    assert(type(seed) == "number" and seed > 0, "seed must be a positive number")
    assert(type(data.starter) == "table" and data.starter.item, "data.starter missing")

    local rng = RNG.new(seed)
    local layout = {
        format = 1,
        dataVersion = data.dataVersion,
        modVersion = data.modVersion,
        seed = seed,
        starterItem = nil,
        targets = {},
        grants = {},
        spawnerTargets = {},
        splitElitePools = options and options.SplitElitePools == true or false,
        splitEyePools = options and options.SplitEyePools == true or false,
        monsterRandomMode = normalizeMonsterRandomMode(options),
    }

    local collected = collectItemSlots(data)
    local categories = data.categories
    assert(type(categories) == "table" and #categories > 0, "data.categories missing")

    -- The starter slot is not in mapSlots. Its original item is still one of
    -- the tokens in the global weapon pool. Restore that token, then draw the
    -- starter weapon and remove exactly that token from the regular pool.
    local weaponTokens = collected.tokens["Weapons"]
    if not weaponTokens then
        weaponTokens = {}
        collected.tokens["Weapons"] = weaponTokens
        collected.byCategory["Weapons"] = {}
    end
    weaponTokens[#weaponTokens + 1] = data.starter.item

    local starterWeapons = data.starter.weapons
    assert(type(starterWeapons) == "table" and #starterWeapons > 0, "starter weapon pool missing")
    local chosen = starterWeapons[rng:int(#starterWeapons)]
    if not removeOne(weaponTokens, chosen) then
        error("starter weapon draw could not remove token " .. tostring(chosen), 2)
    end
    layout.starterItem = chosen

    -- Assign every category in a fixed order. A slot's grant quantity expands
    -- to that many tokens: the Knifebelt is three Throwing Daggers, so the
    -- Dagger pool contains three basic-dagger tokens for it. Shuffling every
    -- individual unit in one pool and handing each slot its own quantity of
    -- consecutive tokens preserves every throwable's final obtainable count.
    for _, category in ipairs(categories) do
        local slots = collected.byCategory[category] or {}
        local tokens = collected.tokens[category] or {}
        local unitsNeeded = 0
        for _, slot in ipairs(slots) do unitsNeeded = unitsNeeded + slotQuantity(slot) end
        if unitsNeeded ~= #tokens then
            error(string.format("category %s token/quantity mismatch (%d tokens, %d units across %d slots)",
                category, #tokens, unitsNeeded, #slots), 2)
        end
        rng:shuffle(tokens)
        local tokenIndex = 1
        for _, slot in ipairs(slots) do
            local quantity = slotQuantity(slot)
            local assigned = {}
            for k = 1, quantity do
                assigned[k] = tokens[tokenIndex]
                tokenIndex = tokenIndex + 1
            end
            layout.targets[slot.id] = assigned[1]
            if quantity > 1 then
                layout.grants[slot.id] = assigned
            end
        end
    end

    -- Mode 1 permutes each pool's original token multiset. Modes 2 and 3 are
    -- currently identical full-random modes: every randomizable non-boss
    -- spawner slot independently picks one of the unique non-boss species,
    -- with replacement (duplicates between slots are expected).
    if layout.monsterRandomMode >= 2 then
        assignFullRandomEnemies(data, layout, rng)
    else
        assignEnemyPools(data, layout, rng)
    end

    return layout
end

-- Fill Food-pool targets that are missing from a layout created before the
-- Food pool existed. Existing targets are never changed, so layouts stay
-- frozen while older characters gain only the new Food randomization.
function Layout.migrateFoodPool(data, layout, RNG)
    if type(layout) ~= "table" or type(layout.targets) ~= "table" then
        return nil, "layout targets missing"
    end
    local collected = collectItemSlots(data)
    local foodSlots = collected.byCategory["Food"] or {}
    if #foodSlots == 0 then return false end
    local remainingTokens = {}
    for _, token in ipairs(collected.tokens["Food"] or {}) do
        remainingTokens[#remainingTokens + 1] = token
    end
    local missing = {}
    for _, slot in ipairs(foodSlots) do
        local existing = layout.targets[slot.id]
        if existing == nil then
            missing[#missing + 1] = slot
        elseif not removeOne(remainingTokens, existing) then
            return nil, "existing Food target is not in the Food pool: " .. tostring(slot.id)
        end
    end
    if #missing == 0 then return false end
    if #remainingTokens ~= #missing then
        return nil, string.format("Food token/slot mismatch (%d tokens, %d missing slots)",
            #remainingTokens, #missing)
    end
    local rng = RNG.new(layout.seed)
    rng:shuffle(remainingTokens)
    for i, slot in ipairs(missing) do
        layout.targets[slot.id] = remainingTokens[i]
    end
    return true
end

-- Data version 10 unfixes Fossilized Anemone. Existing layouts were created
-- before its quest reward slot joined the Accessory pool, so they are missing
-- that one slot. Preserve every existing target first, remove those targets
-- from each category's current token multiset, then assign only the leftover
-- tokens to the newly added slots. Older layouts therefore keep the same
-- placements for all previously randomized slots; new characters use the
-- completely rebuilt pool including the newly unfixed reward.
function Layout.migrateAddedItemSlots(data, layout, RNG)
    if type(layout) ~= "table" or type(layout.targets) ~= "table" then
        return nil, "layout targets missing"
    end
    local collected = collectItemSlots(data)
    local rng = RNG.new(layout.seed)
    local changed = false
    for _, category in ipairs(data.categories) do
        local slots = collected.byCategory[category] or {}
        local remainingTokens = {}
        for _, token in ipairs(collected.tokens[category] or {}) do
            remainingTokens[#remainingTokens + 1] = token
        end
        if category == "Weapons" then
            -- The original starter token is restored to the weapon pool,
            -- then the chosen starter is removed (same rule as generate and
            -- validate). Without this step the chosen rusted weapon remains
            -- unmatched when migrating an older layout.
            remainingTokens[#remainingTokens + 1] = data.starter.item
            if not removeOne(remainingTokens, layout.starterItem) then
                return nil, "starter token missing from weapon pool: " .. tostring(layout.starterItem)
            end
        end
        local missing = {}
        for _, slot in ipairs(slots) do
            local existing = layout.targets[slot.id]
            local quantity = slotQuantity(slot)
            if existing == nil then
                missing[#missing + 1] = slot
            elseif quantity > 1 then
                local grants = layout.grants and layout.grants[slot.id]
                if type(grants) ~= "table" or #grants ~= quantity then
                    return nil, "existing bundle has invalid grants: " .. tostring(slot.id)
                end
                for _, item in ipairs(grants) do
                    if not removeOne(remainingTokens, item) then
                        return nil, "existing bundle target is not in its pool: " .. tostring(slot.id)
                    end
                end
            elseif not removeOne(remainingTokens, existing) then
                return nil, "existing target is not in its pool: " .. tostring(slot.id)
            end
        end
        if #missing > 0 then
            local unitsNeeded = 0
            for _, slot in ipairs(missing) do unitsNeeded = unitsNeeded + slotQuantity(slot) end
            if #remainingTokens ~= unitsNeeded then
                return nil, string.format("%s token/new-slot mismatch (%d tokens, %d units)",
                    tostring(category), #remainingTokens, unitsNeeded)
            end
            rng:shuffle(remainingTokens)
            local tokenIndex = 1
            layout.grants = layout.grants or {}
            for _, slot in ipairs(missing) do
                local quantity = slotQuantity(slot)
                local assigned = {}
                for k = 1, quantity do
                    assigned[k] = remainingTokens[tokenIndex]
                    tokenIndex = tokenIndex + 1
                end
                layout.targets[slot.id] = assigned[1]
                if quantity > 1 then
                    layout.grants[slot.id] = assigned
                end
                changed = true
            end
        elseif #remainingTokens ~= 0 then
            return nil, string.format("%s has %d unmatched pool tokens and no new slots",
                tostring(category), #remainingTokens)
        end
    end
    return changed
end

-- Segregate aquatic (Fisher family) enemy targets from the old shared
-- non-flying pool. Only slots that are mismatched need swapping; flying and
-- correctly segregated slots are untouched. Item targets are never changed.
function Layout.migrateAquaticEnemyPool(data, layout, RNG)
    if type(layout) ~= "table" or type(layout.spawnerTargets) ~= "table" then
        return nil, "layout spawnerTargets missing"
    end
    local aquaticData = {}
    local slotsByMap = {}
    for _, slot in ipairs(data.spawners or {}) do
        if slot.aquatic then aquaticData[slot.enemyData] = true end
        if not slotsByMap[slot.map] then slotsByMap[slot.map] = {} end
        slotsByMap[slot.map][#slotsByMap[slot.map] + 1] = slot
    end
    local maps = {}
    for mapName in pairs(slotsByMap) do maps[#maps + 1] = mapName end
    table.sort(maps)
    local rng = RNG.new(layout.seed)
    local changed = false
    for _, mapName in ipairs(maps) do
        local needAquatic, hasAquatic = {}, {}
        for _, slot in ipairs(slotsByMap[mapName]) do
            local target = layout.spawnerTargets[slot.id]
            if target == nil then
                return nil, "layout is missing spawner slot " .. tostring(slot.id)
            end
            local targetIsAquatic = aquaticData[target] == true
            if slot.aquatic and not targetIsAquatic then
                needAquatic[#needAquatic + 1] = slot
            elseif not slot.aquatic and targetIsAquatic then
                if slot.flying then
                    return nil, "flying spawner holds an aquatic target: " .. tostring(slot.id)
                end
                hasAquatic[#hasAquatic + 1] = slot
            end
        end
        if #needAquatic ~= #hasAquatic then
            return nil, string.format("aquatic target mismatch on %s (%d missing, %d misplaced)",
                mapName, #needAquatic, #hasAquatic)
        end
        if #needAquatic > 0 then
            local aquaticTargets, groundTargets = {}, {}
            for i, slot in ipairs(hasAquatic) do
                aquaticTargets[i] = layout.spawnerTargets[slot.id]
            end
            for i, slot in ipairs(needAquatic) do
                groundTargets[i] = layout.spawnerTargets[slot.id]
            end
            rng:shuffle(aquaticTargets)
            rng:shuffle(groundTargets)
            for i, slot in ipairs(needAquatic) do
                layout.spawnerTargets[slot.id] = aquaticTargets[i]
            end
            for i, slot in ipairs(hasAquatic) do
                layout.spawnerTargets[slot.id] = groundTargets[i]
            end
            changed = true
        end
    end
    return changed
end

-- Data version 4 treated the Knifebelt as one Dagger token but still granted
-- its target three times, so the final number of each throwable drifted from
-- vanilla. Re-pool only the Dagger assignments using the expanded tokens
-- (Knifebelt contributes its three original Throwing Daggers). All non-Dagger
-- item targets and all enemy targets are untouched.
function Layout.migrateDaggerQuantityPool(data, layout, RNG)
    if type(layout) ~= "table" or type(layout.targets) ~= "table"
        or type(layout.spawnerTargets) ~= "table" then
        return nil, "layout targets missing"
    end
    local collected = collectItemSlots(data)
    local slots = collected.byCategory["Daggers"] or {}
    local tokens = {}
    for i, token in ipairs(collected.tokens["Daggers"] or {}) do tokens[i] = token end
    local unitsNeeded = 0
    for _, slot in ipairs(slots) do unitsNeeded = unitsNeeded + slotQuantity(slot) end
    if unitsNeeded ~= #tokens then
        return nil, string.format("Dagger token/quantity mismatch (%d tokens, %d units)",
            #tokens, unitsNeeded)
    end
    local rng = RNG.new(layout.seed)
    rng:shuffle(tokens)
    layout.grants = layout.grants or {}
    -- Remove old Dagger entries before rebuilding; grants only exist for
    -- bundle slots (currently only the Knifebelt).
    for _, slot in ipairs(slots) do layout.grants[slot.id] = nil end
    local tokenIndex = 1
    for _, slot in ipairs(slots) do
        local quantity = slotQuantity(slot)
        local assigned = {}
        for k = 1, quantity do
            assigned[k] = tokens[tokenIndex]
            tokenIndex = tokenIndex + 1
        end
        layout.targets[slot.id] = assigned[1]
        if quantity > 1 then layout.grants[slot.id] = assigned end
    end
    return true
end

-- Data version 6+ replaces the old per-map enemy pool with three cross-map
-- rank bands, a global elite pool and a special Royal Orbewa Guard pool.
-- Rebuild every enemy target from the new data, while leaving all item targets
-- and grants untouched. Fixed guards and boss-linked add spawners deliberately
-- have no entry in spawnerTargets anymore, so they revert to vanilla.
function Layout.migrateEnemyPools(data, layout, RNG, options)
    if type(layout) ~= "table" or type(layout.spawnerTargets) ~= "table" then
        return nil, "layout spawnerTargets missing"
    end
    local rng = RNG.new(layout.seed)
    local rebuilt = {
        spawnerTargets = {},
        splitElitePools = options and options.SplitElitePools == true or false,
        splitEyePools = options and options.SplitEyePools == true or false,
        monsterRandomMode = normalizeMonsterRandomMode(options),
    }
    local ok, err = pcall(function()
        if rebuilt.monsterRandomMode >= 2 then
            assignFullRandomEnemies(data, rebuilt, rng)
        else
            assignEnemyPools(data, rebuilt, rng)
        end
    end)
    if not ok then return nil, tostring(err) end
    layout.spawnerTargets = rebuilt.spawnerTargets
    layout.splitElitePools = rebuilt.splitElitePools
    layout.splitEyePools = rebuilt.splitEyePools
    layout.monsterRandomMode = rebuilt.monsterRandomMode
    return true
end

local function checkCounts(actual, expected, label)
    for key, count in pairs(actual) do
        if expected[key] ~= count then
            return string.format("%s: count %s expected %s got %s", label, tostring(key),
                tostring(expected[key] or 0), tostring(count))
        end
    end
    for key, count in pairs(expected) do
        if actual[key] ~= count then
            return string.format("%s: count %s expected %s got %s", label, tostring(key),
                tostring(count), tostring(actual[key] or 0))
        end
    end
end

function Layout.validate(data, layout)
    if type(layout) ~= "table" then
        return nil, "layout is not a table"
    end
    if layout.format ~= 1 then
        return nil, "unsupported layout format"
    end
    if layout.dataVersion ~= data.dataVersion then
        return nil, string.format("data version mismatch: layout %s, data %s",
            tostring(layout.dataVersion), tostring(data.dataVersion))
    end
    if type(layout.seed) ~= "number" or layout.seed <= 0 then
        return nil, "invalid seed"
    end
    if type(layout.targets) ~= "table" or type(layout.spawnerTargets) ~= "table" then
        return nil, "layout target tables missing"
    end
    local starters = {}
    for _, key in ipairs(data.starter.weapons or {}) do
        starters[key] = true
    end
    if not starters[layout.starterItem] then
        return nil, "starter item is not in the rusted weapon pool"
    end

    local collected = collectItemSlots(data)
    local originalTokens = {}
    for _, category in ipairs(data.categories) do
        originalTokens[category] = {}
        for _, token in ipairs(collected.tokens[category] or {}) do
            originalTokens[category][#originalTokens[category] + 1] = token
        end
    end
    originalTokens["Weapons"][#originalTokens["Weapons"] + 1] = data.starter.item
    if not removeOne(originalTokens["Weapons"], layout.starterItem) then
        return nil, "starter token missing from weapon pool"
    end

    if layout.grants ~= nil and type(layout.grants) ~= "table" then
        return nil, "layout grants table has invalid type"
    end
    local targetCounts = {}
    local slotById = {}
    for _, slot in ipairs(collected.allSlots) do slotById[slot.id] = slot end
    for slotId in pairs(layout.targets) do
        if not slotById[slotId] then
            return nil, "layout contains an unknown item slot " .. tostring(slotId)
        end
    end
    for slotId in pairs(layout.grants or {}) do
        local slot = slotById[slotId]
        if not slot then
            return nil, "layout grants contains an unknown item slot " .. tostring(slotId)
        end
        if slotQuantity(slot) <= 1 then
            return nil, "layout grants must not exist for single-item slot " .. tostring(slotId)
        end
    end
    local function countGrant(slot, targetItem)
        local originalMeta = data.items[slot.item]
        local targetMeta = data.items[targetItem]
        if not targetMeta then
            return nil, "layout assigns unknown item " .. tostring(targetItem)
        end
        if originalMeta.category ~= targetMeta.category then
            return nil, string.format("slot %s changed category %s -> %s", slot.id,
                originalMeta.category, targetMeta.category)
        end
        local category = originalMeta.category
        targetCounts[category] = targetCounts[category] or {}
        targetCounts[category][targetItem] = (targetCounts[category][targetItem] or 0) + 1
        return true
    end
    for _, slot in ipairs(collected.allSlots) do
        local targetItem = layout.targets[slot.id]
        if targetItem == nil then
            return nil, "layout is missing item slot " .. tostring(slot.id)
        end
        local quantity = slotQuantity(slot)
        local grants = layout.grants and layout.grants[slot.id]
        if quantity > 1 then
            if type(grants) ~= "table" then
                return nil, "layout is missing grant list for bundle slot " .. tostring(slot.id)
            end
            if #grants ~= quantity then
                return nil, string.format("bundle slot %s grants %d items, expected %d",
                    tostring(slot.id), #grants, quantity)
            end
            if targetItem ~= grants[1] then
                return nil, "bundle slot primary target is not its first grant: " .. tostring(slot.id)
            end
            for _, item in ipairs(grants) do
                local okCount, countErr = countGrant(slot, item)
                if not okCount then return nil, countErr end
            end
        else
            if grants ~= nil then
                return nil, "unexpected grant list for single-item slot " .. tostring(slot.id)
            end
            local okCount, countErr = countGrant(slot, targetItem)
            if not okCount then return nil, countErr end
        end
    end
    for _, category in ipairs(data.categories) do
        local expected = countsOf(originalTokens[category] or {})
        local actual = targetCounts[category] or {}
        local err = checkCounts(actual, expected, "items/" .. category)
        if err then
            return nil, err
        end
    end

    local mode = tonumber(layout.monsterRandomMode) or 1
    if mode ~= 1 and mode ~= 2 and mode ~= 3 then
        return nil, "invalid monsterRandomMode " .. tostring(layout.monsterRandomMode)
    end
    local assigned = {}
    if mode >= 2 then
        -- Full-random modes draw with replacement inside each isolation class.
        -- Duplicates are valid; eyes stay eyes, barnacles stay barnacles,
        -- movement type stays compatible, and excluded royal guards stay at
        -- their original vanilla enemy type.
        local pools = collectFullRandomPools(data)
        local allowed = {}
        for _, class in ipairs(FULL_RANDOM_CLASSES) do
            allowed[class] = {}
            for _, species in ipairs(pools[class]) do allowed[class][species] = true end
        end
        for _, listName in ipairs(ENEMY_SLOT_LISTS) do
            for _, slot in ipairs(data[listName] or {}) do
                local target = layout.spawnerTargets[slot.id]
                if not target then
                    return nil, "full-random layout is missing spawner slot " .. tostring(slot.id)
                end
                local class = fullRandomClassForSlot(listName, slot)
                if class then
                    if not allowed[class][target] then
                        return nil, "full-random target does not belong to isolation class " .. class
                            .. ": " .. tostring(target)
                    end
                elseif target ~= slot.enemyData then
                    return nil, "royal guard is excluded from full-random mode and must stay vanilla: "
                        .. tostring(slot.id)
                end
                assigned[slot.id] = true
            end
        end
    else
        local groups = collectEnemyPools(data, {
            SplitElitePools = layout.splitElitePools == true,
            SplitEyePools = layout.splitEyePools == true,
        })
        local keys = {}
        for key in pairs(groups) do keys[#keys + 1] = key end
        table.sort(keys)
        for _, key in ipairs(keys) do
            local group = groups[key]
            local targets = {}
            for _, slot in ipairs(group.slots) do
                local target = layout.spawnerTargets[slot.id]
                if not target then
                    return nil, "layout is missing spawner slot " .. tostring(slot.id)
                end
                assigned[slot.id] = true
                targets[#targets + 1] = target
            end
            local err = checkCounts(countsOf(targets), countsOf(group.tokens), "spawners/" .. key)
            if err then
                return nil, err
            end
        end
    end
    for slotId in pairs(layout.spawnerTargets) do
        if not assigned[slotId] then
            return nil, "layout contains an unknown spawner slot " .. tostring(slotId)
        end
    end

    return true
end

local function quote(value)
    return string.format("%q", value)
end

local function sortedKeys(map)
    local keys = {}
    for key in pairs(map) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

function Layout.serialize(layout)
    local lines = {}
    lines[#lines + 1] = "-- QDRandomizer character layout. Generated; do not edit."
    lines[#lines + 1] = "return {"
    lines[#lines + 1] = string.format("    format = %d,", layout.format)
    lines[#lines + 1] = string.format("    dataVersion = %d,", layout.dataVersion)
    lines[#lines + 1] = string.format("    modVersion = %s,", quote(layout.modVersion or ""))
    lines[#lines + 1] = string.format("    seed = %d,", layout.seed)
    lines[#lines + 1] = string.format("    starterItem = %s,", quote(layout.starterItem))
    lines[#lines + 1] = string.format("    splitElitePools = %s,", tostring(layout.splitElitePools == true))
    lines[#lines + 1] = string.format("    splitEyePools = %s,", tostring(layout.splitEyePools == true))
    lines[#lines + 1] = string.format("    monsterRandomMode = %d,", normalizeMonsterRandomMode(layout))
    lines[#lines + 1] = "    targets = {"
    for _, key in ipairs(sortedKeys(layout.targets)) do
        lines[#lines + 1] = string.format("        [%s] = %s,", quote(key), quote(layout.targets[key]))
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "    grants = {"
    for _, key in ipairs(sortedKeys(layout.grants or {})) do
        lines[#lines + 1] = string.format("        [%s] = {", quote(key))
        for _, item in ipairs(layout.grants[key]) do
            lines[#lines + 1] = string.format("            %s,", quote(item))
        end
        lines[#lines + 1] = "        },"
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "    spawnerTargets = {"
    for _, key in ipairs(sortedKeys(layout.spawnerTargets)) do
        lines[#lines + 1] = string.format("        [%s] = %s,", quote(key),
            quote(layout.spawnerTargets[key]))
    end
    lines[#lines + 1] = "    },"
    lines[#lines + 1] = "}"
    return table.concat(lines, "\n") .. "\n"
end

return Layout
