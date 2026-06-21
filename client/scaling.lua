--[[
    Scaling math + ground-snap helpers + persistent scale loop + watchdog.
]]

local function norm(vec)
    local mag = math.sqrt(vec.x ^ 2 + vec.y ^ 2 + vec.z ^ 2)
    if mag > 0 then return vec / mag end
    return vec
end

function NexScale.applyScaleToEntity(ped, heightScale, bodyScale)
    local forward, right, upVector, position = GetEntityMatrix(ped)

    -- Height scales the ped uniformly (proportionally taller, not stretched).
    -- Body is an additional horizontal multiplier on top: body 1.0 = proportional,
    -- > 1.0 = fatter, < 1.0 = skinnier.
    local horizScale = heightScale * bodyScale

    local forwardNorm = norm(forward)  * horizScale
    local rightNorm   = norm(right)    * horizScale
    local upNorm      = norm(upVector) * heightScale

    local adjustedZ
    if NexScale.menuOpen then
        -- Menu state: write the ground-snapped Z through the matrix only.
        -- SetEntityCoords[NoOffset] interrupts the animation rig mid-blend
        -- when called rapidly (slider drag) → T-pose. Matrix-only is safe.
        local hit, groundZ = GetGroundZFor_3dCoord(position.x, position.y, position.z + 5.0, false)
        if hit then
            adjustedZ = groundZ + NexScale.PED_FOOT_OFFSET * heightScale
        else
            adjustedZ = position.z
        end
    elseif ped == PlayerPedId()
        and not IsEntityInAir(ped)
        and not IsPedInAnyVehicle(ped, false)
        and not IsPedRagdoll(ped)
        and not IsPedSwimming(ped)
        and not IsPedClimbing(ped)
        and not IsPedJumping(ped)
        and not IsPedFalling(ped) then
        -- Gameplay, local player, on solid ground: track terrain every frame.
        -- Using absolute groundZ means the result never accumulates — feet
        -- always sit at groundZ regardless of how many frames have run.
        local hit, groundZ = GetGroundZFor_3dCoord(position.x, position.y, position.z + 5.0, false)
        if hit then
            adjustedZ = groundZ + NexScale.PED_FOOT_OFFSET * heightScale
        else
            adjustedZ = position.z
        end
    else
        -- Airborne, in-vehicle, ragdoll, climbing, swimming, or a remote ped —
        -- leave Z to the engine so gravity / animation handle it.
        adjustedZ = position.z
    end

    SetEntityMatrix(ped,
        forwardNorm.x, forwardNorm.y, forwardNorm.z,
        rightNorm.x,   rightNorm.y,   rightNorm.z,
        upNorm.x,      upNorm.y,      upNorm.z,
        position.x,    position.y,    adjustedZ
    )
end

-- Menu-time snap: place the ped so its feet land on the ground at the given
-- height scale. Only writes when Z actually drifted, so we don't yank a moving
-- animation rig every frame (which is what causes T-pose).
function NexScale.menuSnapToGround(ped, heightScale)
    if not DoesEntityExist(ped) then return end
    local coords = GetEntityCoords(ped)
    local hit, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 5.0, false)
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
    local hit, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 5.0, false)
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
    CreateThread(function()
        while NexScale.syncedScales[tostring(src)] ~= nil do
            local s = NexScale.syncedScales[tostring(src)]
            -- Re-resolve from the server id every frame. A remote player moves
            -- in and out of streaming scope, which changes (or invalidates)
            -- their local index, so resolving fresh keeps the scale on the
            -- right ped — and on nobody while they're out of scope, never on
            -- our own ped.
            local ped = NexScale.targetPedForServer(src)
            if DoesEntityExist(ped) then
                NexScale.applyScaleToEntity(ped, s.height, s.body)
                local speedCfg = NexScale.Config.scaling and NexScale.Config.scaling.scaleSpeed
                if speedCfg and speedCfg.enabled then
                    SetPedMoveRateOverride(ped, speedCfg.inverse and (1 / s.height) or s.height)
                end
            end
            Wait(0)
        end
    end)
end

-- Watchdog: certain ped tasks (aim, shoot, reload, drive-by, vehicle, ragdoll,
-- swim, cover, climb, jump) rewrite the entity matrix every game tick. We have
-- to keep overwriting it for as long as the task is active, not just on
-- transition, or the ped flickers/reverts to default size for the whole task.
CreateThread(function()
    while true do
        local serverId = GetPlayerServerId(PlayerId())
        local s = NexScale.syncedScales[tostring(serverId)]
        if s ~= nil then
            local ped = PlayerPedId()
            if DoesEntityExist(ped) then
                local plyId = PlayerId()
                local taskActive =
                    IsPlayerFreeAiming(plyId)        or
                    IsPedShooting(ped)               or
                    IsPedReloading(ped)              or
                    IsPedDoingDriveby(ped)           or
                    IsPedRagdoll(ped)                or
                    IsPedInAnyVehicle(ped, false)    or
                    IsPedSwimming(ped)               or
                    IsPedInCover(ped, false)         or
                    IsPedClimbing(ped)               or
                    IsPedJumping(ped)
                if taskActive then
                    NexScale.applyScaleToEntity(ped, s.height, s.body)
                    NexScale.applyScaleToEntity(ped, s.height, s.body)
                end
            end
        end
        Wait(0)
    end
end)
