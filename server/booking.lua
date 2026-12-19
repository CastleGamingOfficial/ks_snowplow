if not Config.Booking.enabled then return end

local bookings = {}
local nextId = 1
local operatorBooking = {} -- [source] = booking id
local pendingRefunds = {}  -- [citizenid] = amount owed to offline requesters

local function notify(src, key, notifyType, ...)
    TriggerClientEvent('ox_lib:notify', src, {
        title = locale('brand_title'),
        description = locale(key, ...),
        type = notifyType or 'inform',
        duration = 5000,
    })
end

local function getLotSize(id)
    for i = 1, #Config.Booking.lotSizes do
        if Config.Booking.lotSizes[i].id == id then
            return Config.Booking.lotSizes[i]
        end
    end
end

local function cleanText(value, maxLen)
    if type(value) ~= 'string' then return '' end
    value = value:gsub('[%c<>]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    return value:sub(1, maxLen)
end

local function getRequiredCells(lot)
    local cell = Config.Booking.cellSize
    return math.max(3, math.floor((math.pi * lot.radius * lot.radius * lot.coverage) / (cell * cell)))
end

local function findOnlineByCitizenId(citizenid)
    local player = exports.qbx_core:GetPlayerByCitizenId(citizenid)
    return player
end

local function refund(booking, reason)
    local player = findOnlineByCitizenId(booking.citizenid)
    if player then
        player.Functions.AddMoney(svConfig.BookingAccount, booking.price, reason)
        notify(player.PlayerData.source, 'booking_refunded', 'inform', booking.label, booking.price)
    else
        pendingRefunds[booking.citizenid] = (pendingRefunds[booking.citizenid] or 0) + booking.price
    end
end

local function releaseOperator(booking, silent)
    local op = booking.operator
    if not op then return end
    operatorBooking[op] = nil
    booking.operator = nil
    booking.cells = {}
    booking.cleared = 0
    if not silent then
        TriggerClientEvent('ks_snowplow:booking:clear', op)
    end
end

local function countActive(citizenid)
    local count = 0
    for _, booking in pairs(bookings) do
        if booking.citizenid == citizenid then count = count + 1 end
    end
    return count
end

local function isOperatorOnline(src)
    if not src or GetPlayerName(src) == nil then return false end
    return true
end

local function serialize(booking, src)
    local ped = GetPlayerPed(src)
    local distance = 0
    if ped ~= 0 then
        distance = #(GetEntityCoords(ped) - booking.coords)
    end
    return {
        id = booking.id,
        label = booking.label,
        street = booking.street,
        notes = booking.notes,
        price = booking.price,
        lotLabel = booking.lot.label,
        required = booking.required,
        requester = booking.requesterName,
        direct = booking.targetCitizenId ~= nil,
        status = booking.operator and 'in_progress' or 'open',
        expiresIn = math.max(0, booking.expiresAt - os.time()),
        distance = distance,
        mine = booking.operator == src,
    }
end

lib.callback.register('ks_snowplow:booking:getOperators', function(source)
    local list = {}
    for _, player in pairs(exports.qbx_core:GetQBPlayers()) do
        local job = player.PlayerData.job
        if job and Config.Job.allowedJobs[job.name] and job.onduty and player.PlayerData.source ~= source then
            local info = player.PlayerData.charinfo or {}
            list[#list + 1] = {
                citizenid = player.PlayerData.citizenid,
                name = ('%s %s'):format(info.firstname or '', info.lastname or ''):gsub('%s+$', ''),
            }
        end
    end
    return list
end)

lib.callback.register('ks_snowplow:booking:create', function(source, data)
    local player = exports.qbx_core:GetPlayer(source)
    if not player or type(data) ~= 'table' then return { ok = false, reason = 'err_booking_invalid' } end

    local lot = getLotSize(data.lotId)
    local price = math.floor(tonumber(data.price) or 0)
    local label = cleanText(data.label, 40)
    if not lot or label == '' or price < Config.Booking.price.min or price > Config.Booking.price.max then
        return { ok = false, reason = 'err_booking_invalid' }
    end

    local citizenid = player.PlayerData.citizenid
    if countActive(citizenid) >= Config.Booking.maxActivePerPlayer then
        return { ok = false, reason = 'err_booking_limit' }
    end

    local targetCitizenId = nil
    if type(data.targetCitizenId) == 'string' and data.targetCitizenId ~= '' then
        local target = exports.qbx_core:GetPlayerByCitizenId(data.targetCitizenId)
        local ok = target and KSSnowplow.hasJob(target)
        if not ok or target.PlayerData.source == source then
            return { ok = false, reason = 'err_booking_operator' }
        end
        targetCitizenId = data.targetCitizenId
    end

    if not player.Functions.RemoveMoney(svConfig.BookingAccount, price, 'ks-snowplow-booking-escrow') then
        return { ok = false, reason = 'err_booking_funds', price = price }
    end

    local ped = GetPlayerPed(source)
    local info = player.PlayerData.charinfo or {}
    local id = nextId
    nextId = nextId + 1
    bookings[id] = {
        id = id,
        citizenid = citizenid,
        requesterSource = source,
        requesterName = ('%s %s'):format(info.firstname or '', info.lastname or ''):gsub('%s+$', ''),
        label = label,
        street = cleanText(data.street, 60),
        notes = cleanText(data.notes, 100),
        coords = GetEntityCoords(ped),
        lot = lot,
        required = getRequiredCells(lot),
        price = price,
        targetCitizenId = targetCitizenId,
        expiresAt = os.time() + (Config.Booking.expireMinutes * 60),
        cells = {},
        cleared = 0,
    }

    if targetCitizenId then
        local target = exports.qbx_core:GetPlayerByCitizenId(targetCitizenId)
        if target then
            notify(target.PlayerData.source, 'booking_direct_received', 'inform', label, price)
        end
    else
        for _, op in pairs(exports.qbx_core:GetQBPlayers()) do
            if KSSnowplow.hasJob(op) and op.PlayerData.source ~= source then
                notify(op.PlayerData.source, 'booking_new_available', 'inform', label, price)
            end
        end
    end

    return { ok = true, price = price }
end)

lib.callback.register('ks_snowplow:booking:listMine', function(source)
    local player = exports.qbx_core:GetPlayer(source)
    local list = {}
    if not player then return list end
    for _, booking in pairs(bookings) do
        if booking.citizenid == player.PlayerData.citizenid then
            list[#list + 1] = serialize(booking, source)
        end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return list
end)

lib.callback.register('ks_snowplow:booking:listOpen', function(source)
    local player = exports.qbx_core:GetPlayer(source)
    local list = {}
    if not player or not KSSnowplow.hasJob(player) then return list end
    local citizenid = player.PlayerData.citizenid
    for _, booking in pairs(bookings) do
        local visible = booking.citizenid ~= citizenid
            and (not booking.operator or booking.operator == source)
            and (not booking.targetCitizenId or booking.targetCitizenId == citizenid)
        if visible then
            list[#list + 1] = serialize(booking, source)
        end
    end
    table.sort(list, function(a, b) return a.distance < b.distance end)
    return list
end)

lib.callback.register('ks_snowplow:booking:cancel', function(source, id)
    local player = exports.qbx_core:GetPlayer(source)
    local booking = bookings[id]
    if not player or not booking or booking.citizenid ~= player.PlayerData.citizenid then
        return { ok = false }
    end
    if booking.operator then
        return { ok = false, reason = 'err_booking_in_progress' }
    end

    bookings[id] = nil
    refund(booking, 'ks-snowplow-booking-cancel')
    return { ok = true }
end)

lib.callback.register('ks_snowplow:booking:accept', function(source, id)
    local player = exports.qbx_core:GetPlayer(source)
    local ok, reason = KSSnowplow.hasJob(player)
    if not ok then return { ok = false, reason = reason } end

    if KSSnowplow.isOnShift(source) then
        return { ok = false, reason = 'err_already_active' }
    end
    if operatorBooking[source] then
        return { ok = false, reason = 'err_booking_has_active' }
    end

    local booking = bookings[id]
    local citizenid = player.PlayerData.citizenid
    if not booking or booking.operator or booking.citizenid == citizenid then
        return { ok = false, reason = 'err_booking_unavailable' }
    end
    if booking.targetCitizenId and booking.targetCitizenId ~= citizenid then
        return { ok = false, reason = 'err_booking_unavailable' }
    end

    booking.operator = source
    booking.cells = {}
    booking.cleared = 0
    operatorBooking[source] = id

    local requester = findOnlineByCitizenId(booking.citizenid)
    if requester then
        local info = player.PlayerData.charinfo or {}
        notify(requester.PlayerData.source, 'booking_accepted', 'success', booking.label,
            ('%s %s'):format(info.firstname or '', info.lastname or ''))
    end

    return {
        ok = true,
        booking = {
            id = booking.id,
            label = booking.label,
            coords = booking.coords,
            radius = booking.lot.radius,
            required = booking.required,
            price = booking.price,
        },
    }
end)

lib.callback.register('ks_snowplow:booking:abandon', function(source)
    local id = operatorBooking[source]
    local booking = id and bookings[id]
    if not booking then return { ok = false } end
    releaseOperator(booking, true)
    return { ok = true }
end)

lib.callback.register('ks_snowplow:booking:progress', function(source)
    local id = operatorBooking[source]
    local booking = id and bookings[id]
    local player = exports.qbx_core:GetPlayer(source)
    if not booking or not player then return { ok = false } end

    local ped = GetPlayerPed(source)
    if ped == 0 then return { ok = false } end

    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return { ok = false } end

    local model = GetEntityModel(veh)
    local allowed = false
    for i = 1, #Config.Vehicles do
        if Config.Vehicles[i].model ~= Config.Sidewalk.vehicleModel and joaat(Config.Vehicles[i].model) == model then
            allowed = true
            break
        end
    end
    if not allowed then return { ok = false, reason = 'err_booking_vehicle' } end

    local coords = GetEntityCoords(ped)
    if #(coords - booking.coords) > booking.lot.radius then return { ok = false } end
    if #(GetEntityVelocity(veh)) < Config.Booking.minSpeed then return { ok = false } end

    local cell = Config.Booking.cellSize
    local key = ('%d:%d'):format(math.floor(coords.x / cell), math.floor(coords.y / cell))
    if not booking.cells[key] then
        booking.cells[key] = true
        booking.cleared = booking.cleared + 1
    end

    if booking.cleared < booking.required then
        return { ok = true, cleared = booking.cleared, required = booking.required }
    end

    bookings[id] = nil
    operatorBooking[source] = nil
    player.Functions.AddMoney(svConfig.Account, booking.price, 'ks-snowplow-booking-payout')

    local requester = findOnlineByCitizenId(booking.citizenid)
    if requester then
        notify(requester.PlayerData.source, 'booking_completed_requester', 'success', booking.label)
    end

    return { ok = true, completed = true, cleared = booking.cleared, required = booking.required, paid = booking.price }
end)

CreateThread(function()
    while true do
        Wait(30000)
        local now = os.time()
        for id, booking in pairs(bookings) do
            if booking.operator and not isOperatorOnline(booking.operator) then
                releaseOperator(booking, true)
            end

            if not booking.operator and booking.expiresAt <= now then
                bookings[id] = nil
                refund(booking, 'ks-snowplow-booking-expired')
            end
        end
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local id = operatorBooking[src]
    if id and bookings[id] then
        releaseOperator(bookings[id], true)
    end
    operatorBooking[src] = nil
end)

-- Pay out refunds that were owed to requesters who were offline when their request expired
AddEventHandler('QBCore:Server:PlayerLoaded', function(player)
    local data = player and player.PlayerData
    local owed = data and pendingRefunds[data.citizenid]
    if not owed then return end
    pendingRefunds[data.citizenid] = nil
    player.Functions.AddMoney(svConfig.BookingAccount, owed, 'ks-snowplow-booking-refund')
    notify(data.source, 'booking_refunded', 'inform', '-', owed)
end)
