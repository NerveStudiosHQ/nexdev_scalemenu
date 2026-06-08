--[[
    Menu lifecycle (open / close) + scale-sync net events + the maintenance
    thread that keeps the matrix and heading asserted while the menu is open.
]]

function NexScale.closeMenu()
    NexScale.menuOpen = false
    NexScale.menuPreviewScale = nil
    NexScale.pedHeading = nil
    NexScale.cameraHeading = nil
    NexScale.stopScaleCamera()
    SetNuiFocus(false, false)
    SendNUIMessage({ action = "visible", data = false })
end

-- Sync events ──────────────────────────────────────────────────────────────

RegisterNetEvent('nex_scalemenu:syncCurrentScaling', function(players)
    for k, v in pairs(players) do
        TriggerEvent('nex_scalemenu:syncScale', tonumber(k), v)
    end
end)

RegisterNetEvent('nex_scalemenu:syncScale', function(src, scale)
    scale = NormalizeScale(scale)
    local targetPlayerId = GetPlayerFromServerId(src)
    local key = tostring(src)
    local existing = NexScale.syncedScales[key]

    -- Already in sync (e.g. server echoed back the scale we just optimistically applied)
    if NexScale.scalesEqual(existing, scale) then return end

    if existing ~= nil then
        NexScale.syncedScales[key] = nil
        local ped = NexScale.targetPedFor(targetPlayerId)
        if DoesEntityExist(ped) then
            NexScale.applyScaleToEntity(ped, 1.0, 1.0)
        end
        Wait(100)
    end

    NexScale.syncedScales[key] = scale
    local isLocal = targetPlayerId == PlayerId()
    if scale ~= nil then
        if isLocal then NexScale.snapLocalPedToGround(scale.height) end
        NexScale.startScale(src, targetPlayerId, scale)
    else
        if isLocal then NexScale.snapLocalPedToGround(1.0) end
        local ped = NexScale.targetPedFor(targetPlayerId)
        if DoesEntityExist(ped) then
            NexScale.applyScaleToEntity(ped, 1.0, 1.0)
        end
    end
end)

RegisterNetEvent('nex_scalemenu:openMenu', function(currentScale)
    local ped = PlayerPedId()
    if not NexScale.isAllowedGender(ped) then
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
        if not NexScale.scalesEqual(NexScale.syncedScales[key], normalized) then
            NexScale.syncedScales[key] = normalized
            NexScale.startScale(serverId, PlayerId(), normalized)
        end
    end

    NexScale.preMenuScale = NexScale.syncedScales[key]
    NexScale.menuPreviewScale = NexScale.syncedScales[key] or { height = 1.0, body = 1.0 }
    NexScale.pedHeading = GetEntityHeading(PlayerPedId())
    NexScale.cameraHeading = NexScale.pedHeading -- lock the camera orbit angle to this

    NexScale.menuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = "visible", data = true })
    NexScale.startScaleCamera()
end)

-- Menu maintenance: while the menu is open the persistent loop is killed
-- (slider_updated clears syncedScales for live preview), so this thread is
-- what keeps the matrix and heading asserted on every frame. Powers the
-- rotation slider — the heading update lands here on the next tick.
CreateThread(function()
    while true do
        if NexScale.menuOpen and NexScale.menuPreviewScale then
            local ped = PlayerPedId()
            if DoesEntityExist(ped) then
                -- Only write heading on actual change so we don't poke the
                -- animation system every frame for no reason (T-pose risk).
                if NexScale.pedHeading ~= nil and NexScale.lastSetHeading ~= NexScale.pedHeading then
                    SetEntityHeading(ped, NexScale.pedHeading)
                    NexScale.lastSetHeading = NexScale.pedHeading
                end
                NexScale.applyScaleToEntity(ped, NexScale.menuPreviewScale.height, NexScale.menuPreviewScale.body)
                -- Only re-frame after the fly-in interp finishes — otherwise
                -- SetCamCoord on the in-flight target makes the zoom-in stutter.
                if NexScale.cameraInterpDone then
                    NexScale.updateScaleCameraFraming(NexScale.menuPreviewScale.height)
                end
            end
            Wait(0)
        else
            NexScale.lastSetHeading = nil
            Wait(100)
        end
    end
end)
