-- v0.8.4 regression suite: frequency & heavy-modpack throttling SandboxVars,
-- strict vehicle/convoy render caps, A-Life 1.5.4 population cap & spawn-queue yield,
-- event caravan cap/boot guard, hostile share control, live mid-save trimming,
-- and PZ 42.23 belt walkie-talkie radio detection.
return function(check, newVehicle)
    local A = ALifeCaravans
    local D = A.Director
    local S = A.Spawn
    local L = A.Ledger
    local R = A.Radio
    local p = ProjectALife

    -- Snapshot mutable state so tests leave the harness clean
    local savedSandbox = SandboxVars
    local savedSettings = A.copy(A.settings)
    local savedMaxR, savedMaxC = D.maxRendered, D.maxCars
    local savedCooldown = D.renderCooldownUntilMs
    local savedEventAt = D.eventCheckAtMs
    local savedPop = p.Population
    local savedALifeSettings = p.Settings
    local savedQueue = p.DebugService.queue
    local savedPlayerX, savedPlayerY = PLAYER.x, PLAYER.y

    -- 1. Defaults and SandboxVars clamping / live sync
    check("v0.8.4 calmer default MaxCaravans is 3", A.defaults.maxCaravans == 3)
    check("v0.8.4 calmer default FoundIntervalMinutes is 15", A.defaults.foundIntervalMinutes == 15)
    check("v0.8.4 default MaxRenderedCaravans is 1", A.defaults.maxRenderedCaravans == 1)
    check("v0.8.4 default MaxRenderedVehicles is 4", A.defaults.maxRenderedVehicles == 4)
    check("v0.8.4 default RenderCooldownSeconds is 180", A.defaults.renderCooldownSeconds == 180)
    check("v0.8.4 default HostileSharePercent is 30", A.defaults.hostileSharePercent == 30)
    check("v0.8.4 default RespectALifePopulationCap is true", A.defaults.respectALifePopulationCap == true)

    SandboxVars = {
        ALifeCaravans = {
            MaxCaravans = 2,
            FoundIntervalMinutes = 999, -- clamps to 480
            MaxRenderedCaravans = 9,    -- clamps to 4
            MaxRenderedVehicles = 20,   -- clamps to 12
            RenderCooldownSeconds = 5,  -- clamps to 15
            HostileSharePercent = 150,  -- clamps to 100
            RespectALifePopulationCap = false,
        },
    }
    A._lastFoundInterval = 15
    local store = L.open()
    store.nextFoundAtMs = CLOCK + 60000
    A.refreshSettings()
    check("FoundIntervalMinutes clamps up to 480", A.settings.foundIntervalMinutes == 480)
    check("MaxRenderedCaravans clamps 1..4 and syncs Director.maxRendered", A.settings.maxRenderedCaravans == 4 and D.maxRendered == 4)
    check("MaxRenderedVehicles clamps 1..12 and syncs Director.maxCars", A.settings.maxRenderedVehicles == 12 and D.maxCars == 12)
    check("RenderCooldownSeconds clamps 15..3600", A.settings.renderCooldownSeconds == 15)
    check("HostileSharePercent clamps 0..100", A.settings.hostileSharePercent == 100)
    check("RespectALifePopulationCap reads false cleanly", A.settings.respectALifePopulationCap == false)
    check("raising FoundIntervalMinutes extends scheduled nextFoundAtMs live", store.nextFoundAtMs >= CLOCK + math.floor(480 * 60000 * 0.7))

    SandboxVars.ALifeCaravans.FoundIntervalMinutes = 2
    A.refreshSettings()
    check("lowering FoundIntervalMinutes clamps scheduled nextFoundAtMs live", store.nextFoundAtMs <= CLOCK + math.floor(2 * 60000 * 1.3))

    -- 2. Event caravan boot guard & MaxCaravans enforcement
    L.reset()
    A.settings.eventCaravans = true
    A.settings.maxCaravans = 1
    A.settings.foundIntervalMinutes = 45
    D.eventCheckAtMs = 0
    D.eventCaravanTick(CLOCK, D.playerRows())
    check("eventCaravanTick does not fire on first tick and scales with FoundIntervalMinutes",
        L.count() == 0 and D.eventCheckAtMs == CLOCK + 45 * 60000, tostring(D.eventCheckAtMs - CLOCK))

    L.create({
        name = "Existing", factionId = "f_trade", kind = "trade", class = "trade",
        vehicles = { "Base.StepVan" }, crew = { "f_trade_p1", "f_trade_p2" },
        route = { "townA", "townB" }, leg = 1, t = 0.5, x = 200, y = 100,
        state = "offline", vehicleIds = {}, actorUids = {},
    })
    local savedRand = A.rand
    A.rand = function() return 0 end -- force 15% roll to succeed if reached
    D.eventCheckAtMs = CLOCK - 1
    D.eventCaravanTick(CLOCK, D.playerRows())
    A.rand = savedRand
    check("eventCaravanTick strictly respects MaxCaravans ceiling", L.count() == 1, tostring(L.count()))

    -- 3. Live mid-save trimming when MaxCaravans is lowered
    L.reset()
    PLAYER.x, PLAYER.y = 20, 100
    local cRend = L.create({
        name = "Live", factionId = "f_trade", kind = "trade", class = "trade",
        vehicles = { "Base.StepVan" }, crew = { "f_trade_p1", "f_trade_p2" },
        route = { "townA", "townB" }, leg = 1, t = 0.5, x = 60, y = 100,
        state = "rendered", vehicleIds = {}, actorUids = {}, createdMs = 100,
    })
    local cNear = L.create({
        name = "NearOff", factionId = "f_trade", kind = "trade", class = "trade",
        vehicles = { "Base.StepVan" }, crew = { "f_trade_p1", "f_trade_p2" },
        route = { "townA", "townB" }, leg = 1, t = 0.5, x = 100, y = 100,
        state = "offline", vehicleIds = {}, actorUids = {}, createdMs = 200,
    })
    local cFar1 = L.create({
        name = "Far1", factionId = "f_trade", kind = "trade", class = "trade",
        vehicles = { "Base.StepVan" }, crew = { "f_trade_p1", "f_trade_p2" },
        route = { "townA", "townB" }, leg = 1, t = 0.5, x = 350, y = 100,
        state = "offline", vehicleIds = {}, actorUids = {}, createdMs = 300,
    })
    local cFar2 = L.create({
        name = "Far2", factionId = "f_trade", kind = "trade", class = "trade",
        vehicles = { "Base.StepVan" }, crew = { "f_trade_p1", "f_trade_p2" },
        route = { "townA", "townB" }, leg = 1, t = 0.5, x = 500, y = 100,
        state = "offline", vehicleIds = {}, actorUids = {}, createdMs = 400,
    })
    A.settings.maxCaravans = 2
    local trimmed = D.trimExcessOffline(D.playerRows())
    check("trimExcessOffline retires 2 farthest offline caravans and preserves rendered + nearest",
        trimmed == 2 and L.count() == 2 and L.get(cRend.id) ~= nil and L.get(cNear.id) ~= nil
        and L.get(cFar1.id) == nil and L.get(cFar2.id) == nil,
        string.format("trimmed=%d count=%d", trimmed, L.count()))

    -- 4. Strict MaxRenderedCaravans, MaxRenderedVehicles, no Unit-2 overflow, and RenderCooldownSeconds
    L.reset()
    CREATED = {}
    PLAYER.x, PLAYER.y = 20, 100
    A.settings.renderRadius = 120
    A.settings.minSpawnDistance = 25
    A.settings.renderCooldownSeconds = 600
    A.settings.respectALifePopulationCap = true
    p.Population = nil
    p.Settings = nil
    p.DebugService.queue = {}

    -- Case A: MaxRenderedVehicles = 1 caps a 3-car caravan to 1 car cleanly (no deadlock, no overflow)
    D.maxRendered, D.maxCars = 1, 1
    D.renderCooldownUntilMs = 0
    local cCap1 = L.create({
        name = "Cap1", factionId = "f_army", factionName = "Cap1", kind = "convoy", class = "military", hostile = false,
        vehicles = { "Base.M998", "Base.M998", "Base.CarNormal" },
        crew = { "f_army_p1", "f_army_p2", "f_army_p3", "f_army_p1" },
        speedKmh = 30, route = { "townA", "townB" }, leg = 1, t = 0.25, x = 110, y = 100,
        goals = { { x = 200, y = 100 }, { x = 380, y = 100 } }, goalIndex = 1,
        state = "offline", vehicleIds = {}, actorUids = {}, nextRenderAtMs = 0, renderFailures = 0,
    })
    local okCap1 = D.tryRender(cCap1, D.playerRows(), CLOCK)
    check("MaxRenderedVehicles=1 renders 1 car cleanly without deadlock", okCap1 == true and #CREATED == 1, tostring(#CREATED))
    check("RenderCooldownSeconds applies 600s cooldown after render", D.renderCooldownUntilMs == CLOCK + 600000, tostring(D.renderCooldownUntilMs - CLOCK))
    completeSpawn(cCap1.requestId)
    check("MaxRenderedVehicles=1 skips Unit 2 and finishes rendered with 1 car",
        cCap1.state == "rendered" and cCap1.pendingUnit == nil and #cCap1.vehicleIds == 1, tostring(cCap1.state) .. "/" .. tostring(#cCap1.vehicleIds))

    -- Case B: Second caravan blocked by MaxRenderedCaravans=1 even after cooldown expires
    local cBlocked = L.create({
        name = "Blocked", factionId = "f_trade", factionName = "Blocked", kind = "trade", class = "trade", hostile = false,
        vehicles = { "Base.StepVan" }, crew = { "f_trade_p1", "f_trade_p2" },
        speedKmh = 30, route = { "townA", "townB" }, leg = 1, t = 0.25, x = 115, y = 100,
        goals = { { x = 200, y = 100 }, { x = 380, y = 100 } }, goalIndex = 1,
        state = "offline", vehicleIds = {}, actorUids = {}, nextRenderAtMs = 0, renderFailures = 0,
    })
    D.renderCooldownUntilMs = 0
    check("MaxRenderedCaravans=1 blocks second caravan from rendering", D.tryRender(cBlocked, D.playerRows(), CLOCK) == false)

    -- Release enforces breathing room cooldown (half of RenderCooldownSeconds)
    D.renderCooldownUntilMs = 0
    D.release(cCap1, "test_cooldown")
    check("release enforces half-cooldown breathing room", D.renderCooldownUntilMs >= CLOCK + 300000, tostring(D.renderCooldownUntilMs - CLOCK))

    -- Case C: MaxRenderedVehicles=3 with a 4-car convoy spawns Unit 1 (2 cars) + Unit 2 capped to 1 car (total 3, never 4)
    L.reset()
    CREATED = {}
    D.maxRendered, D.maxCars = 2, 3
    D.renderCooldownUntilMs = 0
    local cCap3 = L.create({
        name = "Cap3", factionId = "f_army", factionName = "Cap3", kind = "convoy", class = "military", hostile = false,
        vehicles = { "Base.M998", "Base.M998", "Base.CarNormal", "Base.PickUpTruck" },
        crew = { "f_army_p1", "f_army_p2", "f_army_p3", "f_army_p1", "f_army_p2", "f_army_p3" },
        speedKmh = 30, route = { "townA", "townB" }, leg = 1, t = 0.25, x = 120, y = 100,
        goals = { { x = 200, y = 100 }, { x = 380, y = 100 } }, goalIndex = 1,
        state = "offline", vehicleIds = {}, actorUids = {}, nextRenderAtMs = 0, renderFailures = 0,
    })
    check("4-car convoy under MaxRenderedVehicles=3 starts Unit 1 (2 cars)", D.tryRender(cCap3, D.playerRows(), CLOCK) == true and #CREATED == 2, tostring(#CREATED))
    local cntWhileRendering, carsWhileRendering = D.countRendered()
    check("countRendered counts planned vehicles while rendering to block concurrent overflow",
        cntWhileRendering == 1 and carsWhileRendering == 4, string.format("%d/%d", cntWhileRendering, carsWhileRendering))
    completeSpawn(cCap3.requestId)
    check("Unit 2 scheduled because 2 < MaxRenderedVehicles(3)", cCap3.pendingUnit == 2)
    CLOCK = CLOCK + 3000
    D.nextTickMs = 0
    D.tick()
    check("Unit 2 capped to 1 remaining car (total 3, never 4)", #CREATED == 3, tostring(#CREATED))
    completeSpawn(cCap3.requestId)
    check("convoy finishes rendered at exact cap 3 cars", cCap3.state == "rendered" and #cCap3.vehicleIds == 3, tostring(#cCap3.vehicleIds))
    D.release(cCap3, "cleanup")

    -- 5. Project A-Life 1.5.4 population cap & DebugService.queue yield
    L.reset()
    CREATED = {}
    D.maxRendered, D.maxCars = 2, 8
    D.renderCooldownUntilMs = 0
    local cPop = L.create({
        name = "PopGuard", factionId = "f_trade", factionName = "PopGuard", kind = "trade", class = "trade", hostile = false,
        vehicles = { "Base.StepVan", "Base.CarNormal" },
        crew = { "f_trade_p1", "f_trade_p2", "f_trade_p3", "f_trade_p1" },
        speedKmh = 30, route = { "townA", "townB" }, leg = 1, t = 0.25, x = 120, y = 100,
        goals = { { x = 200, y = 100 }, { x = 380, y = 100 } }, goalIndex = 1,
        state = "offline", vehicleIds = {}, actorUids = {}, nextRenderAtMs = 0, renderFailures = 0,
    })
    p.DebugService.queue = { { operationId = "busy_1" } }
    local okBusy = D.tryRender(cPop, D.playerRows(), CLOCK)
    check("tryRender yields when ProjectALife.DebugService.queue is busy without failure penalty",
        okBusy == false and cPop.renderFailures == 0 and cPop.nextRenderAtMs == CLOCK + 3000)
    p.DebugService.queue = {}

    local fakeActive = 30
    p.Population = { capacityUsed = function() return fakeActive end }
    p.Settings = { current = { maximumHostileActors = 32, hostileEnabled = true } }
    A.settings.respectALifePopulationCap = true
    cPop.nextRenderAtMs = 0
    local okPopCap = D.tryRender(cPop, D.playerRows(), CLOCK)
    check("tryRender defers cleanly when A-Life population headroom is insufficient",
        okPopCap == false and cPop.renderFailures == 0 and cPop.nextRenderAtMs == CLOCK + 8000)

    local okAmbushCap, whyAmbushCap = S.ambush(cPop, "raiders", 150, 100, PLAYER)
    check("raider ambush defers when A-Life population headroom is insufficient",
        okAmbushCap == false and whyAmbushCap == "alife_population_cap", tostring(whyAmbushCap))

    -- Disabling RespectALifePopulationCap allows render immediately
    A.settings.respectALifePopulationCap = false
    cPop.nextRenderAtMs = 0
    D.renderCooldownUntilMs = 0
    local okBypass = D.tryRender(cPop, D.playerRows(), CLOCK)
    check("disabling RespectALifePopulationCap allows render even near A-Life cap", okBypass == true)
    completeSpawn(cPop.requestId)
    D.release(cPop, "cleanup")

    -- Unit 2 gracefully skipped on A-Life population cap with maintenance grace timers set
    L.reset()
    CREATED = {}
    D.maxRendered, D.maxCars = 1, 4
    D.renderCooldownUntilMs = 0
    A.settings.respectALifePopulationCap = true
    fakeActive = 10
    local cU2Pop = L.create({
        name = "U2Pop", factionId = "f_army", factionName = "U2Pop", kind = "convoy", class = "military", hostile = false,
        vehicles = { "Base.M998", "Base.M998", "Base.CarNormal", "Base.PickUpTruck" },
        crew = { "f_army_p1", "f_army_p2", "f_army_p3", "f_army_p1", "f_army_p2", "f_army_p3" },
        speedKmh = 30, route = { "townA", "townB" }, leg = 1, t = 0.25, x = 120, y = 100,
        goals = { { x = 200, y = 100 }, { x = 380, y = 100 } }, goalIndex = 1,
        state = "offline", vehicleIds = {}, actorUids = {}, nextRenderAtMs = 0, renderFailures = 0,
    })
    check("Unit 1 starts when population has headroom", D.tryRender(cU2Pop, D.playerRows(), CLOCK) == true)
    completeSpawn(cU2Pop.requestId)
    check("Unit 2 pending after Unit 1", cU2Pop.pendingUnit == 2)
    fakeActive = 31 -- now only 1 slot left while Unit 2 needs 3 crew
    CLOCK = CLOCK + 3000
    D.nextTickMs = 0
    D.tick()
    check("Unit 2 skipped gracefully on A-Life population cap with breakdown/scavenge grace timers",
        cU2Pop.state == "rendered" and cU2Pop.pendingUnit == nil and #cU2Pop.vehicleIds == 2
        and (cU2Pop.breakdownCheckAtMs or 0) >= CLOCK + 60000 and (cU2Pop.scavengeNextAtMs or 0) >= CLOCK + 75000)
    D.release(cU2Pop, "cleanup")

    -- D.found caps planned vehicles to MaxRenderedVehicles
    L.reset()
    A.settings.maxVehicles = 4
    A.settings.maxRenderedVehicles = 1
    A.settings.minVehicles = 2
    local okFoundCap, foundCap = D.found(CLOCK, D.playerRows())
    check("D.found caps newly founded convoy vehicles to MaxRenderedVehicles=1",
        okFoundCap == true and foundCap ~= nil and #foundCap.vehicles == 1,
        foundCap and tostring(#foundCap.vehicles) or tostring(foundCap))
    A.settings.maxRenderedVehicles = 4

    -- 6. HostileSharePercent & ProjectALife.Settings.current.hostileEnabled
    A.settings.allowHostile = true
    p.Settings = { current = { maximumHostileActors = 32, hostileEnabled = true } }
    A.settings.hostileSharePercent = 0
    local sawHostileAt0 = false
    for _ = 1, 20 do
        local f = D.pickFaction()
        if f and p.FactionSpawnRules.hostile(f) then sawHostileAt0 = true end
    end
    check("HostileSharePercent=0 picks only peaceful factions", not sawHostileAt0)

    A.settings.hostileSharePercent = 100
    local sawPeacefulAt100 = false
    for _ = 1, 20 do
        local f = D.pickFaction()
        if f and not p.FactionSpawnRules.hostile(f) then sawPeacefulAt100 = true end
    end
    check("HostileSharePercent=100 picks only hostile factions", not sawPeacefulAt100)

    p.Settings = { current = { maximumHostileActors = 32, hostileEnabled = false } }
    A.settings.hostileSharePercent = 100
    local fDisabled = D.pickFaction()
    check("A-Life global hostileEnabled=false blocks hostile caravans", fDisabled ~= nil and not p.FactionSpawnRules.hostile(fDisabled))

    -- 7. PZ 42.23 belt-attached walkie-talkie detection
    A.settings.requirePoweredRadio = true
    local beltRadio = {
        __class = "Radio",
        getDeviceData = function()
            return {
                getIsTurnedOn = function() return false end,
                getPower = function() return 0.75 end,
                getIsBatteryPowered = function() return true end,
                getChannel = function() return 101600 end,
                getDeviceName = function() return "Belt Walkie-Talkie" end,
            }
        end,
    }
    local beltPlayer = {
        getPrimaryHandItem = function() return nil end,
        getSecondaryHandItem = function() return nil end,
        getAttachedItems = function()
            return {
                size = function() return 1 end,
                get = function() return { getItem = function() return beltRadio end } end,
            }
        end,
        getInventory = function() return { getItems = function() return { size = function() return 0 end } end } end,
        getVehicle = function() return nil end,
        getX = function() return 20 end, getY = function() return 100 end, getZ = function() return 0 end,
    }
    local okBelt, whyBelt, beltScan = R.canUseRadio(beltPlayer)
    check("PZ 42.23 belt-attached powered walkie-talkie is detected by Radio.canUseRadio",
        okBelt == true and beltScan ~= nil and beltScan.best ~= nil and beltScan.best.sourceKind == "belt", tostring(whyBelt))

    -- Restore harness state
    L.reset()
    SandboxVars = savedSandbox
    for k, v in pairs(savedSettings) do A.settings[k] = v end
    D.maxRendered, D.maxCars = savedMaxR, savedMaxC
    D.renderCooldownUntilMs = savedCooldown
    D.eventCheckAtMs = savedEventAt
    p.Population = savedPop
    p.Settings = savedALifeSettings
    p.DebugService.queue = savedQueue
    PLAYER.x, PLAYER.y = savedPlayerX, savedPlayerY
end
