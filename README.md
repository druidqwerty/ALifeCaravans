# A-Life: Caravans [B42]

<p align="center"><a href="https://boosty.to/lrgpp"><img src="https://raw.githubusercontent.com/druidqwerty/ALifeCaravans/1858d2be2573d322611113e4dd056945862a136b/docs/banner.png" alt="LrgPP mods on Boosty" width="640"></a></p>

Faction caravans for [Project A-Life [ALIFE NPCS]](https://steamcommunity.com/sharedfiles/filedetails/?id=3803984183) by Vice. Far from players, convoys travel between towns in a persistent ledger; nearby, they become real cars with NPC drivers and passengers. Catch up, flag them down, trade, ride along or help them escape an ambush.

[Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3829571361) · [Source / releases (MIT)](https://github.com/druidqwerty/ALifeCaravans) · [Русский](README_RU.md) · [简体中文](README_CN.md)

Free and open source. The code is developed with AI; direction, testing and time are mine. [Support the mods on Boosty](https://boosty.to/lrgpp).

> **0.8.5 — Project Zomboid 42.23 & Project A-Life 1.5.6 compatibility fix: fixes the per-frame `Expected 1 argument, got 2` error spam in `06_ALC_Physics.lua` (`syncBodyCrashGuard`) and `08_ALC_Ballistics.lua` (`onShot`), integrates with Project A-Life 1.5.6 `CrashGuard` for non-debug SP crash protection, and fixes MP server `Role.hasCapability` / client `GOD_MODE` handling.**

## New in 0.8.5

- **Fixed PZ 42.23 `Expected 1 argument, got 2` per-frame console & ErrorMagnifier spam (`06_ALC_Physics.lua`, `08_ALC_Ballistics.lua`):**
  - Project Zomboid Build **42.23.0** removed the 2-argument `IsoGameCharacter.setGodMod(boolean, boolean)` overload (leaving only 1-arg `setGodMod(boolean)`), gated `PlayerCheats` on `Core.debug || client || server` (making `setGodMod`/`setInvulnerable` no-ops in non-debug SP), and gated `setGodMod` on `Role.hasCapability` (false for `IsoZombie` NPCs on non-debug MP servers).
  - Replaced all 2-argument `setGodMod(body, flag, true)` calls in `06_ALC_Physics.lua` (`syncBodyCrashGuard`) and `08_ALC_Ballistics.lua` (`onShot`) with `F.setBodyGodMod(body, enabled)`, which prefers 1-arg `setInvulnerable(boolean)` first (preventing `Role.hasCapability` from clearing `GOD_MODE` on MP servers), falls back to 1-arg `setGodMod(boolean)`, and throttles re-probing in non-debug SP.
  - Integrated with **Project A-Life 1.5.6** `ProjectALife.CrashGuard.arm("caravan")` so seated bodiless NPCs remain protected against `BaseVehicle.damagePlayers` `BodyDamage` crashes in non-debug SP on PZ 42.23+ (plus a self-restoring `PlayerDamageFromCrash` fallback if an older Project A-Life build without `CrashGuard` is installed, with `ModData` recovery on reload).
  - Guarded `F.syncBodyCrashGuard` against running on MP clients (`isClient()`), preventing client-side `GOD_MODE` leaks on lead physics vehicles.
  - Full compatibility audit against **Project Zomboid 42.23.0** (`bda9fe80f6`, 18,382 Java methods / 5,121 item scripts / 241 vehicle scripts) and **Project A-Life 1.5.6** (all 114 referenced API targets & 35 hook signatures verified).

## New in 0.8.4

- **New live Sandbox frequency & heavy-modpack load controls (`sandbox-options.txt`, `00_ALC_Core.lua`, `ALC_Director.lua`, `ALC_Spawn.lua`, EN/RU/CN/CH):**
  - `MaxRenderedCaravans` (`1–4`, default `1`, previously hardcoded `3`): limits how many caravans materialize near players simultaneously while others wait in the lightweight offline ledger.
  - `MaxRenderedVehicles` (`1–12`, default `4`, previously hardcoded `8` with Unit-2 overflow): strict hard cap on total materialized caravan vehicles on the road at once (also enforced in `D.found` and across Unit 1 / Unit 2).
  - `RenderCooldownSeconds` (`15–3600`, default `180`, previously hardcoded `15` s): minimum real-time pause between caravan encounters near players (plus half-cooldown breathing room after a convoy leaves).
  - `HostileSharePercent` (`0–100`, default `30`): controls the target share of hostile raider caravans when `AllowHostile` is enabled (prevents Project A-Life's early-game 4× hostile weight from flooding roads with bandits).
  - `RespectALifePopulationCap` (default `true`): defers caravan materialization and raider ambushes cleanly in the offline ledger whenever Project A-Life is at its active NPC cap (`Population.capacityUsed` vs `Settings.current.maximumHostileActors`) or has a busy `DebugService.queue`, preventing spawn spikes and crashes in heavy modpacks.
  - Expanded `FoundIntervalMinutes` from `1–60` to `1–480` minutes (up to 8 real hours) and dialed defaults to calmer values (`MaxCaravans = 3`, `FoundIntervalMinutes = 15`, `MaxVehicles = 3`, `Crew = 3–6`, `OfflineSpeedPercent = 250`). Lowering `MaxCaravans` or changing `FoundIntervalMinutes` mid-save now applies live within 2 seconds.
- **Spawn-burst bugfixes & compatibility (`ALC_Director.lua`, `09_ALC_Radio.lua`):**
  - Fixed `D.eventCaravanTick` ignoring `MaxCaravans` and rolling on the very first tick after load; event checks now respect `MaxCaravans`, scale with `FoundIntervalMinutes`, and avoid double-founding with regular caravans.
  - Fixed `D.countRendered` to include planned vehicles of in-flight `"rendering"` caravans so concurrent renders cannot exceed `MaxRenderedVehicles`.
  - Respected Project A-Life's global `Settings.current.hostileEnabled == false` in `D.factionRows` and `D.armAmbush`.
  - Audited against **Project Zomboid 42.22.2 / 42.23.0-RC3 Pre-Release** (`ModStorage`-compliant `ALifeCaravans` ID, zero forbidden file I/O, added belt/hotbar `getAttachedItems()` walkie-talkie scan in `09_ALC_Radio.lua`) and **Project A-Life 1.5.4** (all 40/40 API hook targets verified).

## New in 0.8.3

- **Fixed recurring `KahluaException: A teammate is no longer loaded.` console spam (`ALC_Spawn.lua`):**
  - Added pre-flight validation (`S.validateCreateCrew` + `findCreateNpc`) inside the `DrivingLifecycle.create` wrapper so missing/dead/stale drivers or passengers cleanly defer as `(nil, reason)` instead of raising Kahlua `error()` inside `ALifeDrivingCrew.lua:55` (which Kahlua logs to `console.txt` even under `pcall`).
  - Automatically invalidates stale 200 ms `DrivingDemo.npcIndex` / `npcMemo` misses before failing a lookup.
  - Hardened `S.recrew` to revalidate passengers before and after `S.releaseCar`, refresh `boarded` flags against `car:getCharacter(seat)`, drop unloaded/dead passengers cleanly, and roll back `S.releaseCar` (preserving `restoredRiders` state) if session creation fails.
  - Fixed `VehicleArrivalSites.find` and `VehicleArrivalVehicle.create` wrappers to forward varargs (`script`, `color`) when `S.pending == nil` for non-caravan A-Life 1.5.4 vehicle arrivals.
  - Verified on **Project Zomboid 42.22.2 + Project A-Life 1.5.4** (`528/528` offline assertions + 5-stage live SP test with `0` `KahluaException`).

## New in 0.8.2

- **Critical Supply Drop & Barter item protection (`09_ALC_Radio.lua`, `05_ALC_Trade.lua`):**
  - Fixed a bug reported by `@PriestSmokey` where ordering a Roadside Supply Drop could consume equipped/hotbar weapons, knives, handheld radios, or keyrings as barter credit.
  - Hotbar/attached items (`isAttachedItem` / `getAttachedSlot >= 0`), hand items, keys/keyrings, containers, radios, weapons, loaded firearms, clothing, writing utensils, favorites, and equipped gear are now strictly protected. Automatic supply-drop credit spending only consumes cash (`Base.Money`, `Base.MoneyBundle`) and safe unprotected food/medical/consumable barter commodities.
  - Fixed `inspectDevice` so dead-battery walkie-talkies (`power <= 0.001`) are properly rejected.
- **Project Zomboid 42.22.2 & Project A-Life 1.5.3 compatibility (`03_ALC_Roads.lua`, `ALC_Spawn.lua`, `04_ALC_Convoy.lua`, `06_ALC_Physics.lua`, `02_ALC_Vehicles.lua`, `ALC_Cargo.lua`):**
  - Integrated with Project A-Life 1.5.2/1.5.3 modules (`CarSweep`, `CarOffline`, `CarWatchdog`, `CarBrain`, `DrivingBoarding.seatResult`, `DrivingLifecycle.carseatRelease`, `DrivingBrakeRelease`, `HeliModels`) and resolved the `cars8_site_rim` / `Cars9.streetSite` / `VehicleArrivals.minSiteTiles` spawn deadlock on highways.
  - Replaced 11 removed/renamed Build 42.22.2 item and vehicle IDs (`Base.WaterBottle`, `Base.WaterRationCan`, `Base.WalkieTalkie4`, `Base.CigarettePack`, `Base.Coffee2`, `Base.Flour2`, `Base.Bullets357Box`, `Base.PotatoBagSeed2`, `Base.CabbageBagSeed2`, `Base.VanAmbulance`) and updated roadside refuel/repair (`ALC_Cargo.assistRepair`) to drain B42 `FluidContainer` gas cans cleanly.
- **Additional fixes (`00_ALC_Core.lua`, `ALC_RadioServer.lua`, `ALC_Director.lua`, `ALC_Interact.lua`, `ALC_Client.lua`, `ALC_RadioWindow.lua`):**
  - Fixed `NightTravelPenalty` Sandbox normalization (`/ 100`), atomic `claimSupplyDrop` inventory delivery check, localized SOS `distressTick` radio broadcasts, `threaten` extortion item delivery, `Claim Supply Drop` context menu visibility alongside convoys, F9 hotkey pause/menu/chat focus guard, and `ALCRadioWindow:prerender()` 500 ms scan cache.

## New in 0.8.1

- **Complete Chinese localization (`Translate/CN` & `Translate/CH`, EN/RU/CN/CH parity):**
  - Added full Simplified Chinese (`CN`) and Traditional Chinese (`CH`) translations across `IG_UI.json`, `Sandbox.json`, and `UI.json`, plus [README_CN.md](README_CN.md) and Steam Workshop CN/CH store pages.
  - Vanilla Project Zomboid Build 42 includes built-in `CH` font glyph coverage out of the box; `CN` provides Simplified Chinese text.
  - No `.lua` runtime files were changed from `0.8.0`.

## New in 0.8.0

- **Project A-Life 1.5 / 1.5.1 compatibility & organized multi-car convoys (`ALC_Spawn.lua`, `02_ALC_Vehicles.lua`, `00_ALC_Core.lua`).**
  - Integrated with Project A-Life 1.5.1's `CarLife`, `CarLifeServer`, `Cars2`, `VehicleEvasion`, and `RadioReserved` modules: A-Life foot squads never claim or break into parked caravan vehicles during roadside stops, and the Caravan radio channel automatically steps past any frequency reserved by Project A-Life.
  - Since lone survivor cars are now driven by Project A-Life 1.5's `CarLife`, Caravans now defaults to **organized 2–4 vehicle convoys** (`MinVehicles = 2`, `CrewMin = 4`, configurable in Sandbox). No Java agent or `ZombieBuddy` installation is required.
- **101.6 MHz Caravan & Trade Net (`09_ALC_Radio.lua`, `ALC_RadioServer.lua`, `ALC_RadioWindow.lua`, `ALC_Map.lua`).** Merged the best features of *A-Life: Airwaves & Contracts* directly into Caravans:
  - Dedicated **101.6 MHz Caravan & Trade Net** registered in vanilla `ZomboidRadio` / `DynamicRadio` (audible on Walkie-Talkies, HAM Radios, and Vehicle Radios) plus an in-game broadcast log and overhead `HaloText` notifications.
  - Custom 3-tab **Caravan Radio & Supply Dispatch window (`ALCRadioWindow`)** opened via hotkey **F9** (configurable in `Options → Mods`), right-clicking any radio, or clicking **Radio Dispatch (101.6)** inside the Convoy Contact Window.
  - **Hail Nearest Caravan by Radio:** call the closest friendly trading convoy on `101.6 MHz` to hold position (or route toward you) and broadcast its coordinates.
  - **Roadside Supply Drops:** spend cash or barter goods to order 5 types of supply crates (**Medical**, **Ammo**, **Fuel & Repair**, **Tools**, **Rations**) delivered to a nearby road point.
  - **Town Market & Road Intel + Auto Map Notes:** request a regional shortage bulletin showing which towns pay **+35% higher barter credit** for scarce goods, with automatic `WorldMapSymbols` notes when carrying a pen or pencil (`Base.Pen`, `Base.Pencil`).

## New in 0.7.2

- **Multi-car convoy crew ownership & safe boarding (`ALC_Spawn.lua`, `ALC_Crew.lua`, `ALC_Director.lua`, `04_ALC_Convoy.lua`).** Fixed a bug reported by `@PriestSmokey` where survivors in a 2+ vehicle convoy could exit the lead car, leave it behind, and die while trying to board the second car:
  - Each vehicle in a convoy now remembers its own assigned home crew (`caravan.carCrews`); follower cars never claim the lead car's driver or passengers while the lead car is still a working convoy vehicle, and recrew requests process in convoy order (lead car first).
  - Non-combat roadside stops (`roadside_inspection`, `scavenge_stop`, `safehouse_visit`) now keep each survivor's dismount target beside their own assigned car instead of walking down the road to another vehicle in the convoy.
  - All vehicles in a convoy hold formation (`speed = 0`) while any car in the group is boarding or exiting, moving cars brake to a stop before boarding begins, caravan vehicles no longer run over friendly caravan NPCs on foot (`VehicleRules.strike` guard), and brief curb/corpse bounces no longer trigger a false tilt abort.
- **Armored KI5 vehicle spawn chance & salvage condition settings (`02_ALC_Vehicles.lua`, `ALC_Lifecycle.lua`, `sandbox-options.txt`).** Added two live-polled Sandbox options requested by `@PriestSmokey`:
  - `ArmoredVehicleChance` (`0–100%`, default `25%`): controls how often caravans spawn armored or tactical vehicles (such as KI5 armored cars, Humvees, SWAT trucks, MRAPs, or military trucks), falling back to standard unarmored vehicles (`0` disables armored vehicles completely).
  - `TrophyVehicleCondition` (`10–100%`, default `40%`): caps the part, battery, and fuel condition left on caravan vehicles after their entire crew is wiped out (with extra battle wear on armored vehicles) so defeated convoys leave battle-damaged salvage rather than pristine free armored cars (`100` keeps full condition).

## New in 0.7.1

- **Regional town supply & demand economy (`07_ALC_Market.lua`, `ALC_Economy.lua`).** Towns on the road graph now track shortages and surpluses across Medical, Food, Ammo, Fuel, and Tools. Convoys route toward shortages, display their destination's demand in the contact and trade headers, pay **+35% higher barter credit** for scarce goods, and replenish town reserves upon real arrival.
- **5 distinct special Event Caravans (`trade_fair`, `medical_aid`, `supply_drop`, `refugees`, `scavenger_haul`).** Trade Fairs (up to 12 stock items and +15% buy rates), Medical Aid convoys (large medical stock and free field treatment), Military Supply Drops (+120 escort bonus), Refugee Convoys (relief supply donations for high faction favor and rewards), and Scavenger Hauls (tools, fuel, and salvaged gear) now feature unique stock pools, dialogue, map badges, and services.
- **Physical trunk cargo & roadside field services (`ALC_Cargo.lua`, `ALC_ContactWindow.lua`).** Caravan trunks (`TruckBed`, `Trunk`) are populated with physical cargo on spawn, and crews react if a player loots their trunk without trading. New buttons in the Convoy Contact Window let players **Help repair / refuel** broken-down convoys for cash & favor, request **Field first aid**, **Donate supplies**, **Service their own vehicle** (fuel top-up & engine patch), and request **Road intel**.
- **Bug fixes from Steam Workshop comments:**
  - Fixed `BodyDamage` crash (`IngameState.updateInternal`) with *Collapse - Destructible Buildings* (`@melixrism`) by keeping the seated crash-damage exemption active across all seated states (including braking, halted, and MP servers) and clearing it on exit.
  - Restored firearm/ballistic damage against seated NPCs inside caravan vehicles (`@farleymarley1`): shots damage windows/doors first, reduce seated NPC health, and trigger caravan combat or flee reactions.
  - Filtered modded main battle tanks (`T-90`, `Abrams`, `BTR`, `APC`) and construction machinery out of standard road convoys by default (`@TreeasaurusRex`), with a new `AllowHeavyArmor` Sandbox toggle.
  - Fixed convoys revving and waiting on distant pedestrians with *Jeem Extension*, *Living Factions*, and *Viewpoint* (`@Orion`, `@MiX74P3`).

## New in 0.6.3

- **Eliminated FPS drops when a convoy spawns or drives nearby.** Caravan obstacle scanning (`DrivingRoute.scene`) no longer iterates the entire cell's zombie list (`getCell():getZombieList()`) 50–120 times per second; instead, it reads active A-Life NPCs directly and shares cached collision tiles, edges and world bodies across all cars of the convoy.
- **Faster road scouting and unloaded-chunk guards.** `R.scout` now uses a binary min-heap with a 6 ms frame budget and zero closure allocations, `D.tryRender` and `R.siteNear` fast-fail before scanning 1,369 tiles when a caravan's ledger coordinate is still outside loaded chunks, route extensions are staggered to at most one car per tick, and local zombie threat checks pre-filter by bounding box.
- **Cleaner vehicle physics and frame-spike resilience.** Suppressed redundant `applyImpulseGeneric` calls on parked, coasting or physics-inactive vehicles (cutting native console log I/O spam), refreshed `checkSurroundingChunks()` across chunk boundaries so NPC-driven cars do not freeze into `isStatic` state, and clamped frame-hitch `dt` spikes so chunk loading or GC pauses do not trigger emergency brake/reset loops.

## New in 0.6.2

- **No more back-and-forth U-turn loops or sudden stalls on clear roads.** Road scouting now combines path cost and heading constraints, stops cleanly at unloaded chunk boundaries instead of detouring backward into loaded tiles, merges short tail stubs, and skips intermediate graph goals already passed or bypassed by road curves. Same-convoy vehicles and non-blocking roadside pedestrians no longer trigger reverse obstacle maneuvers, and convoy formation speed is no longer overwritten by upstream escape ticks.
- **Reliable parked-brake release and true stopped state.** Distant unloaded chunks no longer block local wheel-brake release at departure; when a caravan car parks or halts, a pure-Lua `parkBrake` step clears the controller's regulator gas state (`isGasPedalPressed() == false`) and engages parking brake force so parked cars do not creep and `BaseVehicle:isStopped()` is accurate.
- **Crews dismount for pinned combat and roadside stops, then re-board reliably.** When a caravan car is pinned by zombies (`>= 8s` without progress under contact), the crew dismounts to fight and automatically re-boards once clear. Roadside inspections, scavenging stops and friendly safehouse visits also dismount crews onto the road and queue immediate re-boarding on resume; cancelled approach walks retry automatically, and hailed caravans resume early if the player walks away.

## New in 0.6.1

- **No ZombieBuddy or Java agent installation required.** Caravans now handles singleplayer vehicle authority (`BaseVehicle:authorizationChanged`), save/reload physics wake (`checkSurroundingChunks` / `setPhysicsActive`) and parked wheel-brake release entirely in Lua (`06_ALC_Physics.lua`). The bundled `ALifeCaravans.jar` bridge and the `ZombieBuddy` dependency in `mod.info` have been removed.
- **Immediate physics preparation on spawn and reboarding.** Newly rendered and re-crewed caravan sessions prepare local vehicle physics as soon as the convoy entry is published, avoiding premature authority loss on the first client tick.
- **Vanilla car-crash NPE guard for seated NPCs.** In Build 42.21, `BaseVehicle.addRandomDamageFromCrash` assumes every seated passenger has a `BodyDamage` object, which is `null` on `IsoZombie`-backed A-Life NPCs. Seated bodiless crew now receive the engine crash-damage exemption while actively driving and clear it on release or exit.

## New in 0.6.0

- **Leave after arrival.** A new trip discards the previous route tail; restart trims already-reached/duplicate waypoints. Silent A-Life departure refusals are no longer counted as a successful start. This fixes a stationary-car loop reproduced with two clients.
- **Dead crews leave loot, not ghost caravans.** The director checks confirmed crew deaths even while parked or fighting. A fully defeated caravan loses its map marker, context actions and open trade/contact windows. Its physical cars, bodies and cargo remain. A missing/unloaded NPC is not considered dead; one surviving crew member keeps the caravan active. A car occupied by a player is not released until the player leaves.
- **React to nearby zombies.** Same-floor zombies close to the actual car prompt departure and real reboarding when necessary. The old wide-area horde stop is removed; a distant crowd no longer creates repeated three-minute stops. Active scripted ambush combat still has its own resolution. This uses the existing Living World setting.
- **Stop the error loop.** Safehouse inspection now calls the actual Build 42.21 square-based API. This fixes the repeated exception found in the supplied coop logs.
- **Roadside exchange and contact panels.** Item icons, separate searches, quantity controls, a persistent basket and clear cost/offer/balance feedback; resize and controller controls. A new contact panel groups convoy actions and shows live crew status and cargo. Optional Jeem Extension supplies its public colour palette; the layouts and code are original.

## What you can do

- **Meet faction convoys:** military, police, rescue crews, traders and raiders; named leaders and callsigns, 3–8 NPCs and up to four vehicles. Vehicle mods are considered through the loaded vehicle definitions; wrecks and trailers are excluded.
- **Find them on the map:** coloured car markers on the world map and minimap, with headings and callsigns. Marker visibility and labels are personal settings.
- **Flag them down:** right-click near a caravan, honk or flash headlights three times. Their response depends on stance. Ask for news, more waiting time or departure.
- **Barter:** cash or goods, faction-specific stock and favor-based prices. The world owner validates and exchanges the actual items; clients receive replicated inventory and a receipt. Equipped/favorite items, filled bags and loaded firearms are protected from sale.
- **Use a controller:** caravan context discovery is supported; in the trade window, A selects quantity, left/right switch columns, up/down select rows, X trades, Y clears and B closes. Split-screen interactions retain the initiating player's slot.
- **Ride or escort:** ask for a free seat or accept a destination escort contract. Cars carrying players are protected from routine removal. Ordinary escort contracts are separate from SOS rescue.
- **Answer SOS:** accept a friendly ambushed convoy's rescue, stay close and cover genuine NPC-driven escape. Defaults require 80 tiles and at least 30 seconds of movement; success awards +3 favor once. Accepting alone, offline ledger movement and teleport jumps do not earn the reward.
- **Face consequences:** threatening civilians can yield one item before they flee; military, police and raiders can fight. A paid raider toll grants a temporary truce. A-Life reputation and EN/RU/CN/CH radio/dialogue remain part of the encounter.

## Crews should return to their cars

A usable car is no longer treated as abandoned merely because its driving session ended or its crew stepped outside. The director watches for unexpected exits, lets crews regroup after combat, and retries real boarding when a body, door or network owner is temporarily unavailable. Surviving crew are allocated across cars without claiming the same NPC twice; an available survivor can replace a dead driver.

A replacement driver receives the vehicle key through A-Life's official key service. If that grant is temporarily unavailable, the existing session is preserved for retry instead of being released prematurely.

If A-Life removes a dead NPC passenger and ends its driving session, the surviving crew can reconnect around a seated player. Recovery requires confirmed crew death, matching NPC identities, an owned stopped vehicle and explicit mixed-seat permission; it never takes over a human driver's seat.

Temporary inspection/breakdown stops and roadside activity should finish with boarding and departure. Truly unusable cars or a dead crew can still leave a vehicle behind. Recovery uses A-Life's boarding and driving, not vehicle teleportation, and cannot guarantee passage through every physical obstruction.

Save/reload recovery also preserves a seated player instead of deadlocking the crew behind the occupied-car protection. It restores surviving NPC ownership, wakes parked native vehicle physics when needed and resumes genuine driving. Generated routes retain all their bounded goals (up to 61), instead of truncating the client's route at 40.

## Requirements and installation

- **Project Zomboid Build 42.22.2** and **Project A-Life 1.5.3** are the verified target for 0.8.2. Keep A-Life Driving enabled. Later dependency/game versions require their own verification.
- [Project A-Life [ALIFE NPCS]](https://steamcommunity.com/sharedfiles/filedetails/?id=3803984183).
- [A-Life: Factions Expanded](https://steamcommunity.com/sharedfiles/filedetails/?id=3813871509) is optional, but recommended for the full experience.
- [Project A-Life – Jeem Extension](https://steamcommunity.com/sharedfiles/filedetails/?id=3806944055) is optional, but recommended for the full experience; its public palette integrates with the new windows.
- Every player and the server need the same mod/dependency versions. Load `ProjectALifeNPCs;ALifeCaravans`, then restart after an update. No Java agent or `ZombieBuddy` installation is required. Use the published package's existing directory layout rather than mixing files from different releases.

## Settings and use

Host settings are under **Sandbox > A-Life: Caravans**; personal menu, notice and map settings are under **Options > Mods**. Defaults include five caravans, 35 km/h cruising, up to four cars, a 180-second hail stop and 120/200-tile appearance/release distances. Sandbox also controls ambush/SOS rules, event caravans, scavenging, inspection stops, refuelling, cargo, weather and other world activity. Features can be disabled independently.

Right-click within about 18 tiles of a caravan to interact. Trade and ride requests normally require it to stop first. A caravan waiting for unloaded terrain or retrying a blocked boarding path may remain stationary for a while; this is not by itself evidence that its crew has abandoned it.

## How the world simulation works

- **Distant travel is approximate.** The ledger follows A-Life's town/road graph and interpolates between graph points. A faraway map marker is not a recording of a physical car precisely following every road bend; it can appear to cross terrain between coarse nodes.
- **Nearby travel is physical.** Loaded road tiles supply local routes; A-Life drives actual vehicles with collision, formation, steering and boarding. Unloaded terrain and obstacles can make them wait.
- **The world owner controls records and inventory.** SP owns its world directly; an MP server owns the ledger and exchanges. A-Life assigns driving simulation to clients in multiplayer.
- **Compatibility is limited in scope.** Pure-Lua vehicle physics adapters (`06_ALC_Physics.lua`) handle the required NPC-vehicle compatibility, parked-body wake, brake release and seated crash-damage guard without any Java agent. The add-on does not redistribute A-Life source code. Persistent caravan records are reconciled with surviving cars and crews on load, including cars carrying a player.

## Verification

[0.8.0 current-source report](TEST_0.8.0.md). Earlier verification remains in [0.7.2](TEST_0.7.2.md), [0.7.1](TEST_0.7.1.md), [0.6.3](TEST_0.6.3.md), [0.6.2](TEST_0.6.2.md), [0.6.1](TEST_0.6.1.md), two-client MP evidence in [0.6.0](TEST_0.6.0.md), and passenger save/reload and driver replacement evidence in [0.5.0](TEST_0.5.0.md).

Developer checks: `python tools/run_test.py` (517 assertions) and `python tools/pz_loadcheck.py`.

## Current limits

- At most four cars per convoy; no trailer towing.
- Distant markers follow the coarse graph, not exact road geometry. Physical driving requires loaded terrain.
- NPC recruitment and player-created caravans are **not shipped features**; incomplete commands refuse instead of removing crew or reporting a false success.
- SOS currently means covering an ambush escape, not repairing vehicles, treating NPCs or transporting refugees.
- Recovery uses real turning/reversing/replanning and is not necessarily immediate. Multi-client ownership handoff, combat balance, long rider journeys, extended sessions and vehicle-mod combinations need broader coverage.

## Credits

**Vice / Project A-Life:** NPCs, driving, arrivals, road graph, Knox County Radio and dialogue. **Minidoracat / MiniMap - AutoDrive for B42 (MIT):** studied for road-following, waypoint and stuck-recovery ideas; its code was not copied. Development uses AI assistance, with direction and testing by druid.

Jeem Extension and A-Life: Living Factions were studied and loaded in the joint compatibility lab. No third-party code or assets are bundled.

© 2026 druidqwerty. Released under the MIT License. Project A-Life by Vice.
