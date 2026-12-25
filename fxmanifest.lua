fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'partytruck'
description 'Christmas party truck with synced lights, snow and music - spawn name: partytruck'
version '3.0.0'

shared_scripts { '@ox_lib/init.lua', 'config.lua' }
client_script 'client.lua'
server_script 'server.lua'

ui_page 'html/sound.html'

files {
    'html/sound.html',
    'data/vehicles.meta',
    'data/handling.meta',
    'data/carvariations.meta',
}

data_file 'HANDLING_FILE' 'data/handling.meta'
data_file 'VEHICLE_METADATA_FILE' 'data/vehicles.meta'
data_file 'VEHICLE_VARIATION_FILE' 'data/carvariations.meta'

dependencies { 'ox_lib', 'xsound' }
