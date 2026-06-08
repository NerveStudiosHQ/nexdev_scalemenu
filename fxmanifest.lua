fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_experimental_fxv2_oal 'yes'

name 'nex_scalemenu'
author 'NEX Development | Donk'
description 'Advanced Scale Menu for player peds.'
version '1.0.0'

ui_page 'web/build/index.html'

dependency 'oxmysql'

files {
    'web/build/app.js',
    'web/build/app.css',
    'web/build/index.html',
    'config.lua',
    'locale/*.json',
}

shared_scripts {
    'shared/util.lua',
}

client_scripts {
    'client/**.lua'
}

server_scripts {
    'server/**.lua'
}
