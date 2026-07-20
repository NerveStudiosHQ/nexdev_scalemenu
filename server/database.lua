--[[
    Persistence via oxmysql. Schema is auto-created on first start.

    Provides on NexScale:
      • fetchStoredScale(identifier)
      • persistScale(identifier, scale)
      • deleteScale(identifier)

    Also exposes onPlayerLoaded as a global so framework files can call it
    on their respective player-loaded events.
]]

local SCHEMA = [[
CREATE TABLE IF NOT EXISTS `nexdev_scalemenu` (
    `identifier` VARCHAR(64) NOT NULL,
    `height` DECIMAL(5,3) NOT NULL DEFAULT 1.000,
    `body` DECIMAL(5,3) NOT NULL DEFAULT 1.000,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`identifier`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
]]

local function ensureSchema()
    local ok, err = pcall(function()
        MySQL.query.await(SCHEMA)
    end)
    if not ok then
        print(('^1[nexdev_scalemenu] failed to ensure schema: %s^7'):format(err))
    end
end

function NexScale.fetchStoredScale(identifier)
    if not identifier then return nil end
    local ok, row = pcall(function()
        return MySQL.single.await(
            'SELECT `height`, `body` FROM `nexdev_scalemenu` WHERE `identifier` = ?',
            { identifier }
        )
    end)
    if not ok or not row then return nil end
    return { height = tonumber(row.height) or 1.0, body = tonumber(row.body) or 1.0 }
end

function NexScale.persistScale(identifier, scale)
    if not identifier then return end
    local normalized = NormalizeScale(scale)
    if normalized == nil or IsDefaultScale(normalized) then
        NexScale.deleteScale(identifier)
        return
    end
    local ok, err = pcall(function()
        MySQL.query.await([[
            INSERT INTO `nexdev_scalemenu` (`identifier`, `height`, `body`)
            VALUES (?, ?, ?)
            ON DUPLICATE KEY UPDATE `height` = VALUES(`height`), `body` = VALUES(`body`)
        ]], { identifier, normalized.height, normalized.body })
    end)
    if not ok then
        print(('^1[nexdev_scalemenu] persistScale failed: %s^7'):format(err))
    end
end

function NexScale.deleteScale(identifier)
    if not identifier then return end
    local ok, err = pcall(function()
        MySQL.query.await('DELETE FROM `nexdev_scalemenu` WHERE `identifier` = ?', { identifier })
    end)
    if not ok then
        print(('^1[nexdev_scalemenu] deleteScale failed: %s^7'):format(err))
    end
end

-- Exposed as a global so framework files (esx.lua, qb.lua, qbox.lua,
-- standalone.lua) can call it on their player-loaded events.
function onPlayerLoaded(identifier, source)
    local stored = NexScale.fetchStoredScale(identifier)

    if stored and not IsDefaultScale(stored) then
        NexScale.scaledPlayers[tostring(source)] = NormalizeScale(stored)
    end

    TriggerClientEvent('nexdev_scalemenu:syncCurrentScaling', source, NexScale.scaledPlayers)

    if stored and not IsDefaultScale(stored) then
        TriggerClientEvent('nexdev_scalemenu:syncScale', -1, source, stored)
    end
end

AddEventHandler('onResourceStart', function(resourceName)
    if (GetCurrentResourceName() ~= resourceName) then return end
    ensureSchema()
    Wait(1000)
    for _, player in pairs(GetPlayers()) do
        local source = tonumber(player)
        if source then
            local ok, identifier = pcall(getPlayerIdentifier, source)
            if ok and identifier then
                onPlayerLoaded(identifier, source)
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    NexScale.scaledPlayers[tostring(source)] = nil
end)
