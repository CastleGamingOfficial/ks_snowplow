fx_version 'cerulean'
game 'gta5'

name 'ks_snowplow'
author 'KnightshiftRP'
description 'KnightshiftRP Statewide Snowplow Operations'
version '1.2.2'

ox_lib 'locale'

shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
    'config/shared.lua',
    'shared/speedlimit.lua',
}

client_scripts {
    'client/speedlimit.lua',
    'client/management.lua',
    '@qbx_core/modules/playerdata.lua',
    'client/route_map.lua',
    'client/main.lua',
    'client/booking.lua',
}

server_scripts {
    'config/server.lua',
    'server/main.lua',
    'server/booking.lua',
    'server/management.lua',
    'server/version.lua',
}

files {
    'locales/*.json',
}

dependencies {
    'qbx_core',
    'ox_lib',
}

lua54 'yes'
use_experimental_fxv2_oal 'yes'
