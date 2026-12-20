local sectors = {}
local remaining = {}
local routeColor
local routeWidth
local routeRadius = 30.0
local kinds = {}

SnowplowRouteMap = {}

function SnowplowRouteMap.clearSector(index)
    for _, blip in ipairs(sectors[index] or {}) do
        if DoesBlipExist(blip) then RemoveBlip(blip) end
    end
    sectors[index] = nil
    kinds[index] = nil
    remaining[index] = nil
end

function SnowplowRouteMap.clear()
    for index in pairs(sectors) do
        SnowplowRouteMap.clearSector(index)
    end
    remaining = {}
    kinds = {}
end

-- Fallback marker when no road segment is available (not streamed in yet, or too long): a circle around the checkpoint
local function addCircle(index, point)
    local blip = AddBlipForRadius(point.x, point.y, point.z, routeRadius)
    SetBlipColour(blip, routeColor)
    SetBlipAlpha(blip, 120)
    sectors[index] = { blip }
    kinds[index] = 'circle'
end

function SnowplowRouteMap.refresh()
    for index, point in pairs(remaining) do
        if not sectors[index] or kinds[index] == 'circle' then
            local found, a, b = GetClosestRoad(point.x, point.y, point.z, 1.0, 1, false)
            local length = found and a and b and math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2) or 0
            if length > 0.1 and length <= 250.0 then
                for _, blip in ipairs(sectors[index] or {}) do
                    if DoesBlipExist(blip) then RemoveBlip(blip) end
                end
                local blip = AddBlipForArea((a.x + b.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2, routeWidth, length)
                SetBlipRotation(blip, math.floor(GetHeadingFromVector_2d(b.x - a.x, b.y - a.y)))
                SetBlipColour(blip, routeColor)
                SetBlipAlpha(blip, 150)
                SetBlipDisplay(blip, 2)
                sectors[index] = { blip }
                kinds[index] = 'road'
            elseif not sectors[index] then
                addCircle(index, point)
            end
        end
    end
end

function SnowplowRouteMap.show(points, color, width, radius)
    SnowplowRouteMap.clear()
    routeColor, routeWidth, routeRadius = color, width, radius or routeRadius
    for i, point in ipairs(points) do
        remaining[i] = point
    end
    SnowplowRouteMap.refresh()
end
