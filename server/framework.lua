--[[
    Framework detection + identifier resolution.

    Defines:
      • getPlayerIdentifier(source) — global, called from handlers.lua
      • A player-loaded event hook that calls onPlayerLoaded(identifier, source)

    Priority order (first match wins):
        qbx_core    → Qbox     (citizenid)
        qb-core     → QBCore   (citizenid)
        es_extended → ESX      (identifier)
        otherwise   → Standalone (license)
]]

local qbxStarted = GetResourceState('qbx_core')    == 'started'
local qbStarted  = GetResourceState('qb-core')     == 'started'
local esxStarted = GetResourceState('es_extended') == 'started'

if qbxStarted then
    function getPlayerIdentifier(source)
        local xPlayer = exports.qbx_core:GetPlayer(source)
        return xPlayer.PlayerData.citizenid
    end

    AddEventHandler('QBCore:Server:PlayerLoaded', function(Player)
        onPlayerLoaded(Player.PlayerData.citizenid, Player.PlayerData.source)
    end)

elseif qbStarted then
    QBCore = exports["qb-core"]:GetCoreObject()

    function getPlayerIdentifier(source)
        local xPlayer = QBCore.Functions.GetPlayer(source)
        return xPlayer.PlayerData.citizenid
    end

    AddEventHandler('QBCore:Server:PlayerLoaded', function(Player)
        onPlayerLoaded(Player.PlayerData.citizenid, Player.PlayerData.source)
    end)

elseif esxStarted then
    ESX = exports["es_extended"]:getSharedObject()

    function getPlayerIdentifier(source)
        local xPlayer = ESX.GetPlayerFromId(source)
        return xPlayer.identifier
    end

    AddEventHandler('esx:playerLoaded', function(playerId, xPlayer, isNew)
        onPlayerLoaded(xPlayer.identifier, playerId)
    end)

else
    function getPlayerIdentifier(source)
        return GetPlayerIdentifierByType(source, 'license')
    end

    AddEventHandler('playerJoining', function(playerId)
        local identifier = getPlayerIdentifier(playerId)
        onPlayerLoaded(identifier, playerId)
    end)
end
