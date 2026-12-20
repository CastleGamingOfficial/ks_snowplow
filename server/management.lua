local cfg = Config.Management
if not cfg or not cfg.enabled then return end

local resource = GetCurrentResourceName()
local prefix = resource .. ':management:'
local garageVehicles = {}
local spawning = {}

local function getPlayer(source)
    return exports.qbx_core:GetPlayer(source)
end

local function getJob(player)
    return player and player.PlayerData and player.PlayerData.job
end

local function fail(key, ...)
    return { ok = false, reason = locale(key, ...) }
end

local function notify(source, description, kind)
    TriggerClientEvent('ox_lib:notify', source, { description = description, type = kind or 'inform' })
end

local function isNear(source, coords, distance)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end
    return #(GetEntityCoords(ped) - vec3(coords.x, coords.y, coords.z)) <= distance
end

local function fullName(player)
    local info = player and player.PlayerData and player.PlayerData.charinfo
    if not info then return nil end
    return ('%s %s'):format(info.firstname or '', info.lastname or '')
end

-- Returns the player and job when the caller works for the managed job, else nil and a locale key.
local function requireEmployee(source)
    local player = getPlayer(source)
    local job = getJob(player)
    if not job or job.name ~= cfg.job then return nil, 'mgmt_not_employee' end
    return player, job
end

local function requireBoss(source)
    local player, job = requireEmployee(source)
    if not player then return nil, job end
    if job.isboss ~= true then return nil, 'mgmt_not_boss' end
    if not isNear(source, cfg.bossMenu.coords, cfg.interactDistance + 3.0) then return nil, 'mgmt_too_far' end
    return player, job
end

local function platePrefix()
    return (ServerConfig and ServerConfig.PlatePrefix) or (svConfig and svConfig.PlatePrefix) or 'KS'
end

local function getVehicleConfig(model)
    for i = 1, #Config.Vehicles do
        if Config.Vehicles[i].model == model then return Config.Vehicles[i] end
    end
end

local function removeGarageVehicle(source)
    local entry = garageVehicles[source]
    garageVehicles[source] = nil
    if entry and entry.vehicle and DoesEntityExist(entry.vehicle) then
        DeleteEntity(entry.vehicle)
        return true
    end
    return false
end

local function getMembers()
    local ok, members = pcall(function()
        return exports.qbx_core:GetGroupMembers(cfg.job, 'job')
    end)
    if not ok or type(members) ~= 'table' then return nil end

    local list = {}
    for _, member in pairs(members) do
        local citizenid = member.citizenid
        if citizenid then
            local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
            local name = fullName(online)
            if not name then
                local offlineOk, offline = pcall(function() return exports.qbx_core:GetOfflinePlayer(citizenid) end)
                name = offlineOk and fullName(offline) or nil
            end
            list[#list + 1] = { citizenid = citizenid, name = name or citizenid, grade = tonumber(member.grade) or 0 }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

lib.callback.register(prefix .. 'nearby', function(source)
    local boss, reason = requireBoss(source)
    if not boss then return fail(reason) end

    local bossCoords = GetEntityCoords(GetPlayerPed(source))
    local players = {}
    for _, id in ipairs(GetPlayers()) do
        local target = tonumber(id)
        local targetPlayer = target ~= source and getPlayer(target)
        local job = getJob(targetPlayer)
        if targetPlayer and job and job.name ~= cfg.job and isNear(target, bossCoords, cfg.hire.maxDistance) then
            players[#players + 1] = { source = target, name = fullName(targetPlayer) or tostring(target) }
        end
    end
    return { ok = true, players = players }
end)

lib.callback.register(prefix .. 'hire', function(source, target)
    local boss, reason = requireBoss(source)
    if not boss then return fail(reason) end

    target = tonumber(target)
    local targetPlayer = target and target ~= source and getPlayer(target)
    if not targetPlayer then return fail('mgmt_failed') end

    local job = getJob(targetPlayer)
    if job and job.name == cfg.job then return fail('mgmt_already_employed') end
    if not isNear(target, GetEntityCoords(GetPlayerPed(source)), cfg.hire.maxDistance) then
        return fail('mgmt_target_too_far')
    end

    local citizenid = targetPlayer.PlayerData.citizenid
    local ok, added = pcall(function()
        return exports.qbx_core:AddPlayerToJob(citizenid, cfg.job, cfg.hire.grade)
    end)
    if not ok or not added then return fail('mgmt_failed') end
    pcall(function() exports.qbx_core:SetPlayerPrimaryJob(citizenid, cfg.job) end)

    notify(target, locale('mgmt_hired_target', cfg.label), 'success')
    return { ok = true, message = locale('mgmt_hired', fullName(targetPlayer) or citizenid) }
end)

lib.callback.register(prefix .. 'employees', function(source)
    local boss, reason = requireBoss(source)
    if not boss then return fail(reason) end

    local members = getMembers()
    if not members then return fail('mgmt_failed') end

    local ownId = boss.PlayerData.citizenid
    local list = {}
    for _, member in ipairs(members) do
        if member.citizenid ~= ownId then list[#list + 1] = member end
    end
    return { ok = true, employees = list }
end)

lib.callback.register(prefix .. 'fire', function(source, citizenid)
    local boss, job = requireBoss(source)
    if not boss then return fail(job) end
    if type(citizenid) ~= 'string' then return fail('mgmt_failed') end
    if citizenid == boss.PlayerData.citizenid then return fail('mgmt_cannot_fire_self') end

    local members = getMembers()
    local target
    for _, member in ipairs(members or {}) do
        if member.citizenid == citizenid then target = member end
    end
    if not target then return fail('mgmt_failed') end
    local bossGrade = job.grade and job.grade.level or 0
    if target.grade >= bossGrade then return fail('mgmt_cannot_fire_senior') end

    local ok, removed = pcall(function()
        return exports.qbx_core:RemovePlayerFromJob(citizenid, cfg.job)
    end)
    if not ok or not removed then return fail('mgmt_failed') end

    local online = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    if online and online.PlayerData.source then
        notify(online.PlayerData.source, locale('mgmt_fired_target', cfg.label), 'error')
    end
    return { ok = true, message = locale('mgmt_fired', target.name) }
end)

lib.callback.register(prefix .. 'locker', function(source)
    local player, reason = requireEmployee(source)
    if not player then return fail(reason) end
    if not cfg.locker.enabled or not isNear(source, cfg.locker.coords, cfg.interactDistance + 3.0) then
        return fail('mgmt_too_far')
    end
    if GetResourceState('ox_inventory') ~= 'started' then return fail('mgmt_no_inventory') end

    local id = cfg.locker.personal
        and ('%s_locker_%s'):format(resource, player.PlayerData.citizenid)
        or ('%s_locker'):format(resource)
    exports.ox_inventory:RegisterStash(id, locale('mgmt_locker_label', cfg.label), cfg.locker.slots, cfg.locker.weight)
    return { ok = true, id = id }
end)

lib.callback.register(prefix .. 'garageTake', function(source, model)
    local player, job = requireEmployee(source)
    if not player then return fail(job) end
    if not cfg.garage.enabled or not isNear(source, cfg.garage.coords, cfg.interactDistance + 3.0) then
        return fail('mgmt_too_far')
    end
    if Config.Job and Config.Job.requireDuty and not job.onduty then return fail('mgmt_garage_need_duty') end
    if type(model) ~= 'string' or not getVehicleConfig(model) then return fail('mgmt_failed') end
    if spawning[source] then return fail('mgmt_failed') end

    local existing = garageVehicles[source]
    if existing and existing.vehicle and DoesEntityExist(existing.vehicle) then return fail('mgmt_garage_have') end

    spawning[source] = true
    local netId, vehicle = qbx.spawnVehicle({ model = model, spawnSource = cfg.garage.spawn, warp = false })
    spawning[source] = nil
    if not netId or netId == 0 or not vehicle or not DoesEntityExist(vehicle) then return fail('mgmt_failed') end

    local plate = ('%s%04d'):format(platePrefix(), math.random(0, 9999))
    SetVehicleNumberPlateText(vehicle, plate)
    Entity(vehicle).state:set('fuel', 100.0, true)
    if GetResourceState('qbx_vehiclekeys') == 'started' then
        exports.qbx_vehiclekeys:GiveKeys(source, vehicle, true)
    else
        TriggerClientEvent('vehiclekeys:client:SetOwner', source, plate)
    end

    garageVehicles[source] = { vehicle = vehicle, netId = netId }
    return { ok = true, netId = netId, message = locale('mgmt_garage_taken') }
end)

lib.callback.register(prefix .. 'garageStore', function(source)
    local player, reason = requireEmployee(source)
    if not player then return fail(reason) end

    local entry = garageVehicles[source]
    if not entry or not entry.vehicle or not DoesEntityExist(entry.vehicle) then
        garageVehicles[source] = nil
        return fail('mgmt_garage_none')
    end
    local vehicleCoords = GetEntityCoords(entry.vehicle)
    if #(vehicleCoords - vec3(cfg.garage.coords.x, cfg.garage.coords.y, cfg.garage.coords.z)) > cfg.garage.returnDistance then
        return fail('mgmt_garage_far')
    end
    removeGarageVehicle(source)
    return { ok = true, message = locale('mgmt_garage_stored') }
end)

AddEventHandler('playerDropped', function()
    removeGarageVehicle(source)
end)

AddEventHandler('onResourceStop', function(stopped)
    if stopped ~= resource then return end
    for source in pairs(garageVehicles) do removeGarageVehicle(source) end
end)
