-- Run from the repository root with: lua5.4 ks_snowplow/tests/route_map_client.lua
local created, removed, available = {}, {}, false
function GetClosestRoad(x, y, z)
    if not available then return false end
    return true, { x = x, y = y, z = z }, { x = x, y = y + 20, z = z }
end
function AddBlipForArea(x, y, z, width, length)
    local id = #created + 1
    created[id] = { x = x, y = y, z = z, width = width, length = length }
    return id
end
function GetHeadingFromVector_2d() return 0 end
function SetBlipRotation() end
function SetBlipColour() end
function SetBlipAlpha() end
function SetBlipDisplay() end
function AddBlipForRadius(x, y, z, r)
    local id = #created + 1
    created[id] = { circle = true, radius = r }
    return id
end
function DoesBlipExist(blip) return not removed[blip] end
function RemoveBlip(blip) removed[blip] = true end

dofile('ks_snowplow/client/route_map.lua')
local points = {
    { x = 1, y = 2, z = 3 },
    { x = 4, y = 5, z = 6 },
}
SnowplowRouteMap.show(points, 3, 8, 24)
assert(#created == 2 and created[1].circle and created[1].radius == 24)
SnowplowRouteMap.refresh()
assert(#created == 2)
available = true
SnowplowRouteMap.refresh()
assert(#created == 4 and removed[1] and removed[2] and created[3].length == 20 and created[3].width == 8)
SnowplowRouteMap.refresh()
assert(#created == 4)
local first = created[3].x == points[1].x and 3 or 4
local second = first == 3 and 4 or 3
SnowplowRouteMap.clearSector(1)
assert(removed[first] and not removed[second])
SnowplowRouteMap.refresh()
assert(#created == 4)
SnowplowRouteMap.clear()
assert(removed[second])
print('route map client tests passed')
