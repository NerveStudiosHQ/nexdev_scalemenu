--[[
    ███╗   ██╗███████╗██╗  ██╗     ███████╗ ██████╗ █████╗ ██╗     ███████╗
    ████╗  ██║██╔════╝╚██╗██╔╝     ██╔════╝██╔════╝██╔══██╗██║     ██╔════╝
    ██╔██╗ ██║█████╗   ╚███╔╝█████╗███████╗██║     ███████║██║     █████╗
    ██║╚██╗██║██╔══╝   ██╔██╗╚════╝╚════██║██║     ██╔══██║██║     ██╔══╝
    ██║ ╚████║███████╗██╔╝ ██╗     ███████║╚██████╗██║  ██║███████╗███████╗
    ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝     ╚══════╝ ╚═════╝╚═╝  ╚═╝╚══════╝╚══════╝
]]

local Config = LoadConfig()

scaledPlayers = {}

local function getDiscordId(source)
    local id = GetPlayerIdentifierByType(source, 'discord')
    if id then return id:gsub('discord:', '') end
    return nil
end

-- Discord role lookup ──────────────────────────────────────────────────────
local roleCache = {} -- [source] = { roles = {...}, expires = <epoch> }

local function fetchDiscordRoles(discordId)
    local cfg = Config.permissions and Config.permissions.discord
    if not cfg or not cfg.enabled then return {} end
    if not cfg.botToken or cfg.botToken == "" then return {} end
    if not cfg.guildId  or cfg.guildId  == "" then return {} end

    local url = ('https://discord.com/api/v10/guilds/%s/members/%s'):format(cfg.guildId, discordId)
    local p = promise.new()
    PerformHttpRequest(url, function(status, body)
        if status ~= 200 or not body then
            p:resolve({})
            return
        end
        local ok, data = pcall(json.decode, body)
        if not ok or type(data) ~= 'table' or type(data.roles) ~= 'table' then
            p:resolve({})
            return
        end
        p:resolve(data.roles)
    end, 'GET', '', {
        ['Authorization'] = 'Bot ' .. cfg.botToken,
        ['Content-Type']  = 'application/json',
    })

    return Citizen.Await(p)
end

local function getCachedRoles(source)
    local cfg = Config.permissions and Config.permissions.discord
    if not cfg or not cfg.enabled then return {} end

    local now = os.time()
    local cached = roleCache[source]
    if cached and cached.expires > now then
        return cached.roles
    end

    local discordId = getDiscordId(source)
    if not discordId then
        roleCache[source] = { roles = {}, expires = now + 60 }
        return {}
    end

    local roles = fetchDiscordRoles(discordId)
    roleCache[source] = { roles = roles, expires = now + (cfg.cacheSeconds or 300) }
    return roles
end

AddEventHandler('playerDropped', function()
    roleCache[source] = nil
end)

function hasPermission(source, permission)
    if not Config.permissions or not Config.permissions.enabled then return true end

    if Config.permissions.defaultPermissions and Config.permissions.defaultPermissions[permission] then
        return true
    end

    -- ACE
    for k, v in pairs(Config.permissions.ace or {}) do
        if IsPlayerAceAllowed(source, k) and v[permission] then return true end
    end

    -- Identifier whitelist (any prefix the player carries)
    local whitelist = Config.permissions.whitelist or {}
    if next(whitelist) then
        local count = GetNumPlayerIdentifiers(source)
        for i = 0, count - 1 do
            local ident = GetPlayerIdentifier(source, i)
            local entry = whitelist[ident]
            if entry and entry[permission] then return true end
        end
    end

    -- Discord role check (asks Discord, cached per cacheSeconds)
    local dCfg = Config.permissions.discord
    if dCfg and dCfg.enabled and dCfg.roles and next(dCfg.roles) then
        local roles = getCachedRoles(source)
        for _, roleId in ipairs(roles) do
            local entry = dCfg.roles[roleId]
            if entry and entry[permission] then return true end
        end
    end

    return false
end

RegisterNetEvent('nex_scalemenu:syncScale', function(scale)
    local src = source
    scale = NormalizeScale(scale)

    scaledPlayers[tostring(src)] = scale

    local ok, identifier = pcall(getPlayerIdentifier, src)
    if ok and identifier then
        persistScale(identifier, scale)
    end

    TriggerClientEvent('nex_scalemenu:syncScale', -1, src, scale)
end)

if Config.commands and Config.commands.openMenu and Config.commands.openMenu.enabled then
    RegisterCommand(Config.commands.openMenu.command, function(source, args)
        local id = tonumber(args[1]) or source
        if hasPermission(source, id == source and "openSelf" or "openOther") then
            local stored = scaledPlayers[tostring(id)]
            if not stored then
                local ok, identifier = pcall(getPlayerIdentifier, id)
                if ok and identifier then
                    stored = fetchStoredScale(identifier)
                end
            end
            TriggerClientEvent('nex_scalemenu:openMenu', id, stored)
        end
    end, false)
end

if Config.commands and Config.commands.resetScale and Config.commands.resetScale.enabled then
    RegisterCommand(Config.commands.resetScale.command, function(source, args)
        local id = tonumber(args[1]) or source
        if hasPermission(source, id == source and "resetSelf" or "resetOther") then
            scaledPlayers[tostring(id)] = nil
            local ok, identifier = pcall(getPlayerIdentifier, id)
            if ok and identifier then
                deleteScale(identifier)
            end
            TriggerClientEvent('nex_scalemenu:syncScale', -1, id, nil)
        end
    end, false)
end
