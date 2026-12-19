if not Config.Booking.enabled then return end

local activeBooking = nil
local bookingBlip = nil
local radiusBlip = nil

local function notify(msg, msgType)
    lib.notify({
        title = locale('brand_title'),
        description = msg,
        type = msgType or 'inform',
        duration = 4500,
    })
end

local function clearActiveBooking()
    activeBooking = nil
    if bookingBlip then RemoveBlip(bookingBlip) bookingBlip = nil end
    if radiusBlip then RemoveBlip(radiusBlip) radiusBlip = nil end
end

local function drawBookingText(text)
    SetTextFont(4)
    SetTextScale(0.0, 0.45)
    SetTextColour(255, 255, 255, 230)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(0.5, 0.92)
end

local function startBookingLoops()
    CreateThread(function()
        while activeBooking do
            Wait(1000)
            local booking = activeBooking
            if not booking then break end

            local ped = cache.ped
            if IsPedInAnyVehicle(ped, false)
                and #(GetEntityCoords(ped) - booking.coords) <= booking.radius then
                local res = lib.callback.await('ks_snowplow:booking:progress', false)
                if res and res.ok then
                    booking.cleared = res.cleared
                    if res.completed then
                        notify(locale('booking_job_complete', booking.label, res.paid), 'success')
                        clearActiveBooking()
                        return
                    end
                elseif res and res.reason then
                    notify(locale(res.reason), 'error')
                end
            end
        end
    end)

    CreateThread(function()
        while activeBooking do
            local booking = activeBooking
            local coords = GetEntityCoords(cache.ped)
            local distance = #(coords - booking.coords)
            if distance < booking.radius + 150.0 then
                DrawMarker(1, booking.coords.x, booking.coords.y, booking.coords.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0,
                    booking.radius * 2.0, booking.radius * 2.0, 2.0, 80, 160, 255, 60, false, false, 2, false, nil, nil, false)
            end
            if distance <= booking.radius then
                drawBookingText(locale('hud_booking', booking.label, booking.cleared, booking.required))
                Wait(0)
            else
                Wait(distance < booking.radius + 150.0 and 0 or 500)
            end
        end
    end)
end

local function setActiveBooking(data)
    clearActiveBooking()
    activeBooking = {
        id = data.id,
        label = data.label,
        coords = vector3(data.coords.x, data.coords.y, data.coords.z),
        radius = data.radius,
        required = data.required,
        cleared = 0,
    }

    bookingBlip = AddBlipForCoord(activeBooking.coords.x, activeBooking.coords.y, activeBooking.coords.z)
    SetBlipSprite(bookingBlip, 1)
    SetBlipColour(bookingBlip, 38)
    SetBlipScale(bookingBlip, 0.9)
    SetBlipRoute(bookingBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(locale('blip_booking'))
    EndTextCommandSetBlipName(bookingBlip)

    radiusBlip = AddBlipForRadius(activeBooking.coords.x, activeBooking.coords.y, activeBooking.coords.z, activeBooking.radius)
    SetBlipColour(radiusBlip, 38)
    SetBlipAlpha(radiusBlip, 90)

    startBookingLoops()
end

local function getStreet()
    local coords = GetEntityCoords(cache.ped)
    local streetHash = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    return GetStreetNameFromHashKey(streetHash) or ''
end

local function openRequestDialog()
    local operators = lib.callback.await('ks_snowplow:booking:getOperators', false) or {}

    local operatorOptions = { { value = '', label = locale('booking_any_operator') } }
    for i = 1, #operators do
        operatorOptions[#operatorOptions + 1] = { value = operators[i].citizenid, label = operators[i].name }
    end

    local lotOptions = {}
    for i = 1, #Config.Booking.lotSizes do
        local lot = Config.Booking.lotSizes[i]
        lotOptions[#lotOptions + 1] = { value = lot.id, label = lot.label }
    end

    local input = lib.inputDialog(locale('booking_request_title'), {
        { type = 'input', label = locale('booking_field_name'), required = true, max = 40 },
        { type = 'select', label = locale('booking_field_lot'), options = lotOptions, default = lotOptions[1].value, required = true },
        { type = 'number', label = locale('booking_field_price'), min = Config.Booking.price.min, max = Config.Booking.price.max, default = Config.Booking.price.min, required = true },
        { type = 'select', label = locale('booking_field_operator'), options = operatorOptions, default = '' },
        { type = 'input', label = locale('booking_field_notes'), max = 100 },
    })
    if not input then return end

    local res = lib.callback.await('ks_snowplow:booking:create', false, {
        label = input[1],
        lotId = input[2],
        price = input[3],
        targetCitizenId = input[4],
        notes = input[5],
        street = getStreet(),
    })

    if res and res.ok then
        notify(locale('booking_created', res.price), 'success')
    elseif res and res.reason == 'err_booking_funds' then
        notify(locale('err_booking_funds', res.price or 0), 'error')
    else
        notify(locale(res and res.reason or 'err_booking_invalid'), 'error')
    end
end

local function openMyRequests()
    local list = lib.callback.await('ks_snowplow:booking:listMine', false) or {}
    local options = {}

    if #list == 0 then
        options[1] = { title = locale('booking_none_mine'), disabled = true, icon = 'inbox' }
    end

    for i = 1, #list do
        local b = list[i]
        options[#options + 1] = {
            title = ('%s — $%s'):format(b.label, b.price),
            description = locale(b.status == 'in_progress' and 'booking_status_in_progress' or 'booking_status_open',
                b.lotLabel, math.ceil(b.expiresIn / 60)),
            icon = b.status == 'in_progress' and 'truck-plow' or 'clock',
            disabled = b.status == 'in_progress',
            onSelect = function()
                local confirm = lib.alertDialog({
                    header = locale('booking_cancel_title'),
                    content = locale('booking_cancel_confirm', b.label, b.price),
                    centered = true,
                    cancel = true,
                })
                if confirm ~= 'confirm' then return end
                local res = lib.callback.await('ks_snowplow:booking:cancel', false, b.id)
                if res and res.ok then
                    notify(locale('booking_cancelled', b.price), 'success')
                else
                    notify(locale(res and res.reason or 'err_booking_unavailable'), 'error')
                end
            end,
        }
    end

    lib.registerContext({
        id = 'ks_snowplow_my_requests',
        title = locale('booking_my_requests'),
        menu = 'ks_snowplow_request_menu',
        options = options,
    })
    lib.showContext('ks_snowplow_my_requests')
end

local function openRequestMenu()
    lib.registerContext({
        id = 'ks_snowplow_request_menu',
        title = locale('booking_menu_title'),
        options = {
            {
                title = locale('booking_request_title'),
                description = locale('booking_request_desc'),
                icon = 'snowflake',
                onSelect = openRequestDialog,
            },
            {
                title = locale('booking_my_requests'),
                description = locale('booking_my_requests_desc'),
                icon = 'list',
                onSelect = openMyRequests,
            },
        },
    })
    lib.showContext('ks_snowplow_request_menu')
end

function OpenPlowJobsMenu()
    if activeBooking then
        lib.registerContext({
            id = 'ks_snowplow_jobs_menu',
            title = locale('booking_jobs_title'),
            options = {
                {
                    title = locale('booking_abandon_title', activeBooking.label),
                    description = locale('booking_abandon_desc'),
                    icon = 'ban',
                    onSelect = function()
                        lib.callback.await('ks_snowplow:booking:abandon', false)
                        clearActiveBooking()
                        notify(locale('booking_abandoned'), 'inform')
                    end,
                },
            },
        })
        lib.showContext('ks_snowplow_jobs_menu')
        return
    end

    local list = lib.callback.await('ks_snowplow:booking:listOpen', false) or {}
    local options = {}

    if #list == 0 then
        options[1] = { title = locale('booking_none_open'), disabled = true, icon = 'inbox' }
    end

    for i = 1, #list do
        local b = list[i]
        options[#options + 1] = {
            title = ('%s — $%s%s'):format(b.label, b.price, b.direct and (' ' .. locale('booking_direct_tag')) or ''),
            description = locale('booking_job_desc', b.street ~= '' and b.street or '-', b.lotLabel,
                math.floor(b.distance), b.notes ~= '' and b.notes or '-'),
            icon = 'truck-plow',
            onSelect = function()
                local res = lib.callback.await('ks_snowplow:booking:accept', false, b.id)
                if res and res.ok then
                    setActiveBooking(res.booking)
                    notify(locale('booking_accepted_operator', res.booking.label), 'success')
                else
                    notify(locale(res and res.reason or 'err_booking_unavailable'), 'error')
                end
            end,
        }
    end

    lib.registerContext({
        id = 'ks_snowplow_jobs_menu',
        title = locale('booking_jobs_title'),
        options = options,
    })
    lib.showContext('ks_snowplow_jobs_menu')
end

RegisterCommand(Config.Booking.requestCommand, openRequestMenu, false)

RegisterCommand(Config.Booking.jobsCommand, function()
    if not QBX or not QBX.PlayerData or table.type(QBX.PlayerData) == 'empty' then return end
    local job = QBX.PlayerData.job
    if Config.Job.requireJob and (not job or not Config.Job.allowedJobs[job.name]) then
        notify(locale('err_job_required'), 'error')
        return
    end
    if Config.Job.requireDuty and job and not job.onduty then
        notify(locale('err_duty_required'), 'error')
        return
    end
    OpenPlowJobsMenu()
end, false)

RegisterNetEvent('ks_snowplow:booking:clear', function()
    if activeBooking then
        clearActiveBooking()
        notify(locale('booking_unassigned'), 'inform')
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    clearActiveBooking()
end)
