-- Locks the speed of the configured work vehicles (Config.Vehicles models) by road type.
local cfg = Config.SpeedLimit
if not cfg or not cfg.enabled then return end

local limitedModels = {}
for name in pairs(KsSpeedLimit.modelNames(Config.Vehicles, cfg.extraModels)) do
    limitedModels[joaat(name)] = true
end

local limitedVehicle
local capMs -- current cap in m/s for limitedVehicle

local function release()
    if limitedVehicle and DoesEntityExist(limitedVehicle) then
        SetVehicleMaxSpeed(limitedVehicle, 0.0)
        SetEntityMaxSpeed(limitedVehicle, 10000.0)
    end
    limitedVehicle, capMs = nil, nil
end

-- Slow thread: find the vehicle and the cap for the current road.
CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)

        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped and limitedModels[GetEntityModel(vehicle)] then
            if limitedVehicle ~= vehicle then release() end
            limitedVehicle = vehicle

            local coords = GetEntityCoords(vehicle)
            local streetHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
            local limit = KsSpeedLimit.limitFor(GetStreetNameFromHashKey(streetHash), cfg)
            capMs = limit * (cfg.unit == 'kmh' and (1 / 3.6) or 0.44704)
            SetVehicleMaxSpeed(vehicle, capMs)
            SetEntityMaxSpeed(vehicle, capMs)
            Wait(250)
        else
            release()
            Wait(1000)
        end
    end
end)

-- Fast thread: the native caps do not always hold (downhill, boosts), so also clamp the forward speed every frame.
CreateThread(function()
    while true do
        if limitedVehicle and capMs and DoesEntityExist(limitedVehicle) then
            if GetEntitySpeed(limitedVehicle) > capMs + 0.3 and not IsEntityInAir(limitedVehicle) then
                SetVehicleForwardSpeed(limitedVehicle, capMs)
            end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then release() end
end)
