-- Pure helpers for readback verification of pickup visual transforms.
-- Kept independent from UE4SS globals so they can be tested offline.
local Visual = {}

local function field(value, names)
    if value == nil then return nil end
    for _, name in ipairs(names) do
        local ok, result = pcall(function() return value[name] end)
        if ok and type(result) == "number" then return result end
    end
    return nil
end

function Visual.vector(value)
    local x = field(value, { "X", "x" })
    local y = field(value, { "Y", "y" })
    local z = field(value, { "Z", "z" })
    if x == nil or y == nil or z == nil then return nil end
    return { X = x, Y = y, Z = z }
end

function Visual.rotator(value)
    local pitch = field(value, { "Pitch", "pitch", "PITCH" })
    local yaw = field(value, { "Yaw", "yaw", "YAW" })
    local roll = field(value, { "Roll", "roll", "ROLL" })
    if pitch == nil or yaw == nil or roll == nil then return nil end
    return { Pitch = pitch, Yaw = yaw, Roll = roll }
end

function Visual.readVector(owner, property)
    if owner == nil then return nil end
    local value
    local ok = pcall(function() value = owner[property] end)
    if not ok then return nil end
    return Visual.vector(value)
end

function Visual.readRotator(owner, property)
    if owner == nil then return nil end
    local value
    local ok = pcall(function() value = owner[property] end)
    if not ok then return nil end
    return Visual.rotator(value)
end

local function close(a, b, tolerance)
    return type(a) == "number" and type(b) == "number"
        and math.abs(a - b) <= tolerance
end

function Visual.vectorClose(a, b, tolerance)
    if a == nil or b == nil then return false end
    tolerance = tolerance or 0.002
    return close(a.X, b.X, tolerance) and close(a.Y, b.Y, tolerance)
        and close(a.Z, b.Z, tolerance)
end

local function angleClose(a, b, tolerance)
    if type(a) ~= "number" or type(b) ~= "number" then return false end
    local delta = (a - b) % 360
    if delta > 180 then delta = delta - 360 end
    return math.abs(delta) <= tolerance
end

function Visual.rotatorClose(a, b, tolerance)
    if a == nil or b == nil then return false end
    tolerance = tolerance or 0.05
    return angleClose(a.Pitch, b.Pitch, tolerance)
        and angleClose(a.Yaw, b.Yaw, tolerance)
        and angleClose(a.Roll, b.Roll, tolerance)
end

function Visual.multiplyVector(a, b)
    if a == nil or b == nil then return nil end
    if type(a.X) ~= "number" or type(a.Y) ~= "number" or type(a.Z) ~= "number"
        or type(b.X) ~= "number" or type(b.Y) ~= "number" or type(b.Z) ~= "number" then
        return nil
    end
    return { X = a.X * b.X, Y = a.Y * b.Y, Z = a.Z * b.Z }
end

local function engineVector(value)
    return { X = value.X, Y = value.Y, Z = value.Z }
end

local function engineRotator(value)
    return { Pitch = value.Pitch, Yaw = value.Yaw, Roll = value.Roll }
end

-- Snapshot the two places where syncPickupVisuals writes: the source actor's
-- root scale and PickupGraphics' relative transform. The snapshot contains
-- numeric copies only; no engine object wrapper outlives this call.
function Visual.captureTransform(actor, component)
    local snapshot = {}
    local root = nil
    if actor ~= nil then pcall(function() root = actor.RootComponent end) end
    if root ~= nil then
        snapshot.root = root
        snapshot.rootScale = Visual.readVector(root, "RelativeScale3D")
    end
    snapshot.location = Visual.readVector(component, "RelativeLocation")
    snapshot.rotation = Visual.readRotator(component, "RelativeRotation")
    snapshot.scale = Visual.readVector(component, "RelativeScale3D")
    return snapshot
end

function Visual.restoreTransform(actor, component, snapshot)
    if type(snapshot) ~= "table" then return false, "no transform snapshot" end
    local errors = {}
    local function attempt(label, fn)
        local ok, err = pcall(fn)
        if not ok then errors[#errors + 1] = label .. ": " .. tostring(err) end
    end
    if snapshot.location ~= nil then
        attempt("location", function()
            component.RelativeLocation = engineVector(snapshot.location)
        end)
    end
    if snapshot.rotation ~= nil then
        attempt("rotation", function()
            component.RelativeRotation = engineRotator(snapshot.rotation)
        end)
    end
    if snapshot.scale ~= nil then
        attempt("scale", function()
            component.RelativeScale3D = engineVector(snapshot.scale)
        end)
    end
    if snapshot.root ~= nil and snapshot.rootScale ~= nil then
        local ok, err = pcall(function()
            snapshot.root.RelativeScale3D = engineVector(snapshot.rootScale)
        end)
        if not ok and actor ~= nil then
            -- Some mounted roots need the actor-level setter. This is only a
            -- fallback; a normal map pickup root is restored through its own
            -- RelativeScale3D above.
            local okActor, actorErr = pcall(function()
                actor:SetActorScale3D(engineVector(snapshot.rootScale))
            end)
            if not okActor then
                errors[#errors + 1] = "root: " .. tostring(err)
                    .. "; actor fallback: " .. tostring(actorErr)
            end
        end
    end
    if #errors == 0 then return true end
    return false, table.concat(errors, "; ")
end

return Visual
