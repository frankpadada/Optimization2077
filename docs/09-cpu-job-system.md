# 09 — CPU Job System & Multithreading

**Phase:** Roadmap Phase 3.1 (CRITICAL priority)
**Data sources:** `Cyberpunk2077.exe` static string scans, passes 1–4 → [exe-matched-strings.txt](../exe-matched-strings.txt), [part2](../exe-matched-strings-part2.txt), [part3](../exe-matched-strings-part3.txt), [part4](../exe-matched-strings-part4.txt).
**Honest-yield note:** pass 4's job-system keywords (`JobSystem`, `TaskGraph`, `WorkSteal`, …) produced **few direct hits** — the engine does not advertise its job system through those generic names. The real evidence comes from mangled C++ names and subsystem tick paths scattered across passes. This doc records what was found plus the negative result (which is itself informative).

---

## 1. Negative Result: What CDPR Does NOT Call It

Zero matches in an 83.5 MB exe for: `JobSystem`, `TaskGraph`, `WorkSteal*`, `LoadBalance*`, `ThreadGroup`, `ThreadPool` (as engine symbol), `ComputeDispatch`, `Meshlet`, `HierarchicalZ`, `GPUDriven`. Only Windows API imports matched (`CreateThreadpoolTimer/Wait/Work`, offsets 69816280–69816952, part3:100–114).

**Conclusion:** REDengine's job system uses the **"PoolJobs / Jobs2"** internal namespace (see §2), not conventional industry naming. Any future symbol search must target `cPJob`, `CJobManager`-style or mangled-namespaces rather than generic terms.

## 2. The "PoolJobs" Dispatcher (Verified Static)

Mangled/RTTI strings found in the 7746xxxx region:

| String | Offset | Meaning |
|---|---|---|
| `??;PoolJobs2Dispatcher` (mangled RTTI name prefix `??`) | 77461269 | RTTI type for a **dispatcher** class in namespace/section "PoolJobs" generation 2 |
| `PoolJobs2ParallelForJobEntries` | 77461464 | Pooled descriptor entries for ParallelFor job dispatch |
| `PoolJobs2ParallelForSharedCounterEntries` | 77461496 | Shared atomic counters for dynamic work-stealing-style chunk distribution |
| `::SIsMainThread() && !g_tls_IsDispatcherThread` (mangled member) | 77462344 | Static assertion/log: runs on main thread but NOT the dispatcher thread → dispatcher lives on a worker; asserts via TLS flag |
| `::SIsMainThread()` (standalone assert body) | 71409920 | Companion string of same assertion family |
| `WorkerThreadStackSizeKB` | 77462128 | Configurable per-worker stack size — classic pre-allocated worker pool parameter |

**Interpretation (Strong inference):** a fixed-size worker pool ("PoolJobs") with a dedicated dispatcher thread, ParallelFor helpers over pooled entry arrays, and shared counters for distributing variable-cost chunks. The presence of `SharedCounter` entries implies **dynamic chunk claiming** rather than static partitioning — the closest evidence to work-stealing in this build.

## 3. ParallelFor as an Engine-Wide Primitive (Verified Static)

Parallel execution appears under many subsystem tick labels:

- `Client/UpdateEntityStates[ParallelForWithLock]` (73867080, part4:51) — entity state update forked across workers **with a lock** (mutex-guarded sections; suggests mixed read/write workloads).
- `Server/PreCaptureStateSnapshots[ParallelForWithLock]` (73867160, part4:257) — same for server-side replication snapshot capture.
- `StreamInParallelFor`, `StreamInParallelFor_Epilogue` (72899024, 72899048, part4:267–268) — **parallel streaming-in** with a two-phase epilogue: dearchive/resolve work is forked and finalized after join. Directly supports the doc-04 sector-streaming findings (streaming decompression off main thread).
- `[U]/PopulationSystem/UpdatePoolingFinish` + `Kick` (part3:40–41) — kick/finish split = async population system work dispatched then joined later.

The bracketed `[ParallelForWithLock]` suffix convention shows the engine **labels fork points per-subsystem** for profiling.

## 4. GPU Synchronization Points on the CPU Timeline

- `SubmitFenceWaitEvent` (77501072, part4:269) — fence-wait events submitted around command-list submission; pairs with doc-12 batched submit path (`CloseAndSubmitCommandLists_ReleaseBatch_*`). Implies per-batch GPU fences tracked as CPU events for stall profiling.
- `FlowAllocator_PreConsume_Batch` / `FlowAllocator_Resolve_AllocBatch` (part3:207–208) — frame allocator with pre-consumption resolution during the job/batch phase.

## 5. Crowds/Physics as Multithreaded Consumers (from part3)

- Crowd workspots, stub controller updates (`CrowdSystem_UpdateStubCtrls*`, part3:148–150) and `CommunitySystem/UpdateDistantCrowd` (part3:106) — distant-crowd update path is a distinct low-rate system.
- `AggressiveCrowdsEnabled` (72837736, part3:48), `long_distant_crowds` (77234776, part3:423), `m_distantCrowdOnly` (part3:451) — crowd LOD/density tiers.
- Batched physics queries: `Batched_RaycastN_Preprocessing/Processing`, `Batched_SweepN_*` (71886368–71886504, part3:80–83) — N-ray batched PhysX queries split into preprocessing and processing phases (two-phase = fork/join shape).
- Wwise memory pools (`SetMemPool@WriteBytesMem`, `HasValidMemPool`, 80439141/80450993, part3:36–37) — audio IO has its own memory pool interface (cross-ref doc-04 pool table).

## 6. Broadphase Evidence Beyond Rendering (feeds docs 01 & 17)

`Broadphase` keyword hits split into two families:

- **Rendering visibility:** `Vis/Broadphase_Rasterize` (77281448), `CameraShowOccluderBroadphaseRange` (77486184) — recorded in doc 10/11 as well.
- **Gameplay targeting AI:** `TargetingSystem::Tick_UsersBroadphase`, `TargetingSystemUser::BroadphaseCreateLoSParams / BroadphaseFrustumTests / BroadphaseGatherLoSData` (75549864–75549960) — the NPC targeting system runs a frustum-test broadphase before line-of-sight tests, i.e. **AI perception has its own coarse filter**.
- `vehicles.npc_collision.playerVehicleBroadphasesScale` (75626416) and `PxRigidBody*` PhysX 3.4.2 strings (70000488–70008944; path leak `d:\r6.main\dev\external\physx342\...`, part3:158) — vehicle collision broadphase scaling + PhysX version pin.

## 7. Open Questions for Runtime Verification (Phase 3 RE / Nsight Systems)

1. Worker thread count and affinity policy → attach Nsight Systems, enumerate threads named after job workers; compare `WorkerThreadStackSizeKB` default vs override in general.ini.
2. Real work-stealing behavior: measure load variance across workers during crowd-heavy scenes.
3. Which tick paths use `[ParallelForWithLock]` most → CPU flame graph of a Downtown capture.
4. Confirm dispatcher thread model via `g_tls_IsDispatcherThread` TLS slot inspection in the RE reference project (`C:\APPS\Coding\Github Projects\rea`).

## Source Index

| String | Offset | File |
|---|---|---|
| `??;PoolJobs2Dispatcher` (RTTI) | 77461269 | part3:34 |
| `PoolJobs2ParallelForJobEntries` / `...SharedCounterEntries` | 77461464, 77461496 | part4:191–192 |
| `::SIsMainThread() && !g_tls_IsDispatcherThread` | 77462344 | part4:18 |
| `WorkerThreadStackSizeKB` | 77462128 | part4:298 |
| `Client/UpdateEntityStates[ParallelForWithLock]` | 73867080 | part4:51 |
| `StreamInParallelFor(_Epilogue)` | 72899024, 72899048 | part4:267–268 |
| `SubmitFenceWaitEvent` | 77501072 | part4:269 |
| Batched Raycast/SweepN phases | 71886368–71886504 | part3:80–83 |
| Targeting broadphase family | 75549864–75549960 | part4:272–275 |
| Windows threadpool imports (negative control) | 69816280–69816952 | part3:100–114 |

*All offsets are byte offsets into `bin\x64\Cyberpunk2077.exe`.*