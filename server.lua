local model = joaat(Config.Model)
local lastUse = {}

local function allowedUrl(url)
    if type(url) ~= 'string' or #url > 200 then return false end
    local host = url:match('^https://([%w%.%-]+)/[%w%?%=%&%-_%./]+$')
    if not host then return false end
    host = host:lower()
    for _, h in ipairs(Config.AllowedHosts) do
        if host == h or host:sub(-(#h + 1)) == '.' .. h then return true end
    end
    return false
end

local nextUse = {}                     -- [vehicle .. effect] = time it can be used again

-- smoke and crackers: tell every player near the truck to show it
local function effect(src, veh, netId, kind)
    local wait = kind == 'smoke' and 5 or kind == 'crackers' and Config.CrackerWait
    if not wait then return end
    local key, now = veh .. kind, GetGameTimer()
    if nextUse[key] and now < nextUse[key] then
        return TriggerClientEvent('ox_lib:notify', src, { type = 'inform', description = ('Ready again in %d seconds.'):format(math.ceil((nextUse[key] - now) / 1000)) })
    end
    nextUse[key] = now + wait * 1000
    local pos, seed = GetEntityCoords(veh), math.random(1, 2147483646)
    local mode = (Entity(veh).state.party or {}).mode or 'christmas'
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        local ped = GetPlayerPed(id)
        if ped ~= 0 and #(GetEntityCoords(ped) - pos) < 300.0 then
            if kind == 'smoke' then TriggerClientEvent('partytruck:smoke', id, netId)
            else TriggerClientEvent('partytruck:crackers', id, pos, seed, mode) end
        end
    end
end

-- Clients only ask; the server checks who, which vehicle and what before anyone else sees it
RegisterNetEvent('partytruck:set', function(netId, change)
    local src = source
    if type(netId) ~= 'number' or type(change) ~= 'table' then return end
    local now = GetGameTimer()
    if lastUse[src] and now - lastUse[src] < 400 then return end
    lastUse[src] = now

    local veh = NetworkGetEntityFromNetworkId(netId)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityModel(veh) ~= model then return end
    local ped = GetPlayerPed(src)
    if ped == 0 or #(GetEntityCoords(ped) - GetEntityCoords(veh)) > 6.0 then return end

    if change.fx ~= nil then return effect(src, veh, netId, change.fx) end

    local old = Entity(veh).state.party or {}
    local new = {
        on = old.on or false, mode = old.mode or 'christmas', bpm = old.bpm or Config.Bpm,
        url = old.url, volume = old.volume or 0.4, start = old.start,
    }
    if type(change.on) == 'boolean' then
        new.on = change.on
        if not new.on then new.url, new.start = nil, nil end
    end
    if type(change.mode) == 'string' and Config.Modes[change.mode] then new.mode = change.mode end
    local bpm = tonumber(change.bpm)
    if bpm and bpm == bpm then new.bpm = math.floor(math.max(40, math.min(150, bpm))) end
    local vol = tonumber(change.volume)
    if vol and vol == vol then new.volume = math.max(0.0, math.min(1.0, vol)) end
    if change.stop == true then new.url, new.start = nil, nil end
    if change.url ~= nil then
        if not allowedUrl(change.url) then
            return TriggerClientEvent('ox_lib:notify', src, { type = 'error', description = 'Only YouTube links can be played.' })
        end
        new.url, new.start, new.on = change.url, os.time(), true
    end
    Entity(veh).state:set('party', new, true)
end)

AddEventHandler('entityRemoved', function(ent)
    nextUse[ent .. 'smoke'], nextUse[ent .. 'crackers'] = nil, nil
end)
AddEventHandler('playerDropped', function() lastUse[source] = nil end)

-- /partytruck : admins get a truck next to them with the show running ("true" = needs the command permission)
RegisterCommand(Config.SpawnCommand, function(src)
    if src == 0 then return print('Use this command in game.') end
    local ped = GetPlayerPed(src)
    if ped == 0 then return end
    local pos, heading = GetEntityCoords(ped), GetEntityHeading(ped)
    local veh = CreateVehicleServerSetter(model, 'automobile', pos.x, pos.y, pos.z + 0.5, heading)
    local tries = 0
    while not DoesEntityExist(veh) and tries < 50 do Wait(50); tries = tries + 1 end
    if not DoesEntityExist(veh) then return print('[partytruck] could not create the truck') end
    SetVehicleNumberPlateText(veh, 'HO HO HO')
    Entity(veh).state:set('party', { on = true, mode = 'christmas', bpm = Config.Bpm, volume = 0.4 }, true)
    Wait(200)
    TaskWarpPedIntoVehicle(ped, veh, -1)
    TriggerClientEvent('partytruck:fresh', src, NetworkGetNetworkIdFromEntity(veh))
end, true)
