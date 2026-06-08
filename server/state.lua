--[[
    Server namespace + shared state. Loaded first; every other server file
    reads from / writes to NexScale.*
]]

NexScale = NexScale or {}

NexScale.Config = LoadConfig()

-- Live cache of currently-online players' scales, keyed by source.
-- Used by syncCurrentScaling broadcasts and the /scale open command fast path.
NexScale.scaledPlayers = {}

-- Discord role lookup cache, keyed by source: { roles = {...}, expires = epoch }
NexScale.roleCache = {}
