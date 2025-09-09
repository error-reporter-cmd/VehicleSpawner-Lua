local VehicleDatabase = {}
local Categories = {}
local Disabled = {}

function ConfigReader()
    local data = LoadResourceFile(GetCurrentResourceName(), "config.json")
    if not data then
        ProcessError("The config file could not be read.")
        return
    end

    local loaded = json.decode(data)
    if not loaded or not loaded["VehicleSpawner"] then
        ProcessError()
        return
    end

    MenuCommand(loaded["VehicleSpawner"]["CommandName"])

    for categoryName, categoryData in pairs(loaded) do
        if categoryName ~= "VehicleSpawner" then
            ProcessCategory(categoryName, categoryData)
        end
    end
end

function ProcessCategory(categoryName, categoryData, parentPath)
    local fullPath = parentPath and (parentPath .. ">" .. categoryName) or categoryName

    if type(categoryData) == "table" then
                local hasSub = false
        for k, v in pairs(categoryData) do
            if type(v) == "table" then
                hasSub = true
                ProcessCategory(k, v, fullPath)
            elseif type(v) == "string" then
                                local spawnCode = k
                local modelSuffix = v

                if modelSuffix ~= "" then
                    local hash = GetHashKey(spawnCode)
                    if not IsModelValid(hash) then
                        ProcessError("The spawn code " .. spawnCode .. " is invalid.")
                    else
                        if not Contains(Categories, fullPath) then
                            table.insert(Categories, fullPath)
                        end

                        if not VehicleDatabase[fullPath] then
                            VehicleDatabase[fullPath] = {}
                        end

                        VehicleDatabase[fullPath][spawnCode] = modelSuffix
                    end
                else
                    ProcessError()
                end
            end
        end

                if not Contains(Categories, fullPath) then
            table.insert(Categories, fullPath)
        end
    end
end

function MenuCommand(name)
    TriggerEvent('chat:addSuggestion', '/' .. name, 'Open the vehicle spawner menu.')
    RegisterCommand(name, function(source, args, rawCommand)
        ToggleMenu()
    end, false)
end

function ProcessError(message)
    message = message or "The config file has not been configured correctly."
    PlaySoundFrontend(-1, "ERROR", "HUD_AMMO_SHOP_SOUNDSET", true)
    print(message)
    lib.notify({
        id = 'Error',
        title = 'Vehicle Spawner',
        description = 'ERROR ' .. message,
        showDuration = false,
        position = 'top',
        style = {
            backgroundColor = '#141517',
            color = '#C1C2C5',
            ['.description'] = {
                color = '#909296'
            }
        },
        icon = 'ban',
        iconColor = '#C53030'
    })
end

function SpawnVehicle(vehicle)
    local hash = GetHashKey(vehicle)
    local playerPed = PlayerPedId()
    local currentVehicle = GetVehiclePedIsIn(playerPed, true)

    if IsPedInAnyVehicle(playerPed, true) then
        SetEntityAsMissionEntity(currentVehicle, false, false)
        DeleteEntity(currentVehicle)
    end

    RequestModel(hash)
    while not HasModelLoaded(hash) do
        Citizen.Wait(500)
    end

    local coords = GetOffsetFromEntityInWorldCoords(playerPed, 0, 5.0, 0.1)
    local vehicleHandle = CreateVehicle(hash, coords.x, coords.y, coords.z + 1.0, GetEntityHeading(playerPed), true, false)
    
    TaskWarpPedIntoVehicle(playerPed, vehicleHandle, -1)
    SetVehicleEngineOn(vehicleHandle, true, true, false)
    PlaceObjectOnGroundProperly(vehicleHandle)
end

function Contains(tbl, element)
    for _, value in pairs(tbl) do
        if value == element then
            return true
        end
    end
    return false
end

function BuildMenuRecursive(menu, parentPath)
    local directVehicles = VehicleDatabase[parentPath]
    if directVehicles then
        for spawnCode, modelName in pairs(directVehicles) do
            local menuItem = NativeUI.CreateItem(modelName, spawnCode)
            menuItem:SetRightBadge(BadgeStyle.Car)

            if Contains(Disabled, spawnCode) then
                menuItem:SetRightBadge(BadgeStyle.Lock)
                menuItem:Description("Out of service")
                menuItem:Enabled(false)
            end

            menu:AddItem(menuItem)
        end
        menu.OnItemSelect = function(sender, item, index)
            SpawnVehicle(item:Description())
            ToggleMenu()
        end
    end

    for _, category in pairs(Categories) do
        local prefix = parentPath and (parentPath .. ">") or ""
        if string.match(category, "^" .. prefix .. "[^>]+$") and category ~= parentPath then
            local subCatName = category:match("[^>]+$")
            local subMenu = MenuPool:AddSubMenu(menu, subCatName)
            BuildMenuRecursive(subMenu, category)
        end
    end
end

local function CreateMainMenu()
    MenuPool = NativeUI.CreatePool()
    mainMenu = NativeUI.CreateMenu("Vehicle Spawner", "Categories")
    MenuPool:Add(mainMenu)

        for _, value in pairs(Categories) do
        if not string.find(value, ">") then
            local categoryMenu = MenuPool:AddSubMenu(mainMenu, value)
            BuildMenuRecursive(categoryMenu, value)
        end
    end

    MenuPool:RefreshIndex()
end

function ToggleMenu()
    if MenuPool:IsAnyMenuOpen() then
        MenuPool:CloseAllMenus()
    else
        mainMenu:Visible(true)
        Citizen.CreateThread(function()
            while MenuPool:IsAnyMenuOpen() do
                MenuPool:ProcessMenus()
                MenuPool:ControlDisablingEnabled(false)
                MenuPool:MouseControlsEnabled(false)
                Citizen.Wait(0)
            end
        end)
    end
end

Citizen.CreateThread(function()
    ConfigReader()
    CreateMainMenu()
end)
