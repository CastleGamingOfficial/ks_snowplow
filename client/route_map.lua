local sectors = {}
local remaining = {}
local routeColor
local routeWidth

SnowplowRouteMap = {}

function SnowplowRouteMap.clearSector(index)
    for _, blip in ipairs(sectors[index] or {}) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    sectors[index] = nil
    remaining[index] = nil
end

function SnowplowRouteMap.clear()
    for index in pairs(sectors) do
        SnowplowRouteMap.clearSector(index)
    end
    remaining = {}
end

function SnowplowRouteMap.refresh()
    for index, point in pairs(remaining) do
        if not sectors[index] then
            local found, a, b = GetClosestRoad(point.x, point.y, point.z, 1.0, 1, false)
            if found and a and b then
                local dx, dy = b.x - a.x, b.y - a.y
                local length = math.sqrt(dx * dx + dy * dy)
                if length > 0.1 and length <= 250.0 then
                    local blip = AddBlipForArea((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2, routeWidth, length)
                    SetBlipRotation(blip, math.floor(GetHeadingFromVector_2d(dx, dy)))
                    SetBlipColour(blip, routeColor)
                    SetBlipAlpha(blip, 150)
                    SetBlipDisplay(blip, 2)
                    sectors[index] = { blip }
                end
            end
        end
    end
end

function SnowplowRouteMap.show(points, color, width)
    SnowplowRouteMap.clear()
    routeColor, routeWidth = color, width
    for i, point in ipairs(points) do
        remaining[i] = point
    end
    SnowplowRouteMap.refresh()
end
