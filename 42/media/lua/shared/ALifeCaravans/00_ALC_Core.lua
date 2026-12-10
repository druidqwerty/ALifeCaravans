-- A-Life: Caravans - shared core. One global table, ALifeCaravans.
-- Nothing here touches Project A-Life at load time; everything is installed at
-- OnGameStart / OnServerStarted (server/ALifeCaravans/ALC_Boot.lua).
-- Global settings live in the host's Sandbox options, page "A-Life: Caravans"
-- (SandboxVars.ALifeCaravans); per-player ones in Options > Mods.

ALifeCaravans = ALifeCaravans or {}
local A = ALifeCaravans

A.MOD_ID = "ALifeCaravans"
A.VERSION = "0.8.4"
A.TAG = "[ALC]"
A.MODULE = "ALifeCaravans"        -- client<->server command module name
A.MODDATA_ID = "ALifeCaravanId"   -- vehicle ModData key (authoritative side only)
A.SCHEMA = 2                      -- ledger schema (1 = 0.1.0)

-- Defaults = the Sandbox defaults in 42/media/sandbox-options.txt.
A.defaults = {
    enabled = true,
    maxCaravans = 3,              -- balanced world caravan cap (1..8)
    foundIntervalMinutes = 15,    -- real minutes between new caravans (1..480)
    maxRenderedCaravans = 1,      -- max caravans materialized on the road at once (1..4)
    maxRenderedVehicles = 4,      -- strict cap on total materialized caravan vehicles at once (1..12)
    renderCooldownSeconds = 180,  -- min real seconds between materializing convoys near players (15..3600)
    respectALifePopulationCap = true, -- defer spawning when Project A-Life is at its NPC cap or busy
    cruiseKmh = 35,               -- convoy cruising speed
    crewMin = 3,
    crewMax = 6,
    minVehicles = 2,              -- organized multi-car convoys by default (single cars are driven by A-Life 1.5 CarLife)
    maxVehicles = 3,              -- cars per caravan (1..4; 3-4 split into two A-Life arrival units)
    renderRadius = 120,           -- a caravan this close to a player drives for real
    releaseRadius = 200,          -- this far from every player it goes back to the ledger
    minSpawnDistance = 40,        -- never materialise closer than this to a player
    offlineSpeedPercent = 250,    -- ledger travel speed as % of the cruise speed, far from players
    tripsPerCaravan = 4,          -- town-to-town trips before the caravan is retired
    haltSeconds = 180,            -- how long a flagged-down caravan waits
    hornHails = true,             -- horn / headlight flashes flag a caravan down
    allowHostile = true,          -- raider/gang caravans (toll, ambush)
    hostileSharePercent = 30,     -- % target share of hostile/raider caravans when AllowHostile is true
    allowRiders = true,           -- players may hitch a ride
    tradeEnabled = true,
    escortContracts = true,
    ambushPercent = 30,           -- chance per leg of an ambush while a player is near
    radioChatter = true,          -- convoy chatter on A-Life's Knox County Radio
    abandonCars = true,           -- out-of-fuel / dead-engine cars are left behind
    markers = true,               -- caravans may be shown on players' maps
    debug = false,
    -- NEW FEATURES:
    eventCaravans = true,         -- special event caravans (supply drops, refugees, etc.)
    scavengingEnabled = true,     -- caravans can scavenge while travelling
    breakdownChance = 10,         -- % per two-minute check for a temporary inspection
    refuelEnabled = true,         -- caravans stop at gas stations
    mergeCaravans = true,         -- same-faction caravans can merge
    caravanCargo = true,          -- physical cargo in trunks that can be looted
    weatherEffects = true,        -- weather affects speed and events
    nightTravelPenalty = 0.7,     -- speed multiplier at night
    distressCalls = true,         -- caravans can send distress signals
    sosContracts = true,          -- verifiable rescue escort after an ambush
    sosTimeoutMinutes = 10,
    sosEscapeTiles = 80,
    livingWorld = true,           -- caravans interact with world (zombie hordes, player bases)
    allowHeavyArmor = false,      -- allow modded APCs/tanks for military convoys
    armoredVehicleChance = 25,    -- % chance for armored/tactical vehicles (KI5, Humvees, SWAT, etc.)
    trophyVehicleCondition = 40,  -- max part/fuel % condition on cars left after crew is wiped out
    economyEnabled = true,        -- regional town supply & demand market
    fieldServices = true,         -- roadside first aid, repair/refuel assistance, and road intel
    radioFreqKhz = 101600,        -- 101.6 MHz Caravan & Trade Net frequency
    radioDispatchEnabled = true,  -- hail caravans, order supply drops, and request market intel by radio
    supplyDropCooldownMinutes = 10,
    autoMapMarkers = true,        -- auto-annotate radio coordinates on WorldMapSymbols when carrying pen/pencil
    requirePoweredRadio = true,   -- require a turned-on powered radio for radio dispatch & drops
}
A.settings = A.settings or {}
for key, value in pairs(A.defaults) do A.settings[key] = value end

A.metrics = {
    founded = 0, rendered = 0, renderRefused = 0, released = 0, retired = 0, legs = 0, halts = 0,
    hails = 0, trades = 0, rides = 0, tolls = 0, fights = 0, flights = 0, lines = 0, errors = 0,
    recrews = 0, abandoned = 0, unstuck = 0, rescouts = 0, escorts = 0, ambushes = 0, radio = 0, barters = 0,
    events = 0, scavenging = 0, breakdowns = 0, refuels = 0, merges = 0, lostCargo = 0, playerCaravans = 0,
    deliveries = 0, repairs = 0, services = 0, shots = 0,
    radioDispatches = 0, supplyDrops = 0, supplyClaimed = 0, marketIntel = 0, mapMarks = 0,
}

function A.now()
    if type(getTimestampMs) == "function" then return getTimestampMs() end
    return math.floor(os.time() * 1000)
end

function A.log(...)
    local parts = { A.TAG }
    for index = 1, select("#", ...) do parts[#parts + 1] = tostring(select(index, ...)) end
    print(table.concat(parts, " "))
end

function A.debug(...)
    if A.settings.debug then A.log(...) end
end

function A.fail(where, err)
    A.metrics.errors = A.metrics.errors + 1
    A.log(where, "failed:", err)
end

function A.rand(n)
    n = math.max(1, math.floor(tonumber(n) or 1))
    if type(ZombRand) == "function" then return ZombRand(n) end
    return math.random(0, n - 1)
end

function A.randFloat()
    if type(ZombRandFloat) == "function" then return ZombRandFloat(0, 1) end
    return A.rand(1000000) / 1000000
end

function A.pick(list)
    if type(list) ~= "table" or #list == 0 then return nil end
    return list[A.rand(#list) + 1]
end

-- Stable small hash of a string (deterministic names, colours).
function A.hash(text)
    local value = 5381
    for index = 1, #tostring(text) do value = (value * 33 + string.byte(text, index)) % 4294967296 end
    return value
end

function A.side()
    local server = type(isServer) == "function" and isServer() == true
    local client = type(isClient) == "function" and isClient() == true
    if server then return "server" end
    if client then return "client" end
    return "singleplayer"
end

-- The side that owns the world: single player, or the server. Server Lua also
-- runs on a multiplayer client, where this is false.
function A.authority()
    return A.side() ~= "client"
end

-- The side that drives NPC cars: single player, or a multiplayer client.
function A.drivingSide()
    return A.side() ~= "server"
end

local function readXYZ(body)
    return body:getX(), body:getY(), body:getZ()
end

function A.xyz(body)
    if body == nil or type(body.getX) ~= "function" then return nil end
    local ok, x, y, z = pcall(readXYZ, body)
    if not ok or type(x) ~= "number" or type(y) ~= "number" then return nil end
    return x, y, type(z) == "number" and z or 0
end

function A.dist(x1, y1, x2, y2)
    local dx, dy = (x1 or 0) - (x2 or 0), (y1 or 0) - (y2 or 0)
    return math.sqrt(dx * dx + dy * dy)
end

-- Kahlua (the game's Lua) has no `next`; use this for "is the table empty".
function A.isEmpty(value)
    if type(value) ~= "table" then return true end
    for _ in pairs(value) do return false end
    return true
end

function A.copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, item in pairs(value) do out[key] = A.copy(item) end
    return out
end

function A.clamp(value, low, high, default)
    value = tonumber(value)
    if value == nil or value ~= value then return default end
    return math.max(low, math.min(high, value))
end

-- math.atan2 exists in the game's Kahlua; newer Lua only has math.atan(y, x).
function A.atan2(y, x)
    if type(math.atan2) == "function" then return math.atan2(y, x) end
    return math.atan(y, x)
end

function A.lerp(a, b, t)
    t = math.max(0, math.min(1, t))
    return a + (b - a) * t
end

-- Replace tbl[name] with factory(original). False when there is nothing to wrap.
A.wrapped = A.wrapped or {}
function A.wrap(tbl, name, factory, label)
    label = label or name
    if type(tbl) ~= "table" or type(tbl[name]) ~= "function" then
        A.log("hook skipped:", label)
        return false
    end
    if A.wrapped[label] ~= nil then return true end
    local original = tbl[name]
    tbl[name] = factory(original)
    A.wrapped[label] = original
    return true
end

-- Sandbox options (host page) -> A.settings. Polled by the boot file: B42 has
-- no Lua event for a sandbox change, so admins can edit them in a running game.
function A.refreshSettings()
    local sandbox = type(SandboxVars) == "table" and SandboxVars.ALifeCaravans or nil
    local s = A.settings
    local d = A.defaults
    local prevInterval = A._lastFoundInterval
    if type(sandbox) ~= "table" then
        for key, value in pairs(d) do s[key] = value end
        if A.Director ~= nil then
            A.Director.maxRendered = s.maxRenderedCaravans
            A.Director.maxCars = s.maxRenderedVehicles
        end
        A._lastFoundInterval = s.foundIntervalMinutes
        return false
    end
    s.enabled = sandbox.Enabled ~= false
    s.maxCaravans = A.clamp(sandbox.MaxCaravans, 1, 8, d.maxCaravans)
    s.foundIntervalMinutes = A.clamp(sandbox.FoundIntervalMinutes, 1, 480, d.foundIntervalMinutes)
    s.maxRenderedCaravans = A.clamp(sandbox.MaxRenderedCaravans, 1, 4, d.maxRenderedCaravans)
    s.maxRenderedVehicles = A.clamp(sandbox.MaxRenderedVehicles, 1, 12, d.maxRenderedVehicles)
    s.renderCooldownSeconds = A.clamp(sandbox.RenderCooldownSeconds, 15, 3600, d.renderCooldownSeconds)
    s.respectALifePopulationCap = sandbox.RespectALifePopulationCap ~= false
    s.cruiseKmh = A.clamp(sandbox.CruiseKmh, 10, 70, d.cruiseKmh)
    s.crewMin = A.clamp(sandbox.CrewMin, 2, 12, d.crewMin)
    s.crewMax = math.max(s.crewMin, A.clamp(sandbox.CrewMax, 2, 12, d.crewMax))
    s.maxVehicles = A.clamp(sandbox.MaxVehicles, 1, 4, d.maxVehicles)
    s.minVehicles = math.min(s.maxVehicles, A.clamp(sandbox.MinVehicles, 1, 4, d.minVehicles))
    s.renderRadius = A.clamp(sandbox.RenderRadius, 60, 200, d.renderRadius)
    s.releaseRadius = math.max(s.renderRadius + 30, A.clamp(sandbox.ReleaseRadius, 90, 300, d.releaseRadius))
    s.minSpawnDistance = A.clamp(sandbox.MinSpawnDistance, 25, 90, d.minSpawnDistance)
    s.offlineSpeedPercent = A.clamp(sandbox.OfflineSpeedPercent, 25, 800, d.offlineSpeedPercent)
    s.tripsPerCaravan = A.clamp(sandbox.TripsPerCaravan, 1, 10, d.tripsPerCaravan)
    s.haltSeconds = A.clamp(sandbox.HaltSeconds, 30, 600, d.haltSeconds)
    s.hornHails = sandbox.HornHails ~= false
    s.allowHostile = sandbox.AllowHostile ~= false
    s.hostileSharePercent = A.clamp(sandbox.HostileSharePercent, 0, 100, d.hostileSharePercent)
    s.allowRiders = sandbox.AllowRiders ~= false
    s.tradeEnabled = sandbox.TradeEnabled ~= false
    s.escortContracts = sandbox.EscortContracts ~= false
    s.ambushPercent = A.clamp(sandbox.AmbushPercent, 0, 100, d.ambushPercent)
    s.radioChatter = sandbox.RadioChatter ~= false
    s.abandonCars = sandbox.AbandonCars ~= false
    s.markers = sandbox.Markers ~= false
    s.debug = sandbox.Debug == true
    -- NEW SETTINGS:
    s.eventCaravans = sandbox.EventCaravans ~= false
    s.scavengingEnabled = sandbox.ScavengingEnabled ~= false
    s.breakdownChance = A.clamp(sandbox.BreakdownChance, 0, 50, d.breakdownChance)
    s.refuelEnabled = sandbox.RefuelEnabled ~= false
    s.mergeCaravans = sandbox.MergeCaravans ~= false
    s.caravanCargo = sandbox.CaravanCargo ~= false
    s.weatherEffects = sandbox.WeatherEffects ~= false
    local nightRaw = tonumber(sandbox.NightTravelPenalty)
    if nightRaw ~= nil and nightRaw > 1 then nightRaw = nightRaw / 100 end
    s.nightTravelPenalty = A.clamp(nightRaw, 0.3, 1.0, d.nightTravelPenalty)
    s.distressCalls = sandbox.DistressCalls ~= false
    s.sosContracts = sandbox.SOSContracts ~= false
    s.sosTimeoutMinutes = A.clamp(sandbox.SOSTimeoutMinutes, 2, 30, d.sosTimeoutMinutes)
    s.sosEscapeTiles = A.clamp(sandbox.SOSEscapeTiles, 40, 300, d.sosEscapeTiles)
    s.livingWorld = sandbox.LivingWorld ~= false
    s.allowHeavyArmor = sandbox.AllowHeavyArmor == true
    s.armoredVehicleChance = A.clamp(sandbox.ArmoredVehicleChance, 0, 100, d.armoredVehicleChance)
    s.trophyVehicleCondition = A.clamp(sandbox.TrophyVehicleCondition, 10, 100, d.trophyVehicleCondition)
    s.economyEnabled = sandbox.EconomyEnabled ~= false
    s.fieldServices = sandbox.FieldServices ~= false
    s.radioFreqKhz = A.clamp(sandbox.RadioFreqKhz, 88000, 108000, d.radioFreqKhz)
    s.radioDispatchEnabled = sandbox.RadioDispatchEnabled ~= false
    s.supplyDropCooldownMinutes = A.clamp(sandbox.SupplyDropCooldownMinutes, 1, 120, d.supplyDropCooldownMinutes)
    s.autoMapMarkers = sandbox.AutoMapMarkers ~= false
    s.requirePoweredRadio = sandbox.RequirePoweredRadio ~= false
    if A.Director ~= nil then
        A.Director.maxRendered = s.maxRenderedCaravans
        A.Director.maxCars = s.maxRenderedVehicles
    end
    if prevInterval ~= nil and prevInterval ~= s.foundIntervalMinutes and A.Ledger ~= nil and type(A.Ledger.store) == "table" then
        local scheduled = tonumber(A.Ledger.store.nextFoundAtMs) or 0
        if scheduled > 0 then
            local now = A.now()
            local base = s.foundIntervalMinutes * 60000
            if s.foundIntervalMinutes > prevInterval then
                A.Ledger.store.nextFoundAtMs = math.max(scheduled, now + math.floor(base * 0.7))
            else
                A.Ledger.store.nextFoundAtMs = math.min(scheduled, now + math.floor(base * 1.3))
            end
            if type(A.Ledger.touch) == "function" then A.Ledger.touch() end
        end
    end
    A._lastFoundInterval = s.foundIntervalMinutes
    return true
end

-- Vehicle tag (authoritative side; vehicle ModData does not reach MP clients).
function A.tagVehicle(vehicle, caravanId, index)
    local ok = pcall(function()
        local data = vehicle:getModData()
        data[A.MODDATA_ID] = caravanId
        data.ALifeCaravanIndex = index
    end)
    return ok
end

local function readVehicleTag(vehicle)
    local data = vehicle:getModData()
    if data == nil then return nil end
    return data[A.MODDATA_ID], data.ALifeCaravanIndex
end

function A.vehicleTag(vehicle)
    if vehicle == nil or type(vehicle.getModData) ~= "function" then return nil end
    local ok, id, index = pcall(readVehicleTag, vehicle)
    if ok and type(id) == "string" then return id, index end
    return nil
end

-- True when a player sits in the vehicle (riders): such a car is never removed.
function A.vehicleHasPlayer(vehicle)
    if vehicle == nil or type(instanceof) ~= "function" then return false end
    local ok, found = pcall(function()
        local seats = type(vehicle.getMaxPassengers) == "function" and vehicle:getMaxPassengers() or 0
        for seat = 0, math.max(0, seats - 1) do
            local character = vehicle:getCharacter(seat)
            if character ~= nil and instanceof(character, "IsoPlayer") then return true end
        end
        return false
    end)
    return ok and found == true
end

function A.players()
    local out = {}
    local ok = pcall(function()
        if type(getOnlinePlayers) == "function" and (A.side() ~= "singleplayer") then
            local list = getOnlinePlayers()
            for index = 0, list:size() - 1 do out[#out + 1] = list:get(index) end
        end
    end)
    if (not ok or #out == 0) and type(getSpecificPlayer) == "function" then
        for index = 0, 3 do
            local ok2, player = pcall(getSpecificPlayer, index)
            if ok2 and player ~= nil then out[#out + 1] = player end
        end
    end
    if #out == 0 and type(getPlayer) == "function" then
        local ok3, player = pcall(getPlayer)
        if ok3 and player ~= nil then out[#out + 1] = player end
    end
    return out
end

function A.playerKey(player)
    local speech = ProjectALife and ProjectALife.Speech
    if speech ~= nil and type(speech.playerKey) == "function" then
        local ok, key = pcall(speech.playerKey, player)
        if ok and key ~= nil then return tostring(key) end
    end
    local ok, name = pcall(function() return player:getUsername() end)
    if ok and name ~= nil then return tostring(name) end
    return "sp:0"
end

function A.counters()
    local m = A.metrics
    return "founded=" .. m.founded .. " rendered=" .. m.rendered .. " refused=" .. m.renderRefused
        .. " released=" .. m.released .. " retired=" .. m.retired .. " legs=" .. m.legs .. " halts=" .. m.halts
        .. " hails=" .. m.hails .. " trades=" .. m.trades .. " barters=" .. m.barters .. " rides=" .. m.rides
        .. " tolls=" .. m.tolls .. " fights=" .. m.fights .. " flights=" .. m.flights .. " recrews=" .. m.recrews
        .. " abandoned=" .. m.abandoned .. " unstuck=" .. m.unstuck .. " rescouts=" .. m.rescouts
        .. " escorts=" .. m.escorts .. " ambushes=" .. m.ambushes .. " radio=" .. m.radio
        .. " lines=" .. m.lines .. " errors=" .. m.errors
        .. " events=" .. m.events .. " scavenging=" .. m.scavenging .. " breakdowns=" .. m.breakdowns
        .. " refuels=" .. m.refuels .. " merges=" .. m.merges .. " lostCargo=" .. m.lostCargo
        .. " playerCaravans=" .. m.playerCaravans .. " deliveries=" .. (m.deliveries or 0)
        .. " repairs=" .. (m.repairs or 0) .. " services=" .. (m.services or 0)
end

-- Console helper: ALifeCaravans.status()
function A.status()
    A.log("v" .. A.VERSION, "side=" .. A.side(), "enabled=" .. tostring(A.settings.enabled))
    A.log(A.counters())
    for label in pairs(A.wrapped) do A.log("wrapped", label) end
    if A.Director ~= nil and type(A.Director.describe) == "function" then
        for _, line in ipairs(A.Director.describe()) do A.log(line) end
    end
end

return A
