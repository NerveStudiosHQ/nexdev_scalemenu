--[[
    Tiered permission resolver: defaultPermissions → ACE → identifier whitelist
    → Discord roles (live bot lookup, cached per cacheSeconds).
]]

function NexScale.getDiscordId(source)
    local id = GetPlayerIdentifierByType(source, 'discord')
    if id then return id:gsub('discord:', '') end
    return nil
end

-- Bot token is read from server.cfg: set nexdev_scalemenu_discord_bot_token "..."
function NexScale.getDiscordBotToken()
    return GetConvar('nexdev_scalemenu_discord_bot_token', '')
end

function NexScale.fetchDiscordRoles(discordId)
    local cfg = NexScale.Config.permissions and NexScale.Config.permissions.discord
    if not cfg or not cfg.enabled then return {} end
    local botToken = NexScale.getDiscordBotToken()
    if botToken == "" then return {} end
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
        ['Authorization'] = 'Bot ' .. botToken,
        ['Content-Type']  = 'application/json',
    })

    return Citizen.Await(p)
end

function NexScale.getCachedRoles(source)
    local cfg = NexScale.Config.permissions and NexScale.Config.permissions.discord
    if not cfg or not cfg.enabled then return {} end

    local now = os.time()
    local cached = NexScale.roleCache[source]
    if cached and cached.expires > now then
        return cached.roles
    end

    local discordId = NexScale.getDiscordId(source)
    if not discordId then
        NexScale.roleCache[source] = { roles = {}, expires = now + 60 }
        return {}
    end

    local roles = NexScale.fetchDiscordRoles(discordId)
    NexScale.roleCache[source] = { roles = roles, expires = now + (cfg.cacheSeconds or 300) }
    return roles
end

function NexScale.hasPermission(source, permission)
    local perms = NexScale.Config.permissions
    if not perms or not perms.enabled then return true end

    if perms.defaultPermissions and perms.defaultPermissions[permission] then
        return true
    end

    -- ACE
    for k, v in pairs(perms.ace or {}) do
        if IsPlayerAceAllowed(source, k) and v[permission] then return true end
    end

    -- Identifier whitelist (any prefix the player carries)
    local whitelist = perms.whitelist or {}
    if next(whitelist) then
        local count = GetNumPlayerIdentifiers(source)
        for i = 0, count - 1 do
            local ident = GetPlayerIdentifier(source, i)
            local entry = whitelist[ident]
            if entry and entry[permission] then return true end
        end
    end

    -- Discord role check (asks Discord, cached per cacheSeconds)
    local dCfg = perms.discord
    if dCfg and dCfg.enabled and dCfg.roles and next(dCfg.roles) then
        local roles = NexScale.getCachedRoles(source)
        for _, roleId in ipairs(roles) do
            local entry = dCfg.roles[roleId]
            if entry and entry[permission] then return true end
        end
    end

    return false
end

AddEventHandler('playerDropped', function()
    NexScale.roleCache[source] = nil
end)
