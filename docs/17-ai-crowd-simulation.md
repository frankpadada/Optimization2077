# 17 — AI & Crowd Simulation

Phase 3 area: how CP2077 simulates hundreds of pedestrians and vehicles in Night City without melting the CPU. Crowd/traffic is one subsystem with a shared data model (lanes, slots, spots) but three cost tiers: full agents, stub-controlled crowd members, and instanced/baked crowds.

## Data sources

- `exe-matched-strings-part2.txt` + `part3.txt`, keyword groups `Crowd`/`crowd`/`Traffic` (209 matches reviewed in full)
- Cross-references: doc 02 (LOD), doc 04 (streaming), doc 14 (physics broadphases, batched raycasts)

---

## §1 — World nodes define the crowd/traffic simulation space

Crowd and traffic are driven by **world graph nodes** placed in cells — not by per-entity scripts. Verified static: node class names appear as serialized type strings next to `worldTrafficSplineNodeInstance`, i.e. part of the world persistence layer (same machinery as doc 04's cell streaming).

| Node | Offset | Role |
|---|---|---|
| `worldTrafficSplineNodeInstance` | 74153008 | Road lane splines — navigation graph for traffic |
| `worldTrafficCollisionGroupNodeInstance` | 74153040 | Collision grouping for vehicle traffic queries |
| `worldTrafficPersistentNodeInstance` | 74161672 (+ `World/TrafficPersistentNodeInstance/Initialize` @74161624) | Persists spawned vehicles across streaming boundaries |
| `worldTrafficCompiledNodeInstance` | 74170216 | Precompiled (cooked) traffic node data |
| `worldTrafficSpotNodeInstance` | 74963424 | Spawn/park spots; `AISpotNodeInstance_BindToNearestTrafficSource` @74367912 binds AI spots to the nearest source |
| `worldCrowdAreaNode` / `Crowd Area` | 72832560 / 72832624 | Region where crowds may spawn |
| `worldCrowdNullAreaNode` / `Crowd Null Area` | 72832512 / 72832584 | Regions suppressing crowd spawns (roads, plazas) — has its own collision data (`worldCrowdNullAreaCollisionHeader/Data` @74148912/968) |
| `worldCrowdParkingSpaceNode(Instance)` | 72832400 / 75742760 (+ compiled variant 75746392) | Workspots where crowd members stand/idle; `CrowdMemberComponent::WorkspotUsage` @75270528–664 manages reservations |
| `worldCrowdPortalNode(Instance)` | 74192704 | Stream-boundary transfer points — crowd agents are re-created/teleported as the player crosses cells (same idea as doc 04 cell streaming, for actors) |

**Interpretation.** Traffic navigation is a lane-spline graph compiled into cooked data (`TrafficCompiled`, `PoolTrafficPersistentLanes`), so pathfinding cost at runtime is slot/spline lookup, not A*. Null areas and parking spaces are authored spatial data, letting the designer carve walkable-vs-road space without code. **Label: Strong inference** (node names + collision headers); **Verified**: strings/offsets above.

## §2 — TweakDB record model: crowds are data-driven

Crowd behavior is fully TweakDB-record driven — a single `CrowdMemberSettings` record per template, with appearance name lists and slot movement patterns:

| Record / field | Offset |
|---|---|
| `CrowdSlotMovementPatternBase(_Record)` | 72956184–968 (gamedata variant) |
| `CrowdSlotMovementSettingsBase(_Record)` | 73033848, 73036328–36 |
| `CrowdMember` / `CrowdMemberSettings(Handle)` | 73248008–032 (`.crowdMemberSettings` @73253496) |
| `CrowdAppearanceNames` + Count/Item/Contains accessors | 73248664–752 (`.crowdAppearanceNames` @73254480) |
| `IsLightCrowd` / `.isLightCrowd` / `.isCrowd` | 73250832, 73255184, 73254960 |
| `CrowdSettingsPackageBase(_Record)` | 73293696–736 (gamedata variant) |
| `ChanceInCrowd` / `.chanceInCrowd` | 73318472, 73321888 |

Creation-side registry (`game*` scriptable types): `gameCrowdCreationData(MergeMode/Index)` 75741056–128, `gameCrowdTemplateEntry(Phase)` 75741176, `gameCrowdCreationDataRegistry` 75745640 (`m_crowdCreationRegistry` 75755152), `gameCrowdEntityReuseEvent` 74513944 — entities are **reused** when a crowd despawns rather than destroyed.

**Optimization angle.** Appearance = name into a shared table (mesh/clothes variants loaded once per appearance, deduped across the whole city); `ChanceInCrowd` gives statistical spawn weighting instead of authored lists; entity reuse events mean zero allocation churn at population turnover. **Label: Strong inference**; record names Verified static.

## §3 — LOD tiers: light crowd, stub controllers, instanced crowds

Three-tier simulation cost ladder, all Verified as strings:

1. **Full agent** — animation graph driven. `m_useCrowdAnimationGraph` @75967600, `AIbehaviorShouldEnterCrowdConditionDefinition` @75919096 (`gameInCrowd`/`gameOutOfCrowd` states 75270992–75271024, `WasForcedToEnterCrowd` @75377056).
2. **Stub controller** — cheap surrogate entity stands in for the full AI while out of focus:
   - `CrowdSystem_UpdateStubCtrls` / `_Vehicle` / `_Pedestrian` @75760784–856 (separate update loops per class)
   - `GetCrowdStubsEntitiesIDs` @71486120, `GetBasicCrowdInfo` @71485656 — stubs expose only basic info to other systems
3. **Instanced / baked crowd** — no simulation at all:
   - `BlobCrowd` @72799280 (blob = aggregate mass movement)
   - `AnimationPersistentDataSystem_InstancedCrowdBlend` @75521104, "Instanced Crowd Control" / `questInstancedCrowdControlNodeDefinition` 76498096–120
   - `m_useAnimCommandsForCrowd` @71960032 + MTA_* command set (below) — crowd members driven by *animation commands* instead of a full anim graph

LOD flags: `IsLightCrowd` 73250832, `HasCrowdStaticLOD` 75218472 (crowd members have static LOD meshes — ties into doc 02), `StrictCrowdLodsEnabled` 73894288 (quality setting forcing the cheaper path).

### MTA_* animation commands (Verified, @71974272–71974608)

A closed vocabulary of ~11 crowd locomotion moves replaces per-agent state machines:
`MTA_CrowdHardStop`, `MTA_CrowdSprintStop`, `MTA_CrowdRelaxedStop/Start`, `MTA_CrowdMove`, `MTA_CrowdMoveStairs`, `MTA_CrowdMoveSlopes`, `MTA_CrowdDirectionalStartFast`, `MTA_CrowdFleeStartMotion/Idle`, `MTA_CrowdFleeStopFront/Back`.
Feeder features: `animAnimFeature_Crowd` / `_CrowdLocomotion` 72219776, `crowd_locomotion` 72219720, `m_isCrowd` 72219744, `crowdAnimFeature` 76103680.

**Interpretation.** This is the classic REDengine crowd pattern: locomotion is a tiny command language; pose blending happens in a shared system (`InstancedCrowdBlend`) instead of N anim graphs ticked independently. **Label: Strong inference** (command set + blend-system pairing); strings Verified.

## §4 — Distant crowds: the CommunitySystem pipeline

| Evidence | Offset |
|---|---|
| `CommunitySystem/UpdateDistantCrowd` | 75752712 |
| `PoolGMPL_Population_Crowd` / `_DistantCrowd` (separate pools!) | 74379616 / 74379536 |
| `Traffic/DistantCrowd/Priorities` | 75763376 |
| `CommunitySystem/CrowdVehicleOccupantsHandler/UpdateBucket` | 75753112 |
| `m_distantCrowdOnly`, `questICrowdManager_NodeType` | 76502736, 76502760 |
| `long_distant_crowds` (render setting) | 77234776 |
| `noReducedCrowd` (debug toggle) | 77389096 |

**Interpretation.** A dedicated **CommunitySystem** manages populations at distance: it updates distant crowds on a priority schedule (`Traffic/DistantCrowd/Priorities`, bucket-based occupant handling), keeps them in their own memory pool separate from near-field crowd entities, and quests can spawn "distant-only" variants. `long_distant_crowds` as a render flag suggests LOD-driven draw ranges for the same population. **Label: Strong inference**; strings Verified.

## §5 — Pools: traffic simulation data structures are pooled

16+ named pools (`PoolTraffic*`, 74143584–74144280) — every simulation data structure is a preallocated pool, matching doc 13's CSV-driven pool philosophy:

- Spatial/nav: `PoolTrafficSpots` (74143584), `PoolTrafficSlots`, `PoolTrafficLanes`, `PoolTrafficPersistentLanes` (74144056–74144200... 74143968), `PoolTrafficGrid`, `PoolTrafficNavigation`, `PoolTrafficLookup`
- Movement: `PoolTrafficDynamicMovement{,_Vehicles,_Pedestrians}`, `PoolTrafficCrowdLocomotion/Marbles/Paths/Avoidance` (avoidance = inter-agent collision, i.e. the "marble" separation model)
- Collision: `PoolTrafficStaticCollisions`, `PoolTrafficDynamicCollisions`, `PoolTrafficCollisionMap`
- Debug: `PoolTrafficDebug`

Plus `Crowds.DefaultMovement` 74151904 / `Crowds.DefaultDriving` 75547864 (default profile records) and `base\gameplay\community\crowd.mesh` @75762784 — a shared representation mesh used for crowd pathfinding collision.

**Interpretation.** Traffic sim never allocates at runtime; lanes/slots/spots are slot indices into fixed arrays. This is also why `worldTrafficCompiledNodeInstance` can bake lane graphs per-cell. **Label: Strong inference**; pool names Verified.

## §6 — Memory & population control knobs

| Knob | Offset | Meaning |
|---|---|---|
| `MaxLoadedCrowdAppearancesThreshold` | 75760080 | Cap on how many distinct appearances stay loaded — direct VRAM/memory governor for crowd cosmetics (ties to doc 13 pool budgets) |
| Debug stat string `"Unattached: %u, attached: (%u) %u/s, despawned: %u/s, teleported: %u/s, wasted: %u/s, appearances: %uc+%unc=%u, colorset crowd apps: %u(%u)"` | 75759888 | Live population accounting: attach/despawn/teleport **rates**, appearance cache counts (`c`+`unc` = cached / uncached), colorset dedup — confirms heavy churn management via teleport (portal nodes) and despawn recycling |
| `Overlay/Stats/CrowdDensity` / `CrowdDensity` | 72711080 / 71796752 | On-screen density telemetry hook |
| `CrowdsOnMinimap`, `UpdateCrowdMappin` | 74250176, 75470440 | UI-side crowd tracking cost |

The stat string is the best single runtime-verification target: it exposes despawn/teleport throughput per second — a direct measure of streaming-driven actor churn.

## §7 — Cross-system integration (how crowds stop being free)

Crowd members participate in other systems selectively — each hook is a potential cost center:

- **Physics**: `VehicleSystem_ProcessCrowdCollisions` @75627672, `IsCrowdVehicle` 75650216; `TryEnable/DisableCrowdCollider` 74096912–936 — colliders are toggled per crowd member (off at distance), linking to doc 14's broadphase domains
- **Prevention system** (respawn/policing): `GetPreventionSystemCanSpawnInCrowd` 75720056, `TogglePreventionCrowdSpawns` 75720440, `maxCountPoliceVehicles/PedestriansInCrowd` 75722472/528, `allowTeleportOfPoliceInCrowd` 75732768 — police respawn *inside* the crowd population rather than as new entities (saves entity slots)
- **Gameplay**: `TargetIsCrowd` 73820216, `OnCrowdReaction` / `m_forceCrowdToIgnore` 75270920–936, `CrowdHit`, `questVehicleCrowdHit_ConditionType` 76186436, `questCharacterManagerParameters_SetAsCrowdObstacle` 76338152 (V gets crowd-obstacle physics), influence-map bumps (`GameSystem/InfluenceMap/Bump/CrowdBumpTrigger`, `crowd_bumps` 76048744–76049056)
- **Quality/debug**: `AggressiveCrowdsEnabled` 72837736, `SetCrowdsAggressiveState` 75469824, `UncrowdMultiLaneRoads/OneLaneRoads` 75762688–712 (debug toggles to clear traffic per road class), `m_crowdWhitelist/blacklist` + `m_useCrowd*` 74368816–888, "disable crowd" toggle 75760768

## §8 — Negative results / not found

- No RVO/Recast/Detour class names (avoidance is CDPR's own: `PoolTrafficCrowdAvoidance`, `Marbles`).
- No per-agent pathfinding strings (`Pathfind` hits were vehicle/AI targeting, see doc 14).
- No "Havok Crowd" / physX crowd solver references — crowd avoidance is data-structure based (marble model), physics only for actual collisions.

## §9 — Open questions for runtime verification

1. `Overlay/Stats/CrowdDensity` + the @75759888 stat string: measure despawned/s and teleported/s in Dogtown vs Westbrook crowd hotspots — quantify portal-churn cost.
2. Nsight Aftermath/CPU captures around `CrowdSystem_UpdateStubCtrls_Pedestrian`: stub-vs-full tick ratio at various densities.
3. Does `StrictCrowdLodsEnabled` change appearance load count (watch `MaxLoadedCrowdAppearancesThreshold` stat)?
4. Compare frame cost of "disable crowd" toggle in a dense market area — direct measure of the whole subsystem's share.

## Source index

- `exe-matched-strings-part2.txt`: traffic nodes, visibility (`Traffic/Slot/Visibility` @75547224), InstancedCrowdBlend
- `exe-matched-strings-part3.txt`: all Crowd/crowd + Pool matches (offsets inline above)
- Related: [02-lod-systems.md](../docs/02-lod-systems.md) (HasCrowdStaticLOD), [04-streaming-systems.md](../docs/04-streaming-systems.md) (portal/streaming analogy), [13-memory-and-vram.md](../docs/13-memory-and-vram.md) (pools, appearance budget), [14-physics-collision.md](../docs/14-physics-collision.md) (crowd collisions, broadphases)