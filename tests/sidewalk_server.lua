-- Run from the repository root with: lua5.4 ks_snowplow/tests/sidewalk_server.lua
local vector = {}
vector.__index = function(v, key)
    if key == 'xyz' then return v end
end
vector.__sub = function(a, b)
    return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, vector)
end
vector.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, vector) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, vector) end

dofile('ks_snowplow/config/shared.lua')
dofile('ks_snowplow/config/server.lua')
svConfig.Bail = 0

local callbacks = {}
lib = { callback = { register = function(name, callback) callbacks[name] = callback end } }
local players = {}
for id = 1, 2 do
    players[id] = {
        PlayerData = { source = id, citizenid = tostring(id), job = { name = 'snowplow', onduty = true } },
        Functions = { RemoveMoney = function() return true end, AddMoney = function() end },
    }
end
exports = { qbx_core = {
    GetPlayer = function(_, id) return players[id] end,
    GetQBPlayers = function() return players end,
    GetPlayerByCitizenId = function(_, id) return players[tonumber(id)] end,
} }
local spawnedModel, coords, speed, driver = nil, Config.Stations[1].pedCoords, 2.0, 1
qbx = { spawnVehicle = function(args) spawnedModel = args.model return 100, 100 end }
GlobalState = {}
function GetPlayerPed(id) return id end
function GetEntityCoords() return coords end
function GetVehiclePedIsIn() return 100 end
function GetPedInVehicleSeat() return driver end
function GetEntitySpeed() return speed end
function GetEntityVelocity() return vector3(speed, 0, 0) end
function GetEntityModel() return spawnedModel end
function DoesEntityExist() return true end
function GetResourceState() return 'missing' end
function SetVehicleNumberPlateText() end
function Entity() return { state = { set = function() end } } end
function TriggerClientEvent() end
function AddEventHandler() end
function DeleteEntity() end
function CreateThread() end
function joaat(value) return value end
function locale(key) return key end

dofile('ks_snowplow/server/main.lua')
dofile('ks_snowplow/server/booking.lua')
local start = callbacks['ks_snowplow:server:startShift']
local clear = callbacks['ks_snowplow:server:clearRouteSection']
local finish = callbacks['ks_snowplow:server:completeShift']
local atv, truck = Config.Sidewalk.vehicleModel, Config.Vehicles[1].model

assert(not start(1, 1, atv, 'route', 1).ok)
assert(not start(1, 1, atv, 'patrol').ok)
assert(not start(1, 1, truck, 'sidewalk', 1).ok)
assert(not start(1, 1, atv, 'sidewalk', 999).ok)
Config.Sidewalk.enabled = false
assert(not start(1, 1, atv, 'sidewalk', 1).ok)
Config.Sidewalk.enabled = true
assert(start(1, 1, atv, 'sidewalk', 1).ok)
assert(not finish(1, 1).ok)
local points = Config.Sidewalk.routes[1].points
coords = points[1]
assert(not clear(1, 2).ok)
driver = 2
assert(not clear(1, 1).ok)
driver = 1
speed = 0
assert(not clear(1, 1).ok)
speed = Config.Sidewalk.maxSpeed / 3.6 + 1
assert(not clear(1, 1).ok)
speed = 2
coords = vector3(points[1].x + Config.Sidewalk.clearRadius + 1, points[1].y, points[1].z)
assert(not clear(1, 1).ok)
for i = #points, 1, -1 do
    coords = points[i]
    local result = clear(1, i)
    assert(result.ok and result.completed == (i == 1))
    assert(not clear(1, i).ok)
end
coords = Config.Stations[1].vehicleSpawn
assert(finish(1, 1).ok)

coords = Config.Stations[1].pedCoords
assert(start(1, 1, truck, 'route', 1).ok)
assert(callbacks['ks_snowplow:server:cancelShift'](1).ok)

local create = callbacks['ks_snowplow:booking:create']
assert(create(2, { label = 'Test', lotId = 'small', price = Config.Booking.price.min }).ok)
assert(callbacks['ks_snowplow:booking:accept'](1, 1).ok)
spawnedModel = atv
assert(callbacks['ks_snowplow:booking:progress'](1).reason == 'err_booking_vehicle')
spawnedModel = truck
assert(callbacks['ks_snowplow:booking:progress'](1).ok)
print('sidewalk server tests passed')
