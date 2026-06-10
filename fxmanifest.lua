fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_experimental_fxv2_oal 'yes'

name 'nex_scalemenu'
author 'NEX Development | Donk'
description 'Advanced Scale Menu for player peds.'
version '1.0.0-hotfix1'

ui_page 'web/build/index.html'

dependency 'oxmysql'

files {
    'web/build/app.js',
    'web/build/app.css',
    'web/build/index.html',
    'config.lua',
    'locales/*.json',
}

shared_scripts {
    'shared/util.lua',
}

client_scripts {
    'client/state.lua',      -- namespace, state vars, small helpers
    'client/scaling.lua',    -- matrix math, ground snap, persistent loop, watchdog
    'client/camera.lua',     -- cinematic camera lifecycle + framing
    'client/menu.lua',       -- open/close, sync events, maintenance thread
    'client/callbacks.lua',  -- NUI callbacks
    'client/inputs.lua',     -- control disable thread + resource-stop cleanup
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/state.lua',          -- namespace, scaledPlayers, roleCache, Config
    'server/framework.lua',      -- framework detection + getPlayerIdentifier resolver
    'server/permissions.lua',    -- tiered hasPermission + Discord helpers
    'server/database.lua',       -- oxmysql persistence + onPlayerLoaded
    'server/handlers.lua',       -- syncScale event + commands
    'server/version_check.lua',  -- NEX update notifier
}

escrow_ignore {
    'config.lua',
}
