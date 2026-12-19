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
function DoesBlipExist(blip) return not removed[blip] end
function RemoveBlip(blip) removed[blip] = true end

dofile('ks_snowplow/client/route_map.lua')
local points = {
    { x = 1, y = 2, z = 3 },
    { x = 4, y = 5, z = 6 },
}
SnowplowRouteMap.show(points, 3, 8)
assert(#created == 0)
available = true
SnowplowRouteMap.refresh()
assert(#created == 2 and created[1].length == 20 and created[1].width == 8)
SnowplowRouteMap.refresh()
assert(#created == 2)
local first = created[1].x == points[1].x and 1 or 2
local second = first == 1 and 2 or 1
SnowplowRouteMap.clearSector(1)
assert(removed[first] and not removed[second])
SnowplowRouteMap.refresh()
assert(#created == 2)
SnowplowRouteMap.clear()
assert(removed[second])
print('route map client tests passed')
