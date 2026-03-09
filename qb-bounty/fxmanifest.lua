fx_version 'cerulean'
game 'gta5'

description 'QB-Bounty - Sistema de Cazarrecompensas con tablero de más buscados'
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
