local cfg = svConfig.VersionCheck or {}
if cfg.enabled == false then return end

local resource = GetCurrentResourceName()
local current = GetResourceMetadata(resource, 'version', 0) or '0.0.0'
local url = ('https://api.github.com/repos/%s/releases/latest'):format(cfg.repo or '')
local releasesUrl = ('https://github.com/%s/releases/latest'):format(cfg.repo or '')

local function parse(version)
    local stripped = (tostring(version):gsub('^[vV]', ''))
    local parts = {}
    for number in stripped:gmatch('%d+') do
        parts[#parts + 1] = tonumber(number)
    end
    return parts
end

local function compare(a, b)
    local pa, pb = parse(a), parse(b)
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x < y then return -1 end
        if x > y then return 1 end
    end
    return 0
end

local function log(color, message)
    print(('%s[%s]^7 %s'):format(color, resource, message))
end

local function check(onlyIfOutdated)
    PerformHttpRequest(url, function(status, body)
        local data = status == 200 and body and json.decode(body) or nil
        local latest = data and data.tag_name
        if not latest then
            if not onlyIfOutdated then
                log('^3', ('Version %s | Could not check for updates (HTTP %s)'):format(current, tostring(status)))
            end
            return
        end

        local result = compare(current, latest)
        if result < 0 then
            log('^1', ('Version %s | UPDATE AVAILABLE: %s - download it at %s'):format(current, latest, releasesUrl))
        elseif not onlyIfOutdated and result == 0 then
            log('^2', ('Version %s | Up to date'):format(current))
        elseif not onlyIfOutdated then
            log('^5', ('Version %s | Newer than the latest public release (%s)'):format(current, latest))
        end
    end, 'GET', '', { ['User-Agent'] = resource, ['Accept'] = 'application/vnd.github+json' })
end

CreateThread(function()
    Wait(5000)
    log('^5', ('Starting version %s'):format(current))
    check(false)

    local interval = (tonumber(cfg.intervalHours) or 6) * 3600000
    while true do
        Wait(interval)
        check(true)
    end
end)

RegisterCommand(resource .. '_version', function(source)
    if source ~= 0 then return end
    check(false)
end, true)
