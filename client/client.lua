--[[
    ███╗   ██╗███████╗██╗  ██╗     ███████╗ ██████╗ █████╗ ██╗     ███████╗
    ████╗  ██║██╔════╝╚██╗██╔╝     ██╔════╝██╔════╝██╔══██╗██║     ██╔════╝
    ██╔██╗ ██║█████╗   ╚███╔╝█████╗███████╗██║     ███████║██║     █████╗
    ██║╚██╗██║██╔══╝   ██╔██╗╚════╝╚════██║██║     ██╔══██║██║     ██╔══╝
    ██║ ╚████║███████╗██╔╝ ██╗     ███████║╚██████╗██║  ██║███████╗███████╗
    ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚══════╝ ╚═════╝╚═╝  ╚═╝╚══════╝╚══════╝
]]

local Config = LoadConfig()

local scaleCam = nil
local menuOpen = false
local syncedScales = {}
local preMenuScale = nil
local menuPreviewScale = nil
local pedHeading = nil
local lastSetHeading = nil
local cameraHeading = nil  -- frozen at menu-open so rotating the ped doesn't orbit the camera
local cameraInterpDone = false -- true after the fly-in finishes; gates per-frame reframing

-- Camera ────────────────────────────────────────────────────────────────────

local function startScaleCamera()
    if not (Config.camera and Config.camera.enabled) then return end
    if scaleCam ~= nil then return end

    local ped = PlayerPedId()
    if not DoesEntityExist(ped) or IsPedInAnyVehicle(ped, false) then return end

    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local rad = math.rad(heading)
    local distance = Config.camera.distance or 3.0
    local camHeight = Config.camera.height or 0.4
    local lookHeight = Config.camera.lookAtHeight or 0.2
    local fov = Config.camera.fov or 50.0

    local camX = coords.x - math.sin(rad) * distance
    local camY = coords.y + math.cos(rad) * distance
    local camZ = coords.z + camHeight

    -- Shift the look-at point along the camera's right axis so the ped
    -- sits on the left side of the frame, away from the menu.
    local sideOffset = Config.camera.lookAtSide or 0.0
    local lookX = coords.x - math.cos(rad) * sideOffset
    local lookY = coords.y - math.sin(rad) * sideOffset

    local startCoord = GetGameplayCamCoord()
    local startRot = GetGameplayCamRot(2)
    local startCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA",
        startCoord.x, startCoord.y, startCoord.z,
        startRot.x, startRot.y, startRot.z,
        fov, true, 2)

    scaleCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA",
        camX, camY, camZ,
        0.0, 0.0, 0.0,
        fov, true, 2)
    PointCamAtCoord(scaleCam, lookX, lookY, coords.z + lookHeight)

    cameraInterpDone = false
    RenderScriptCams(true, false, 0, true, true)
    SetCamActiveWithInterp(scaleCam, startCam, Config.camera.inDuration or 800, 1, 1)

    CreateThread(function()
        Wait((Config.camera.inDuration or 800) + 50)
        DestroyCam(startCam, false)
        cameraInterpDone = true
    end)

    DisplayRadar(false)
end

local function stopScaleCamera()
    if scaleCam == nil then return end

    local endCoord = GetGameplayCamCoord()
    local endRot = GetGameplayCamRot(2)
    local endCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA",
        endCoord.x, endCoord.y, endCoord.z,
        endRot.x, endRot.y, endRot.z,
        Config.camera and Config.camera.fov or 50.0, true, 2)

    SetCamActiveWithInterp(endCam, scaleCam, Config.camera and Config.camera.outDuration or 700, 1, 1)

    local closingCam = scaleCam
    scaleCam = nil
    cameraInterpDone = false

    CreateThread(function()
        Wait((Config.camera and Config.camera.outDuration or 700) + 50)
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(closingCam, false)
        DestroyCam(endCam, false)
    end)

    DisplayRadar(true)
end

-- Scale matrix application ─────────────────────────────────────────────────

local function norm(vec)
    local mag = math.sqrt(vec.x ^ 2 + vec.y ^ 2 + vec.z ^ 2)
    if mag > 0 then return vec / mag end
    return vec
end

-- Vertical distance from a default-scale ped's entity origin (root) down to its feet.
-- GTA's ped root sits roughly at the pelvis, ~1 m above the soles.
local PED_FOOT_OFFSET = 1.0

local function applyScaleToEntity(ped, heightScale, bodyScale)
    local forward, right, upVector, position = GetEntityMatrix(ped)

    -- Height scales the ped uniformly (proportionally taller, not stretched).
    -- Body is an additional horizontal multiplier on top: body 1.0 = proportional,
    -- > 1.0 = fatter, < 1.0 = skinnier.
    local horizScale = heightScale * bodyScale

    local forwardNorm = norm(forward)  * horizScale
    local rightNorm   = norm(right)    * horizScale
    local upNorm      = norm(upVector) * heightScale

    local adjustedZ
    if menuOpen then
        -- Menu state: write the ground-snapped Z through the matrix only.
        -- SetEntityCoords[NoOffset] interrupts the animation rig mid-blend
        -- when called rapidly (slider drag) → T-pose. Matrix-only is safe.
        local hit, groundZ = GetGroundZFor_3dCoord(position.x, position.y, position.z + 5.0, false)
        if hit then
            adjustedZ = groundZ + PED_FOOT_OFFSET * heightScale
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
            adjustedZ = groundZ + PED_FOOT_OFFSET * heightScale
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
local function menuSnapToGround(ped, heightScale)
    if not DoesEntityExist(ped) then return end
    local coords = GetEntityCoords(ped)
    local hit, groundZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 5.0, false)
    if not hit then return end
    local targetZ = groundZ + PED_FOOT_OFFSET * (heightScale or 1.0)
    if math.abs(coords.z - targetZ) > 0.005 then
        SetEntityCoordsNoOffset(ped, coords.x, coords.y, targetZ, false, false, false)
    end
end

-- One-shot ground snap for the local player. Used at scale transitions only —
-- never in the per-frame loop. Skips when the ped is clearly airborne so we
-- don't yank a falling/jumping player down onto whatever's below.
local function snapLocalPedToGround(heightScale)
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
        groundZ + PED_FOOT_OFFSET * (heightScale or 1.0),
        false, false, false
    )
end

-- Gender lock ──────────────────────────────────────────────────────────────

local function isAllowedGender(ped)
    local g = Config.gender or { male = true, female = true }
    if IsPedMale(ped) then return g.male end
    return g.female
end

-- Weapon block while menu open ─────────────────────────────────────────────

CreateThread(function()
    while true do
        if menuOpen then
            -- Movement lock so the ped stays put without FreezeEntityPosition
            -- (which causes T-pose when combined with per-frame matrix writes).
            DisableControlAction(0, 21, true)  -- sprint
            DisableControlAction(0, 22, true)  -- jump
            DisableControlAction(0, 23, true)  -- enter vehicle
            DisableControlAction(0, 30, true)  -- move LR
            DisableControlAction(0, 31, true)  -- move UD
            DisableControlAction(0, 32, true)  -- move up
            DisableControlAction(0, 33, true)  -- move down
            DisableControlAction(0, 34, true)  -- move left
            DisableControlAction(0, 35, true)  -- move right

            if Config.blockWeapons then
                DisablePlayerFiring(PlayerId(), true)
                DisableControlAction(0, 24,  true) -- attack
                DisableControlAction(0, 25,  true) -- aim
                DisableControlAction(0, 257, true) -- attack2
                DisableControlAction(0, 263, true) -- melee attack 1
                DisableControlAction(0, 264, true) -- melee attack 2
                DisableControlAction(0, 140, true) -- melee light
                DisableControlAction(0, 141, true) -- melee heavy
                DisableControlAction(0, 142, true) -- melee alternate
                DisableControlAction(0, 37,  true) -- weapon wheel
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

-- Sync / lifecycle ─────────────────────────────────────────────────────────

RegisterNetEvent('nex_scalemenu:syncCurrentScaling', function(players)
    for k, v in pairs(players) do
        TriggerEvent('nex_scalemenu:syncScale', tonumber(k), v)
    end
end)

local function targetPedFor(playerId)
    if playerId == PlayerId() then return PlayerPedId() end
    return GetPlayerPed(playerId)
end

local function scalesEqual(a, b)
    if a == nil and b == nil then return true end
    if a == nil or b == nil then return false end
    return math.abs((a.height or 1.0) - (b.height or 1.0)) < 0.001
       and math.abs((a.body   or 1.0) - (b.body   or 1.0)) < 0.001
end

RegisterNetEvent('nex_scalemenu:syncScale', function(src, scale)
    scale = NormalizeScale(scale)
    local targetPlayerId = GetPlayerFromServerId(src)
    local key = tostring(src)
    local existing = syncedScales[key]

    -- Already in sync (e.g. server echoed back the scale we just optimistically applied)
    if scalesEqual(existing, scale) then return end

    if existing ~= nil then
        syncedScales[key] = nil
        local ped = targetPedFor(targetPlayerId)
        if DoesEntityExist(ped) then
            applyScaleToEntity(ped, 1.0, 1.0)
        end
        Wait(100)
    end

    syncedScales[key] = scale
    local isLocal = targetPlayerId == PlayerId()
    if scale ~= nil then
        if isLocal then snapLocalPedToGround(scale.height) end
        startScale(src, targetPlayerId, scale)
    else
        if isLocal then snapLocalPedToGround(1.0) end
        local ped = targetPedFor(targetPlayerId)
        if DoesEntityExist(ped) then
            applyScaleToEntity(ped, 1.0, 1.0)
        end
    end
end)

function startScale(src, playerId, scale)
    CreateThread(function()
        while syncedScales[tostring(src)] ~= nil do
            local s = syncedScales[tostring(src)]
            local ped = targetPedFor(playerId)
            if DoesEntityExist(ped) then
                applyScaleToEntity(ped, s.height, s.body)
                if Config.scaling and Config.scaling.scaleSpeed and Config.scaling.scaleSpeed.enabled then
                    SetPedMoveRateOverride(ped, Config.scaling.scaleSpeed.inverse and (1 / s.height) or s.height)
                end
            end
            Wait(0)
        end
    end)
end

-- Re-frame the scripted camera every frame so its VERTICAL position tracks
-- the ped's current height. Distance and side-offset stay constant — only
-- camZ and lookZ scale with heightScale.
local function updateScaleCameraFraming(heightScale)
    if scaleCam == nil then return end
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) then return end

    local coords = GetEntityCoords(ped)
    -- Use the heading the ped was facing when the menu opened — NOT the live
    -- pedHeading (which the rotation drag updates) — so the camera stays put
    -- while the ped spins in place.
    local heading = cameraHeading or GetEntityHeading(ped)
    local rad = math.rad(heading)
    local h = heightScale or 1.0

    local cam = Config.camera or {}
    local distance = cam.distance or 3.0
    local baseCamH = cam.height or 0.4
    local baseLookH = cam.lookAtHeight or 0.2
    local sideOffset = cam.lookAtSide or 0.0

    local camX = coords.x - math.sin(rad) * distance
    local camY = coords.y + math.cos(rad) * distance
    local camZ = coords.z + baseCamH * h

    local lookX = coords.x - math.cos(rad) * sideOffset
    local lookY = coords.y - math.sin(rad) * sideOffset
    local lookZ = coords.z + baseLookH * h

    SetCamCoord(scaleCam, camX, camY, camZ)
    PointCamAtCoord(scaleCam, lookX, lookY, lookZ)
end

-- Menu maintenance: while the menu is open the persistent loop is killed
-- (slider_updated clears syncedScales for live preview), so this thread is
-- what keeps the matrix and heading asserted on every frame. Powers the
-- rotation slider — the heading update lands here on the next tick.
CreateThread(function()
    while true do
        if menuOpen and menuPreviewScale then
            local ped = PlayerPedId()
            if DoesEntityExist(ped) then
                -- Only write heading on actual change so we don't poke the
                -- animation system every frame for no reason (T-pose risk).
                if pedHeading ~= nil and lastSetHeading ~= pedHeading then
                    SetEntityHeading(ped, pedHeading)
                    lastSetHeading = pedHeading
                end
                applyScaleToEntity(ped, menuPreviewScale.height, menuPreviewScale.body)
                -- Only re-frame after the fly-in interp finishes — otherwise
                -- SetCamCoord on the in-flight target makes the zoom-in stutter.
                if cameraInterpDone then
                    updateScaleCameraFraming(menuPreviewScale.height)
                end
            end
            Wait(0)
        else
            lastSetHeading = nil
            Wait(100)
        end
    end
end)

-- Watchdog: certain ped tasks (aim, shoot, reload, drive-by, vehicle, ragdoll,
-- swim, cover, climb, jump) rewrite the entity matrix every game tick. We have
-- to keep overwriting it for as long as the task is active, not just on
-- transition, or the ped flickers/reverts to default size for the whole task.
CreateThread(function()
    while true do
        local serverId = GetPlayerServerId(PlayerId())
        local s = syncedScales[tostring(serverId)]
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
                    applyScaleToEntity(ped, s.height, s.body)
                    applyScaleToEntity(ped, s.height, s.body)
                end
            end
        end
        Wait(0)
    end
end)

-- NUI callbacks ────────────────────────────────────────────────────────────

RegisterNUICallback('slider_updated', function(data, cb)
    local serverId = GetPlayerServerId(PlayerId())
    if syncedScales[tostring(serverId)] ~= nil then
        syncedScales[tostring(serverId)] = nil
    end

    local h = tonumber(data.height) or tonumber(data.value) or 1.0
    local b = tonumber(data.body)   or 1.0
    menuPreviewScale = { height = h, body = b }

    local playerPed = PlayerPedId()
    if DoesEntityExist(playerPed) then
        applyScaleToEntity(playerPed, h, b)
    end
    cb('ok')
end)

RegisterNUICallback('rotate_ped', function(data, cb)
    local h = tonumber(data.heading)
    if h ~= nil then
        pedHeading = ((h % 360) + 360) % 360
    end
    cb('ok')
end)

RegisterNUICallback('save_scale', function(data, cb)
    local h = tonumber(data.height) or tonumber(data.scale) or 1.0
    local b = tonumber(data.body)   or 1.0
    local scale = { height = h, body = b }
    local serverId = GetPlayerServerId(PlayerId())

    -- Optimistic local apply so the persistent loop is already running when
    -- the server echo arrives — no flicker between Confirm and re-sync.
    syncedScales[tostring(serverId)] = scale
    startScale(serverId, PlayerId(), scale)

    TriggerServerEvent('nex_scalemenu:syncScale', scale)
    preMenuScale = nil
    closeMenu()
    -- One-shot snap after the menu freeze lifts so feet land at ground level
    -- with the new scale. The steady-state loop never modifies Z after this.
    snapLocalPedToGround(h)
    cb('ok')
end)

RegisterNUICallback('close_menu', function(data, cb)
    -- Closing without Confirm — roll back to whatever scale was in effect on open.
    local serverId = GetPlayerServerId(PlayerId())
    local key = tostring(serverId)
    local restore = preMenuScale
    if restore ~= nil then
        syncedScales[key] = restore
        startScale(serverId, PlayerId(), restore)
    else
        syncedScales[key] = nil
        local ped = PlayerPedId()
        if DoesEntityExist(ped) then
            applyScaleToEntity(ped, 1.0, 1.0)
        end
    end
    preMenuScale = nil
    closeMenu()
    -- Snap after the freeze lifts, using the restored height.
    snapLocalPedToGround(restore and restore.height or 1.0)
    cb('ok')
end)

function closeMenu()
    menuOpen = false
    menuPreviewScale = nil
    pedHeading = nil
    cameraHeading = nil
    stopScaleCamera()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = "visible", data = false })
end

RegisterNUICallback('get_config', function(data, cb)
    local serverId = GetPlayerServerId(PlayerId())
    local current = syncedScales[tostring(serverId)] or { height = 1.0, body = 1.0 }
    local heading = pedHeading or GetEntityHeading(PlayerPedId()) or 0.0

    SendNUIMessage({
        action = "config_data",
        data = {
            scaling = {
                height = { min = Config.scaling.height.min, max = Config.scaling.height.max },
                body   = { min = Config.scaling.body.min,   max = Config.scaling.body.max   },
            },
            current = { height = current.height, body = current.body },
            heading = heading,
            ui = Config.ui or {},
        }
    })
    cb('ok')
end)

RegisterNUICallback('getLocale', function(data, cb)
    cb(Config.locale or {})
end)

RegisterNetEvent('nex_scalemenu:openMenu', function(currentScale)
    local ped = PlayerPedId()
    if not isAllowedGender(ped) then
        SetNotificationTextEntry('STRING')
        AddTextComponentString('This menu is not available for your character.')
        DrawNotification(false, true)
        return
    end

    local serverId = GetPlayerServerId(PlayerId())
    local key = tostring(serverId)

    -- Server hands us the authoritative current scale on open, so the menu
    -- always shows the right slider values even if syncedScales drifted.
    if currentScale ~= nil then
        local normalized = NormalizeScale(currentScale)
        if not scalesEqual(syncedScales[key], normalized) then
            syncedScales[key] = normalized
            startScale(serverId, PlayerId(), normalized)
        end
    end

    preMenuScale = syncedScales[key]
    menuPreviewScale = syncedScales[key] or { height = 1.0, body = 1.0 }
    pedHeading = GetEntityHeading(PlayerPedId())
    cameraHeading = pedHeading -- lock the camera orbit angle to this

    menuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = "visible", data = true })
    startScaleCamera()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    if scaleCam ~= nil then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(scaleCam, false)
        scaleCam = nil
    end
    cameraInterpDone = false
    DisplayRadar(true)
    menuOpen = false
end)
