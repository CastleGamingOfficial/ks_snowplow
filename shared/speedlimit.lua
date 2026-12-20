KsSpeedLimit = {}

local function lower(value)
    return tostring(value or ''):lower()
end

-- Returns a set of lower-case model spawn names from Config.Vehicles plus any extra names.
function KsSpeedLimit.modelNames(vehicles, extra)
    local names = {}
    for _, vehicle in ipairs(vehicles or {}) do
        if vehicle.model then names[lower(vehicle.model)] = true end
    end
    for _, name in ipairs(extra or {}) do
        names[lower(name)] = true
    end
    return names
end

-- Returns the speed cap (in cfg.unit) for a street name. Exact street lists win over patterns.
function KsSpeedLimit.limitFor(street, cfg)
    local name = lower(street)
    for _, exact in ipairs(cfg.cityStreets or {}) do
        if lower(exact) == name then return cfg.city end
    end
    for _, exact in ipairs(cfg.highwayStreets or {}) do
        if lower(exact) == name then return cfg.highway end
    end
    if name ~= '' then
        for _, pattern in ipairs(cfg.highwayPatterns or {}) do
            if name:find(lower(pattern), 1, true) then return cfg.highway end
        end
    end
    return cfg.city
end
