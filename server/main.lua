local activeJobs = {}
local spawningJobs = {}
local clearedRoadCells = {}
local lastPrune = 0

local function hasSnowplowJob(player)
    if not player then return false, 'err_job_required' end
    if not Config.Job.requireJob then return true end

    local job = player.PlayerData and player.PlayerData.job
    if not job or not Config.Job.allowedJobs[job.name] then
        return false, 'err_job_required'
    end

    if Config.Job.requireDuty and not job.onduty then
        return false, 'err_duty_required'
    end

    return true
end

KSSnowplow = {
    hasJob = hasSnowplowJob,
    isOnShift = function(src) return activeJobs[src] ~= nil end,
}

local function isAllowedVehicle(model)
    if type(model) ~= 'string' then return false end
    for i = 1, #Config.Vehicles do
        if Config.Vehicles[i].model == model then
            return true
        end
    end
    return false
end

local function getAssignmentRoute(mode, routeIndex)
    if mode == 'sidewalk' then return Config.Sidewalk.routes[routeIndex] end
    if mode == 'route' then return Config.Routes[routeIndex] end
end

local function getWeatherMultiplier()
    if not Config.WeatherBonus.enabled then return 1.0 end
    local weather = GlobalState.weather
    if weather and weather.hasSnow then
        return Config.WeatherBonus.multiplier or 1.0
    end
    return 1.0
end

local function applyWeatherBonus(amount)
    return math.floor(amount * getWeatherMultiplier() + 0.5)
end

local function pruneExpiredCells(now)
    if (now - lastPrune) < 120 then return end
    lastPrune = now
    for key, expiresAt in pairs(clearedRoadCells) do
        if expiresAt <= now then
            clearedRoadCells[key] = nil
        end
    end
end

local function cleanupJobVehicle(src, job)
    if not job then return end
    if job.vehicle and DoesEntityExist(job.vehicle) then
        if GetResourceState('qbx_vehiclekeys') == 'started' then
            pcall(function()
                exports.qbx_vehiclekeys:RemoveKeys(src, job.vehicle, true)
            end)
        end
        DeleteEntity(job.vehicle)
    end
end

local function sendWebhook(src, assignmentLabel, sectorsCleared, totalEarned)
    if not svConfig.Webhook or svConfig.Webhook == '' then return end

    local playerName = GetPlayerName(src) or ('Player %s'):format(src)
    local embeds = {
        {
            color = svConfig.WebhookColor or 3447003,
            author = {
                name = svConfig.WebhookName or 'KnightshiftRP DOT',
            },
            title = ('%s — Snowplow Operations'):format(Config.ServerName),
            description = ('**%s** %s'):format(
                playerName,
                locale('webhook_completed', assignmentLabel, sectorsCleared, totalEarned)
            ),
            footer = {
                text = os.date('%Y-%m-%d %H:%M:%S'),
            },
        },
    }

    PerformHttpRequest(
        svConfig.Webhook,
        function() end,
        'POST',
        json.encode({
            username = svConfig.WebhookName or 'KnightshiftRP DOT',
            embeds = embeds,
        }),
        { ['Content-Type'] = 'application/json' }
    )
end

lib.callback.register('ks_snowplow:server:startShift', function(source, stationIndex, vehicleModel, mode, routeIndex)
    local player = exports.qbx_core:GetPlayer(source)
    local ok, reason = hasSnowplowJob(player)
    if not ok then
        return { ok = false, reason = reason }
    end

    local station = Config.Stations[stationIndex]
    if not station or not isAllowedVehicle(vehicleModel) then
        return { ok = false, reason = 'err_spawn_failed' }
    end

    if mode ~= 'route' and mode ~= 'patrol' and mode ~= 'sidewalk' then
        return { ok = false, reason = 'err_spawn_failed' }
    end

    if mode ~= 'sidewalk' and vehicleModel == Config.Sidewalk.vehicleModel then
        return { ok = false, reason = 'err_sidewalk_vehicle_only' }
    end

    if mode == 'patrol' and not Config.RoadPatrol.enabled then
        return { ok = false, reason = 'err_spawn_failed' }
    end

    local route = nil
    if mode == 'route' then
        route = Config.Routes[routeIndex]
        if not route then
            return { ok = false, reason = 'err_spawn_failed' }
        end
    elseif mode == 'sidewalk' then
        route = Config.Sidewalk.routes[routeIndex]
        if not Config.Sidewalk.enabled or vehicleModel ~= Config.Sidewalk.vehicleModel or not route or #route.points == 0 then
            return { ok = false, reason = 'err_spawn_failed' }
        end
    end

    if spawningJobs[source] or activeJobs[source] then
        return { ok = false, reason = 'err_already_active' }
    end

    local ped = GetPlayerPed(source)
    if ped == 0 or #(GetEntityCoords(ped) - station.pedCoords.xyz) > 15.0 then
        return { ok = false, reason = 'err_spawn_failed' }
    end

    local bailAmount = svConfig.Bail or 0
    if bailAmount > 0 then
        local removed = player.Functions.RemoveMoney(svConfig.Account, bailAmount, 'ks-snowplow-bail')
        if not removed then
            return { ok = false, reason = 'err_no_bail', bail = bailAmount }
        end
    end

    spawningJobs[source] = true
    local netId, veh = qbx.spawnVehicle({
        model = vehicleModel,
        spawnSource = station.vehicleSpawn,
        warp = false,
    })
    spawningJobs[source] = nil

    if not netId or netId == 0 or not veh or not DoesEntityExist(veh) then
        if bailAmount > 0 then
            player.Functions.AddMoney(svConfig.Account, bailAmount, 'ks-snowplow-bail-refund')
        end
        return { ok = false, reason = 'err_spawn_failed' }
    end

    if not exports.qbx_core:GetPlayer(source) then
        DeleteEntity(veh)
        return { ok = false, reason = 'err_spawn_failed' }
    end

    local plate = ('%s%04d'):format(svConfig.PlatePrefix or 'KSRP', math.random(0, 9999))
    SetVehicleNumberPlateText(veh, plate)
    Entity(veh).state:set('fuel', 100.0, true)

    if GetResourceState('qbx_vehiclekeys') == 'started' then
        exports.qbx_vehiclekeys:GiveKeys(source, veh, true)
    else
        TriggerClientEvent('vehiclekeys:client:SetOwner', source, plate)
    end

    activeJobs[source] = {
        vehicle = veh,
        netId = netId,
        mode = mode,
        routeIndex = routeIndex,
        assignmentLabel = route and route.label or 'Statewide Road Patrol',
        clearedSections = {},
        sectionsCleared = 0,
        unpaidSections = 0,
        totalEarned = 0,
        startTime = os.time(),
        lastCellTime = 0,
        bailPaid = bailAmount,
    }

    return {
        ok = true,
        netId = netId,
        bailPaid = bailAmount,
        weatherBonus = getWeatherMultiplier() > 1.0,
    }
end)

lib.callback.register('ks_snowplow:server:clearRouteSection', function(source, sectionIndex)
    local player = exports.qbx_core:GetPlayer(source)
    local job = activeJobs[source]
    if not player or not job or (job.mode ~= 'route' and job.mode ~= 'sidewalk') or not DoesEntityExist(job.vehicle) then
        return { ok = false }
    end

    local ped = GetPlayerPed(source)
    if ped == 0 or GetVehiclePedIsIn(ped, false) ~= job.vehicle then
        return { ok = false }
    end

    local route = getAssignmentRoute(job.mode, job.routeIndex)
    if not route or type(sectionIndex) ~= 'number' or sectionIndex % 1 ~= 0
        or sectionIndex < 1 or sectionIndex > #route.points or job.clearedSections[sectionIndex] then
        return { ok = false }
    end

    local targetPt = route.points[sectionIndex]
    local radius = job.mode == 'sidewalk' and Config.Sidewalk.clearRadius or 75.0
    if not targetPt or #(GetEntityCoords(ped) - targetPt) > radius then
        return { ok = false }
    end

    if job.mode == 'sidewalk' then
        local speed = GetEntitySpeed(job.vehicle) * (Config.Speed.useKmh and 3.6 or 2.236936)
        if GetPedInVehicleSeat(job.vehicle, -1) ~= ped or speed < Config.Sidewalk.minSpeed or speed > Config.Sidewalk.maxSpeed then
            return { ok = false }
        end
    end

    local rawPay = math.random(svConfig.RouteSectionPay.min, svConfig.RouteSectionPay.max)
    local pay = applyWeatherBonus(rawPay)
    player.Functions.AddMoney(svConfig.Account, pay, 'ks-snowplow-route-section')

    job.sectionsCleared = job.sectionsCleared + 1
    job.clearedSections[sectionIndex] = true
    job.totalEarned = job.totalEarned + pay

    return {
        ok = true,
        amount = pay,
        sectionsCleared = job.sectionsCleared,
        completed = job.sectionsCleared == #route.points,
        weatherBonus = getWeatherMultiplier() > 1.0,
    }
end)

lib.callback.register('ks_snowplow:server:clearRoadCell', function(source)
    local player = exports.qbx_core:GetPlayer(source)
    local job = activeJobs[source]
    if not player or not job or job.mode ~= 'patrol' or not Config.RoadPatrol.enabled or not DoesEntityExist(job.vehicle) then
        return { ok = false }
    end

    local ped = GetPlayerPed(source)
    if ped == 0 or GetVehiclePedIsIn(ped, false) ~= job.vehicle then
        return { ok = false }
    end

    local now = os.time()
    if (now - job.lastCellTime) < 1 then
        return { ok = false }
    end
    job.lastCellTime = now

    pruneExpiredCells(now)

    local coords = GetEntityCoords(ped)
    local cellSize = Config.RoadPatrol.cellSize or 45.0
    local cellKey = ('%d:%d'):format(math.floor(coords.x / cellSize), math.floor(coords.y / cellSize))

    local expiresAt = clearedRoadCells[cellKey]
    if expiresAt and expiresAt > now then
        return { ok = false, reason = 'already_clear' }
    end

    clearedRoadCells[cellKey] = now + ((Config.RoadPatrol.cooldownMinutes or 15) * 60)
    job.sectionsCleared = job.sectionsCleared + 1
    job.unpaidSections = job.unpaidSections + 1

    local paid = 0
    local perPaycheck = Config.RoadPatrol.sectionsPerPaycheck or 4
    if job.unpaidSections >= perPaycheck then
        job.unpaidSections = 0
        local rawPay = math.random(svConfig.PatrolIntervalPay.min, svConfig.PatrolIntervalPay.max)
        paid = applyWeatherBonus(rawPay)
        job.totalEarned = job.totalEarned + paid
        player.Functions.AddMoney(svConfig.Account, paid, 'ks-snowplow-patrol-pay')
    end

    return {
        ok = true,
        paid = paid,
        sectionsCleared = job.sectionsCleared,
        quotaMet = job.sectionsCleared >= (Config.RoadPatrol.minSectionsToFinish or 4),
        weatherBonus = getWeatherMultiplier() > 1.0,
    }
end)

lib.callback.register('ks_snowplow:server:completeShift', function(source, stationIndex)
    local player = exports.qbx_core:GetPlayer(source)
    local job = activeJobs[source]
    if not player or not job then
        return { ok = false, reason = 'err_not_ready' }
    end

    local station = Config.Stations[stationIndex]
    local ped = GetPlayerPed(source)
    if not station or ped == 0 then
        return { ok = false, reason = 'err_not_ready' }
    end

    if not DoesEntityExist(job.vehicle) or GetVehiclePedIsIn(ped, false) ~= job.vehicle then
        return { ok = false, reason = 'err_need_truck' }
    end

    if #(GetEntityCoords(ped) - station.vehicleSpawn.xyz) > 18.0 then
        return { ok = false, reason = 'err_not_ready' }
    end

    local bonus = 0
    if job.mode == 'route' or job.mode == 'sidewalk' then
        local route = getAssignmentRoute(job.mode, job.routeIndex)
        if not route or job.sectionsCleared < #route.points then
            return { ok = false, reason = 'err_not_ready' }
        end
        bonus = applyWeatherBonus(math.random(svConfig.RouteBonusPay.min, svConfig.RouteBonusPay.max))
    else
        local minSections = Config.RoadPatrol.minSectionsToFinish or 4
        local elapsed = os.time() - job.startTime
        if job.sectionsCleared < minSections and elapsed < ((Config.RoadPatrol.maxShiftSeconds or 600) - 5) then
            return { ok = false, reason = 'err_not_ready' }
        end
        local baseBonus = math.random(svConfig.PatrolBonusPay.min, svConfig.PatrolBonusPay.max)
        if job.unpaidSections > 0 then
            local perSection = math.floor(svConfig.PatrolIntervalPay.min / math.max(1, Config.RoadPatrol.sectionsPerPaycheck or 4))
            baseBonus = baseBonus + (job.unpaidSections * perSection)
        end
        bonus = applyWeatherBonus(baseBonus)
    end

    player.Functions.AddMoney(svConfig.Account, bonus, 'ks-snowplow-bonus')
    job.totalEarned = job.totalEarned + bonus

    local bailRefunded = 0
    if job.bailPaid > 0 then
        player.Functions.AddMoney(svConfig.Account, job.bailPaid, 'ks-snowplow-bail-refund')
        bailRefunded = job.bailPaid
    end

    local assignmentLabel = job.assignmentLabel
    local sectorsCleared = job.sectionsCleared
    local totalEarned = job.totalEarned

    cleanupJobVehicle(source, job)
    activeJobs[source] = nil

    sendWebhook(source, assignmentLabel, sectorsCleared, totalEarned)

    return {
        ok = true,
        bonus = bonus,
        bailRefunded = bailRefunded,
    }
end)

lib.callback.register('ks_snowplow:server:cancelShift', function(source)
    local player = exports.qbx_core:GetPlayer(source)
    local job = activeJobs[source]
    if not job then
        return { ok = false, bailRefunded = 0 }
    end

    local bailRefunded = 0
    if player and job.bailPaid > 0 and job.vehicle and DoesEntityExist(job.vehicle) then
        player.Functions.AddMoney(svConfig.Account, job.bailPaid, 'ks-snowplow-bail-refund')
        bailRefunded = job.bailPaid
    end

    cleanupJobVehicle(source, job)
    activeJobs[source] = nil

    return { ok = true, bailRefunded = bailRefunded }
end)

AddEventHandler('playerDropped', function()
    local src = source
    local job = activeJobs[src]
    if job and job.vehicle and DoesEntityExist(job.vehicle) then
        DeleteEntity(job.vehicle)
    end
    activeJobs[src] = nil
    spawningJobs[src] = nil
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    for _, job in pairs(activeJobs) do
        if job.vehicle and DoesEntityExist(job.vehicle) then
            DeleteEntity(job.vehicle)
        end
    end
    activeJobs = {}
    spawningJobs = {}
end)
