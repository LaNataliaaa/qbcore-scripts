fx_version 'cerulean'
game 'gta5'

description 'QB-Darknet - App Darknet anónima para el teléfono con anuncios ilegales y valoraciones'
version '1.0.0'

shared_scripts {
    '@qb-core/shared/locale.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

lua54 'yes'
