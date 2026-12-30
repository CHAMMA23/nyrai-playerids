fx_version 'cerulean'
game 'gta5'

name 'playerids'
description 'NYRA-I playerids'
version '1.0.0'

dependencies {
    'ox_lib',
}

shared_scripts {
    '@ox_lib/init.lua',
}

client_scripts {
    '@core/client/init.lua',
    'client/main.lua',
}

files {
    'config/client.lua',
}

lua54 'yes'
use_experimental_fxv2_oal 'yes'
