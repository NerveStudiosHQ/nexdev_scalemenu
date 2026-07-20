--[[
    NUI callbacks — all `RegisterNUICallback` handlers live here so the menu's
    inbound HTTP-style API surface is in one place.
]]

RegisterNUICallback('slider_updated', function(data, cb)
    local serverId = GetPlayerServerId(PlayerId())
    if NexScale.syncedScales[tostring(serverId)] ~= nil then
        NexScale.syncedScales[tostring(serverId)] = nil
    end

    local h = tonumber(data.height) or tonumber(data.value) or 1.0
    local b = tonumber(data.body)   or 1.0
    NexScale.menuPreviewScale = { height = h, body = b }

    local playerPed = PlayerPedId()
    if DoesEntityExist(playerPed) then
        NexScale.applyScaleToEntity(playerPed, h, b)
    end
    cb('ok')
end)

RegisterNUICallback('rotate_ped', function(data, cb)
    local h = tonumber(data.heading)
    if h ~= nil then
        NexScale.pedHeading = ((h % 360) + 360) % 360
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
    NexScale.syncedScales[tostring(serverId)] = scale
    NexScale.startScale(serverId, scale)

    TriggerServerEvent('nexdev_scalemenu:syncScale', scale)
    NexScale.preMenuScale = nil
    NexScale.closeMenu()
    -- One-shot snap after the menu freeze lifts so feet land at ground level
    -- with the new scale. The steady-state loop never modifies Z after this.
    NexScale.snapLocalPedToGround(h)
    cb('ok')
end)

RegisterNUICallback('close_menu', function(data, cb)
    -- Closing without Confirm — roll back to whatever scale was in effect on open.
    local serverId = GetPlayerServerId(PlayerId())
    local key = tostring(serverId)
    local restore = NexScale.preMenuScale
    if restore ~= nil then
        NexScale.syncedScales[key] = restore
        NexScale.startScale(serverId, restore)
    else
        NexScale.syncedScales[key] = nil
        local ped = PlayerPedId()
        if DoesEntityExist(ped) then
            NexScale.applyScaleToEntity(ped, 1.0, 1.0)
        end
    end
    NexScale.preMenuScale = nil
    NexScale.closeMenu()
    NexScale.snapLocalPedToGround(restore and restore.height or 1.0)
    cb('ok')
end)

RegisterNUICallback('get_config', function(data, cb)
    local serverId = GetPlayerServerId(PlayerId())
    local current = NexScale.syncedScales[tostring(serverId)] or { height = 1.0, body = 1.0 }
    local heading = NexScale.pedHeading or GetEntityHeading(PlayerPedId()) or 0.0
    local cfg = NexScale.Config

    SendNUIMessage({
        action = "config_data",
        data = {
            scaling = {
                height = { min = cfg.scaling.height.min, max = cfg.scaling.height.max },
                body   = { min = cfg.scaling.body.min,   max = cfg.scaling.body.max   },
            },
            current = { height = current.height, body = current.body },
            heading = heading,
            ui = cfg.ui or {},
            locale = cfg.locale or {},
        }
    })
    cb('ok')
end)

RegisterNUICallback('getLocale', function(data, cb)
    cb(NexScale.Config.locale or {})
end)
