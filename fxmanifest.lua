fx_version 'bodacious'


games { 'gta5' }
lua54 'yes'

client_scripts {
    'client.lua',
    '@NativeUI/NativeUI.lua',
}

files {
    'config.json',
}
shared_script '@ox_lib/init.lua'

--------------------------------------------------------------------------------------