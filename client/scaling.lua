--[[
    Scaling math + ground-snap helpers + persistent scale loop.
]]

local function norm(vec)
    local mag = math.sqrt(vec.x ^ 2 + vec.y ^ 2 + vec.z ^ 2)
    if mag > 0 then return vec / mag end
    return vec
end

local function vecLen(vec)
    return math.sqrt(vec.x ^ 2 + vec.y ^ 2 + vec.z ^ 2)
end

-- Raycast ground near refZ. Probing from far above (e.g. +5 m) hits overhangs and
-- rooftops in shadowed areas, returning the wrong Z and teleporting the ped.
local function probeGroundZ(x, y, refZ)
    local hit, groundZ = GetGroundZFor_3dCoord(x, y, refZ + 0.5, false)
    if not hit then return false, nil end
    if math.abs(groundZ - refZ) > 1.25 then return false, nil end
    return true, groundZ
end

local lastHitboxRadius = {}

function NexScale.applyHitboxScale(ped, heightScale, bodyScale)
    local cfg = NexScale.Config.scaling and NexScale.Config.scaling.hitbox
    if not cfg or not cfg.enabled then return end
    if not DoesEntityExist(ped) then return end
    if IsPedInAnyVehicle(ped, false) then return end

    local base = cfg.baseRadius or 0.35
    local minR = cfg.minRadius or 0.28
    local maxR = cfg.maxRadius or 0.52
    local radius = base * (heightScale or 1.0)
    radius = math.max(minR, math.min(maxR, radius))

    -- Local player: SetPedCapsule every tick fights movement physics and flings you.
    -- Other clients still apply capsule on your ped so hits register correctly.
    if ped == PlayerPedId() then
        if math.abs((heightScale or 1.0) - 1.0) < 0.001 and lastHitboxRadius[ped] then
            lastHitboxRadius[ped] = nil
            SetPedCapsule(ped, base)
        end
        return
    end

    if lastHitboxRadius[ped] and math.abs(lastHitboxRadius[ped] - radius) < 0.001 then return end
    lastHitboxRadius[ped] = radius
    SetPedCapsule(ped, radius)
end

-- Derive foot-snapped Z from height-above-ground. Menu preview only.
local function footSnappedZ(ped, position, heightScale)
    local hag = GetEntityHeightAboveGround(ped)
    if hag < 0.0 or hag > 5.0 then
        return position.z + NexScale.PED_FOOT_OFFSET * ((heightScale or 1.0) - 1.0)
    end
    local groundZ = position.z - hag
    return groundZ + NexScale.PED_FOOT_OFFSET * heightScale
end

local function shouldGroundSnapPed(ped)
    return not IsEntityInAir(ped)
        and not IsPedInAnyVehicle(ped, false)
        and not IsPedRagdoll(ped)
        and not IsPedSwimming(ped)
        and not IsPedClimbing(ped)
        and not IsPedJumping(ped)
        and not IsPedFalling(ped)
end

-- Movement-aware matrix Z (TGIANN-style): hag-based when still, upright-based when
-- walking — avoids knee bend without absolute ground snaps that fight walk IK.
local function scaledMatrixZ(ped, position, heightScale)
    local speed = GetEntitySpeed(ped)
    local hag = GetEntityHeightAboveGround(ped)
    local adjustedZ
    if speed <= 0.0 and hag < 2.0 then
        adjustedZ = hag - heightScale
    else
        adjustedZ = GetEntityUprightValue(ped) - heightScale
    end
    return position.z - adjustedZ
end

local function matrixScaleOk(forward, right, upVector, horizScale, heightScale)
    local tol = 0.06
    return math.abs(vecLen(forward) - horizScale) < tol
        and math.abs(vecLen(right) - horizScale) < tol
        and math.abs(vecLen(upVector) - heightScale) < tol
end

function NexScale.applyScaleToEntity(ped, heightScale, bodyScale)
    if not DoesEntityExist(ped) then return end
    if IsPedInAnyVehicle(ped, false) then return end

    local forward, right, upVector, position = GetEntityMatrix(ped)

    local horizScale = heightScale * bodyScale
    local forwardNorm = norm(forward)  * horizScale
    local rightNorm   = norm(right)    * horizScale
    local upNorm      = norm(upVector) * heightScale

    local posX, posY, posZ = position.x, position.y, position.z
    local scaled = math.abs((heightScale or 1.0) - 1.0) >= 0.001
        or math.abs((bodyScale or 1.0) - 1.0) >= 0.001

    if NexScale.menuOpen then
        local hit, groundZ = probeGroundZ(position.x, position.y, position.z)
        if hit then
            posZ = groundZ + NexScale.PED_FOOT_OFFSET * heightScale
        else
            posZ = footSnappedZ(ped, position, heightScale)
        end
    elseif scaled and shouldGroundSnapPed(ped) then
        posZ = scaledMatrixZ(ped, position, heightScale)
    end

    -- Local player: skip redundant writes when scale is already correct at 1.0.
    -- When scaled, always apply — TGIANN-style Z needs to track movement each tick.
    local isLocal = ped == PlayerPedId()
    local needsMatrix = not isLocal
        or NexScale.menuOpen
        or scaled
        or not matrixScaleOk(forward, right, upVector, horizScale, heightScale)

    if needsMatrix then
        SetEntityMatrix(ped,
            forwardNorm.x, forwardNorm.y, forwardNorm.z,
            rightNorm.x,   rightNorm.y,   rightNorm.z,
            upNorm.x,      upNorm.y,      upNorm.z,
            posX,          posY,          posZ
        )
    end

    NexScale.applyHitboxScale(ped, heightScale, bodyScale)
end

-- Menu-time snap: place the ped so its feet land on the ground at the given
-- height scale. Only writes when Z actually drifted, so we don't yank a moving
-- animation rig every frame (which is what causes T-pose).
function NexScale.menuSnapToGround(ped, heightScale)
    if not DoesEntityExist(ped) then return end
    local coords = GetEntityCoords(ped)
    local hit, groundZ = probeGroundZ(coords.x, coords.y, coords.z)
    if not hit then return end
    local targetZ = groundZ + NexScale.PED_FOOT_OFFSET * (heightScale or 1.0)
    if math.abs(coords.z - targetZ) > 0.005 then
        SetEntityCoordsNoOffset(ped, coords.x, coords.y, targetZ, false, false, false)
    end
end

-- One-shot ground snap for the local player. Used at scale transitions only —
-- never in the per-frame loop. Skips when the ped is clearly airborne so we
-- don't yank a falling/jumping player down onto whatever's below.
function NexScale.snapLocalPedToGround(heightScale)
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) then return end
    if IsPedInAnyVehicle(ped, false) then return end
    if IsPedFalling(ped) or IsPedJumping(ped) or IsPedRagdoll(ped) then return end

    local coords = GetEntityCoords(ped)
    local hit, groundZ = probeGroundZ(coords.x, coords.y, coords.z)
    if not hit then return end
    if (coords.z - groundZ) > 3.0 then return end -- airborne, leave it

    SetEntityCoordsNoOffset(
        ped,
        coords.x,
        coords.y,
        groundZ + NexScale.PED_FOOT_OFFSET * (heightScale or 1.0),
        false, false, false
    )
end

-- Persistent scale loop — runs for each player whose syncedScales entry is set.
function NexScale.startScale(src, scale)
    local key = tostring(src)
    CreateThread(function()
        while NexScale.syncedScales[key] ~= nil do
            local s = NexScale.syncedScales[key]
            local ped = NexScale.targetPedForServer(src)
            if DoesEntityExist(ped) then
                local ok, err = pcall(NexScale.applyScaleToEntity, ped, s.height, s.body)
                if not ok then
                    print(('^1[nexdev_scalemenu] applyScale failed for %s: %s^7'):format(key, err))
                end
                local speedCfg = NexScale.Config.scaling and NexScale.Config.scaling.scaleSpeed
                if speedCfg and speedCfg.enabled and ped == PlayerPedId() then
                    SetPedMoveRateOverride(ped, speedCfg.inverse and (1 / s.height) or s.height)
                end
            end
            Wait(0)
        end
    end)
end
