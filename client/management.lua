local cfg = Config.Management
if not cfg or not cfg.enabled then return end

local prefix = GetCurrentResourceName() .. ':management:'

local function call(name, ...)
    return lib.callback.await(prefix .. name, false, ...)
end

local function report(result)
    if not result then return end
    lib.notify({
        description = result.message or result.reason,
        type = result.ok and 'success' or 'error',
    })
end

local function isEmployee()
    local job = QBX.PlayerData and QBX.PlayerData.job
    return job and job.name == cfg.job, job
end

local function isBoss()
    local employee, job = isEmployee()
    return employee and job.isboss == true
end

local function openHireMenu()
    local result = call('nearby')
    if not result.ok then return report(result) end
    if #result.players == 0 then
        return lib.notify({ description = locale('mgmt_nobody_near'), type = 'inform' })
    end

    local options = {}
    for _, player in ipairs(result.players) do
        options[#options + 1] = {
            title = player.name,
            icon = 'user-plus',
            onSelect = function() report(call('hire', player.source)) end,
        }
    end
    lib.registerContext({ id = prefix .. 'hire', title = locale('mgmt_hire'), menu = prefix .. 'boss', options = options })
    lib.showContext(prefix .. 'hire')
end

local function openFireMenu()
    local result = call('employees')
    if not result.ok then return report(result) end
    if #result.employees == 0 then
        return lib.notify({ description = locale('mgmt_no_employees'), type = 'inform' })
    end

    local options = {}
    for _, employee in ipairs(result.employees) do
        options[#options + 1] = {
            title = employee.name,
            description = locale('mgmt_grade', employee.grade),
            icon = 'user-minus',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = locale('mgmt_fire'),
                    content = locale('mgmt_fire_confirm', employee.name),
                    centered = true,
                    cancel = true,
                })
                if confirm == 'confirm' then report(call('fire', employee.citizenid)) end
            end,
        }
    end
    lib.registerContext({ id = prefix .. 'fire', title = locale('mgmt_fire'), menu = prefix .. 'boss', options = options })
    lib.showContext(prefix .. 'fire')
end

local function openBossMenu()
    if not isBoss() then
        return lib.notify({ description = locale('mgmt_not_boss'), type = 'error' })
    end
    lib.registerContext({
        id = prefix .. 'boss',
        title = cfg.bossMenu.label,
        options = {
            { title = locale('mgmt_hire'), description = locale('mgmt_hire_desc'), icon = 'user-plus', onSelect = openHireMenu },
            { title = locale('mgmt_fire'), description = locale('mgmt_fire_desc'), icon = 'user-minus', onSelect = openFireMenu },
        },
    })
    lib.showContext(prefix .. 'boss')
end

local function openLocker()
    local result = call('locker')
    if not result.ok then return report(result) end
    exports.ox_inventory:openInventory('stash', result.id)
end

local function openGarage()
    local options = {
        {
            title = locale('mgmt_garage_store'),
            description = locale('mgmt_garage_store_desc'),
            icon = 'warehouse',
            onSelect = function() report(call('garageStore')) end,
        },
    }
    for _, vehicle in ipairs(Config.Vehicles) do
        options[#options + 1] = {
            title = vehicle.label,
            description = vehicle.description,
            icon = 'truck',
            onSelect = function()
                local result = call('garageTake', vehicle.model)
                report(result)
                if not result.ok then return end
                local entity = lib.waitFor(function()
                    if NetworkDoesEntityExistWithNetworkId(result.netId) then return NetToVeh(result.netId) end
                end, nil, 5000)
                if entity then TaskWarpPedIntoVehicle(cache.ped, entity, -1) end
            end,
        }
    end
    lib.registerContext({ id = prefix .. 'garage', title = cfg.garage.label, options = options })
    lib.showContext(prefix .. 'garage')
end

local function addLocation(location, promptKey, onOpen, allowed)
    if not location.enabled then return end

    if location.blip then
        local blip = AddBlipForCoord(location.coords.x, location.coords.y, location.coords.z)
        SetBlipSprite(blip, location.blip.sprite)
        SetBlipColour(blip, location.blip.color)
        SetBlipScale(blip, location.blip.scale)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(location.label)
        EndTextCommandSetBlipName(blip)
    end

    local promptShown = false
    local function hidePrompt()
        if promptShown then
            lib.hideTextUI()
            promptShown = false
        end
    end

    lib.points.new({
        coords = location.coords,
        distance = 10.0,
        nearby = function(point)
            if not allowed() then return hidePrompt() end
            DrawMarker(2, point.coords.x, point.coords.y, point.coords.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                0.4, 0.4, 0.4, 255, 180, 40, 150, false, true, 2, false, nil, nil, false)
            if point.currentDistance <= cfg.interactDistance then
                if not promptShown then
                    lib.showTextUI(locale(promptKey))
                    promptShown = true
                end
                if IsControlJustReleased(0, 38) then onOpen() end
            else
                hidePrompt()
            end
        end,
        onExit = hidePrompt,
    })
end

CreateThread(function()
    addLocation(cfg.bossMenu, 'mgmt_prompt_boss', openBossMenu, isBoss)
    addLocation(cfg.locker, 'mgmt_prompt_locker', openLocker, isEmployee)
    addLocation(cfg.garage, 'mgmt_prompt_garage', openGarage, isEmployee)
end)
