local SCHEMA = [[
CREATE TABLE IF NOT EXISTS `nex_scalemenu` (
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
        print(('^1[nex_scalemenu] failed to ensure schema: %s^7'):format(err))
    end
end

function fetchStoredScale(identifier)
    if not identifier then return nil end
    local ok, row = pcall(function()
        return MySQL.single.await(
            'SELECT `height`, `body` FROM `nex_scalemenu` WHERE `identifier` = ?',
            { identifier }
        )
    end)
    if not ok or not row then return nil end
    return { height = tonumber(row.height) or 1.0, body = tonumber(row.body) or 1.0 }
end

function persistScale(identifier, scale)
    if not identifier then return end
    local normalized = NormalizeScale(scale)
    if normalized == nil or IsDefaultScale(normalized) then
        deleteScale(identifier)
        return
    end
    local ok, err = pcall(function()
        MySQL.query.await([[
            INSERT INTO `nex_scalemenu` (`identifier`, `height`, `body`)
            VALUES (?, ?, ?)
            ON DUPLICATE KEY UPDATE `height` = VALUES(`height`), `body` = VALUES(`body`)
        ]], { identifier, normalized.height, normalized.body })
    end)
    if not ok then
        print(('^1[nex_scalemenu] persistScale failed: %s^7'):format(err))
    end
end

function deleteScale(identifier)
    if not identifier then return end
    local ok, err = pcall(function()
        MySQL.query.await('DELETE FROM `nex_scalemenu` WHERE `identifier` = ?', { identifier })
    end)
    if not ok then
        print(('^1[nex_scalemenu] deleteScale failed: %s^7'):format(err))
    end
end

function onPlayerLoaded(identifier, source)
    local stored = fetchStoredScale(identifier)

    if stored and not IsDefaultScale(stored) then
        scaledPlayers[tostring(source)] = NormalizeScale(stored)
    end

    TriggerClientEvent('nex_scalemenu:syncCurrentScaling', source, scaledPlayers)

    if stored and not IsDefaultScale(stored) then
        TriggerClientEvent('nex_scalemenu:syncScale', -1, source, stored)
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
    scaledPlayers[tostring(source)] = nil
end)
