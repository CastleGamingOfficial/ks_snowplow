local activeJob = nil
local spawnedPeds = {}
local depotBlips = {}
local depotZones = {}
local textUiShown = false

local function notify(msg, msgType)
    lib.notify({
        title = locale('brand_title'),
        description = msg,
        type = msgType or 'inform',
        duration = 4500,
    })
end

local function hasSnowplowJob()
    if not Config.Job.requireJob then return true end
    if not QBX or not QBX.PlayerData or table.type(QBX.PlayerData) == 'empty' then
        return false, 'err_job_required'
    end

    local job = QBX.PlayerData.job
    if not job or not Config.Job.allowedJobs[job.name] then
        return false, 'err_job_required'
    end

    if Config.Job.requireDuty and not job.onduty then
        return false, 'err_duty_required'
    end

    return true
end

local function getVehicleConfig(vehicleModel)
    for i = 1, #Config.Vehicles do
        local vehicleConfig = Config.Vehicles[i]
        if vehicleConfig.model == vehicleModel then return vehicleConfig end
    end
end

local function setVehicleExtra(vehicle, extra, enabled)
    if extra and DoesExtraExist(vehicle, extra) then
        SetVehicleExtra(vehicle, extra, not enabled)
        return true
    end
    return false
end

local function enablePlowAttachment(vehicleModel, vehicle)
    local vehicleConfig = getVehicleConfig(vehicleModel)
    if not vehicleConfig or not vehicleConfig.plowExtra then return end

    setVehicleExtra(vehicle, vehicleConfig.plowExtra, true)
    if vehicleConfig.angleExtras then
        setVehicleExtra(vehicle, vehicleConfig.angleExtras.left, false)
        setVehicleExtra(vehicle, vehicleConfig.angleExtras.right, false)
    end
end

local function getAssignedSnowplow()
    if not activeJob or not activeJob.vehicle or not DoesEntityExist(activeJob.vehicle) then return end
    local ped = PlayerPedId()
    if GetVehiclePedIsIn(ped, false) ~= activeJob.vehicle then return end
    return activeJob.vehicle, activeJob.vehicleModel
end

local function setPlowHeight(raise)
    local vehicle, vehicleModel = getAssignedSnowplow()
    if not vehicle then return end

    local vehicleConfig = getVehicleConfig(vehicleModel)
    if not vehicleConfig or not vehicleConfig.plowExtra then return end
    setVehicleExtra(vehicle, vehicleConfig.plowExtra, not raise)
    if vehicleConfig.angleExtras then
        setVehicleExtra(vehicle, vehicleConfig.angleExtras.left, false)
        setVehicleExtra(vehicle, vehicleConfig.angleExtras.right, false)
    end
end

local function setPlowAngle(angle)
    local vehicle, vehicleModel = getAssignedSnowplow()
    if not vehicle then return end

    local vehicleConfig = getVehicleConfig(vehicleModel)
    local angleExtras = vehicleConfig and vehicleConfig.angleExtras
    if not angleExtras then return end

    setVehicleExtra(vehicle, vehicleConfig.plowExtra, false)
    if angle == 'left' then
        setVehicleExtra(vehicle, angleExtras.left, true)
        setVehicleExtra(vehicle, angleExtras.right, false)
    elseif angle == 'right' then
        setVehicleExtra(vehicle, angleExtras.left, false)
        setVehicleExtra(vehicle, angleExtras.right, true)
    end
end

lib.addKeybind({
    name = 'ks_snowplow_raise',
    description = 'Raise snow plow',
    defaultMapper = 'keyboard',
    defaultKey = Config.Controls.raise,
    onPressed = function() setPlowHeight(true) end,
})

lib.addKeybind({
    name = 'ks_snowplow_lower',
    description = 'Lower snow plow',
    defaultMapper = 'keyboard',
    defaultKey = Config.Controls.lower,
    onPressed = function() setPlowHeight(false) end,
})

lib.addKeybind({
    name = 'ks_snowplow_left',
    description = 'Angle snow plow left',
    defaultMapper = 'keyboard',
    defaultKey = Config.Controls.left,
    onPressed = function() setPlowAngle('left') end,
})

lib.addKeybind({
    name = 'ks_snowplow_right',
    description = 'Angle snow plow right',
    defaultMapper = 'keyboard',
    defaultKey = Config.Controls.right,
    onPressed = function() setPlowAngle('right') end,
})

RegisterCommand('plowextras', function()
    local vehicle = getAssignedSnowplow()
    if not vehicle then
        notify('You must be driving your assigned snowplow.', 'error')
        return
    end

    local found = {}
    for extra = 1, 14 do
        if DoesExtraExist(vehicle, extra) then
            found[#found + 1] = ('%d:%s'):format(extra, IsVehicleExtraTurnedOn(vehicle, extra) and 'on' or 'off')
        end
    end

    local message = #found > 0 and table.concat(found, ', ') or 'No extras found'
    print(('[ks_snowplow] Vehicle extras: %s'):format(message))
    notify(message, 'inform')
end, false)

local function hidePromptUI()
    if textUiShown then
        lib.hideTextUI()
        textUiShown = false
    end
end

local function removeDepotBlips()
    for i = 1, #depotBlips do
        if DoesBlipExist(depotBlips[i]) then
            RemoveBlip(depotBlips[i])
        end
    end
    depotBlips = {}
end

local function refreshDepotBlips()
    removeDepotBlips()

    local allowed = Config.Job.alwaysShowBlip or hasSnowplowJob()
    if not allowed then return end

    for i = 1, #Config.Stations do
        local station = Config.Stations[i]
        local blip = AddBlipForCoord(station.pedCoords.x, station.pedCoords.y, station.pedCoords.z)
        SetBlipSprite(blip, Config.Blips.depot.sprite)
        SetBlipDisplay(blip, 4)
        SetBlipScale(blip, Config.Blips.depot.scale)
        SetBlipColour(blip, Config.Blips.depot.color)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(station.label or locale('depot_blip'))
        EndTextCommandSetBlipName(blip)
        depotBlips[#depotBlips + 1] = blip
    end
end

local function snapToRoad(pt)
    local found, nodeCoords = GetClosestVehicleNode(pt.x, pt.y, pt.z, 1, 3.0, 0)
    if found and #(nodeCoords - pt) < 35.0 then
        return nodeCoords
    end
    return pt
end

local function getStreetName(coords)
    local streetHash, crossingHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local street = streetHash ~= 0 and GetStreetNameFromHashKey(streetHash) or ''
    if crossingHash ~= 0 then
        local cross = GetStreetNameFromHashKey(crossingHash)
        if cross ~= '' and cross ~= street then
            return ('%s / %s'):format(street, cross)
        end
    end
    return street ~= '' and street or 'San Andreas Roadway'
end

local function getNearestStation(coords)
    local bestIdx = 1
    local bestDist = #(coords - Config.Stations[1].vehicleSpawn.xyz)
    for i = 2, #Config.Stations do
        local dist = #(coords - Config.Stations[i].vehicleSpawn.xyz)
        if dist < bestDist then
            bestDist = dist
            bestIdx = i
        end
    end
    return bestIdx, Config.Stations[bestIdx], bestDist
end

local function spawnSnowSpray(vehicle)
    if not Config.Particles.enabled or not DoesEntityExist(vehicle) then return end
    if not lib.requestNamedPtfxAsset(Config.Particles.asset, 500) then return end

    local offset = GetOffsetFromEntityInWorldCoords(vehicle, 0.0, 3.2, -0.45)
    UseParticleFxAsset(Config.Particles.asset)
    StartParticleFxNonLoopedAtCoord(
        Config.Particles.effect,
        offset.x, offset.y, offset.z,
        0.0, 0.0, 0.0,
        Config.Particles.scale or 0.75,
        false, false, false
    )
end

local function drawHudText(x, y, text, scale, r, g, b)
    SetTextFont(4)
    SetTextProportional(true)
    SetTextScale(scale, scale)
    SetTextColour(r, g, b, 235)
    SetTextDropshadow(0, 0, 0, 0, 255)
    SetTextEdge(1, 0, 0, 0, 255)
    SetTextDropShadow()
    SetTextOutline()
    SetTextEntry('STRING')
    AddTextComponentString(text)
    DrawText(x, y)
end

local function removeJobBlips()
    if not activeJob then return end
    for _, blip in pairs(activeJob.sectionBlips or {}) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    if activeJob.checkpointBlip and DoesBlipExist(activeJob.checkpointBlip) then
        RemoveBlip(activeJob.checkpointBlip)
        activeJob.checkpointBlip = nil
    end
    if activeJob.returnBlip and DoesBlipExist(activeJob.returnBlip) then
        RemoveBlip(activeJob.returnBlip)
        activeJob.returnBlip = nil
    end
    if activeJob.vehicleBlip and DoesBlipExist(activeJob.vehicleBlip) then
        RemoveBlip(activeJob.vehicleBlip)
        activeJob.vehicleBlip = nil
    end
end

local function clearShiftState()
    SnowplowRouteMap.clear()
    removeJobBlips()
    hidePromptUI()
    activeJob = nil
end

local function setVehicleBlip(shouldNotify)
    if not activeJob or not DoesEntityExist(activeJob.vehicle) then return end
    if activeJob.vehicleBlip and DoesBlipExist(activeJob.vehicleBlip) then return end

    local blip = AddBlipForEntity(activeJob.vehicle)
    SetBlipSprite(blip, Config.Blips.vehicle.sprite)
    SetBlipDisplay(blip, 4)
    SetBlipScale(blip, Config.Blips.vehicle.scale)
    SetBlipColour(blip, Config.Blips.vehicle.color)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(locale('blip_your_truck'))
    EndTextCommandSetBlipName(blip)
    activeJob.vehicleBlip = blip

    if shouldNotify then
        notify(locale('info_return_to_truck'), 'warning')
    end
end

local function setReturnDepotBlip()
    if not activeJob then return end
    SnowplowRouteMap.clear()
    if activeJob.checkpointBlip and DoesBlipExist(activeJob.checkpointBlip) then
        RemoveBlip(activeJob.checkpointBlip)
        activeJob.checkpointBlip = nil
    end
    if activeJob.returnBlip and DoesBlipExist(activeJob.returnBlip) then
        RemoveBlip(activeJob.returnBlip)
        activeJob.returnBlip = nil
    end

    local _, station = getNearestStation(GetEntityCoords(cache.ped))
    local blip = AddBlipForCoord(station.vehicleSpawn.x, station.vehicleSpawn.y, station.vehicleSpawn.z)
    SetBlipSprite(blip, Config.Blips.returnDepot.sprite)
    SetBlipScale(blip, Config.Blips.returnDepot.scale)
    SetBlipColour(blip, Config.Blips.returnDepot.color)
    SetBlipRoute(blip, true)
    SetBlipRouteColour(blip, Config.Blips.returnDepot.color)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(locale('blip_return_depot'))
    EndTextCommandSetBlipName(blip)
    activeJob.returnBlip = blip
end

local function getAssignmentRoute(mode, routeIndex)
    if mode == 'sidewalk' then return Config.Sidewalk.routes[routeIndex] end
    if mode == 'route' then return Config.Routes[routeIndex] end
end

local function setupRoute()
    if not activeJob then return end
    local route = getAssignmentRoute(activeJob.mode, activeJob.routeIndex)
    if not route then return end

    activeJob.sectionPoints = {}
    activeJob.sectionBlips = {}
    for i, rawPt in ipairs(route.points) do
        local point = activeJob.mode == 'sidewalk' and rawPt or snapToRoad(rawPt)
        activeJob.sectionPoints[i] = point
        local blip = AddBlipForCoord(point.x, point.y, point.z)
        SetBlipSprite(blip, Config.Blips.checkpoint.sprite)
        SetBlipScale(blip, Config.Blips.checkpoint.scale)
        SetBlipColour(blip, Config.Blips.checkpoint.color)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(('%s (%s/%s)'):format(locale('blip_checkpoint'), i, #route.points))
        EndTextCommandSetBlipName(blip)
        activeJob.sectionBlips[i] = blip
    end
    if Config.RouteSettings.highlight then
        SnowplowRouteMap.show(activeJob.sectionPoints, Config.RouteSettings.highlightColor, Config.RouteSettings.highlightWidth, Config.RouteSettings.clearRadius)
    end
end

local function startShiftLoops()
    -- Road plowing & patrol tracking loop
    CreateThread(function()
        local lastOffRoadWarn = 0
        local lastSpeedWarn = 0
        local lastAlreadyClearWarn = 0
        local lastSprayAt = 0
        local lastMapRefresh = 0
        local localClearedCells = {}

        while activeJob do
            Wait(350)
            if not activeJob then break end

            local veh = activeJob.vehicle
            if veh and DoesEntityExist(veh) then
                local inTruck = IsPedInVehicle(cache.ped, veh, false)
                if inTruck and not activeJob.inVehicle then
                    activeJob.inVehicle = true
                    if activeJob.vehicleBlip and DoesBlipExist(activeJob.vehicleBlip) then
                        RemoveBlip(activeJob.vehicleBlip)
                        activeJob.vehicleBlip = nil
                    end
                elseif not inTruck and activeJob.inVehicle then
                    activeJob.inVehicle = false
                    setVehicleBlip(true)
                end

                if inTruck then
                    local coords = GetEntityCoords(veh)
                    activeJob.currentStreet = getStreetName(coords)

                    local rawSpeed = GetEntitySpeed(veh)
                    local speed = Config.Speed.useKmh and (rawSpeed * 3.6) or (rawSpeed * 2.236936)
                    local maxSpeed = activeJob.maxSpeed or Config.Speed.max
                    local onRoad = IsPointOnRoad(coords.x, coords.y, coords.z, veh)
                    local now = GetGameTimer()

                    if (activeJob.mode == 'route' or activeJob.mode == 'sidewalk') and not activeJob.readyToReturn and activeJob.sectionPoints then
                        local sidewalk = activeJob.mode == 'sidewalk'
                        local clearRadius = sidewalk and Config.Sidewalk.clearRadius or (Config.RouteSettings.clearRadius or 24.0)
                        local minSpeed = sidewalk and Config.Sidewalk.minSpeed or Config.Speed.min
                        if now - lastMapRefresh > 5000 then
                            if Config.RouteSettings.highlight then SnowplowRouteMap.refresh() end
                            if not sidewalk then
                                local route = getAssignmentRoute(activeJob.mode, activeJob.routeIndex)
                                for i, rawPt in ipairs(route.points) do
                                    if not activeJob.clearedSections[i] and #(coords - rawPt) < 500.0 then
                                        local point = snapToRoad(rawPt)
                                        activeJob.sectionPoints[i] = point
                                        local blip = activeJob.sectionBlips[i]
                                        if blip and DoesBlipExist(blip) then SetBlipCoords(blip, point.x, point.y, point.z) end
                                    end
                                end
                            end
                            lastMapRefresh = now
                        end
                        local sectionIndex
                        for i, point in ipairs(activeJob.sectionPoints) do
                            if not activeJob.clearedSections[i] and #(coords - point) <= clearRadius then
                                sectionIndex = i
                                break
                            end
                        end
                        if sectionIndex then
                            if not sidewalk and not onRoad then
                                if (now - lastOffRoadWarn) > 4000 then
                                    lastOffRoadWarn = now
                                    notify(locale('info_off_road'), 'warning')
                                end
                            elseif speed > maxSpeed then
                                if (now - lastSpeedWarn) > 4000 then
                                    lastSpeedWarn = now
                                    notify(locale('info_speed_too_fast', maxSpeed, Config.Speed.useKmh and 'km/h' or 'mph'), 'warning')
                                end
                            elseif speed >= minSpeed and (not sidewalk or GetPedInVehicleSeat(veh, -1) == cache.ped) then
                                local job = activeJob
                                local res = lib.callback.await('ks_snowplow:server:clearRouteSection', false, sectionIndex)
                                if activeJob == job and res and res.ok then
                                    job.clearedSections[sectionIndex] = true
                                    job.sectionsCleared = res.sectionsCleared
                                    local blip = job.sectionBlips[sectionIndex]
                                    if blip and DoesBlipExist(blip) then RemoveBlip(blip) end
                                    job.sectionBlips[sectionIndex] = nil
                                    SnowplowRouteMap.clearSector(sectionIndex)
                                    spawnSnowSpray(veh)
                                    PlaySoundFrontend(-1, 'PICK_UP', 'HUD_FRONTEND_DEFAULT_SOUNDSET', false)
                                    local route = getAssignmentRoute(job.mode, job.routeIndex)
                                    notify(
                                        locale('info_section_cleared', job.currentStreet, res.sectionsCleared, #route.points, res.amount),
                                        'success'
                                    )
                                    if res.completed then
                                        job.readyToReturn = true
                                        setReturnDepotBlip()
                                        notify(locale('info_route_complete'), 'success')
                                    end
                                end
                            end
                        elseif (sidewalk or onRoad) and speed >= minSpeed and speed <= maxSpeed and (now - lastSprayAt) > 1500 then
                            lastSprayAt = now
                            spawnSnowSpray(veh)
                        end
                    elseif activeJob.mode == 'patrol' then
                        if not activeJob.patrolAutoReturnSent and (GetGameTimer() - activeJob.startedAtMs) >= ((Config.RoadPatrol.maxShiftSeconds or 600) * 1000) then
                            activeJob.patrolAutoReturnSent = true
                            activeJob.readyToReturn = true
                            setReturnDepotBlip()
                            notify(locale('info_patrol_ready'), 'inform')
                        end

                        if speed >= Config.Speed.min then
                            if not onRoad then
                                if (now - lastOffRoadWarn) > 6000 then
                                    lastOffRoadWarn = now
                                    notify(locale('info_off_road'), 'warning')
                                end
                            elseif speed > maxSpeed then
                                if (now - lastSpeedWarn) > 4000 then
                                    lastSpeedWarn = now
                                    notify(locale('info_speed_too_fast', maxSpeed, Config.Speed.useKmh and 'km/h' or 'mph'), 'warning')
                                end
                            else
                                if (now - lastSprayAt) > 1200 then
                                    lastSprayAt = now
                                    spawnSnowSpray(veh)
                                end

                                local cellSize = Config.RoadPatrol.cellSize or 45.0
                                local cellKey = ('%d:%d'):format(math.floor(coords.x / cellSize), math.floor(coords.y / cellSize))
                                local lastAttempt = localClearedCells[cellKey]
                                if not lastAttempt or (now - lastAttempt) > 60000 then
                                    localClearedCells[cellKey] = now
                                    local res = lib.callback.await('ks_snowplow:server:clearRoadCell', false)
                                    if res and res.ok then
                                        activeJob.sectionsCleared = res.sectionsCleared
                                        if res.quotaMet and not activeJob.readyToReturn then
                                            activeJob.readyToReturn = true
                                            notify(locale('info_patrol_ready'), 'success')
                                        end
                                        if res.paid and res.paid > 0 then
                                            PlaySoundFrontend(-1, 'REMOTE_PLYR_CASH_COUNTER_COMPLETE', 'DLC_HEISTS_GENERAL_FRONTEND_SOUNDS', false)
                                            notify(locale('info_patrol_pay', Config.RoadPatrol.sectionsPerPaycheck, res.paid), 'success')
                                        end
                                    elseif res and res.reason == 'already_clear' and (now - lastAlreadyClearWarn) > 12000 then
                                        lastAlreadyClearWarn = now
                                        notify(locale('info_road_already_clear', activeJob.currentStreet), 'inform')
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    -- HUD, road markers, and depot turn-in loop
    CreateThread(function()
        local wrongVehTries = 0

        while activeJob do
            local sleep = 200

            if Config.HUD.enabled then
                sleep = 0
                local header
                if activeJob.mode == 'route' or activeJob.mode == 'sidewalk' then
                    local route = getAssignmentRoute(activeJob.mode, activeJob.routeIndex)
                    header = locale('hud_route', route.label, activeJob.sectionsCleared, #route.points)
                else
                    header = locale('hud_patrol', activeJob.sectionsCleared)
                end

                local weather = GlobalState.weather
                if Config.WeatherBonus.enabled and weather and weather.hasSnow then
                    header = ('%s  [%s]'):format(header, locale('hud_weather_bonus'))
                end

                drawHudText(0.015, 0.042, header, 0.42, 255, 255, 255)
                if activeJob.readyToReturn then
                    drawHudText(0.015, 0.068, locale('hud_return_ready'), 0.36, 130, 230, 150)
                else
                    drawHudText(0.015, 0.068, locale('hud_street', activeJob.currentStreet or '...'), 0.36, 200, 225, 255)
                end
            end

            if activeJob.readyToReturn then
                local plyCoords = GetEntityCoords(cache.ped)
                local stationIdx, station, dist = getNearestStation(plyCoords)
                if dist < 35.0 then
                    sleep = 0
                    DrawMarker(
                        1,
                        station.vehicleSpawn.x, station.vehicleSpawn.y, station.vehicleSpawn.z - 1.0,
                        0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                        5.5, 5.5, 1.2,
                        100, 230, 140, 150,
                        false, false, 2, false, nil, nil, false
                    )
                    if dist < 6.5 then
                        if not textUiShown then
                            lib.showTextUI(locale('prompt_complete_shift'))
                            textUiShown = true
                        end
                        if IsControlJustReleased(0, 38) then
                            if DoesEntityExist(activeJob.vehicle) and IsPedInVehicle(cache.ped, activeJob.vehicle, false) then
                                local res = lib.callback.await('ks_snowplow:server:completeShift', false, stationIdx)
                                if res and res.ok then
                                    PlaySoundFrontend(-1, 'REMOTE_PLYR_CASH_COUNTER_COMPLETE', 'DLC_HEISTS_GENERAL_FRONTEND_SOUNDS', false)
                                    notify(locale('info_shift_complete', res.bonus), 'success')
                                    if res.bailRefunded and res.bailRefunded > 0 then
                                        notify(locale('info_bail_refunded', res.bailRefunded), 'inform')
                                    end
                                    clearShiftState()
                                    break
                                else
                                    notify(locale(res and res.reason or 'err_not_ready'), 'error')
                                end
                            else
                                wrongVehTries = wrongVehTries + 1
                                notify(locale('err_need_truck'), 'error')
                                if wrongVehTries >= 3 then
                                    notify(locale('info_lost_truck_tip'), 'inform')
                                    wrongVehTries = 0
                                end
                            end
                        end
                    else
                        hidePromptUI()
                    end
                else
                    hidePromptUI()
                end
            end

            Wait(sleep)
        end
    end)
end

local function beginShift(stationIndex, vehicleModel, mode, routeIndex)
    if activeJob then
        notify(locale('err_already_active'), 'error')
        return
    end

    local res = lib.callback.await('ks_snowplow:server:startShift', false, stationIndex, vehicleModel, mode, routeIndex)
    if not res or not res.ok then
        if res and res.reason == 'err_no_bail' then
            notify(locale('err_no_bail', res.bail or 0), 'error')
        else
            notify(locale(res and res.reason or 'err_spawn_failed'), 'error')
        end
        return
    end

    local veh = lib.waitFor(function()
        if NetworkDoesEntityExistWithNetworkId(res.netId) then
            local entity = NetToVeh(res.netId)
            if entity ~= 0 and DoesEntityExist(entity) then
                return entity
            end
        end
    end, 'Failed to resolve snowplow truck', 5000)

    if not veh then
        lib.callback.await('ks_snowplow:server:cancelShift', false)
        notify(locale('err_spawn_failed'), 'error')
        return
    end

    SetVehicleFuelLevel(veh, 100.0)
    enablePlowAttachment(vehicleModel, veh)

    local route = getAssignmentRoute(mode, routeIndex)
    activeJob = {
        vehicle = veh,
        vehicleModel = vehicleModel,
        mode = mode,
        routeIndex = routeIndex,
        maxSpeed = mode == 'sidewalk' and Config.Sidewalk.maxSpeed or (route and route.maxSpeed or Config.Speed.max),
        sectionsCleared = 0,
        clearedSections = {},
        readyToReturn = false,
        inVehicle = false,
        startedAtMs = GetGameTimer(),
        currentStreet = getStreetName(GetEntityCoords(veh)),
    }

    if res.bailPaid and res.bailPaid > 0 then
        notify(locale('info_bail_taken', res.bailPaid), 'inform')
    end

    if res.weatherBonus then
        notify(locale('info_snow_bonus_active', Config.WeatherBonus.multiplier), 'inform')
    end

    setVehicleBlip(false)

    if route then
        notify(locale(mode == 'sidewalk' and 'info_shift_started_sidewalk' or 'info_shift_started_route', route.label), 'success')
        setupRoute()
    else
        notify(locale('info_shift_started_patrol'), 'success')
    end

    startShiftLoops()
end

local function cancelShift()
    if not activeJob then return end
    local res = lib.callback.await('ks_snowplow:server:cancelShift', false)
    clearShiftState()
    notify(locale('info_shift_canceled'), 'inform')
    if res and res.bailRefunded and res.bailRefunded > 0 then
        notify(locale('info_bail_refunded', res.bailRefunded), 'success')
    end
end

local function openAssignmentMenu(stationIndex, vehicle)
    local options = {}

    if Config.RoadPatrol.enabled and vehicle.model ~= Config.Sidewalk.vehicleModel then
        options[#options + 1] = {
            title = locale('menu_patrol_title'),
            description = locale('menu_patrol_desc'),
            icon = 'road',
            onSelect = function()
                beginShift(stationIndex, vehicle.model, 'patrol', nil)
            end,
        }
    end

    if Config.Sidewalk.enabled and vehicle.model == Config.Sidewalk.vehicleModel then
        for i = 1, #Config.Sidewalk.routes do
            local route = Config.Sidewalk.routes[i]
            options[#options + 1] = {
                title = route.label,
                description = ('%s (%s sectors)'):format(route.description, #route.points),
                icon = 'person-walking',
                onSelect = function()
                    beginShift(stationIndex, vehicle.model, 'sidewalk', i)
                end,
            }
        end
    end

    if vehicle.model ~= Config.Sidewalk.vehicleModel then
        for i = 1, #Config.Routes do
            local route = Config.Routes[i]
            options[#options + 1] = {
                title = route.label,
                description = ('%s (%s sectors)'):format(route.description, #route.points),
                icon = 'route',
                onSelect = function()
                    beginShift(stationIndex, vehicle.model, 'route', i)
                end,
            }
        end
    end

    lib.registerContext({
        id = 'ks_snowplow_assignment_menu',
        title = locale('menu_select_mode', vehicle.label),
        menu = 'ks_snowplow_depot_menu',
        options = options,
    })
    lib.showContext('ks_snowplow_assignment_menu')
end

local function openDepotMenu(stationIndex)
    local ok, reason = hasSnowplowJob()
    if not ok then
        notify(locale(reason or 'err_job_required'), 'error')
        return
    end

    local options = {}
    if activeJob then
        options[#options + 1] = {
            title = locale('menu_cancel_title'),
            description = locale('menu_cancel_desc'),
            icon = 'ban',
            onSelect = cancelShift,
        }
    else
        if Config.Booking.enabled and OpenPlowJobsMenu then
            options[#options + 1] = {
                title = locale('menu_booked_jobs_title'),
                description = locale('menu_booked_jobs_desc'),
                icon = 'calendar-check',
                onSelect = OpenPlowJobsMenu,
            }
        end
        for i = 1, #Config.Vehicles do
            local veh = Config.Vehicles[i]
            if veh.model ~= Config.Sidewalk.vehicleModel or (Config.Sidewalk.enabled and #Config.Sidewalk.routes > 0) then
                options[#options + 1] = {
                    title = veh.label,
                    description = veh.description,
                    icon = 'snowflake',
                    onSelect = function()
                        openAssignmentMenu(stationIndex, veh)
                    end,
                }
            end
        end
    end

    lib.registerContext({
        id = 'ks_snowplow_depot_menu',
        title = locale('menu_title'),
        options = options,
    })
    lib.showContext('ks_snowplow_depot_menu')
end

local function setupStations()
    local useOxTarget = Config.Target == 'ox_target' and GetResourceState('ox_target') == 'started'
    local useQbTarget = (not useOxTarget) and Config.Target == 'qb-target' and GetResourceState('qb-target') == 'started'

    for i = 1, #Config.Stations do
        local station = Config.Stations[i]
        local pedHash = joaat(station.pedModel)
        lib.requestModel(pedHash, 10000)

        local ped = CreatePed(4, pedHash, station.pedCoords.x, station.pedCoords.y, station.pedCoords.z - 1.0, station.pedCoords.w, false, false)
        SetModelAsNoLongerNeeded(pedHash)
        SetEntityHeading(ped, station.pedCoords.w)
        FreezeEntityPosition(ped, true)
        SetEntityInvincible(ped, true)
        SetBlockingOfNonTemporaryEvents(ped, true)
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_CLIPBOARD', 0, true)
        spawnedPeds[#spawnedPeds + 1] = ped

        if useOxTarget then
            exports.ox_target:addLocalEntity(ped, {
                {
                    name = ('ks_snowplow_station_%s'):format(i),
                    icon = 'fas fa-snowflake',
                    label = locale('target_open_depot'),
                    distance = 3.0,
                    onSelect = function()
                        openDepotMenu(i)
                    end,
                },
            })
        elseif useQbTarget then
            exports['qb-target']:AddEntityZone(('ks_snowplow_ped_%s'):format(i), ped, {
                name = ('ks_snowplow_ped_%s'):format(i),
                debugPoly = false,
            }, {
                options = {
                    {
                        icon = 'fas fa-snowflake',
                        label = locale('target_open_depot'),
                        action = function()
                            openDepotMenu(i)
                        end,
                    },
                },
                distance = 2.5,
            })
        else
            local inZone = false
            local zone = lib.zones.sphere({
                coords = station.pedCoords.xyz,
                radius = 2.5,
                debug = false,
                onEnter = function()
                    inZone = true
                    lib.showTextUI(locale('prompt_open_depot'))
                    CreateThread(function()
                        while inZone do
                            Wait(0)
                            if IsControlJustPressed(0, 38) then
                                openDepotMenu(i)
                            end
                        end
                    end)
                end,
                onExit = function()
                    inZone = false
                    lib.hideTextUI()
                end,
            })
            depotZones[#depotZones + 1] = zone
        end
    end
end

CreateThread(function()
    setupStations()
    refreshDepotBlips()
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    refreshDepotBlips()
end)

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    refreshDepotBlips()
end)

RegisterNetEvent('QBCore:Client:OnPlayerUnload', function()
    clearShiftState()
    refreshDepotBlips()
end)

RegisterNetEvent('QBCore:Player:SetPlayerData', function()
    refreshDepotBlips()
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end

    clearShiftState()
    removeDepotBlips()

    for i = 1, #depotZones do
        depotZones[i]:remove()
    end
    depotZones = {}

    local useOxTarget = Config.Target == 'ox_target' and GetResourceState('ox_target') == 'started'
    for i = 1, #spawnedPeds do
        local ped = spawnedPeds[i]
        if useOxTarget and DoesEntityExist(ped) then
            exports.ox_target:removeLocalEntity(ped)
        end
        if DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end
    spawnedPeds = {}
end)
