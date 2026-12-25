AddTextEntry('partytruck', 'Christmas Party Truck')

local model  = joaat(Config.Model)
local active = {}                      -- [vehicle] = running party
local SET_TRIM, SET_DASH = 0xF40DD601A65F7F19, 0x6089CDF6A57F326C   -- the two LED colour channels

local function setLeds(veh, a, b)
    Citizen.InvokeNative(SET_DASH, veh, a)
    Citizen.InvokeNative(SET_TRIM, veh, b)
end

-- ------------------------------------------------------------------ music
local function stopMusic(p)
    if p.sound and exports.xsound:soundExists(p.sound) then exports.xsound:Destroy(p.sound) end
    p.sound, p.url, p.start = nil, nil, nil
end

local function updateMusic(veh, p, s, dist)
    local want = s.url and dist < Config.MusicRange + 15
    if p.sound and (not want or p.url ~= s.url or p.start ~= s.start) then stopMusic(p) end
    if not want then return end
    local pos = GetOffsetFromEntityInWorldCoords(veh, 0.0, -1.1, 0.8)
    if not p.sound then
        local id = 'partytruck_' .. p.net
        p.sound, p.url, p.start, p.volume = id, s.url, s.start, s.volume
        exports.xsound:PlayUrlPos(id, s.url, s.volume, pos, true, {
            onPlayStart = function()          -- join the song where everyone else is
                local t = GetCloudTimeAsInt() - (s.start or 0)
                if not p.synced and t > 4 and t < 7200 then exports.xsound:setTimeStamp(id, t) end
                p.synced = true
            end,
        })
        exports.xsound:Distance(id, Config.MusicRange)
        p.synced = false
    elseif exports.xsound:soundExists(p.sound) then
        exports.xsound:Position(p.sound, pos)
        if p.volume ~= s.volume then p.volume = s.volume; exports.xsound:setVolumeMax(p.sound, s.volume) end
    end
end

-- ------------------------------------------------------------------ start / stop
local function startParty(veh)
    local p = { net = VehToNet(veh), neon = {}, flakes = {}, beat = -1 }
    for i = 0, 3 do p.neon[i] = IsVehicleNeonLightEnabled(veh, i) end
    p.neonColor = { GetVehicleNeonLightsColour(veh) }
    for i = 1, Config.SnowFlakes do
        p.flakes[i] = { math.random() * 5.0 - 2.5, math.random() * 7.5 - 3.8, math.random(), 0.25 + math.random() * 0.3 }
    end
    active[veh] = p
    return p
end

local function stopParty(veh, p)
    stopMusic(p)
    active[veh] = nil
    if not DoesEntityExist(veh) then return end
    setLeds(veh, 0, 0)
    for i = 0, 3 do SetVehicleNeonLightEnabled(veh, i, p.neon[i]) end
    SetVehicleNeonLightsColour(veh, p.neonColor[1], p.neonColor[2], p.neonColor[3])
end

-- find party trucks nearby
CreateThread(function()
    while true do
        local me = GetEntityCoords(PlayerPedId())
        for veh, p in pairs(active) do
            local s = DoesEntityExist(veh) and Entity(veh).state.party
            if not s or not s.on or #(me - GetEntityCoords(veh)) > Config.LightRange then stopParty(veh, p) end
        end
        for _, veh in ipairs(GetGamePool('CVehicle')) do
            if GetEntityModel(veh) == model and NetworkGetEntityIsNetworked(veh) then
                local s, dist = Entity(veh).state.party, #(me - GetEntityCoords(veh))
                if s and s.on and dist <= Config.LightRange then
                    local p = active[veh] or startParty(veh)
                    p.state = s
                    updateMusic(veh, p, s, dist)
                end
            end
        end
        Wait(next(active) and 400 or 1500)
    end
end)

-- ------------------------------------------------------------------ light show
-- lamp positions on the truss, matching the model: x, y, z, colour channel
local LAMPS = {
    { -0.74, -0.93, 1.74, 2 }, { 0.74, -0.93, 1.74, 1 },
    { -0.84, -1.75, 1.74, 1 }, { 0.84, -1.75, 1.74, 2 },
    { -0.74, -2.58, 1.74, 2 }, { 0.74, -2.58, 1.74, 1 },
}
local BALL = vector3(0.0, -1.62, 1.68)
local GROUND = -0.62

-- Light beam that fades to nothing: several triangles of different length share one tip, so
-- the light is strongest at the lamp and never ends in a hard edge. It always faces the camera.
local STEPS = 8
local function drawBeam(from, to, c, radius, alpha)
    local d, v = to - from, GetFinalRenderedCamCoord() - from
    local side = vector3(d.y * v.z - d.z * v.y, d.z * v.x - d.x * v.z, d.x * v.y - d.y * v.x)
    if #side < 0.001 then return end
    side = side / #side * radius
    local a = math.max(1, math.floor(alpha / STEPS + 0.5))
    for i = 1, STEPS do
        local k = i / STEPS
        local p, q = from + (d + side) * k, from + (d - side) * k
        DrawPoly(from.x, from.y, from.z, p.x, p.y, p.z, q.x, q.y, q.z, c[2], c[3], c[4], a)
        DrawPoly(from.x, from.y, from.z, q.x, q.y, q.z, p.x, p.y, p.z, c[2], c[3], c[4], a)
    end
end

-- lights placed around the body, in the cab and in the bed
local WASH = {
    vector3(1.4, 1.6, 0.4), vector3(-1.4, 1.6, 0.4), vector3(1.4, -0.3, 0.5), vector3(-1.4, -0.3, 0.5),
    vector3(1.4, -2.2, 0.5), vector3(-1.4, -2.2, 0.5), vector3(0.0, 3.1, 0.4), vector3(0.0, -3.3, 0.6),
    vector3(0.0, 0.1, 0.8), vector3(0.0, -1.7, 0.9), vector3(0.0, 2.0, 1.1), vector3(0.0, -0.3, 1.7),
}

local SKY = { vector3(-0.85, -0.93, 1.98), vector3(0.85, -0.93, 1.98), vector3(-0.85, -2.58, 1.98), vector3(0.85, -2.58, 1.98) }

-- Mirror ball: glowing tiles drawn just outside the model's own ball, turning all the time
local RINGS, TILES, RADIUS = 8, 14, 0.152
local function drawBall(veh, t, cols, dist)
    local spin   = (t % 3600000) / 1000 * Config.BallSpeed
    local centre = GetOffsetFromEntityInWorldCoords(veh, BALL.x, BALL.y, BALL.z)
    local right, fwd, up = GetOffsetFromEntityInWorldCoords(veh, BALL.x + 1.0, BALL.y, BALL.z) - centre,
        GetOffsetFromEntityInWorldCoords(veh, BALL.x, BALL.y + 1.0, BALL.z) - centre,
        GetOffsetFromEntityInWorldCoords(veh, BALL.x, BALL.y, BALL.z + 1.0) - centre
    local cam = GetFinalRenderedCamCoord() - centre
    local function point(ring, tile)
        local v, h = ring / RINGS * 3.14159, tile / TILES * 6.28318 + spin
        return right * (math.sin(v) * math.cos(h)) + fwd * (math.sin(v) * math.sin(h)) + up * math.cos(v)
    end

    if dist < 40.0 then
        for ring = 0, RINGS - 1 do
            for tile = 0, TILES - 1 do
                local mid = point(ring + 0.5, tile + 0.5)
                if mid.x * cam.x + mid.y * cam.y + mid.z * cam.z > RADIUS then      -- only tiles facing the camera
                    local p1, p2 = centre + point(ring, tile) * RADIUS, centre + point(ring, tile + 1) * RADIUS
                    local p3, p4 = centre + point(ring + 1, tile + 1) * RADIUS, centre + point(ring + 1, tile) * RADIUS
                    local pick, cr, cg, cb = (tile + 2 * ring) % 3, 255, 255, 255
                    if pick > 0 then local c = cols[(tile + ring) % #cols + 1]; cr, cg, cb = c[2], c[3], c[4] end
                    DrawPoly(p1.x, p1.y, p1.z, p2.x, p2.y, p2.z, p3.x, p3.y, p3.z, cr, cg, cb, 235)
                    DrawPoly(p1.x, p1.y, p1.z, p3.x, p3.y, p3.z, p4.x, p4.y, p4.z, cr, cg, cb, 235)
                    DrawPoly(p3.x, p3.y, p3.z, p2.x, p2.y, p2.z, p1.x, p1.y, p1.z, cr, cg, cb, 235)
                    DrawPoly(p4.x, p4.y, p4.z, p3.x, p3.y, p3.z, p1.x, p1.y, p1.z, cr, cg, cb, 235)
                end
            end
        end
    end

    local glow = cols[math.floor(t / 600) % #cols + 1]
    DrawLightWithRange(centre.x, centre.y, centre.z - 0.2, glow[2], glow[3], glow[4], 6.0, Config.BallGlow)

    for i = 1, Config.BallSpots do                          -- rays turning with the ball
        local w, c = spin + i * 6.28318 / Config.BallSpots, cols[(i // 2) % #cols + 1]
        local dir = right * math.cos(w) + fwd * math.sin(w)
        if i % 2 == 0 then
            local far = 3.0 + (i % 4) * 0.5
            local g = GetOffsetFromEntityInWorldCoords(veh, BALL.x + math.cos(w) * far, BALL.y + math.sin(w) * far, GROUND + 0.12)
            DrawLightWithRange(g.x, g.y, g.z, c[2], c[3], c[4], 0.9, 4.0)
            if Config.Beams then drawBeam(centre, centre + (g - centre) * 1.05, c, 0.16, Config.BeamAlpha * 3) end
        elseif Config.Beams then
            drawBeam(centre, centre + (dir * 0.95 + up * 0.31) * 8.0, c, 0.24, Config.BeamAlpha * 3)
        end
    end
end

local function drawParty(veh, p, dist)
    local s    = p.state
    local cols = (Config.Modes[s.mode] or Config.Modes.christmas).colors
    local t    = GetNetworkTime()                          -- same clock for every player
    local beat = math.floor(t / (60000 / s.bpm))
    local a, b = cols[beat % #cols + 1], cols[(beat + 1) % #cols + 1]

    if beat ~= p.beat then
        p.beat = beat
        setLeds(veh, a[1], b[1])
        for i = 0, 3 do SetVehicleNeonLightEnabled(veh, i, true) end
        SetVehicleNeonLightsColour(veh, a[2], a[3], a[4])
    end

    local tree = GetOffsetFromEntityInWorldCoords(veh, 0.42, -2.2, 1.2)
    local nose = GetOffsetFromEntityInWorldCoords(veh, 0.0, 2.75, 0.25)
    DrawLightWithRange(tree.x, tree.y, tree.z, b[2], b[3], b[4], 4.0, 1.5)
    DrawLightWithRange(nose.x, nose.y, nose.z, 255, 20, 10, 1.6, 1.2)       -- Rudolph

    for i, o in ipairs(LAMPS) do                            -- six sweeping disco lamps
        local c, w = o[4] == 1 and a or b, t / 1000 * 0.9 + i * 1.05
        local out  = o[1] < 0 and -1 or 1
        local from = GetOffsetFromEntityInWorldCoords(veh, o[1], o[2], o[3])
        local to   = GetOffsetFromEntityInWorldCoords(veh, o[1] + out * (2.4 + math.sin(w)), o[2] + math.cos(w) * 1.8, GROUND)
        local d    = to - from
        d = d / #d
        DrawSpotLight(from.x, from.y, from.z, d.x, d.y, d.z, c[2], c[3], c[4], 14.0, 8.0, 0.0, 14.0, 18.0)
        if Config.Beams and dist < 60.0 then drawBeam(from, from + (to - from) * 1.08, c, 0.70, Config.BeamAlpha * 3) end
    end

    if dist < 60.0 then drawBall(veh, t, cols, dist) end

    if Config.Beams then                                    -- four search beams sweeping the sky
        for i, o in ipairs(SKY) do
            local w = t / 1000 * 0.6 + i * 1.57
            local from = GetOffsetFromEntityInWorldCoords(veh, o.x, o.y, o.z)
            local to   = GetOffsetFromEntityInWorldCoords(veh, o.x * 3.5 + math.sin(w) * 4.0, o.y + (o.y + 1.75) * 3.0 + math.cos(w) * 4.0, 13.0)
            drawBeam(from, to, i % 2 == 0 and a or b, 0.9, Config.BeamAlpha * 3)
        end
    end

    if dist < 45.0 then                                     -- coloured glow over the whole truck
        for i, o in ipairs(WASH) do
            local c = cols[(beat + i) % #cols + 1]
            local g = GetOffsetFromEntityInWorldCoords(veh, o.x, o.y, o.z)
            DrawLightWithRange(g.x, g.y, g.z, c[2], c[3], c[4], 2.6, Config.TruckGlow)
        end
    end

    if Config.Snow and dist < 35.0 then
        for _, f in ipairs(p.flakes) do
            local h = (f[3] - t / 1000 * f[4] / 3.2) % 1.0
            local q = GetOffsetFromEntityInWorldCoords(veh, f[1] + math.sin(t / 900 + f[2]) * 0.15, f[2], h * 3.2 - 0.6)
            DrawMarker(28, q.x, q.y, q.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.018, 0.018, 0.018, 255, 255, 255, 210, false, false, 2, false, nil, nil, false)
        end
    end
end

CreateThread(function()
    while true do
        local busy = false
        local me = GetEntityCoords(PlayerPedId())
        for veh, p in pairs(active) do
            if p.state and DoesEntityExist(veh) then busy = true; drawParty(veh, p, #(me - GetEntityCoords(veh))) end
        end
        Wait(busy and 0 or 500)
    end
end)

-- lights come on by themselves the first time somebody drives the truck
CreateThread(function()
    local last
    while Config.AutoStart do
        local veh = GetVehiclePedIsIn(PlayerPedId(), false)
        if veh ~= 0 and veh ~= last and GetEntityModel(veh) == model and NetworkGetEntityIsNetworked(veh) and not Entity(veh).state.party then
            TriggerServerEvent('partytruck:set', VehToNet(veh), { on = true })
        end
        last = veh
        Wait(1000)
    end
end)

-- ------------------------------------------------------------------ smoke and crackers
local smoking = {}                     -- [vehicle] = running smoke effects

local function sound(name, pos, range)
    local d = #(GetEntityCoords(PlayerPedId()) - pos)
    if d < range then SendNUIMessage({ sound = name, volume = (1.0 - d / range) ^ 2 * Config.EffectVolume }) end
end

local function loadEffect(asset)
    RequestNamedPtfxAsset(asset)
    local tries = 0
    while not HasNamedPtfxAssetLoaded(asset) and tries < 100 do Wait(20); tries = tries + 1 end
    return HasNamedPtfxAssetLoaded(asset)
end

local function stopSmoke(veh)
    for _, fx in ipairs(smoking[veh] or {}) do StopParticleFxLooped(fx, false) end
    smoking[veh] = nil
end

-- where the smoke comes out: both sides, back and front (x, y, z)
local NOZZLES = {
    vector3(-1.1, -2.3, 0.0), vector3(1.1, -2.3, 0.0), vector3(-1.1, -0.9, 0.0), vector3(1.1, -0.9, 0.0),
    vector3(-0.6, -3.0, 0.0), vector3(0.6, -3.0, 0.0), vector3(-0.7, 2.8, 0.0), vector3(0.7, 2.8, 0.0),
}

RegisterNetEvent('partytruck:smoke', function(net)
    if not NetworkDoesNetworkIdExist(net) then return end
    local veh = NetToVeh(net)
    if veh == 0 or not DoesEntityExist(veh) then return end
    local trail, cloud = loadEffect('scr_ar_planes'), loadEffect('core')
    if not trail and not cloud then return print('[partytruck] the smoke effects did not load') end
    stopSmoke(veh)
    local list = {}
    smoking[veh] = list
    if trail then                                           -- coloured streams fixed to the truck
        for _, n in ipairs(NOZZLES) do
            UseParticleFxAsset('scr_ar_planes')
            local fx = StartParticleFxLoopedOnEntity('scr_ar_trail_smoke', veh, n.x, n.y, n.z, 0.0, 0.0, 0.0, math.min(0.9, Config.SmokeSize), false, false, false)
            if fx ~= 0 then list[#list + 1] = fx end
        end
        if #list == 0 then print('[partytruck] the smoke streams did not start') end
    end
    sound('smoke', GetEntityCoords(veh), 40.0)

    local stop, step = GetGameTimer() + Config.SmokeSeconds * 1000, 0
    while smoking[veh] == list and GetGameTimer() < stop and DoesEntityExist(veh) do
        local s = Entity(veh).state.party
        local cols = (Config.Modes[s and s.mode or ''] or Config.Modes.christmas).colors
        for i, fx in ipairs(list) do
            local c = cols[(step // 2 + i) % #cols + 1]
            SetParticleFxLoopedColour(fx, c[2] / 255, c[3] / 255, c[4] / 255, false)
        end
        if cloud then                                       -- thick clouds on the ground, also when parked
            for k = 0, 1 do
                local n = NOZZLES[(step * 2 + k) % #NOZZLES + 1]
                local c, p = cols[(step + k) % #cols + 1], GetOffsetFromEntityInWorldCoords(veh, n.x * 1.3, n.y, -0.4)
                UseParticleFxAsset('core')
                SetParticleFxNonLoopedColour(c[2] / 255, c[3] / 255, c[4] / 255)
                StartParticleFxNonLoopedAtCoord('exp_grd_bzgas_smoke', p.x, p.y, p.z, 0.0, 0.0, 0.0, Config.CloudSize, false, false, false)
            end
        end
        step = step + 1
        Wait(500)
    end
    if smoking[veh] == list then stopSmoke(veh) end
end)

-- one cracker: climbs with a glowing tail, then blasts
local function cracker(from, to, c)
    sound('launch', from, 120.0)
    local start, time = GetGameTimer(), 1300
    while true do
        local k = (GetGameTimer() - start) / time
        if k >= 1.0 then break end
        local function at(q) q = math.max(0.0, q); return from + (to - from) * (1.0 - (1.0 - q) ^ 2) end
        local p = at(k)
        drawBeam(p, at(k - 0.22), { 0, 255, 200, 90 }, 0.10, 240)
        DrawMarker(28, p.x, p.y, p.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.10, 0.10, 0.10, 255, 240, 200, 255, false, false, 2, false, nil, nil, false)
        DrawLightWithRange(p.x, p.y, p.z, 255, 190, 90, 8.0, 6.0)
        Wait(0)
    end
    UseParticleFxAsset('scr_indep_fireworks')
    SetParticleFxNonLoopedColour(c[2] / 255, c[3] / 255, c[4] / 255)
    StartParticleFxNonLoopedAtCoord('scr_indep_firework_starburst', to.x, to.y, to.z, 0.0, 0.0, 0.0, Config.CrackerSize, false, false, false)
    sound('blast', to, 250.0)
    local flash = GetGameTimer()
    while GetGameTimer() - flash < 500 do
        local f = 1.0 - (GetGameTimer() - flash) / 500
        DrawLightWithRange(to.x, to.y, to.z, c[2], c[3], c[4], 60.0, 12.0 * f)
        Wait(0)
    end
end

-- the server sends the launch place and a number, so every player sees the same show
RegisterNetEvent('partytruck:crackers', function(pos, seed, mode)
    if type(pos) ~= 'vector3' or not loadEffect('scr_indep_fireworks') then return end
    local cols = (Config.Modes[mode] or Config.Modes.christmas).colors
    local function rnd() seed = (seed * 16807) % 2147483647; return seed / 2147483647 end
    for i = 1, Config.Crackers do
        local from = pos + vector3(rnd() * 1.6 - 0.8, rnd() * 1.6 - 0.8, 1.5)
        local to   = pos + vector3(rnd() * 24.0 - 12.0, rnd() * 24.0 - 12.0, 28.0 + rnd() * 14.0)
        local c, pause = cols[i % #cols + 1], 350 + math.floor(rnd() * 450)
        CreateThread(function() cracker(from, to, c) end)
        Wait(pause)
    end
end)

-- a truck from /partytruck starts clean, undamaged and red
RegisterNetEvent('partytruck:fresh', function(net)
    local tries = 0
    while not NetworkDoesNetworkIdExist(net) and tries < 50 do Wait(50); tries = tries + 1 end
    if not NetworkDoesNetworkIdExist(net) then return end
    local veh = NetToVeh(net)
    if veh == 0 then return end
    SetVehicleFixed(veh)
    SetVehicleDirtLevel(veh, 0.0)
    SetVehicleColours(veh, 27, 111)
end)

-- ------------------------------------------------------------------ menu
local function myTruck()
    local ped = PlayerPedId()
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 and GetEntityModel(veh) == model then return veh end
    local me, best, dist = GetEntityCoords(ped), nil, 5.0
    for _, v in ipairs(GetGamePool('CVehicle')) do
        if GetEntityModel(v) == model then
            local d = #(me - GetEntityCoords(v))
            if d < dist then best, dist = v, d end
        end
    end
    return best
end

local function openMenu()
    local veh = myTruck()
    if not veh or not NetworkGetEntityIsNetworked(veh) then
        return lib.notify({ type = 'error', description = 'You need to be in or next to a party truck.' })
    end
    local net, s = VehToNet(veh), Entity(veh).state.party or {}
    local function send(change) TriggerServerEvent('partytruck:set', net, change) end

    local opts = {
        { title = s.on and 'Stop the party' or 'Start the party', icon = 'power-off', onSelect = function() send({ on = not s.on }) end },
        { title = 'Light speed', description = ('%d beats per minute'):format(s.bpm or Config.Bpm), icon = 'gauge', onSelect = function()
            local r = lib.inputDialog('Light speed', { { type = 'slider', label = 'Beats per minute', min = 40, max = 150, default = s.bpm or Config.Bpm } })
            if r then send({ bpm = r[1] }) end
        end },
        { title = 'Play a YouTube link', icon = 'music', onSelect = function()
            local r = lib.inputDialog('Music', { { type = 'input', label = 'YouTube link', placeholder = 'https://www.youtube.com/watch?v=...', required = true } })
            if r then send({ url = r[1]:gsub('%s+', '') .. '' }) end
        end },
        { title = 'Volume', description = ('%d%%'):format(math.floor((s.volume or 0.4) * 100 + 0.5)), icon = 'volume-high', onSelect = function()
            local r = lib.inputDialog('Volume', { { type = 'slider', label = 'Percent', min = 0, max = 100, default = math.floor((s.volume or 0.4) * 100) } })
            if r then send({ volume = r[1] / 100 }) end
        end },
    }
    table.insert(opts, 2, { title = 'Smoke', description = 'Key: ' .. Config.SmokeKey, icon = 'smog', onSelect = function() send({ fx = 'smoke' }) end })
    table.insert(opts, 3, { title = 'Crackers', description = 'Key: ' .. Config.CrackerKey, icon = 'burst', onSelect = function() send({ fx = 'crackers' }) end })
    if s.url then opts[#opts + 1] = { title = 'Stop the music', icon = 'stop', onSelect = function() send({ stop = true }) end } end
    for key, m in pairs(Config.Modes) do
        opts[#opts + 1] = { title = 'Lights: ' .. m.label, icon = 'lightbulb', disabled = s.mode == key, onSelect = function() send({ mode = key }) end }
    end
    for _, song in ipairs(Config.Songs) do
        opts[#opts + 1] = { title = song.label, icon = 'play', onSelect = function() send({ url = song.url }) end }
    end
    lib.registerContext({ id = 'partytruck', title = 'Christmas Party Truck', options = opts })
    lib.showContext('partytruck')
end

RegisterCommand(Config.Command, openMenu, false)
RegisterKeyMapping(Config.Command, 'Party truck menu', 'keyboard', Config.Key)

-- quick keys work while sitting in the truck
local function trigger(kind)
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh ~= 0 and GetEntityModel(veh) == model and NetworkGetEntityIsNetworked(veh) then
        TriggerServerEvent('partytruck:set', VehToNet(veh), { fx = kind })
    elseif myTruck() then
        lib.notify({ type = 'inform', description = 'Sit in the party truck to use this key.' })
    end
end
RegisterCommand('partysmoke', function() trigger('smoke') end, false)
RegisterCommand('partycrackers', function() trigger('crackers') end, false)
RegisterKeyMapping('partysmoke', 'Party truck smoke', 'keyboard', Config.SmokeKey)
RegisterKeyMapping('partycrackers', 'Party truck crackers', 'keyboard', Config.CrackerKey)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for veh, p in pairs(active) do stopParty(veh, p) end
    for veh in pairs(smoking) do stopSmoke(veh) end
end)
