-- QDRandomizer v1.2.0 for Queen's Domain
--
-- Runtime randomizer for newly created characters. Layouts are deterministic
-- from a seed stored in the save slot's NamedSaveData and are never re-rolled
-- for an existing character. Old characters without the seed marker are left
-- entirely vanilla.
--
-- The mod deliberately works on item/enemy references rather than rewriting
-- map or blueprint packages:
--   * item drops are the EnemyData.Drop soft-object references,
--   * shop entries are the ShopConfigData Stock values,
--   * map pickups are the ItemPickup_Base ItemsToGrant maps,
--   * non-Food quest rewards are redirected by pickup class; Food quest rewards
--     patch the NPC RewardList ItemPickup entries by reward index,
--   * monsters use BeginDeferredActorSpawnFromClass to swap the spawner's
--     EnemyData and EnemyBP class at the actual spawn site.
-- Non-Food Keys, Coin and flow items stay fixed. The six Food-tagged Keys form
-- their own Food pool and only exchange with each other.

local PREFIX = "[QDRandomizer] "
local scriptsDir = assert(debug.getinfo(1, "S").source:match("^@(.+[/\\])[^/\\]+$"))
local stateDir = scriptsDir .. "../state/"

-- ---------------------------------------------------------------------------
-- Config, logging and modules
-- ---------------------------------------------------------------------------
local DEFAULT_CONFIG = {
    RandomizeItems = true,
    RandomizeMonsters = true,
    SplitElitePools = false,
    SplitEyePools = false,
    MonsterRandomMode = 1,
    EaseBeltBasicDagger = false,
    EaseEnergyBatteryShop = false,
    EaseShopTrident = false,
    RandomizeCriticalItems = false,
    DebugLogging = false,
    WriteLayoutFiles = true,
    ConsoleCommands = true,
}
local config = {}
for key, value in pairs(DEFAULT_CONFIG) do
    config[key] = value
end
local configError
do
    local path = scriptsDir .. "../config.lua"
    local chunk, err = loadfile(path, "t", {})
    if not chunk then
        configError = tostring(err)
    else
        local ok, supplied = pcall(chunk)
        if ok and type(supplied) == "table" then
            for key, value in pairs(supplied) do
                if key == "MonsterRandomMode" then
                    local mode = tonumber(value)
                    if mode == 1 or mode == 2 or mode == 3 then
                        config[key] = math.floor(mode)
                    end
                elseif key == "RandomizeItems" or key == "RandomizeMonsters" or key == "DebugLogging"
                    or key == "WriteLayoutFiles" or key == "ConsoleCommands"
                    or key == "SplitElitePools" or key == "SplitEyePools"
                    or key == "EaseBeltBasicDagger" or key == "EaseEnergyBatteryShop"
                    or key == "EaseShopTrident" or key == "RandomizeCriticalItems" then
                    config[key] = value == true
                end
            end
        else
            configError = "config.lua must return a table"
        end
    end
end

local function appendLogLine(line)
    local function write()
        local file = io.open(stateDir .. "qdr.log", "a")
        if file then
            file:write(line)
            file:close()
        end
    end
    pcall(write)
end

local function say(message)
    local text = tostring(message)
    pcall(print, PREFIX .. text .. "\n")
    appendLogLine(os.date("[%Y-%m-%d %H:%M:%S] ") .. text .. "\n")
end

local function debug(message)
    if config.DebugLogging then say(message) end
end

local warned = {}
local function warnOnce(tag, message)
    if warned[tag] then return end
    warned[tag] = true
    say("WARNING " .. tostring(message))
end

for _, key in pairs({ "RandomizeItems", "RandomizeMonsters", "DebugLogging", "WriteLayoutFiles", "ConsoleCommands",
    "SplitElitePools", "SplitEyePools", "EaseBeltBasicDagger", "EaseEnergyBatteryShop", "EaseShopTrident",
    "RandomizeCriticalItems" }) do
    if type(config[key]) ~= "boolean" then
        config[key] = DEFAULT_CONFIG[key]
    end
end
if config.MonsterRandomMode ~= 1 and config.MonsterRandomMode ~= 2 and config.MonsterRandomMode ~= 3 then
    config.MonsterRandomMode = DEFAULT_CONFIG.MonsterRandomMode
end
if configError then
    say("config.lua unavailable (" .. configError .. "); using defaults")
end

local function loadLuaModule(name, sandbox)
    local path = scriptsDir .. name
    local chunk, err
    if sandbox then
        chunk, err = loadfile(path, "t", sandbox)
    else
        chunk, err = loadfile(path, "t")
    end
    if not chunk then
        return nil, tostring(err)
    end
    local ok, result = pcall(chunk)
    if not ok then
        return nil, tostring(result)
    end
    return result
end

local RNG, rngErr = loadLuaModule("qdr_rng.lua")
local Layout, layoutErr = loadLuaModule("qdr_layout.lua")
local Visual, visualErr = loadLuaModule("qdr_visual.lua")
local Ease, easeErr = loadLuaModule("qdr_ease.lua")
local Critical, criticalErr = loadLuaModule("qdr_critical.lua")
local data, dataErr = loadLuaModule("qdr_data.lua", {})
if config.RandomizeCriticalItems and Critical then Critical.augmentData(data) end
if not RNG or not Layout or not Visual or not Ease or not data then
    say("Could not load QDRandomizer modules: "
        .. tostring(rngErr or layoutErr or visualErr or easeErr or dataErr))
    return
end
if type(data) ~= "table" or type(data.items) ~= "table" or type(data.categories) ~= "table" then
    say("qdr_data.lua is not a valid data table")
    return
end

say("Loaded v" .. tostring(data.modVersion or "?") .. " (data " .. tostring(data.dataVersion) .. ")")

-- ---------------------------------------------------------------------------
-- Small UE4SS helpers
-- ---------------------------------------------------------------------------
local function isValid(obj)
    if obj == nil then return false end
    local ok, value = pcall(function() return obj:IsValid() end)
    return ok and value == true
end

local function pget(param)
    if param == nil then return nil end
    local ok, value = pcall(function() return param:get() end)
    if ok then return value end
    return param
end

local function pset(param, value)
    if param == nil then return false end
    local ok = pcall(function() param:set(value) end)
    return ok
end

local function objectAddress(obj)
    if obj == nil then return 0 end
    local ok, value = pcall(function() return obj:GetAddress() end)
    if ok and type(value) == "number" then return value end
    return 0
end

local function fullName(obj)
    local ok, value = pcall(function() return obj:GetFullName() end)
    if ok then return value end
    return tostring(obj)
end

local function shortNameFromFull(value)
    if type(value) ~= "string" then return "" end
    return value:match("([^%.]+)$") or value
end

local function objectShortName(obj)
    if obj == nil then return "" end
    local ok, value = pcall(function() return obj:GetFName():ToString() end)
    if ok and type(value) == "string" then return value end
    return shortNameFromFull(fullName(obj))
end

local function classOf(obj)
    if obj == nil then return nil end
    local ok, value = pcall(function() return obj:GetClass() end)
    if ok then return value end
    return nil
end

local function loadObject(path)
    if type(path) ~= "string" or path == "" then return nil end
    local ok, obj = pcall(StaticFindObject, path)
    if ok and isValid(obj) then return obj end
    -- Load by full object path first. Package-only loading can return while
    -- the actual data object is still not registered (notably EnemyData),
    -- and some data assets are more reliable with the full path.
    pcall(LoadAsset, path)
    ok, obj = pcall(StaticFindObject, path)
    if ok and isValid(obj) then return obj end
    local package = path:match("^(.+)%.[^%.]+$")
    if package and package ~= path then
        pcall(LoadAsset, package)
    else
        pcall(LoadAsset, path)
    end
    ok, obj = pcall(StaticFindObject, path)
    if ok and isValid(obj) then return obj end
    return nil
end

local function classCDO(classPath)
    local classObj = loadObject(classPath)
    if not isValid(classObj) then return nil end
    for _, method in ipairs({ "GetCDO", "GetDefaultObject" }) do
        local ok, value = pcall(function() return classObj[method](classObj) end)
        if ok and isValid(value) then return value end
    end
    local package, className = classPath:match("^(.+)%.([^%.]+)$")
    if package and className then
        local candidate = package .. ".Default__" .. className
        local ok, value = pcall(StaticFindObject, candidate)
        if ok and isValid(value) then return value end
    end
    return nil
end

local function getKismetSystemLibrary()
    local ok, value = pcall(StaticFindObject, "/Script/Engine.Default__KismetSystemLibrary")
    if ok and isValid(value) then return value end
    return nil
end

local function objectToSoftReference(itemObj)
    local library = getKismetSystemLibrary()
    if not library then return nil end
    local ok, value = pcall(function() return library:Conv_ObjectToSoftObjectReference(itemObj) end)
    if ok then return value end
    return nil
end

local function actorWorldIdentity(actor)
    local full = fullName(actor)
    local mapName = full:match("/([^/]+)%.[^%.:]+:PersistentLevel%.")
    local actorName = full:match(":PersistentLevel%.([^%.]+)$")
    if mapName and actorName then
        return mapName, actorName, full
    end
    return nil, nil, full
end

-- ---------------------------------------------------------------------------
-- Item metadata and object caches
-- ---------------------------------------------------------------------------
local itemObjectCache = {}

local function itemObject(itemKey)
    local meta = data.items[itemKey]
    if not meta then return nil end
    local cached = itemObjectCache[itemKey]
    if isValid(cached) then return cached end
    local value = loadObject(meta.path)
    if isValid(value) then
        itemObjectCache[itemKey] = value
        return value
    end
    return nil
end

-- ---------------------------------------------------------------------------
-- Save marker and frozen layout persistence
-- ---------------------------------------------------------------------------
local SEED_KEY = "QDRandomizerSeed"
local VERSION_KEY = "QDRandomizerDataVersion"

local function findGameInstance()
    local ok, instance = pcall(FindFirstOf, "FS_GameInstance_C")
    if ok and isValid(instance) then return instance end
    return nil
end

local function activeSave(instance)
    if not isValid(instance) then instance = findGameInstance() end
    if not isValid(instance) then return nil end
    local save
    pcall(function() save = instance.ActiveSaveSlot end)
    if not isValid(save) then
        pcall(function() save = instance.BaseActiveSave end)
    end
    if not isValid(save) then
        local utils = StaticFindObject("/Script/QueensDomain.Default__FS_SaveGameUtils")
        if isValid(utils) then
            pcall(function() save = utils:GetActiveBaseSave(instance) end)
        end
    end
    if isValid(save) then return save end
    return nil
end

local function readNamed(save, key)
    if not isValid(save) then return nil end
    local ok, map = pcall(function() return save.NamedSaveData end)
    if not ok or not map then return nil end
    local name = FName(key)
    local contains
    ok, contains = pcall(function() return map:Contains(name) end)
    if not ok or contains ~= true then return nil end
    local findOk, entry = pcall(function() return map:Find(name) end)
    if not findOk or entry == nil then return nil end
    local value = pget(entry)
    if type(value) == "number" then return value end
    return nil
end

local function writeNamed(save, key, value)
    if not isValid(save) then return false end
    local ok, map = pcall(function() return save.NamedSaveData end)
    if not ok or not map then return false end
    local name = FName(key)
    ok = pcall(function() map:Add(name, value) end)
    return ok
end

local function writeMarker(instance, save, key, value)
    local saved = writeNamed(save, key, value)
    if isValid(instance) then
        local other
        pcall(function() other = instance.BaseActiveSave end)
        if isValid(other) and other:GetAddress() ~= save:GetAddress() then
            saved = writeNamed(other, key, value) or saved
        end
        pcall(function() other = instance.ActiveSaveSlot end)
        if isValid(other) and other:GetAddress() ~= save:GetAddress() then
            saved = writeNamed(other, key, value) or saved
        end
    end
    return saved
end

local function readBoolProperty(obj, field)
    if not isValid(obj) then return nil, false end
    local ok, value = pcall(function() return obj[field] end)
    if ok and type(value) == "boolean" then return value, true end
    return nil, false
end

local function generateSeed(save)
    local salt = 1
    local last = os.time() * 31 + math.floor(os.clock() * 1000000)
    for _ = 1, 16 do
        local seed = (last * 1103515245 + salt * 12345 + objectAddress(save)) & 0x7fffffff
        if seed == 0 then seed = 1 end
        local path = stateDir .. string.format("char_%d.lua", seed)
        local file = io.open(path, "rb")
        local exists = file ~= nil
        if file then file:close() end
        if not exists then return seed end
        salt = salt + 1
    end
    return (last + 1) & 0x7fffffff
end

local function layoutPath(seed)
    return stateDir .. string.format("char_%d.lua", seed)
end

local function readLayoutFile(seed)
    local chunk, err = loadfile(layoutPath(seed), "t", {})
    if not chunk then return nil, tostring(err) end
    local ok, layout = pcall(chunk)
    if not ok then return nil, tostring(layout) end
    if type(layout) ~= "table" then return nil, "layout file did not return a table" end
    if layout.seed ~= seed then return nil, "layout seed does not match save seed" end
    return layout
end

local function writeLayoutFile(layout)
    if not config.WriteLayoutFiles then return true end
    local ok, text = pcall(Layout.serialize, layout)
    if not ok then return false, tostring(text) end
    local file, err = io.open(layoutPath(layout.seed), "w")
    if not file then return false, tostring(err) end
    local wrote, writeErr = file:write(text)
    file:close()
    if not wrote then return false, tostring(writeErr) end
    return true
end

local function layoutForSeed(seed, storedVersion)
    local layout, readErr = readLayoutFile(seed)
    if layout then
        if layout.dataVersion == data.dataVersion then
            local valid, err = Layout.validate(data, layout)
            if valid then
                local wantedElite = config.SplitElitePools == true
                local wantedEye = config.SplitEyePools == true
                local wantedMode = config.MonsterRandomMode or 1
                local haveElite = layout.splitElitePools == true
                local haveEye = layout.splitEyePools == true
                local haveMode = tonumber(layout.monsterRandomMode) or 1
                if wantedElite == haveElite and wantedEye == haveEye and wantedMode == haveMode then
                    return layout
                end
                -- Pool-layout settings changed. Rebuild only enemy targets
                -- from the same frozen seed; item targets, grants and the
                -- starter weapon stay exactly as they were.
                say("Enemy pool options changed; rebuilding enemy targets (items preserved)")
                local oldSpawnerTargets = layout.spawnerTargets
                local oldSplitElite = layout.splitElitePools
                local oldSplitEye = layout.splitEyePools
                local oldMonsterRandomMode = layout.monsterRandomMode
                local oldModVersion = layout.modVersion
                local ok, changed, rebuildErr = pcall(Layout.migrateEnemyPools, data, layout, RNG, config)
                if ok and changed then
                    local rebuiltValid, rebuiltErr = Layout.validate(data, layout)
                    if rebuiltValid then
                        layout.modVersion = data.modVersion
                        local written, writeErr = writeLayoutFile(layout)
                        if written then
                            say("Rebuilt enemy targets for pool options: splitElitePools="
                                .. tostring(wantedElite) .. ", splitEyePools=" .. tostring(wantedEye)
                                .. ", monsterRandomMode=" .. tostring(wantedMode)
                                .. "; item targets preserved")
                            return layout
                        end
                        warnOnce("pool-option-write", "Could not save rebuilt enemy targets: " .. tostring(writeErr))
                        return layout
                    end
                    layout.spawnerTargets = oldSpawnerTargets
                    layout.splitElitePools = oldSplitElite
                    layout.splitEyePools = oldSplitEye
                    layout.monsterRandomMode = oldMonsterRandomMode
                    layout.modVersion = oldModVersion
                    warnOnce("pool-option-validate", "Rebuilt layout for changed pool options failed validation: "
                        .. tostring(rebuiltErr))
                else
                    layout.spawnerTargets = oldSpawnerTargets
                    layout.splitElitePools = oldSplitElite
                    layout.splitEyePools = oldSplitEye
                    layout.monsterRandomMode = oldMonsterRandomMode
                    layout.modVersion = oldModVersion
                    warnOnce("pool-option-rebuild", "Could not rebuild layout for changed pool options: "
                        .. tostring(changed) .. " / " .. tostring(rebuildErr))
                end
                -- Preserve the previous valid frozen layout if the rebuild
                -- could not be produced; do not destroy the character's items.
                return layout
            end
            say("Frozen layout failed validation (" .. tostring(err) .. "); trying to regenerate")
        else
            say("Frozen layout came from data version " .. tostring(layout.dataVersion)
                .. " (current " .. tostring(data.dataVersion) .. "); preserving existing targets")
            if layout.dataVersion < data.dataVersion then
                local oldVersion = layout.dataVersion
                local oldModVersion = layout.modVersion
                local okLayout = true
                local foodChanged = false
                local daggerChanged = false
                local enemyChanged = false
                local itemSlotsChanged = false
                if oldVersion < 3 then
                    local ok, changed, migrateErr = pcall(Layout.migrateFoodPool, data, layout, RNG)
                    if not ok or changed == nil then
                        okLayout = false
                        warnOnce("food-migration", "Could not add Food pool to existing layout: "
                            .. tostring(changed) .. " / " .. tostring(migrateErr))
                    else
                        foodChanged = changed
                    end
                end
                if okLayout and oldVersion < 5 then
                    local ok, changed, migrateErr = pcall(Layout.migrateDaggerQuantityPool, data, layout, RNG)
                    if not ok or changed == nil then
                        okLayout = false
                        warnOnce("dagger-quantity-migration",
                            "Could not re-pool Dagger quantities in existing layout: "
                            .. tostring(changed) .. " / " .. tostring(migrateErr))
                    else
                        daggerChanged = changed
                    end
                end
                if okLayout and oldVersion < 12 then
                    local ok, changed, migrateErr = pcall(Layout.migrateEnemyPools, data, layout, RNG, config)
                    if not ok or changed == nil then
                        okLayout = false
                        warnOnce("enemy-pool-migration",
                            "Could not rebuild enemy pools in existing layout: "
                            .. tostring(changed) .. " / " .. tostring(migrateErr))
                    else
                        enemyChanged = changed
                    end
                end
                if okLayout and oldVersion < 10 then
                    local ok, changed, migrateErr = pcall(Layout.migrateAddedItemSlots, data, layout, RNG)
                    if not ok or changed == nil then
                        okLayout = false
                        warnOnce("item-slot-migration",
                            "Could not add newly randomized item slots to existing layout: "
                            .. tostring(changed) .. " / " .. tostring(migrateErr))
                    else
                        itemSlotsChanged = changed
                    end
                end
                if okLayout then
                    layout.dataVersion = data.dataVersion
                    layout.modVersion = data.modVersion
                    local valid, validateErr = Layout.validate(data, layout)
                    if not valid then
                        okLayout = false
                        layout.dataVersion = oldVersion
                        layout.modVersion = oldModVersion
                        warnOnce("layout-migration-validate",
                            "Migrated layout failed validation: " .. tostring(validateErr))
                    end
                end
                if okLayout then
                    local written, writeErr = writeLayoutFile(layout)
                    if not written then
                        warnOnce("layout-migration-write", "Could not save migrated layout: "
                            .. tostring(writeErr))
                    else
                        local notes = {}
                        if foodChanged then notes[#notes + 1] = "Food placements added" end
                        if daggerChanged then notes[#notes + 1] = "throwable quantities re-pooled" end
                        if enemyChanged then notes[#notes + 1] = "enemy pools rebuilt" end
                        if itemSlotsChanged then notes[#notes + 1] = "newly randomized item slots added" end
                        if #notes == 0 then notes[#notes + 1] = "metadata refreshed" end
                        say("Migrated existing layout to data version " .. tostring(data.dataVersion)
                            .. ": " .. table.concat(notes, ", ") .. "; item targets preserved")
                    end
                end
            end
            return layout
        end
    else
        debug("No usable layout file for seed " .. tostring(seed) .. ": " .. tostring(readErr))
    end
    if storedVersion ~= data.dataVersion then
        if layout then
            return layout
        end
        warnOnce("layout-version-missing",
            "Seed exists but no compatible layout file (stored data version "
            .. tostring(storedVersion) .. ", current " .. tostring(data.dataVersion) .. ")")
        return nil
    end
    local ok, generated = pcall(Layout.generate, data, seed, RNG, config)
    if not ok then
        say("Could not regenerate layout: " .. tostring(generated))
        return nil
    end
    local valid, err = Layout.validate(data, generated)
    if not valid then
        say("Regenerated layout failed validation: " .. tostring(err))
        return nil
    end
    local written, writeErr = writeLayoutFile(generated)
    if not written then
        warnOnce("layout-write", "Could not write layout file: " .. tostring(writeErr))
    end
    return generated
end

-- ---------------------------------------------------------------------------
-- Runtime state
-- ---------------------------------------------------------------------------
local currentInstance
local currentSave
local currentSeed
local currentDataVersion
local currentLayout
local currentSaveKind -- "random", "legacy", or nil
local lastReportedState
local lastAppliedItemState
local slotLoadSeen = false

local mapSlotByID = {}
for _, slot in ipairs(data.mapSlots or {}) do
    mapSlotByID[slot.id] = slot
end
local starterClassShort = shortNameFromFull(data.starter and data.starter.pickupClass or "")

-- ---------------------------------------------------------------------------
-- "Easier Experience" optional overlays (frozen seed layout stays untouched)
-- ---------------------------------------------------------------------------
local itemTargetBySlotId = {}
for _, listName in ipairs({ "mapSlots", "dropSlots", "questSlots", "shopSlots" }) do
    for _, slot in ipairs(data[listName] or {}) do
        if slot.id and slot.item then itemTargetBySlotId[slot.id] = slot.item end
    end
end
local currentEaseTridentPlan
local currentCriticalPlan = {}
local vanillaCriticalPlan = Critical.protectionPlan(itemTargetBySlotId, itemTargetBySlotId, false)
-- If RandomizeItems is off (or a legacy character is loaded) the base item
-- assignment is vanilla identity; the shop Trident swap can still apply there.
local vanillaEaseTridentPlan = Ease.tridentSwapPlan(itemTargetBySlotId, data.shopSlots, true)

local function effectiveItemTarget(slotId, useLayout)
    local base
    if useLayout and currentLayout then
        base = currentLayout.targets[slotId]
    end
    if base == nil then base = itemTargetBySlotId[slotId] end
    if base == nil then return base end
    if not config.RandomizeCriticalItems then
        base = Critical.appliedTarget(slotId, base, useLayout and currentCriticalPlan or vanillaCriticalPlan)
    end
    if base == nil or not config.EaseShopTrident then return base end
    local plan = useLayout and currentEaseTridentPlan or vanillaEaseTridentPlan
    return Ease.swappedTarget(slotId, base, plan)
end

local energyShopBaseProgression
local energyShopLastOwned
local energyShopLastWeapon
local energyShopQueryWarned = false

local function ownedEnergyWeaponKey()
    if not config.EaseEnergyBatteryShop then return nil end
    if not isValid(currentInstance) then return nil end
    local utils = StaticFindObject("/Script/QueensDomain.Default__FS_SaveGameUtils")
    if not isValid(utils) then return nil end
    local contexts = { currentInstance }
    if isValid(currentSave) then contexts[#contexts + 1] = currentSave end
    for _, key in ipairs(Ease.ENERGY_WEAPON_KEYS) do
        local meta = data.items[key]
        local path = meta and meta.path or Ease.ENERGY_WEAPON_PATHS[key]
        local itemObj = meta and itemObject(key) or loadObject(path)
        if isValid(itemObj) then
            local soft = objectToSoftReference(itemObj)
            if soft ~= nil then
                for _, context in ipairs(contexts) do
                    local ok, count = pcall(function() return utils:GetInventoryItemCountSoft(context, soft) end)
                    if ok and type(count) == "number" then
                        if count > 0 then return key end
                        break
                    end
                end
            end
        end
    end
    return nil
end

-- The vanilla shop already has one Small Energy Cell stock row. It normally
-- unlocks at story progression 3. With this option, owning ANY item tagged
-- ItemTags.EnergyWeapon unlocks that same row early. No stock row is added,
-- removed or duplicated; only RequiredProgression is temporarily lowered.
local function refreshEaseEnergyBatteryShop()
    if not config.EaseEnergyBatteryShop then return end
    local shop = loadObject(data.shopPath)
    if not isValid(shop) then
        warnOnce("ease-energy-shop", "Could not load ShopConfigData for energy battery option")
        return
    end
    local okStock, stock = pcall(function() return shop.Stock end)
    if not okStock or stock == nil then
        warnOnce("ease-energy-stock", "Could not access Shop.Stock for energy battery option")
        return
    end
    local okFind, entryParam = pcall(function() return stock:Find(FName(Ease.ENERGY_CELL_STOCK_KEY)) end)
    if not okFind or entryParam == nil then
        warnOnce("ease-energy-entry", "Shop energy battery entry missing: " .. tostring(Ease.ENERGY_CELL_STOCK_KEY))
        return
    end
    local entry = pget(entryParam)
    if type(entry) ~= "table" and type(entry) ~= "userdata" then
        warnOnce("ease-energy-value", "Shop energy battery entry has unexpected type: " .. type(entry))
        return
    end
    if energyShopBaseProgression == nil then
        local okRead, base = pcall(function() return entry.RequiredProgression end)
        if not okRead or type(base) ~= "number" then
            if not energyShopQueryWarned then
                energyShopQueryWarned = true
                warnOnce("ease-energy-progression", "Could not read Small Energy Cell RequiredProgression")
            end
            return
        end
        energyShopBaseProgression = base
    end
    local ownedKey = ownedEnergyWeaponKey()
    local desired = ownedKey and 0 or energyShopBaseProgression
    local okCurrent, current = pcall(function() return entry.RequiredProgression end)
    if not okCurrent or current ~= desired then
        local okSet, setErr = pcall(function()
            entry.RequiredProgression = desired
            entryParam:set(entry)
        end)
        if not okSet then
            if not energyShopQueryWarned then
                energyShopQueryWarned = true
                warnOnce("ease-energy-write", "Could not update Small Energy Cell unlock requirement: " .. tostring(setErr))
            end
            return
        end
    end
    local owned = ownedKey ~= nil
    if energyShopLastOwned ~= owned or energyShopLastWeapon ~= ownedKey then
        energyShopLastOwned = owned
        energyShopLastWeapon = ownedKey
        if owned then
            say("Easier Experience: Small Energy Cell shop stock unlocked by owning " .. tostring(ownedKey))
        elseif energyShopBaseProgression ~= nil and current == 0 then
            say("Easier Experience: Small Energy Cell unlock requirement restored")
        end
    end
end

-- Quest pickup classes are unique to the quest that grants the item. The
-- mapping is by class name, so it survives asset GC/reloads.
local questClassMap = { full = {}, short = {} }

local function clearQuestClassMap()
    questClassMap = { full = {}, short = {} }
end

local function buildQuestClassMap()
    clearQuestClassMap()
    if not config.RandomizeItems or not currentLayout then return end
    for _, slot in ipairs(data.questSlots or {}) do
        local targetItem = effectiveItemTarget(slot.id, true)
        if not slot.rewardListPatch and targetItem and targetItem ~= slot.item then
            local targetMeta = data.items[targetItem]
            if not targetMeta or not targetMeta.pickupClass then
                warnOnce("quest-target-" .. targetItem, "Quest target has no pickup class: " .. targetItem)
            else
                questClassMap.full[slot.pickupClass] = targetMeta.pickupClass
                questClassMap.short[shortNameFromFull(slot.pickupClass)] = targetMeta.pickupClass
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Applying item plans to shared game data (shop stock + enemy drops)
-- ---------------------------------------------------------------------------
local function softAndObject(itemKey)
    local item = itemObject(itemKey)
    if not item then
        warnOnce("item-load-" .. itemKey, "Could not load item object: " .. tostring(itemKey))
        return nil, nil
    end
    return objectToSoftReference(item), item
end

local function setShopValue(entry, field, soft, itemObjectValue)
    if soft then
        local ok = pcall(function() entry[field] = soft end)
        if ok then return true end
    end
    if itemObjectValue then
        local ok = pcall(function() entry[field] = itemObjectValue end)
        if ok then return true end
    end
    return false
end

local function applyShopTargets(useLayout)
    local shop = loadObject(data.shopPath)
    if not isValid(shop) then
        warnOnce("shop-object", "Could not load ShopConfigData at " .. tostring(data.shopPath))
        return
    end
    local stock
    local ok = pcall(function() stock = shop.Stock end)
    if not ok or stock == nil then
        warnOnce("shop-stock", "Could not access Shop.Stock")
        return
    end
    for _, slot in ipairs(data.shopSlots or {}) do
        local targetKey = effectiveItemTarget(slot.id, useLayout) or slot.item
        local soft, item = softAndObject(targetKey)
        if soft or item then
            local found, entryParam = pcall(function() return stock:Find(FName(slot.stockKey)) end)
            if not found or entryParam == nil then
                warnOnce("shop-entry-" .. slot.stockKey, "Shop stock entry missing: " .. tostring(slot.stockKey))
            else
                local entry = pget(entryParam)
                if type(entry) == "table" or type(entry) == "userdata" then
                    if not setShopValue(entry, "DisplayItem", soft, item) then
                        warnOnce("shop-display-" .. slot.stockKey, "Could not set DisplayItem for " .. slot.stockKey)
                    end
                    local okMap, grants = pcall(function() return entry.ItemsToGrant end)
                    if okMap and grants then
                        local cleared = pcall(function() grants:Empty() end)
                        local added = pcall(function() grants:Add(soft or item, 1) end)
                        if not cleared or not added then
                            warnOnce("shop-grants-" .. slot.stockKey,
                                "Could not replace ItemsToGrant for " .. slot.stockKey)
                        end
                    else
                        warnOnce("shop-grants-missing-" .. slot.stockKey,
                            "ItemsToGrant unavailable for " .. slot.stockKey)
                    end
                    pcall(function() entryParam:set(entry) end)
                else
                    warnOnce("shop-value-" .. slot.stockKey,
                        "Shop stock value has unexpected type " .. type(entry) .. ": " .. slot.stockKey)
                end
            end
        end
    end
    refreshEaseEnergyBatteryShop()
end

local function applyDropTargets(useLayout)
    local byAsset = {}
    for _, slot in ipairs(data.dropSlots or {}) do
        local group = byAsset[slot.asset]
        if not group then
            group = {}
            byAsset[slot.asset] = group
        end
        group[#group + 1] = slot
    end
    for assetPath, slots in pairs(byAsset) do
        local enemyData = loadObject(assetPath)
        if not isValid(enemyData) then
            warnOnce("drop-object-" .. assetPath, "Could not load EnemyData " .. assetPath)
        else
            local okDrop, rawDrop = pcall(function() return enemyData.Drop end)
            local drop = okDrop and rawDrop or nil
            if drop ~= nil then drop = pget(drop) end
            if drop == nil then
                warnOnce("drop-struct-" .. assetPath, "EnemyData has no Drop struct: " .. assetPath)
            else
                for _, slot in ipairs(slots) do
                    local targetKey = effectiveItemTarget(slot.id, useLayout) or slot.item
                    local soft, item = softAndObject(targetKey)
                    if soft or item then
                        local assigned = false
                        if soft then
                            assigned = pcall(function() drop[slot.field] = soft end)
                        end
                        if not assigned and item then
                            assigned = pcall(function() drop[slot.field] = item end)
                        end
                        if not assigned then
                            warnOnce("drop-field-" .. slot.id, "Could not set drop field " .. tostring(slot.field))
                        end
                    end
                end
                pcall(function() enemyData.Drop = drop end)
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Food quest rewards: per-index NPC RewardList patching
-- ---------------------------------------------------------------------------
-- Six Chef rewards share the original Pizza pickup class, so a class-only
-- redirect cannot preserve a per-slot Food permutation. These Food reward
-- slots are patched directly in the NPC's RewardList[Index].ItemPickup field.
local questRewardNpcGroupList = {}
local questRewardNpcGroupByClass = {}

local function buildQuestRewardNpcGroups()
    questRewardNpcGroupList = {}
    questRewardNpcGroupByClass = {}
    for _, slot in ipairs(data.questSlots or {}) do
        if slot.rewardListPatch then
            local classShort = slot.npcClassShort or shortNameFromFull(slot.npcClass or "")
            local group = questRewardNpcGroupByClass[classShort]
            if not group then
                group = {
                    npcClass = slot.npcClass,
                    npcClassShort = classShort,
                    slots = {},
                }
                questRewardNpcGroupByClass[classShort] = group
                questRewardNpcGroupList[#questRewardNpcGroupList + 1] = group
            end
            group.slots[#group.slots + 1] = slot
        end
    end
end

buildQuestRewardNpcGroups()

local questRewardClassByPath = {}

local function questRewardClass(path, label)
    if not path or path == "" then return nil end
    local cached = questRewardClassByPath[path]
    if isValid(cached) then return cached end
    local class = loadObject(path)
    if not isValid(class) then
        warnOnce("quest-rewardlist-class-" .. tostring(label),
            "Could not load Food quest pickup class " .. tostring(path))
        return nil
    end
    questRewardClassByPath[path] = class
    return class
end

local function applyRewardListToNpc(npc, useLayout)
    if not isValid(npc) then return end
    local group = questRewardNpcGroupByClass[objectShortName(classOf(npc))]
    if not group then return end
    local list
    local okList = pcall(function() list = npc.RewardList end)
    if not okList or list == nil then return end
    for _, slot in ipairs(group.slots) do
        local targetItem = slot.item
        local path = slot.pickupClass
        if useLayout and currentLayout then
            local chosen = effectiveItemTarget(slot.id, true) or slot.item
            local meta = data.items[chosen]
            if meta and meta.pickupClass then
                targetItem = chosen
                path = meta.pickupClass
            end
        end
        local targetClass = questRewardClass(path, targetItem)
        if targetClass then
            local entry
            local okEntry, entryErr = pcall(function() entry = list[slot.index + 1] end)
            if not okEntry or entry == nil then
                warnOnce("quest-rewardlist-entry-" .. slot.id,
                    "Could not read RewardList[" .. tostring(slot.index) .. "] for " .. slot.id
                    .. ": " .. tostring(entryErr))
            else
                local okSet, setErr = pcall(function() entry[slot.rewardField] = targetClass end)
                if not okSet then
                    warnOnce("quest-rewardlist-set-" .. slot.id,
                        "Could not patch RewardList[" .. tostring(slot.index) .. "] for " .. slot.id
                        .. ": " .. tostring(setErr))
                else
                    local readback
                    pcall(function() readback = entry[slot.rewardField] end)
                    if not isValid(readback) or objectAddress(readback) ~= objectAddress(targetClass) then
                        warnOnce("quest-rewardlist-readback-" .. slot.id,
                            "RewardList update did not stick for " .. slot.id)
                    else
                        debug("Food reward list " .. group.npcClassShort .. "[" .. tostring(slot.index)
                            .. "] -> " .. tostring(targetItem))
                    end
                end
            end
        end
    end
end

local function applyQuestRewardLists(useLayout)
    for _, group in ipairs(questRewardNpcGroupList) do
        local cdo = classCDO(group.npcClass)
        if isValid(cdo) then
            applyRewardListToNpc(cdo, useLayout)
        else
            warnOnce("quest-rewardlist-cdo-" .. group.npcClassShort,
                "Could not load NPC CDO " .. tostring(group.npcClass))
        end
        local okFind, actors = pcall(FindAllOf, group.npcClassShort)
        if okFind and actors ~= nil then
            local iterated = pcall(function()
                for _, actor in ipairs(actors) do
                    if isValid(actor) then applyRewardListToNpc(actor, useLayout) end
                end
            end)
            if not iterated then
                pcall(function()
                    for i = 1, #actors do
                        local actor = actors[i]
                        if isValid(actor) then applyRewardListToNpc(actor, useLayout) end
                    end
                end)
            end
        end
        local okFirst, firstActor = pcall(FindFirstOf, group.npcClassShort)
        if okFirst and isValid(firstActor) then
            applyRewardListToNpc(firstActor, useLayout)
        end
    end
end

local function applyItemAssets(force)
    local useLayout = config.RandomizeItems and currentLayout ~= nil
    if not useLayout then
        local easeShopActive = config.EaseEnergyBatteryShop == true or config.EaseShopTrident == true
        if not easeShopActive then
            if lastAppliedItemState == nil then
                lastAppliedItemState = "identity"
                return
            end
            if lastAppliedItemState == "identity" then return end
        elseif lastAppliedItemState == "identity" and not force then
            return
        end
        applyShopTargets(false)
        applyDropTargets(false)
        applyQuestRewardLists(false)
        lastAppliedItemState = "identity"
        if easeShopActive then
            debug("Applied vanilla-identity item references with Easier Experience overlays")
        else
            debug("Reset shop stock and enemy drops to vanilla references")
        end
        return
    end
    local stateKey = "layout:" .. tostring(currentSeed)
    if not force and lastAppliedItemState == stateKey then
        return
    end
    applyShopTargets(true)
    applyDropTargets(true)
    applyQuestRewardLists(true)
    lastAppliedItemState = stateKey
    debug("Applied item plan for seed " .. tostring(currentSeed))
end

-- ---------------------------------------------------------------------------
-- Map pickup remapping and visual sync
-- ---------------------------------------------------------------------------
local visualSyncLogged = {}

local function readPickupAnchorScale(actor)
    -- A target pickup's template scale is its intended *final* visual scale.
    -- The placed actor root may carry its own scale (instance override or
    -- blueprint template), which multiplies PickupGraphics.RelativeScale3D.
    -- Read the full world scale of the source actor's root so we can divide it
    -- out and make the final world scale equal to the target item's scale.
    local scale = nil
    local ok = pcall(function() scale = actor:GetActorScale3D() end)
    if not ok or scale == nil then
        local root = nil
        pcall(function() root = actor.RootComponent end)
        if isValid(root) then
            pcall(function() scale = root.RelativeScale3D end)
        end
    end
    local function component(name)
        if scale == nil then return 1 end
        local value = nil
        local readOk = pcall(function() value = scale[name] end)
        if (not readOk or type(value) ~= "number") then
            local upper = name:upper()
            readOk = pcall(function() value = scale[upper] end)
        end
        if readOk and type(value) == "number" and math.abs(value) > 1e-8 then
            return value
        end
        return 1
    end
    return { X = component("x"), Y = component("y"), Z = component("z") }
end

local function normalizePickupAnchorScale(actor, targetKey)
    -- v1.3.6 experiment: force the source map actor's root scale to 1 so
    -- PickupGraphics.RelativeScale3D can be the target item's own scale
    -- directly. This avoids relying on the anchor root scale being read back
    -- correctly after any blueprint/map-instance scaling.
    local root = nil
    pcall(function() root = actor.RootComponent end)
    if isValid(root) then
        local ok, err = pcall(function()
            root.RelativeScale3D = { X = 1, Y = 1, Z = 1 }
        end)
        if ok then
            local readback = Visual.readVector(root, "RelativeScale3D")
            -- If readback is unavailable (an old UE4SS build), trust the
            -- successful write. When it is numeric, require the value to stick.
            if readback == nil or Visual.vectorClose(readback, { X = 1, Y = 1, Z = 1 }, 0.002) then
                return true
            end
        else
            warnOnce("visual-anchor-scale-" .. tostring(targetKey),
                "Could not normalize pickup root scale for " .. tostring(targetKey) .. ": " .. tostring(err))
        end
    end
    local ok, err = pcall(function()
        actor:SetActorScale3D({ X = 1, Y = 1, Z = 1 })
    end)
    if not ok then
        warnOnce("visual-anchor-scale-" .. tostring(targetKey),
            "Could not set pickup actor scale to 1 for " .. tostring(targetKey) .. ": " .. tostring(err))
        return false
    end
    local readback = readPickupAnchorScale(actor)
    if not Visual.vectorClose(readback, { X = 1, Y = 1, Z = 1 }, 0.002) then
        warnOnce("visual-anchor-scale-readback-" .. tostring(targetKey),
            "Pickup root scale did not become 1 for " .. tostring(targetKey)
            .. " (readback X=" .. tostring(readback.X) .. ", Y=" .. tostring(readback.Y)
            .. ", Z=" .. tostring(readback.Z) .. ")")
        return false
    end
    return true
end

local function syncPickupVisuals(actor, targetKey, useTargetRestTransform, useTargetScale)
    local meta = data.items[targetKey]
    if not meta or not meta.pickupClass then
        warnOnce("visual-meta-" .. tostring(targetKey),
            "Target item has no pickup class for visual sync: " .. tostring(targetKey))
        return
    end
    local destGraphics = actor.PickupGraphics
    if destGraphics == nil then
        local smcClass = StaticFindObject("/Script/Engine.StaticMeshComponent")
        if smcClass ~= nil then
            for _, componentName in ipairs({ "PickupGraphics_GEN_VARIABLE", "PickupGraphics" }) do
                local ok, component = pcall(FindObject, smcClass, actor, componentName, true)
                if ok and component ~= nil then
                    destGraphics = component
                    break
                end
            end
        end
    end
    if destGraphics == nil then
        warnOnce("visual-dest-" .. tostring(targetKey),
            "Pickup actor has no PickupGraphics component: " .. tostring(classOf(actor)))
        return
    end
    local visual = meta.visual
    if type(visual) ~= "table" then
        warnOnce("visual-config-" .. tostring(targetKey),
            "No pickup visual configuration for " .. tostring(targetKey))
        return
    end
    if type(visual.meshPath) ~= "string" then
        -- A few custom pickups (skeletal/custom-mesh weapons) have no regular
        -- PickupGraphics StaticMesh in their template. Leave that source actor
        -- completely untouched instead of clearing its existing visual.
        debug("Target pickup uses a custom visual component; keeping source visual for "
            .. tostring(targetKey))
        return
    end
    -- A StaticMesh read from a CDO component template is a property proxy;
    -- SetStaticMesh(proxy) returns without error but clears the mesh to None
    -- (the model then disappears). Load the real asset by its resolved path.
    local sourceMesh = loadObject(visual.meshPath)
    if sourceMesh == nil then
        warnOnce("visual-mesh-load-" .. tostring(targetKey),
            "Could not load target StaticMesh " .. tostring(visual.meshPath)
            .. " for " .. tostring(targetKey))
        return
    end
    local previousMesh
    local previousMeshReadOk = pcall(function() previousMesh = destGraphics.StaticMesh end)
    local setOk, setResult = pcall(function() return destGraphics:SetStaticMesh(sourceMesh) end)
    local sameMesh = false
    if setOk and setResult == false then
        local okCurrent, currentMesh = pcall(function() return destGraphics.StaticMesh end)
        if okCurrent and currentMesh ~= nil then
            sameMesh = currentMesh == sourceMesh
            if not sameMesh then
                local okA, nameA = pcall(fullName, currentMesh)
                local okB, nameB = pcall(fullName, sourceMesh)
                sameMesh = okA and okB and type(nameA) == "string" and nameA == nameB
            end
        end
    end
    if not setOk or (setResult == false and not sameMesh) then
        warnOnce("visual-setmesh-" .. tostring(targetKey),
            "Could not set pickup mesh for " .. tostring(targetKey))
        return
    end
    if not visualSyncLogged[targetKey] then
        visualSyncLogged[targetKey] = true
        debug("Synced pickup visuals from target " .. tostring(targetKey))
    end
    -- Keep the source map actor's root placement as the world anchor, but use
    -- the target item's own PickupGraphics rest location/rotation so each mesh
    -- gets its own pivot and axis correction (e.g. Pandora Blade vs Rusted
    -- Spear). Scale is the target's intended final scale divided by the
    -- source root's world scale, because the root scale would otherwise
    -- multiply our child-component value. If target scale is absent, use 1.
    -- Assign plain Lua tables (FVector/FRotator shape) for UE4SS.
    if useTargetRestTransform or useTargetScale then
        local loc = visual.location or {}
        local rot = visual.rotation or {}
        local scale = visual.scale or {}
        local desiredLocation = {
            X = tonumber(loc.x) or 0,
            Y = tonumber(loc.y) or 0,
            Z = tonumber(loc.z) or 0,
        }
        local desiredRotation = {
            Pitch = tonumber(rot.pitch) or 0,
            Yaw = tonumber(rot.yaw) or 0,
            Roll = tonumber(rot.roll) or 0,
        }
        local desiredWorldScale = {
            X = tonumber(scale.x) or 1,
            Y = tonumber(scale.y) or 1,
            Z = tonumber(scale.z) or 1,
        }
        -- Snapshot the original root scale and child transform before any
        -- write. If a write does not stick, both are restored and the source
        -- StaticMesh is put back so the actor never stays half-transformed.
        local transformBefore = Visual.captureTransform(actor, destGraphics)
        if useTargetScale and not useTargetRestTransform then
            normalizePickupAnchorScale(actor, targetKey)
        end
        local rootScale = readPickupAnchorScale(actor)
        local desiredChildScale = {
            X = desiredWorldScale.X / rootScale.X,
            Y = desiredWorldScale.Y / rootScale.Y,
            Z = desiredWorldScale.Z / rootScale.Z,
        }
        local okLoc, errLoc = pcall(function()
            destGraphics.RelativeLocation = desiredLocation
        end)
        if not okLoc then
            warnOnce("visual-location-" .. tostring(targetKey),
                "Could not set pickup location for " .. tostring(targetKey) .. ": " .. tostring(errLoc))
        end
        local okRot, errRot = pcall(function()
            destGraphics.RelativeRotation = desiredRotation
        end)
        if not okRot then
            warnOnce("visual-rotation-" .. tostring(targetKey),
                "Could not set pickup rotation for " .. tostring(targetKey) .. ": " .. tostring(errRot))
        end
        local okScale, errScale = pcall(function()
            destGraphics.RelativeScale3D = desiredChildScale
        end)
        if not okScale then
            warnOnce("visual-scale-" .. tostring(targetKey),
                "Could not set pickup scale for " .. tostring(targetKey) .. ": " .. tostring(errScale))
        end

        -- Read back whatever the reflection layer exposes. Unavailable
        -- readback is treated as "unverified" (old UE4SS), not as a mismatch.
        -- A numeric mismatch triggers a rollback of the whole transform.
        local actualLocation = Visual.readVector(destGraphics, "RelativeLocation")
        local actualRotation = Visual.readRotator(destGraphics, "RelativeRotation")
        local actualChildScale = Visual.readVector(destGraphics, "RelativeScale3D")
        local actualRootScale = readPickupAnchorScale(actor)
        local actualWorldScale = Visual.multiplyVector(actualRootScale, actualChildScale)
        local mismatches = {}
        if actualLocation ~= nil and not Visual.vectorClose(actualLocation, desiredLocation, 0.002) then
            mismatches[#mismatches + 1] = "location"
        end
        if actualRotation ~= nil and not Visual.rotatorClose(actualRotation, desiredRotation, 0.05) then
            mismatches[#mismatches + 1] = "rotation"
        end
        if actualWorldScale ~= nil and not Visual.vectorClose(actualWorldScale, desiredWorldScale, 0.01) then
            mismatches[#mismatches + 1] = "world scale"
        end
        if #mismatches > 0 then
            local restored, restoreErr = Visual.restoreTransform(actor, destGraphics, transformBefore)
            local meshRestored = true
            local meshErr
            if previousMeshReadOk then
                meshRestored, meshErr = pcall(function() destGraphics:SetStaticMesh(previousMesh) end)
            end
            local restoreText = restored and "previous transform restored" or
                ("transform rollback failed: " .. tostring(restoreErr))
            if not meshRestored then
                restoreText = restoreText .. "; source mesh rollback failed: " .. tostring(meshErr)
            end
            warnOnce("visual-readback-" .. tostring(targetKey),
                "Pickup transform readback mismatch for " .. tostring(targetKey)
                .. " (" .. table.concat(mismatches, ", ") .. "); " .. restoreText)
            return
        end
    end
    -- Apply the target pickup class's material overrides too. Some
    -- templates have no mesh material on slot 0 and rely on an override;
    -- others use a per-item material instance. Clear stale source
    -- overrides through SetMaterial first (never assign the TArray proxy).
    for slot = 0, 3 do
        pcall(function() destGraphics:SetMaterial(slot, nil) end)
    end
    for _, entry in ipairs(visual.materialOverrides or {}) do
        local slot = tonumber(entry.slot) or 0
        local material = loadObject(entry.path)
        if material == nil then
            warnOnce("visual-material-" .. tostring(targetKey) .. "-" .. tostring(slot),
                "Could not load pickup material " .. tostring(entry.path)
                .. " for " .. tostring(targetKey))
        else
            local okMaterial = pcall(function()
                destGraphics:SetMaterial(slot, material)
            end)
            if not okMaterial then
                warnOnce("visual-setmaterial-" .. tostring(targetKey) .. "-" .. tostring(slot),
                    "Could not set pickup material for " .. tostring(targetKey))
            end
        end
    end
end

local function applyPickupItem(actor, targetKey, quantity, preserve, grantPlan, useTargetRestTransform)
    local meta = data.items[targetKey]
    if not meta then
        warnOnce("pickup-target-" .. tostring(targetKey), "Unknown pickup target " .. tostring(targetKey))
        return
    end
    local item = itemObject(targetKey)
    if not item then
        warnOnce("pickup-item-" .. tostring(targetKey), "Could not load item for pickup target " .. tostring(targetKey))
        return
    end
    local soft = objectToSoftReference(item)
    local grants = {}
    local planned = grantPlan or {
        { item = targetKey, count = math.max(1, math.floor(tonumber(quantity) or 1)) },
    }
    for _, entry in ipairs(planned) do
        local grantItem = entry.item == targetKey and item or itemObject(entry.item)
        if not grantItem then
            warnOnce("pickup-grant-item-" .. tostring(entry.item),
                "Could not load item for pickup grant " .. tostring(entry.item)
                .. " (target " .. tostring(targetKey) .. ")")
            return
        end
        grants[#grants + 1] = {
            soft = objectToSoftReference(grantItem),
            object = grantItem,
            count = math.max(1, math.floor(tonumber(entry.count) or 1)),
        }
    end
    local preserved = {}
    for _, entry in ipairs(preserve or {}) do
        local preservedObject = loadObject(entry.path)
        if not isValid(preservedObject) then
            warnOnce("pickup-preserve-" .. tostring(entry.item),
                "Could not load preserved pickup item " .. tostring(entry.item))
            return
        end
        preserved[#preserved + 1] = {
            soft = objectToSoftReference(preservedObject),
            object = preservedObject,
            count = math.max(1, math.floor(tonumber(entry.count) or 1)),
        }
    end
    local itemsMap = actor.ItemsToGrant
    if itemsMap then
        local ok = pcall(function()
            itemsMap:Empty()
            for _, entry in ipairs(grants) do
                itemsMap:Add(entry.soft or entry.object, entry.count)
            end
            for _, entry in ipairs(preserved) do
                itemsMap:Add(entry.soft or entry.object, entry.count)
            end
        end)
        if not ok then
            warnOnce("pickup-grant-" .. tostring(targetKey), "Could not write ItemsToGrant for " .. targetKey)
        end
    end
    if soft or item then
        local ok = pcall(function() actor.PickupConfigOverride = soft end)
        if not ok then
            pcall(function() actor.PickupConfigOverride = item end)
        end
    end
    syncPickupVisuals(actor, targetKey, useTargetRestTransform, true)
end

-- The vanilla Knight_RustySwordPickup destroys itself only when the player
-- owns the original RustySword_Item or its evolved form. A randomized starter
-- is a different item, so the vanilla check stays false forever and the camp
-- keeps offering the remapped starter again after every map load. Mirror the
-- vanilla ownership check for the chosen starter (including its evolved form).
-- A persisted claim is only a fallback for the unlikely case where the game's
-- inventory query is unavailable.
local STARTER_CLAIM_KEY = "QDRandomizerStarterClaimed"
-- Evolved weapons are not part of the randomized item catalog (data.items),
-- so their object paths are listed explicitly. Vanilla checks RustySword_Item
-- and RustedSwordEvolved_Item; the randomized Rusted Spear can likewise evolve
-- into Jigeki's Serpent Thrust and stop counting as the base starter item.
local STARTER_EVOLUTIONS = {
    wep_rustysword = "/Game/Items/Weapons/RustedSwordEvolved/RustedSwordEvolved_Item.RustedSwordEvolved_Item",
    wep_rustyspear = "/Game/Items/Weapons/BasicSpearEvolved/BasicSpearEvolved_Item.BasicSpearEvolved_Item",
}

local function starterInventoryCount(actor, starterItem)
    local utils = StaticFindObject("/Script/QueensDomain.Default__FS_SaveGameUtils")
    if not isValid(utils) then return nil, "FS_SaveGameUtils unavailable" end
    local meta = data.items[starterItem]
    if not meta then return nil, "starter metadata unavailable: " .. tostring(starterItem) end
    local candidates = { meta.path }
    if STARTER_EVOLUTIONS[starterItem] then
        candidates[#candidates + 1] = STARTER_EVOLUTIONS[starterItem]
    end
    local total = 0
    for _, path in ipairs(candidates) do
        local itemObj = loadObject(path)
        if not isValid(itemObj) then return nil, "item object unavailable: " .. tostring(path) end
        local soft = objectToSoftReference(itemObj)
        if soft == nil then return nil, "soft item reference unavailable: " .. tostring(path) end
        local ok, count = pcall(function() return utils:GetInventoryItemCountSoft(actor, soft) end)
        if not ok or type(count) ~= "number" then
            return nil, "inventory query failed for " .. tostring(path) .. ": " .. tostring(count)
        end
        total = total + count
    end
    return total
end

local function starterAlreadyOwned(actor, starterItem)
    if starterItem == data.starter.item then return false end
    local count, queryErr = starterInventoryCount(actor, starterItem)
    if count ~= nil then
        if count > 0 then
            if readNamed(currentSave, STARTER_CLAIM_KEY) ~= 1 then
                writeMarker(currentInstance, currentSave, STARTER_CLAIM_KEY, 1)
            end
            return true
        end
        return false
    end
    warnOnce("starter-ownership", "Could not check randomized starter ownership: " .. tostring(queryErr))
    return readNamed(currentSave, STARTER_CLAIM_KEY) == 1
end

local function rememberStarterClaim()
    if currentSaveKind ~= "random" or not currentLayout then return end
    local target = currentLayout.starterItem
    if not target or target == data.starter.item then return end
    if readNamed(currentSave, STARTER_CLAIM_KEY) == 1 then return end
    if writeMarker(currentInstance, currentSave, STARTER_CLAIM_KEY, 1) then
        debug("Starter claimed marker saved: " .. tostring(target))
    end
end

local function applyPickupMapping(actor)
    local useLayout = config.RandomizeItems and currentLayout ~= nil
    if not useLayout and not config.EaseShopTrident then return end
    local className = objectShortName(classOf(actor))
    if useLayout and className == starterClassShort then
        local target = currentLayout.starterItem
        if target and target ~= data.starter.item then
            debug("Starter pickup -> " .. tostring(target) .. " (" .. className .. ")")
            applyPickupItem(actor, target, 1, nil, nil, true)
        end
        return
    end
    local mapName, actorName = actorWorldIdentity(actor)
    if not mapName then
        debug("Pickup without map identity: " .. className .. " " .. fullName(actor))
        return
    end
    local slotId = "M|" .. mapName .. "|" .. actorName
    local slot = mapSlotByID[slotId]
    if not slot then
        -- Placed actors can acquire a UE instance suffix at runtime:
        -- map data says WoodClub_Pickup, the live actor is WoodClub_Pickup_4.
        -- If the exact name is absent, retry with the final _<digits> removed.
        -- Data was checked for collisions with an unsuffixed prefix; the exact
        -- lookup always wins, so deliberate names ending in _<digits> are safe.
        local baseActorName = actorName:match("^(.-)_%d+$")
        if baseActorName then
            local aliasId = "M|" .. mapName .. "|" .. baseActorName
            local aliasSlot = mapSlotByID[aliasId]
            if aliasSlot then
                slotId = aliasId
                slot = aliasSlot
            end
        end
    end
    local target = effectiveItemTarget(slotId, useLayout)
    if not slot or not target then
        debug("Pickup candidate " .. className .. " " .. fullName(actor)
            .. " at " .. mapName .. "|" .. actorName
            .. " slot=" .. tostring(slot ~= nil) .. " target=" .. tostring(target))
    end
    if not slot then
        if target then
            debug("Pickup target without current slot: " .. slotId .. " (" .. className .. ")")
        end
        return
    end
    if not target then
        debug("Pickup slot without layout target: " .. slotId .. " (" .. className .. ")")
        return
    end
    local grantList
    if useLayout then
        grantList = currentLayout.grants and currentLayout.grants[slotId]
        if config.EaseBeltBasicDagger and slotId == Ease.BELT_SLOT_ID and grantList then
            grantList = Ease.beltGrantPlan(grantList, true)
        end
    end
    -- A bundle slot may have its original first item but different extra
    -- grants (e.g. Knifebelt primary Throwing Dagger plus a Stone Block), so
    -- only skip plain single-item slots whose target is unchanged.
    if slot.item == target and grantList == nil then return end
    debug("Map pickup " .. slotId .. " (" .. className .. ") -> " .. tostring(target)
        .. " qty=" .. tostring(slot.quantity or 1))
    local grantTargets = grantList or { target }
    local order, counts = {}, {}
    for _, itemKey in ipairs(grantTargets) do
        if counts[itemKey] == nil then
            counts[itemKey] = 0
            order[#order + 1] = itemKey
        end
        counts[itemKey] = counts[itemKey] + 1
    end
    local grantPlan, parts = {}, {}
    for _, itemKey in ipairs(order) do
        grantPlan[#grantPlan + 1] = { item = itemKey, count = counts[itemKey] }
        parts[#parts + 1] = tostring(itemKey) .. "x" .. tostring(counts[itemKey])
    end
    if #grantTargets > 1 then
        debug("Pickup grants for " .. slotId .. ": " .. table.concat(parts, " + "))
    end
    -- Map/chest pickups anchor at the source actor root's placed position and
    -- rotation, then apply the target item's own PickupGraphics rest offset,
    -- rest rotation and root-compensated scale.
    applyPickupItem(actor, target, slot.quantity, slot.preserve, grantPlan, false)
end

local function currentActiveWorldAddress()
    local ok, controllers = pcall(FindAllOf, "PlayerController")
    if not ok or type(controllers) ~= "table" then return nil end
    local checked = 0
    for _, controller in ipairs(controllers) do
        if isValid(controller) then
            checked = checked + 1
            if checked > 32 then break end
            local isLocalOk, isLocal = pcall(function() return controller:IsLocalPlayerController() end)
            if not isLocalOk or isLocal then
                local world = nil
                local pawn = nil
                pcall(function() pawn = controller.Pawn end)
                if isValid(pawn) then
                    pcall(function() world = pawn:GetWorld() end)
                end
                if not isValid(world) then
                    pcall(function() world = controller:GetWorld() end)
                end
                if isValid(world) then return objectAddress(world) end
            end
        end
    end
    return nil
end

local function actorBelongsToActiveWorld(actor, worldAddress)
    if not worldAddress or worldAddress == 0 then return false end
    local world = nil
    pcall(function() world = actor:GetWorld() end)
    if isValid(world) and objectAddress(world) == worldAddress then return true end
    local level = nil
    pcall(function() level = actor:GetLevel() end)
    if isValid(level) then
        local owningWorld = nil
        pcall(function() owningWorld = level.OwningWorld end)
        if isValid(owningWorld) and objectAddress(owningWorld) == worldAddress then return true end
        local levelWorld = nil
        pcall(function() levelWorld = level:GetWorld() end)
        if isValid(levelWorld) and objectAddress(levelWorld) == worldAddress then return true end
    end
    return false
end

local function rescanPickups()
    if not config.RandomizeItems or not currentLayout then return 0 end
    local ok, actors = pcall(FindAllOf, "ItemPickup_Base_C")
    if not ok or type(actors) ~= "table" then
        debug("Pickup rescan returned no actor list (" .. tostring(actors) .. ")")
        return 0
    end
    local worldAddress = currentActiveWorldAddress()
    if not worldAddress then
        debug("Pickup rescan deferred: no active local player world")
        return 0
    end
    local count, skipped = 0, 0
    for _, actor in ipairs(actors) do
        if isValid(actor) and actorBelongsToActiveWorld(actor, worldAddress) then
            pcall(applyPickupMapping, actor)
            count = count + 1
        elseif isValid(actor) then
            skipped = skipped + 1
        end
    end
    debug("Pickup rescan inspected " .. count .. " active-world actors; skipped " .. skipped)
    return count
end

-- ---------------------------------------------------------------------------
-- Quest reward class redirection
-- ---------------------------------------------------------------------------
local function resolveQuestReplacement(classParam, worldContextParam, ownerParam)
    if not config.RandomizeItems or not currentLayout then return nil end
    local classObj = pget(classParam)
    if not isValid(classObj) then return nil end
    local clsFull = fullName(classObj)
    local clsShort = objectShortName(classObj)
    local targetPath = questClassMap.full[clsFull] or questClassMap.short[clsShort]
    if not targetPath then return nil end
    -- The non-Key quest pickup classes are unique to NPC reward lists. An
    -- optional owner check is still used when the owner carries RewardList,
    -- avoiding accidental use of the same class elsewhere.
    local owner = pget(ownerParam)
    local context = pget(worldContextParam)
    local function hasRewardList(obj)
        if not isValid(obj) then return false, false end
        local ok, value = pcall(function() return obj.RewardList end)
        if not ok then return false, false end
        return value ~= nil, true
    end
    local hasOwner, ownerChecked = hasRewardList(owner)
    local hasContext, contextChecked = hasRewardList(context)
    if not hasOwner and not hasContext then
        if ownerChecked or contextChecked then
            return nil
        end
        -- If neither object exposes RewardList we cannot verify; the class
        -- itself is sufficiently unique for this scope.
    end
    local targetClass = loadObject(targetPath)
    if not isValid(targetClass) then
        warnOnce("quest-class-" .. targetPath, "Could not load quest replacement class " .. targetPath)
        return nil
    end
    debug("Quest reward " .. clsShort .. " -> " .. tostring(targetPath))
    return targetClass
end

local function resolveEnemySpawnerReplacement(classParam, ownerParam)
    if not config.RandomizeMonsters or not currentLayout then return nil end
    local classObj = pget(classParam)
    if not isValid(classObj) then return nil end
    local owner = pget(ownerParam)
    if not isValid(owner) then return nil end
    local mapName, actorName = actorWorldIdentity(owner)
    if not mapName then return nil end
    local slotPrefix = "E|" .. mapName .. "|"
    local targetPath = currentLayout.spawnerTargets[slotPrefix .. actorName]
    if not targetPath then
        -- Map actor labels in map_actors3.tsv have numeric instance suffixes
        -- stripped. Live spawner objects may be named e.g.
        -- Boner_Mossy_Archer_Spawner2_2; try the same safe alias as pickups.
        -- Potion Lizers use explicit runtime names where labels collide.
        local baseActorName = actorName:match("^(.-)_%d+$")
        if baseActorName then
            targetPath = currentLayout.spawnerTargets[slotPrefix .. baseActorName]
        end
    end
    if not targetPath then return nil end

    local currentData
    pcall(function() currentData = owner.EnemyData end)
    if not isValid(currentData) then return nil end
    local currentClass
    pcall(function() currentClass = currentData.EnemyBP end)
    if not isValid(currentClass) then return nil end
    if currentClass:GetAddress() ~= classObj:GetAddress() then return nil end

    local targetData = loadObject(targetPath)
    if not isValid(targetData) then
        warnOnce("spawner-data-" .. targetPath, "Could not load target EnemyData " .. targetPath)
        return nil
    end
    local targetClass
    pcall(function() targetClass = targetData.EnemyBP end)
    if not isValid(targetClass) then
        warnOnce("spawner-class-" .. targetPath, "Target EnemyData has no EnemyBP: " .. targetPath)
        return nil
    end

    if currentData:GetAddress() ~= targetData:GetAddress() then
        local assigned = pcall(function() owner.EnemyData = targetData end)
        if not assigned then
            warnOnce("spawner-assign-" .. targetPath,
                "Could not assign EnemyData to spawner for " .. targetPath)
            return nil
        end
        local readback
        pcall(function() readback = owner.EnemyData end)
        if not isValid(readback) or readback:GetAddress() ~= targetData:GetAddress() then
            warnOnce("spawner-readback-" .. targetPath,
                "EnemyData assignment did not stick for " .. targetPath)
            return nil
        end
    end
    debug("Monster spawn " .. mapName .. "|" .. actorName .. " -> " .. targetPath)
    return targetClass
end

-- ---------------------------------------------------------------------------
-- Frozen-state activation
-- ---------------------------------------------------------------------------
local function setCurrentState(instance, save, seed, layout, version, kind)
    currentInstance = instance
    currentSave = save
    currentSeed = seed
    currentLayout = layout
    currentDataVersion = version
    currentSaveKind = kind
    currentEaseTridentPlan = nil
    currentCriticalPlan = {}
    if layout and config.EaseShopTrident then
        if not config.RandomizeCriticalItems then
            currentCriticalPlan = Critical.protectionPlan(layout.targets, itemTargetBySlotId, false)
        end
        currentEaseTridentPlan = Ease.tridentSwapPlan(
            Critical.applyPlan(layout.targets, currentCriticalPlan), data.shopSlots, true)
    elseif layout and not config.RandomizeCriticalItems then
        currentCriticalPlan = Critical.protectionPlan(layout.targets, itemTargetBySlotId, false)
    end
    buildQuestClassMap()
    local parts = {}
    if kind == "random" then
        parts[#parts + 1] = "random seed=" .. tostring(seed)
        if layout then
            parts[#parts + 1] = "starter=" .. tostring(layout.starterItem)
        end
    else
        parts[#parts + 1] = "legacy (no randomizer marker)"
    end
    parts[#parts + 1] = "items=" .. (config.RandomizeItems and "on" or "off")
    parts[#parts + 1] = "monsters=" .. (config.RandomizeMonsters and "on" or "off")
    parts[#parts + 1] = "easier=" .. tostring(Ease.countEnabled(config)) .. "/" .. tostring(#Ease.OPTION_KEYS)
    local report = table.concat(parts, ", ")
    if report ~= lastReportedState then
        lastReportedState = report
        say("Character state: " .. report)
    end
end

local function refreshCharacter(instance, reason, allowNew)
    if not isValid(instance) then instance = findGameInstance() end
    local save = activeSave(instance)
    if not isValid(save) then return end
    local seed = readNamed(save, SEED_KEY)
    local storedVersion = readNamed(save, VERSION_KEY)
    if not seed or seed <= 0 then
        local hasSaved, checked = readBoolProperty(save, "HasEverSaved")
        if allowNew and checked and hasSaved == false then
            local newSeed = generateSeed(save)
            local ok, layout = pcall(Layout.generate, data, newSeed, RNG, config)
            if not ok then
                say("Could not generate new layout: " .. tostring(layout))
                setCurrentState(instance, save, nil, nil, nil, "legacy")
            else
                local valid, err = Layout.validate(data, layout)
                if not valid then
                    say("New layout failed validation: " .. tostring(err))
                    setCurrentState(instance, save, nil, nil, nil, "legacy")
                else
                    local seeded = writeMarker(instance, save, SEED_KEY, newSeed)
                    writeMarker(instance, save, VERSION_KEY, data.dataVersion)
                    if not seeded then
                        warnOnce("seed-write", "Could not write randomizer seed into save data")
                    end
                    local written, writeErr = writeLayoutFile(layout)
                    if not written then
                        warnOnce("layout-write-new", "Could not write layout file: " .. tostring(writeErr))
                    end
                    setCurrentState(instance, save, newSeed, layout, data.dataVersion, "random")
                    say("Generated new frozen layout for seed " .. newSeed .. " (" .. tostring(reason) .. ")")
                end
            end
        else
            setCurrentState(instance, save, nil, nil, nil, "legacy")
        end
    else
        local layout = layoutForSeed(seed, storedVersion)
        if layout then
            setCurrentState(instance, save, seed, layout, storedVersion, "random")
        else
            setCurrentState(instance, save, nil, nil, storedVersion, "legacy")
        end
    end
end

-- ---------------------------------------------------------------------------
-- Hooks
-- ---------------------------------------------------------------------------
local hooksInstalled = false
local pendingBlueprintHooks = {}
local blueprintRetryScheduled = false
local blueprintRetryAttempts = 0
local BLUEPRINT_RETRY_LIMIT = 160
local BLUEPRINT_RETRY_INTERVAL_MS = 250

local function runOnGameThread(fn)
    local okThread, isGameThread = pcall(function() return IsInGameThread() end)
    if okThread and isGameThread then
        return pcall(fn)
    end
    if ExecuteInGameThread then
        return pcall(ExecuteInGameThread, fn)
    end
    return pcall(fn)
end

-- A map load can still be constructing pickups when ClientRestart fires.
-- Re-scan a few times on the game thread, filtering to the active player
-- world. The token cancels timers from an older map/character.
local PICKUP_RETRY_DELAYS_MS = { 500, 1500, 4000 }
local pickupRetryToken = 0
local function schedulePickupRetries()
    if not ExecuteWithDelay then return end
    pickupRetryToken = pickupRetryToken + 1
    local token = pickupRetryToken
    local function retry(index)
        if token ~= pickupRetryToken then return end
        if not config.RandomizeItems or not currentLayout then return end
        runOnGameThread(function()
            if token ~= pickupRetryToken then return end
            rescanPickups()
            if index < #PICKUP_RETRY_DELAYS_MS then
                pcall(ExecuteWithDelay, PICKUP_RETRY_DELAYS_MS[index + 1], function()
                    retry(index + 1)
                end)
            end
        end)
    end
    pcall(ExecuteWithDelay, PICKUP_RETRY_DELAYS_MS[1], function() retry(1) end)
end

local function installBlueprintSpec(spec)
    if spec.installed then return true end
    local path = spec.classPath .. ":" .. spec.method
    local functionObject
    pcall(function() functionObject = StaticFindObject(path) end)
    if not isValid(functionObject) then
        spec.lastError = "function not loaded"
        return false
    end
    local function invokeCallback(...)
        local success, callbackErr = pcall(spec.callback, ...)
        if not success then
            warnOnce("hook-" .. spec.label .. spec.method,
                spec.method .. " callback error: " .. tostring(callbackErr))
        end
    end
    -- UE4SS 4.0: a single callback on a Blueprint (non-/Script/) UFunction is
    -- a post-hook. A third argument is only a native post-hook and is ignored
    -- for Blueprint functions, so always use the single-callback form here.
    local ok, err = pcall(RegisterHook, path, invokeCallback)
    if not ok then
        spec.lastError = tostring(err)
        return false
    end
    spec.installed = true
    debug("Installed Blueprint hook " .. path)
    return true
end

local function retryPendingBlueprintHooks()
    blueprintRetryScheduled = false
    local remaining = 0
    for i = #pendingBlueprintHooks, 1, -1 do
        local spec = pendingBlueprintHooks[i]
        if installBlueprintSpec(spec) then
            table.remove(pendingBlueprintHooks, i)
        else
            remaining = remaining + 1
        end
    end
    if remaining > 0 and blueprintRetryAttempts < BLUEPRINT_RETRY_LIMIT then
        blueprintRetryAttempts = blueprintRetryAttempts + 1
        if ExecuteWithDelay then
            blueprintRetryScheduled = true
            pcall(ExecuteWithDelay, BLUEPRINT_RETRY_INTERVAL_MS, function()
                runOnGameThread(retryPendingBlueprintHooks)
            end)
        end
    elseif remaining > 0 then
        for _, spec in ipairs(pendingBlueprintHooks) do
            warnOnce("hook-final-" .. spec.label .. spec.method,
                "Could not install Blueprint hook " .. spec.classPath .. ":" .. spec.method
                .. " (" .. tostring(spec.lastError) .. ")")
        end
    end
end

local function scheduleBlueprintRetries()
    if blueprintRetryScheduled then return end
    if not ExecuteWithDelay then return end
    blueprintRetryScheduled = true
    pcall(ExecuteWithDelay, BLUEPRINT_RETRY_INTERVAL_MS, function()
        runOnGameThread(retryPendingBlueprintHooks)
    end)
end

local function installBlueprintHook(classPath, method, callback, label)
    local spec = {
        classPath = classPath,
        method = method,
        callback = callback,
        label = label,
    }
    if installBlueprintSpec(spec) then return true end
    pendingBlueprintHooks[#pendingBlueprintHooks + 1] = spec
    scheduleBlueprintRetries()
    local ok = pcall(NotifyOnNewObject, classPath, function()
        installBlueprintSpec(spec)
    end)
    if not ok then
        warnOnce("hook-notify-" .. label .. method, "NotifyOnNewObject failed for " .. classPath)
    end
    return false
end

local function installNativeHook(path, callback, label)
    local ok, err = pcall(RegisterHook, path, function(...)
        local success, callbackErr = pcall(callback, ...)
        if not success then
            warnOnce("native-" .. label, "Native hook error " .. label .. ": " .. tostring(callbackErr))
        end
    end)
    if ok then
        debug("Installed native pre-hook " .. path)
    else
        warnOnce("native-install-" .. label, "Could not hook " .. path .. ": " .. tostring(err))
    end
    return ok
end

local function installNativePostHook(path, callback, label)
    local ok, err = pcall(RegisterHook, path, function() end, function(...)
        local success, callbackErr = pcall(callback, ...)
        if not success then
            warnOnce("native-post-" .. label, "Native post-hook error " .. label .. ": " .. tostring(callbackErr))
        end
    end)
    if ok then
        debug("Installed native post-hook " .. path)
    else
        warnOnce("native-post-install-" .. label, "Could not post-hook " .. path .. ": " .. tostring(err))
    end
    return ok
end

-- Seed access hooks ---------------------------------------------------------
installBlueprintHook("/Game/Blueprints/FS_GameInstance.FS_GameInstance_C", "InitSave",
    function(self)
        debug("Hook event InitSave")
        refreshCharacter(pget(self), "InitSave", slotLoadSeen)
    end, "gameinstance")

installBlueprintHook("/Game/Blueprints/FS_GameInstance.FS_GameInstance_C", "SetActiveSave",
    function(self)
        debug("Hook event SetActiveSave")
        refreshCharacter(pget(self), "SetActiveSave", slotLoadSeen)
    end, "gameinstance")

installBlueprintHook("/Game/Blueprints/FS_GameInstance.FS_GameInstance_C", "ForceLoadNewSlot",
    function(self)
        debug("Hook event ForceLoadNewSlot")
        slotLoadSeen = true
        refreshCharacter(pget(self), "ForceLoadNewSlot", true)
        -- Patch reward-list class defaults before the new character's map is
        -- opened, so Chef/Fishwife instances inherit the frozen Food targets.
        applyQuestRewardLists(config.RandomizeItems and currentLayout ~= nil)
    end, "gameinstance")

-- Map pickups ---------------------------------------------------------------
-- Blueprint RegisterHook callbacks in UE4SS 4.0 run after the Blueprint
-- function returns. Remap after the pickup initializes and after any state
-- restore/refresh that can rebuild its visuals or its grant map. Also remap
-- at interaction/pickup time so the final write is as close as possible to
-- the actual grant.
local function remapPickupCallback(self)
    local actor = pget(self)
    -- After the randomized starter has been granted, the native pickup
    -- completion flow still calls Pickup / HideToWaitForActivation / state
    -- callbacks. Do not re-apply item config, transforms or visuals during
    -- those callbacks: that re-arms the already-taken starter and can leave
    -- its ground model visible again when the camp reloads. Leave the
    -- original deactivation flow alone once the starter is owned.
    if config.RandomizeItems and currentLayout then
        local target = currentLayout.starterItem
        if target and target ~= data.starter.item
            and objectShortName(classOf(actor)) == starterClassShort
            and starterAlreadyOwned(actor, target) then
            -- The quest-state interface on Knight_RustySwordPickup can make
            -- the same actor visible again after a boss/progress event. Hide
            -- it again after that native callback (never destroy during the
            -- pickup animation, which owns player input).
            local hideOk, hideErr = pcall(function() actor:SetActorHiddenInGame(true) end)
            pcall(function() actor:SetActorEnableCollision(false) end)
            if hideOk then
                debug("Starter pickup post-grant remap skipped and kept hidden (already owned "
                    .. tostring(target) .. ")")
            else
                warnOnce("starter-hide-duplicate", "Could not hide already-owned starter pickup: " .. tostring(hideErr))
            end
            return
        end
    end
    applyPickupMapping(actor)
end

installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "ReceiveBeginPlay",
    remapPickupCallback, "pickup")

-- Activated contents (for example chest items) can run state setup after the
-- initial BeginPlay. Re-apply the frozen mapping after activation as well.
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "Activate",
    remapPickupCallback, "pickup-activate")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "SetState",
    remapPickupCallback, "pickup-state")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "RefreshFullState",
    remapPickupCallback, "pickup-refresh")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "RestoreGrantedItemsFromSave",
    remapPickupCallback, "pickup-restore")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "Restore State From Save Data",
    remapPickupCallback, "pickup-restore-state")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "Interact",
    remapPickupCallback, "pickup-interact")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "Pickup",
    remapPickupCallback, "pickup-pickup")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "HideToWaitForActivation",
    remapPickupCallback, "pickup-hide")

-- Blueprint hooks only observe the function on the class that defines it.
-- Several pickup families override the base lifecycle, so hook each
-- intermediate class that actually defines those events. TreasurePickup_Base
-- alone is used by 49 randomizable map slots; Food has separate pickup and
-- pedestal bases; GoldCrab overrides its own interaction methods.
installBlueprintHook("/Game/Items/Treasure/Shared/TreasurePickup_Base.TreasurePickup_Base_C", "ReceiveBeginPlay",
    remapPickupCallback, "pickup-treasure-begin")
installBlueprintHook("/Game/Items/Treasure/Shared/TreasurePickup_Base.TreasurePickup_Base_C", "Activate",
    remapPickupCallback, "pickup-treasure-activate")
installBlueprintHook("/Game/Items/Treasure/Shared/TreasurePickup_Base.TreasurePickup_Base_C", "HideToWaitForActivation",
    remapPickupCallback, "pickup-treasure-hide")
installBlueprintHook("/Game/Items/Treasure/Shared/TreasurePickup_Base.TreasurePickup_Base_C", "Interact",
    remapPickupCallback, "pickup-treasure-interact")
installBlueprintHook("/Game/Items/Treasure/Shared/TreasurePickup_Base.TreasurePickup_Base_C", "Pickup",
    remapPickupCallback, "pickup-treasure-pickup")

installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pickup_Base.Food_Pickup_Base_C", "Restore State From Save Data",
    remapPickupCallback, "pickup-food-restore-state")
installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pickup_Base.Food_Pickup_Base_C", "Interact",
    remapPickupCallback, "pickup-food-interact")
installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pickup_Base.Food_Pickup_Base_C", "Pickup",
    remapPickupCallback, "pickup-food-pickup")
installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pedestal_Base.Food_Pedestal_Base_C", "Restore State From Save Data",
    remapPickupCallback, "pickup-food-pedestal-restore-state")
installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pedestal_Base.Food_Pedestal_Base_C", "HideToWaitForActivation",
    remapPickupCallback, "pickup-food-pedestal-hide")
installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pedestal_Base.Food_Pedestal_Base_C", "Interact",
    remapPickupCallback, "pickup-food-pedestal-interact")
installBlueprintHook("/Game/Items/Upgrades/SharedContent/Food_Pedestal_Base.Food_Pedestal_Base_C", "Pickup",
    remapPickupCallback, "pickup-food-pedestal-pickup")

installBlueprintHook("/Game/Items/Treasure/GoldCrab/GoldCrab_Pickup.GoldCrab_Pickup_C", "HideToWaitForActivation",
    remapPickupCallback, "pickup-goldcrab-hide")
installBlueprintHook("/Game/Items/Treasure/GoldCrab/GoldCrab_Pickup.GoldCrab_Pickup_C", "Interact",
    remapPickupCallback, "pickup-goldcrab-interact")
installBlueprintHook("/Game/Items/Treasure/GoldCrab/GoldCrab_Pickup.GoldCrab_Pickup_C", "Pickup",
    remapPickupCallback, "pickup-goldcrab-pickup")

-- The starter sword pickup overrides ReceiveBeginPlay and Pickup. Its original
-- ReceiveBeginPlay prepares another ground pickup whenever the player has
-- neither the vanilla RustySword nor RustedSwordEvolved. For a randomized
-- starter, this check is now satisfied by owning the chosen starter (or its
-- evolved form): remove that respawned duplicate before remapping it. The
-- first spawn still works normally because inventory does not contain it yet.
--
-- IMPORTANT: only guard ReceiveBeginPlay here. Pickup also runs AFTER the
-- actual acquisition has added the item and while the game's pickup animation
-- owns player input; destroying the actor from that callback leaves input
-- permanently locked (observed in v1.3.11). The Pickup hook must stay a plain
-- remap-only callback.
local function starterPickupCallback(self)
    local actor = pget(self)
    if not config.RandomizeItems or not currentLayout then return end
    local target = currentLayout.starterItem
    if target and target ~= data.starter.item and starterAlreadyOwned(actor, target) then
        local ok, destroyErr = pcall(function() actor:K2_DestroyActor() end)
        if ok then
            debug("Starter pickup duplicate suppressed; already owned " .. tostring(target))
        else
            warnOnce("starter-duplicate-destroy", "Could not remove duplicate starter pickup: " .. tostring(destroyErr))
        end
        return
    end
    applyPickupMapping(actor)
end

local function starterGrantedCallback(self)
    local actor = pget(self)
    if not config.RandomizeItems or not currentLayout then return end
    if objectShortName(classOf(actor)) ~= starterClassShort then return end
    rememberStarterClaim()
end

installBlueprintHook("/Game/NPCs/Knight/Knight_Ekonta/Knight_RustySwordPickup.Knight_RustySwordPickup_C", "ReceiveBeginPlay",
    starterPickupCallback, "pickup-starter")
installBlueprintHook("/Game/NPCs/Knight/Knight_Ekonta/Knight_RustySwordPickup.Knight_RustySwordPickup_C", "Pickup",
    remapPickupCallback, "pickup-starter-pickup")
-- Knight_RustySwordPickup implements QuestStateInterface. Camp/progress
-- restoration calls these directly, without ReceiveBeginPlay or rescanning
-- pickups. Without these hooks the already-collected starter can be re-shown
-- after the first boss while still reporting that it is owned.
installBlueprintHook("/Game/NPCs/Knight/Knight_Ekonta/Knight_RustySwordPickup.Knight_RustySwordPickup_C", "SetQuestStateActive",
    remapPickupCallback, "pickup-starter-quest-active")
installBlueprintHook("/Game/NPCs/Knight/Knight_Ekonta/Knight_RustySwordPickup.Knight_RustySwordPickup_C", "SetQuestStateInactive",
    remapPickupCallback, "pickup-starter-quest-inactive")
installBlueprintHook("/Game/Blueprints/ItemPickup_Base.ItemPickup_Base_C", "GrantItemsAndActivate",
    starterGrantedCallback, "pickup-starter-granted")

-- Food quest reward classes are patched per index in the NPC RewardList. The
-- post-BeginPlay hook also updates already-instantiated NPCs, while the shared
-- data pass above updates their class defaults for future instances.
local function remapRewardListNpcCallback(self)
    applyRewardListToNpc(pget(self), config.RandomizeItems and currentLayout ~= nil)
end

for _, group in ipairs(questRewardNpcGroupList) do
    installBlueprintHook(group.npcClass, "ReceiveBeginPlay", remapRewardListNpcCallback,
        "quest-rewardlist-" .. group.npcClassShort)
end

-- Quest reward pickup class redirection -------------------------------------
installNativeHook("/Script/Engine.GameplayStatics:BeginDeferredActorSpawnFromClass",
    function(context, worldContextParam, actorClassParam, spawnTransform, collisionHandling, ownerParam)
        local targetClass = resolveQuestReplacement(actorClassParam, worldContextParam, ownerParam)
        if not targetClass then
            targetClass = resolveEnemySpawnerReplacement(actorClassParam, ownerParam)
        end
        if targetClass then
            pset(actorClassParam, targetClass)
        end
    end, "BeginDeferredActorSpawnFromClass")

-- Re-apply shared-data mutations after map loads and catch missed pickups ----
installNativePostHook("/Script/Engine.PlayerController:ClientRestart",
    function(self)
        refreshCharacter(nil, "ClientRestart", false)
        if #pendingBlueprintHooks > 0 then
            retryPendingBlueprintHooks()
        end
        if currentLayout then
            applyItemAssets(true)
            rescanPickups()
            schedulePickupRetries()
        else
            applyItemAssets(true)
        end
    end, "ClientRestart")

-- Keep the optional early energy-battery unlock in sync with the active
-- inventory. The normal item plan runs on map loads; this light poll also
-- notices energy weapons obtained from shop purchases or non-pickup grants.
if config.EaseEnergyBatteryShop and ExecuteWithDelay then
    local function easeShopTick()
        pcall(function()
            runOnGameThread(function()
                if currentSave then refreshEaseEnergyBatteryShop() end
            end)
        end)
        pcall(ExecuteWithDelay, 1000, easeShopTick)
    end
    pcall(ExecuteWithDelay, 1000, easeShopTick)
end

-- ---------------------------------------------------------------------------
-- Console commands
-- ---------------------------------------------------------------------------
if config.ConsoleCommands then
    local function tableCount(t)
        local count = 0
        for _ in pairs(t or {}) do count = count + 1 end
        return count
    end

    local function describeState()
        local save = currentSave
        local parts = {}
        parts[#parts + 1] = "QDRandomizer " .. tostring(data.modVersion)
        parts[#parts + 1] = "dataVersion=" .. tostring(data.dataVersion)
        if currentSaveKind == "random" then
            parts[#parts + 1] = "character=random seed=" .. tostring(currentSeed)
            if currentLayout then
                parts[#parts + 1] = "starter=" .. tostring(currentLayout.starterItem)
                parts[#parts + 1] = "itemTargets=" .. tostring(tableCount(currentLayout.targets))
                parts[#parts + 1] = "spawnerTargets=" .. tostring(tableCount(currentLayout.spawnerTargets))
            end
        else
            parts[#parts + 1] = "character=legacy"
        end
        parts[#parts + 1] = "items=" .. (config.RandomizeItems and "on" or "off")
        parts[#parts + 1] = "monsters=" .. (config.RandomizeMonsters and "on" or "off")
        if save then
            parts[#parts + 1] = "save=" .. fullName(save)
        end
        return table.concat(parts, ", ")
    end

    local function registerConsole()
        local ok, err = pcall(RegisterConsoleCommandHandler, "qdr", function(fullCommand, parameters, ar)
            local action = parameters and parameters[1] or "help"
            if action == "status" then
                say(describeState())
                return true
            elseif action == "apply" then
                refreshCharacter(nil, "console", false)
                applyItemAssets(true)
                if currentLayout then
                    rescanPickups()
                    schedulePickupRetries()
                end
                say("Applied current character state: " .. describeState())
                return true
            elseif action == "verify" then
                if not currentLayout then
                    say("No active randomizer layout (legacy character or disabled items)")
                else
                    local valid, err = Layout.validate(data, currentLayout)
                    if valid then
                        say("Layout valid: seed=" .. tostring(currentSeed))
                    else
                        say("Layout invalid: " .. tostring(err))
                    end
                end
                return true
            end
            say("Commands: qdr status | qdr apply | qdr verify")
            return true
        end)
        if not ok then
            warnOnce("console", "Could not register console command: " .. tostring(err))
        end
    end
    registerConsole()
end

-- Optional ESC-menu settings page, backed by Vanilla UI Library. This is a
-- soft dependency: if the library is missing or disabled the randomizer keeps
-- working and logs one warning instead of failing.
do
    local OptionsModule, optionsErr = loadLuaModule("qdr_options.lua")
    if not OptionsModule or type(OptionsModule.start) ~= "function" then
        warnOnce("options-module", "Could not load ESC options module: " .. tostring(optionsErr))
    else
        local ok, startErr = pcall(OptionsModule.start, {
            scriptsDir = scriptsDir,
            configPath = scriptsDir .. "../config.lua",
            config = config,
            ease = Ease,
            debug = debug,
            warnOnce = warnOnce,
        })
        if not ok then
            warnOnce("options-init", "ESC options page unavailable (install/enable Vanilla UI Library 1.0.4+): "
                .. tostring(startErr))
        end
    end
end

-- Try an initial non-creating refresh for the case where a save is already
-- active when the mod finishes loading. (Normally mods load at the title
-- screen, before the player chooses a character.)
if ExecuteWithDelay then
    pcall(ExecuteWithDelay, 1500, function()
        runOnGameThread(function()
            if currentSave == nil then
                refreshCharacter(nil, "initial", false)
            end
        end)
    end)
end
