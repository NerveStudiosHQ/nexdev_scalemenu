--[[
    Client namespace + module-level state.
    Loaded first; every other client file reads from / writes to NexScale.*
]]

NexScale = NexScale or {}

NexScale.Config = LoadConfig()

-- Vertical distance from a default-scale ped's entity origin (root) to its feet.
-- GTA's ped root sits roughly at the pelvis, ~1 m above the soles.
NexScale.PED_FOOT_OFFSET = 1.0

-- Camera + lifecycle
NexScale.scaleCam = nil
NexScale.cameraInterpDone = false   -- true after the fly-in interp completes
NexScale.cameraHeading = nil        -- frozen at menu-open so rotation doesn't orbit the cam

-- Menu lifecycle
NexScale.menuOpen = false
NexScale.menuPreviewScale = nil     -- {height, body} during preview drag
NexScale.preMenuScale = nil         -- restored on close-without-confirm
NexScale.pedHeading = nil           -- live heading driven by drag-to-rotate
NexScale.lastSetHeading = nil       -- skip redundant SetEntityHeading writes

-- Sync caches
NexScale.syncedScales = {}          -- per-source { height, body }

-- Helpers ─────────────────────────────────────────────────────────────────

-- Resolve the ped to scale for a given *server* id. We resolve from the server
-- id (not a cached local player index) on every call so remote scaling stays
-- correct as players stream in and out of scope.
--
-- Critical: GetPlayerFromServerId returns -1 for any player not currently in
-- scope, and GetPlayerPed(-1) returns the LOCAL player's ped. A naive lookup
-- therefore lands every out-of-scope player's scale on *us* — the
-- "I shrink myself and everyone else shrinks too" bug. Guard the -1 case so an
-- unresolved player maps to no ped (0) rather than ourselves.
function NexScale.targetPedForServer(serverId)
    if serverId == GetPlayerServerId(PlayerId()) then
        return PlayerPedId()
    end
    local playerId = GetPlayerFromServerId(serverId)
    if playerId == nil or playerId < 0 then return 0 end
    return GetPlayerPed(playerId)
end

function NexScale.scalesEqual(a, b)
    if a == nil and b == nil then return true end
    if a == nil or b == nil then return false end
    return math.abs((a.height or 1.0) - (b.height or 1.0)) < 0.001
       and math.abs((a.body   or 1.0) - (b.body   or 1.0)) < 0.001
end

-- Locale lookup with fallback so a missing key never renders blank.
function NexScale.L(key, fallback)
    local l = NexScale.Config.locale
    local v = l and l[key]
    if type(v) == 'string' and v ~= '' then return v end
    return fallback
end

function NexScale.isAllowedGender(ped)
    local g = NexScale.Config.gender or { male = true, female = true }
    if IsPedMale(ped) then return g.male end
    return g.female
end
