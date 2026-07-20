--[[
    Client-facing entry points: the syncScale net event (called when a player
    confirms a new scale) and the /scale and /resetscale commands.
]]

RegisterNetEvent('nexdev_scalemenu:syncScale', function(scale)
    local src = source
    scale = NormalizeScale(scale)

    NexScale.scaledPlayers[tostring(src)] = scale

    local ok, identifier = pcall(getPlayerIdentifier, src)
    if ok and identifier then
        NexScale.persistScale(identifier, scale)
    end

    TriggerClientEvent('nexdev_scalemenu:syncScale', -1, src, scale)
end)

local cmd = NexScale.Config.commands

if cmd and cmd.openMenu and cmd.openMenu.enabled then
    RegisterCommand(cmd.openMenu.command, function(source, args)
        local id = tonumber(args[1]) or source
        if NexScale.hasPermission(source, id == source and "openSelf" or "openOther") then
            local stored = NexScale.scaledPlayers[tostring(id)]
            if not stored then
                local ok, identifier = pcall(getPlayerIdentifier, id)
                if ok and identifier then
                    stored = NexScale.fetchStoredScale(identifier)
                end
            end
            TriggerClientEvent('nexdev_scalemenu:openMenu', id, stored)
        end
    end, false)
end

if cmd and cmd.resetScale and cmd.resetScale.enabled then
    RegisterCommand(cmd.resetScale.command, function(source, args)
        local id = tonumber(args[1]) or source
        if NexScale.hasPermission(source, id == source and "resetSelf" or "resetOther") then
            NexScale.scaledPlayers[tostring(id)] = nil
            local ok, identifier = pcall(getPlayerIdentifier, id)
            if ok and identifier then
                NexScale.deleteScale(identifier)
            end
            TriggerClientEvent('nexdev_scalemenu:syncScale', -1, id, nil)
        end
    end, false)
end
