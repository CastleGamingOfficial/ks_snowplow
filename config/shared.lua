Config = {}

Config.ServerName = 'KnightshiftRP'

-- Job integration (matches qbx_core/shared/jobs.lua and kartik-dojjob Job Center)
Config.Job = {
    requireJob = true,      -- Restrict plowing to the allowed jobs below
    allowedJobs = {
        snowplow = true,    -- Snowplow Operations
        tow = true,         -- SADOT Roadside Operators
        trucker = true,     -- Freight & Logistics Truckers
    },
    requireDuty = true,     -- Must be on duty (defaultDuty = true for all three in jobs.lua)
    alwaysShowBlip = false, -- false = depot blips only appear for allowed job roles
}

-- Target system: 'ox_target' | 'qb-target' | 'textui' (falls back to 'textui' if target is not running)
Config.Target = 'ox_target'

-- Plowing speed rules
Config.Speed = {
    useKmh = true, -- false = mph
    min = 10,
    max = 65,      -- Highway-friendly plowing cap
}

-- Renewed-Weathersync integration (GlobalState.weather.hasSnow)
Config.WeatherBonus = {
    enabled = true,
    multiplier = 1.5, -- 50% pay boost during active snow/blizzard weather
}

-- Statewide Free-Roam Road Patrol settings
Config.RoadPatrol = {
    enabled = true,
    cellSize = 45.0,            -- Meters per road grid cell (prevents circling one block)
    cooldownMinutes = 15,       -- Server-wide cooldown before a plowed road cell pays again
    sectionsPerPaycheck = 4,    -- Paycheck every N unique road cells cleared
    minSectionsToFinish = 4,    -- Minimum cleared cells before returning for completion bonus
    maxShiftSeconds = 600,      -- Auto-prompt return after 10 minutes
}

-- Assigned San Andreas Route settings
Config.RouteSettings = {
    clearRadius = 24.0, -- Distance to road checkpoint to clear that sector
    highlight = true,   -- Show nearby road segments for route sectors on the minimap and map
    highlightColor = 3, -- Blip color index
    highlightWidth = 8.0,
}

-- Sidewalk checkpoints are not snapped to vehicle road nodes. Verify them against your map.
Config.Sidewalk = {
    enabled = true,
    vehicleModel = 'snowatv',
    clearRadius = 5.0,
    minSpeed = 5, -- Uses Config.Speed.useKmh
    maxSpeed = 25,
    routes = {
        {
            id = 'legion_sidewalks',
            label = 'Legion Square Sidewalks',
            description = 'Clear the sidewalks around Legion Square using the compact plow.',
            points = {
                vector3(201.0, -927.0, 30.7),
                vector3(223.0, -918.0, 30.7),
                vector3(245.0, -909.0, 30.3),
                vector3(263.0, -900.0, 29.5),
            },
        },
    },
}

-- Optional particle spray while actively clearing a road sector
Config.Particles = {
    enabled = true,
    asset = 'core',
    effect = 'ent_sht_steam',
    scale = 0.75,
}

-- On-screen snowplow shift HUD
Config.HUD = {
    enabled = true,
}

Config.Blips = {
    depot = { sprite = 529, color = 4, scale = 0.75 },
    checkpoint = { sprite = 1, color = 38, scale = 0.85 },
    returnDepot = { sprite = 474, color = 2, scale = 0.9 },
    vehicle = { sprite = 227, color = 4, scale = 0.7 },
}

-- Snowplow units from [xmas]/plow
Config.Vehicles = {
    { model = '18f350plow', label = 'Vapid V-350 Snowplow', description = '4x4 Pickup Truck with Front Plow' },
    { model = 'cxt1',       label = 'HVY CXT Snowplow',     description = 'Medium Commercial Utility Plow', plowExtra = 1, angleExtras = { left = 2, right = 3 } },
    { model = 'plow',       label = 'HVY Utility Snowplow', description = 'Standard Municipal Snowplow', plowExtra = 9 },
    { model = 'snowatv',    label = 'Snowplow ATV',         description = 'Compact Sidewalk & Alley Plow' },
    { model = 'snowplow',   label = 'HVY Heavy Snowplow',   description = 'Heavy Duty Highway Snowplow', plowExtra = 1, angleExtras = { left = 2, right = 3 } },
}

-- Speed lock for the work vehicles (the models in Config.Vehicles). Players physically cannot exceed it.
-- A vehicle is capped at the highway speed on freeways/highways and at the city speed on every other road.
Config.SpeedLimit = {
    enabled = true,
    unit = 'mph', -- 'mph' or 'kmh': the unit of highway and city below
    highway = 45, -- on interstates, highways and freeways
    city = 25,    -- on every other road
    highwayPatterns = { 'fwy', 'freeway', 'hwy', 'highway', 'route', 'interstate' }, -- street names containing any of these count as highway
    highwayStreets = {}, -- exact street names to treat as highway, e.g. { 'Joshua Rd' }
    cityStreets = {},    -- exact street names forced to the city limit
    extraModels = {},    -- extra vehicle spawn names to limit besides Config.Vehicles
}

-- Management: boss menu (hire/fire), locker room and job garage. Move any location by changing its coords.
-- Stand where you want it in-game, copy your coordinates and paste them here (garage.spawn is where the vehicle appears).
Config.Management = {
    enabled = true,
    job = 'snowplow',          -- Job managed here. Only its members can use the locker room and garage; only its bosses the boss menu.
    label = 'Snowplow Operations',
    interactDistance = 2.0,   -- How close players must be to use a location
    hire = {
        grade = 0,            -- Grade new hires start at
        maxDistance = 5.0,    -- The new hire must be this close to the boss
    },
    bossMenu = {
        enabled = true,
        label = 'Snowplow Operations Management',
        coords = vector3(105.00, -1090.50, 29.30),
        blip = { sprite = 351, color = 5, scale = 0.7 }, -- Remove this line to hide the blip
    },
    locker = {
        enabled = true,       -- Needs ox_inventory
        label = 'Snowplow Operations Locker Room',
        coords = vector3(103.00, -1092.50, 29.30),
        personal = true,      -- true = one stash per player, false = one shared stash
        slots = 50,
        weight = 100000,
        blip = { sprite = 366, color = 5, scale = 0.7 },
    },
    garage = {
        enabled = true,
        label = 'Snowplow Operations Garage',
        coords = vector3(121.00, -1077.00, 29.20),
        spawn = vector4(124.00, -1074.00, 29.19, 340.0),    -- Where the vehicle appears
        returnDistance = 15.0, -- How close the vehicle must be to the garage to store it
        blip = { sprite = 357, color = 5, scale = 0.7 },
    },
}

Config.Controls = {
    raise = 'NUMPAD8',
    lower = 'NUMPAD2',
    left = 'NUMPAD4',
    right = 'NUMPAD6',
}

-- Depots across San Andreas (operators can start at one depot and return to the nearest)
Config.Stations = {
    {
        id = 'ls_legion',
        label = 'LS Snowplow Depot (Downtown)',
        pedCoords = vector4(109.4040, -1088.8149, 29.3025, 349.0272),
        vehicleSpawn = vector4(116.6079, -1080.1251, 29.1924, 338.1011),
        pedModel = 's_m_y_construct_01',
    },
    {
        id = 'sandy_shores',
        label = 'Sandy Shores Snowplow Yard',
        pedCoords = vector4(1862.00, 3678.00, 33.90, 210.0),
        vehicleSpawn = vector4(1868.00, 3672.00, 33.80, 300.0),
        pedModel = 's_m_y_construct_01',
    },
    {
        id = 'paleto_bay',
        label = 'Paleto Bay Maintenance Depot',
        pedCoords = vector4(-14.20, 6532.40, 31.37, 225.0),
        vehicleSpawn = vector4(-9.51, 6529.67, 31.37, 136.50),
        pedModel = 's_m_y_construct_01',
    },
    {
        id = 'grapeseed',
        label = 'Grapeseed Snowplow Depot',
        pedCoords = vector4(1707.00, 4917.00, 42.10, 55.0),
        vehicleSpawn = vector4(1713.00, 4922.00, 42.10, 145.0),
        pedModel = 's_m_y_construct_01',
    },
}

-- Regional San Andreas Road Routes (checkpoints snap to nearest vehicle road node)
Config.Routes = {
    {
        id = 'city_ls',
        label = 'Downtown Los Santos & Vinewood',
        description = 'Clear major avenues from Legion Square through Pillbox, Vinewood, and Rockford Hills.',
        maxSpeed = 55,
        points = {
            vector3(220.64, -1010.81, 29.22),
            vector3(307.47, -1033.60, 29.03),
            vector3(239.19, -681.50, 37.15),
            vector3(229.26, -365.91, 43.75),
            vector3(267.03, 276.01, 105.54),
            vector3(21.65, 375.44, 112.67),
            vector3(-546.90, 286.57, 82.85),
            vector3(-683.23, -169.62, 37.74),
            vector3(-515.19, -260.29, 35.53),
            vector3(-314.26, -698.23, 32.55),
            vector3(-48.58, -790.12, 44.22),
            vector3(240.06, -862.77, 29.73),
        },
    },
    {
        id = 'port_ls',
        label = 'South Los Santos & Port Corridor',
        description = 'Clear Davis, Cypress Flats, Terminal Docks, and La Puerta Freeway.',
        maxSpeed = 60,
        points = {
            vector3(176.63, -1562.03, 29.26),
            vector3(118.06, -1943.96, 20.43),
            vector3(297.94, -2018.26, 20.49),
            vector3(939.27, -2197.54, 30.55),
            vector3(591.74, -2628.22, 5.57),
            vector3(153.00, -3211.68, 5.91),
            vector3(-451.82, -2269.35, 7.17),
            vector3(-970.95, -2410.45, 13.34),
            vector3(-619.24, -2207.29, 5.57),
            vector3(-587.74, -1739.13, 22.47),
            vector3(-71.28, -1761.16, 29.48),
        },
    },
    {
        id = 'hwy_west',
        label = 'Great Ocean Highway (West Coast)',
        description = 'Plow the coastal highway from Del Perro through Chumash, Zancudo, and Paleto Bay.',
        maxSpeed = 75,
        points = {
            vector3(-1057.06, -515.45, 35.83),
            vector3(-1558.64, -478.22, 35.18),
            vector3(-2096.60, -318.15, 13.02),
            vector3(-2723.39, 13.21, 15.13),
            vector3(-2959.92, 396.77, 15.02),
            vector3(-3232.70, 1013.16, 12.09),
            vector3(-2555.31, 2334.01, 33.06),
            vector3(-234.80, 6198.60, 31.90),
            vector3(-93.98, 6420.10, 31.48),
            vector3(-9.51, 6529.67, 31.37),
        },
    },
    {
        id = 'hwy_east',
        label = 'Senora Freeway (East Coast)',
        description = 'Clear the eastern interstate from La Mesa past Tataviam, Grapeseed, and Braddock Pass.',
        maxSpeed = 75,
        points = {
            vector3(818.83, -1029.89, 26.17),
            vector3(1208.66, -1402.64, 35.22),
            vector3(1181.27, -329.57, 69.18),
            vector3(2581.56, 361.65, 108.46),
            vector3(2538.00, 2593.83, 37.94),
            vector3(2680.01, 3265.00, 55.24),
            vector3(1688.42, 4930.85, 42.08),
            vector3(1702.79, 6416.86, 33.64),
            vector3(179.94, 6602.60, 31.85),
        },
    },
    {
        id = 'county_68',
        label = 'Blaine County & Route 68',
        description = 'Plow Route 68 through Harmony, Grand Senora Desert, Sandy Shores, and Grapeseed.',
        maxSpeed = 65,
        points = {
            vector3(49.69, 2778.33, 57.88),
            vector3(264.15, 2607.05, 44.95),
            vector3(1039.34, 2671.78, 39.55),
            vector3(1207.56, 2660.20, 37.81),
            vector3(1785.58, 3330.47, 41.38),
            vector3(1960.47, 3753.59, 32.26),
            vector3(1394.23, 3605.06, 34.98),
            vector3(1649.70, 3789.60, 34.80),
            vector3(1688.42, 4930.85, 42.08),
        },
    },
    {
        id = 'lsia_airport',
        label = 'LSIA Airport Access Roads',
        description = 'Clear the airport entrance, Imperial Avenue, and the terminal ring road around LSIA.',
        maxSpeed = 55,
        points = {
            vector3(-1037.0, -2736.0, 20.0),
            vector3(-1336.0, -3044.0, 13.9),
            vector3(-1020.0, -2480.0, 13.9),
            vector3(-891.0, -2338.0, 13.9),
            vector3(-760.0, -2290.0, 13.0),
            vector3(-540.0, -2150.0, 6.0),
            vector3(-1100.0, -2200.0, 13.2),
        },
    },
    {
        id = 'paleto_town',
        label = 'Paleto Bay Town Streets',
        description = 'Plow Paleto Boulevard, Duluoz Avenue, and the surrounding residential streets.',
        maxSpeed = 45,
        points = {
            vector3(-276.0, 6226.0, 31.5),
            vector3(-134.0, 6358.0, 31.5),
            vector3(-92.0, 6419.0, 31.5),
            vector3(-17.0, 6500.0, 31.4),
            vector3(-379.0, 6040.0, 31.5),
            vector3(-448.0, 6008.0, 31.5),
            vector3(-247.0, 6322.0, 32.0),
        },
    },
    {
        id = 'mirror_park',
        label = 'Mirror Park & East Vinewood',
        description = 'Clear Mirror Park Boulevard, Eclipse Boulevard approaches, and the East Vinewood hill roads.',
        maxSpeed = 50,
        points = {
            vector3(1131.0, -647.0, 56.7),
            vector3(1099.0, -486.0, 65.5),
            vector3(1021.0, -2.0, 83.0),
            vector3(1226.0, -3.0, 87.0),
            vector3(1240.0, -400.0, 68.8),
            vector3(1135.0, -790.0, 57.4),
        },
    },
    {
        id = 'alamo_loop',
        label = 'Sandy Shores & Alamo Sea Loop',
        description = 'Plow Panorama Drive, the Alamo Sea shoreline roads, and the Sandy Shores approaches.',
        maxSpeed = 65,
        points = {
            vector3(1393.0, 3620.0, 34.9),
            vector3(1840.0, 3680.0, 34.0),
            vector3(1994.0, 3046.0, 47.0),
            vector3(1230.0, 2700.0, 37.9),
            vector3(1900.0, 3720.0, 32.5),
        },
    },
}

-- Business plow bookings: players request service at their location and on-duty operators accept it
Config.Booking = {
    enabled = true,
    requestCommand = 'plowrequest', -- Opens the request / manage menu for businesses
    jobsCommand = 'plowjobs',       -- Opens the booked jobs board for operators
    expireMinutes = 30,             -- Open requests expire (and are refunded) after this long
    maxActivePerPlayer = 2,         -- Open or in-progress requests one player can have
    price = { min = 100, max = 3000 },
    cellSize = 10.0,                -- Meters per coverage grid cell inside the lot
    minSpeed = 2.0,                 -- m/s the plow must be moving to count coverage
    lotSizes = {
        { id = 'small',  label = 'Small lot (30m radius)',   radius = 30.0,  coverage = 0.25 },
        { id = 'medium', label = 'Medium lot (60m radius)',  radius = 60.0,  coverage = 0.20 },
        { id = 'large',  label = 'Large lot (100m radius)',  radius = 100.0, coverage = 0.15 },
    },
}
