# 14 — Physics & Collision Optimization

**Phase:** Roadmap Phase 3.8 (MEDIUM priority; first pass from static evidence)
**Data sources:** `Cyberpunk2077.exe` string scans passes 3–4; [exe-matched-strings-part3.txt](../exe-matched-strings-part3.txt), [exe-matched-strings-part4.txt](../exe-matched-strings-part4.txt).

---

## 1. Physics Backend Pin: PhysX 3.4.2 (Verified Static)

Source path leak + API strings at offsets ~70.0 MB in the exe:

- `d:\r6.main\dev\external\physx342\physx_3.4\source\physxextensions\src\serialization\xml\snxmlmemorypool.h` (70006128, part3:158) — **PhysX 3.4.2** extension library, dev branch `r6.main`.
- `PxRigidBody`, `RigidBodyFlags` (70008632, 70000488), `PxRigidBodyExt::updateMassAndInertia` / `setMassAndUpdateInertia` / `addForce methods...eACCELERATION or eVELOCITY_CHANGE` (70008840–70008944) — serialized rigid-body flags + mass/inertia update paths.

Evidence: **Verified static** (version-pinned path).

## 2. Batched Raycast/Sweep Query Pipeline (Verified Static)

Two-phase batched PhysX queries at 71886368–71886504 (part3:80–83):

```
Batched_RaycastN_Preprocessing   (71886368)
Batched_SweepN_Preprocessing     (71886440)
Batched_RaycastN_Processing      (71886472)
Batched_SweepN_Processing        (71886504)
```

**Interpretation:** N-ray casts are split into *preprocessing* (gather query list, sort/package — likely by ray origin or AABB to exploit coherence for the broadphase) and *processing* (dispatch to PhysX `scene::queryRT`-style batch API). Cross-ref doc 08 §batched physics queries; this confirms the phase structure. Also `Audio/BatchRaycastResolverCall/GetResults` (74721848, 74721928) — the **audio system issues its own batched raycasts** for sound occlusion/reverb resolution rather than piggybacking on gameplay queries.

## 3. Broadphase Tiers Across Systems (Verified Static)

`Broadphase` hits cluster into three domains:

| Domain | Strings (offsets) | Notes |
|---|---|---|
| Render visibility | `Vis/Broadphase_Rasterize` (77281448), `CameraShowOccluderBroadphaseRange` (77486184) | docs 01/10 |
| NPC targeting AI | `TargetingSystem::Tick_UsersBroadphase`, `BroadphaseCreateLoSParams`, `BroadphaseFrustumTests`, `BroadphaseGatherLoSData` (75549864–75549960) | Frustum-test coarse pass before per-user LoS raycasts — same batched-ray infrastructure (§2) likely reused |
| Vehicles / collision | `vehicles.npc_collision.playerVehicleBroadphasesScale` (75626416) | TweakDB-tunable scale for the player-vehicle collision broadphase → **broadphase extent adapts to vehicle speed** ("scale" of the query region; Strong inference: larger at high speed to avoid missed collisions) |

No `Narrowphase`/`SleepingBody`/`PhysicsLOD` string hits — negative result recorded (pass 4 keywords). Physics LOD likely exists inside cooked resources/TweakDB rather than exe symbols. **Unknown → runtime/dump target.**

## 4. Foliage Destruction & Dynamic Collision

From part3 foliage family:

- `base\physics\foliage_destruction.foldest` (@72799768 region, path string) — dedicated **.foldest resource format** for destructible foliage.
- `FoliageDestruction_Initialize`, `FoliageBakedDestruction`, `FoliagePhysicalDestruction`, `DT_FoliageDestruction` (71853496–74081552) — three destruction modes: **baked** (precomputed), **physical** (runtime rigid bodies), table-driven.
- `m_foliageLocalBounds`, `Foliage Compiled Resource` (72838512) — local bounds for cheap destruction culling; compiled resource = cooked per-profile data.

## 5. Crowd Collision & Obstacles (cross-ref doc 08 crowd section)

- `Crowd Obstacle` (76339448), `CrowdWalkable`, `m_allowCrowdOnPath` (74903160), `DisableCrowdNullArea` / `EnableDynamicCrowdNullArea` (75752840–75752864) — crowd navigation uses area/obstacle proxies instead of per-agent physics; `HasCrowdStaticLOD` (75112848) confirms crowd member LOD tiering.
- `worldTrafficSyncPointDefinition` (@74146176) — traffic sim sync points on the timeline (vehicle AI).

## 6. Ragdoll / Pose Memory

- `Components/Ragdoll/PoseCacheInfo` (74141384, part4:53) — ragdoll poses cached per component (`PoseCache`), supporting cheap ragdoll→animation transitions without recomputation. Cross-ref doc 09 §animation.

## 7. Open Questions for Runtime Verification

1. Dump PhysX scene query stats during a combat scene → batched ray count/size distribution; confirm preprocessing sort order.
2. Measure `playerVehicleBroadphasesScale` effect (RE or TweakDB read) at different speeds.
3. Find physics LOD evidence in cooked entity resources (`basegame_4_gamedata` / W2OLR parse targets).
4. Confirm foliage destruction body budget: max active rigid bodies when scattering destructible bushes.

## Source Index

| String | Offset | File |
|---|---|---|
| PhysX 3.4.2 path leak | 70006128 | part3:158 |
| PxRigidBody family | 70000488–70008944 | part3 (pass-4 file lines 215–218) |
| Batched_RaycastN/SweepN phases | 71886368–71886504 | part3:80–83 |
| Audio batch raycast resolver | 74721848, 74721928 | part3:68–69 |
| Targeting broadphase family | 75549864–75549960 | pass4 file lines 272–275 |
| Vehicle broadphase scale | 75626416 | pass4 file line 289 |
| Foliage destruction family | 71853496–74081552 | part3:79, 219–229 |
| Ragdoll pose cache | 74141384 | pass4 file line 53 |

*All offsets are byte offsets into `bin\x64\Cyberpunk2077.exe`.*