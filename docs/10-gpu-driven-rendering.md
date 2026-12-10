# 10 — GPU-Driven Rendering & Visibility

**Phase:** Roadmap Phase 3.2 (CRITICAL priority)
**Data sources:** `Cyberpunk2077.exe` static string scans, passes 1–4; engine INI configs (`rendering.ini`, `general.ini`). Cross-refs: docs 01 (culling), 05 (shadows), 06 (clustered lighting).
**Honest-yield note:** pass 4's keywords `Meshlet`, `HierarchicalZ/HiZ`, `GPUDriven`, `VisibilityBuffer` produced **zero direct hits**. CP2077 on PC is not a meshlet/deferred-visibility pipeline in the Nanite/Lumen sense — it is an **instance-culled, batched, compute-assisted forward renderer**. The strings below map what actually exists. Recorded negative results included per methodology.

---

## 1. Negative Result: No Meshlets / Hi-Z Strings

Zero exe matches for `Meshlet*`, `HierarchicalZ`, `HiZ`, `GPUDriven`, `VisibilityBuffer`. Combined with public GPU captures of REDengine 4 (clustered forward lighting, doc 06), the conclusion is:

- **Static evidence verdict:** CP2077 visibility pipeline = CPU-side culling (`DoCull_*` chain, doc 01) → per-object/per-instance batching on render thread → draw commands. GPU-driven elements are limited to specific subsystems (grass instancing, lighting compute, RT structures).
- Evidence label: **Strong inference** from combined negative static evidence + prior docs; runtime capture still required for final confirmation.

## 2. What IS GPU-Driven / Compute-Assisted (Verified Static)

### Indirect & instanced draws
- `DrawIndexedInstanced` (77509328, part4:66) — hardware instancing wrapper in the gpuApi layer.
- `FEATFLAG_IndirectInstancedGrass` (71777072, part3:202) — grass rendering specifically uses **indirect instancing** (GPU-side instance count/args), one of the few true indirect-draw subsystems. Cross-ref doc 08 foliage section.

### Batched mesh submission
- `AddSceneBatch` (77429568, part3:47)
- `AllowBatchedMeshRender` (77277872, part3:61), `m_useBatchedRender` (72661712, part3:495), `BatchSize` (77270753, part3:84)
- `CloseAndSubmitCommandLists_ReleaseBatch_Graphics` / `_Compute` (77501960, 77501735) — batched command-list lifecycle split by queue type.
- Distant shadow batching: `DistantShadowsMaxBatchSize`, `DistantShadowsMaxTrianglesPerBatch`, `DistantShadowsForceFoliageGeometry` (77270736–77270768, 77234800, part3:168–170) — distant shadow casters packed into triangle-budgeted batches.

### Compute-dispatch render passes (from doc 06 + part4)
- `GPUM_TG_System_RayTracing` (71811424), `GPUM_TG_System_RenderTargetUI_Atlas` / `_Pool` (part3:391, part4:95–96) — "TG" thread-group system nodes; the render graph schedules compute work as thread groups.
- Clustered lighting compute shaders (8 permutations, doc 06) and `CRenderNode_RenderRayTracedReSTIRGI` (doc 11).

### Flow allocator batching (GPU memory)
- `FlowAllocator_PreConsume_Batch` (77264256), `FlowAllocator_Resolve_AllocBatch` (77274840) (part3:207–208) — pre-consumed frame allocations resolved in batches; avoids per-draw allocation churn for transient GPU buffers.

## 3. Visibility Broadphase (Verified Static)

- `Rendering/Visibility/CameraShowOccluderBroadphaseRange` (77486184, part4:245) — occluders shown to the visibility broadphase within a camera range parameter; implies an occlusion-scene broadphase distinct from full scene culling.
- `Vis/Broadphase_Rasterize` (77281448, part4:290) — **the broadphase is rasterized**: occluder/proxy geometry is raster-coarse-filtered on GPU or in a rasterization-like pass before narrow tests. This is the closest thing to a hierarchical visibility pipeline CP2077 ships (raster-based coarse culling feeding `DoCull_*` narrow phases; connects to `PoolOccluderShapes` from doc 04).

Evidence: names **Verified static**; "GPU rasterization for coarse culling" mechanism = **Hypothesis** pending Nsight capture.

## 4. Visible Object System (Entity-Level Visibility)

Two distinct subsystems share the name — separated here to avoid confusion in later docs:

1. **Render-visible objects:** `m_visibleObject`, `m_visibleObjectType` (74855512, 74855656); `GetVisibleObject` (75217632); `Entity/Puppet/VisibleObject(/IncludeInactive)` (75218888). Puppet entities register a visible-object representation used by distance culling and the entity visibility controller.
2. **Gameplay sensing:** `senseVisibleObjectComponent`, events `VisibleObjectDistanceEvent` / `...SecondaryDistanceEvent` / `...SecondaryPositionEvent` / `VisibleObjectTypeEvent` / `...DetectionMultEvent` (74843464–74855584) — NPC/AI "can I see X" sensing with distance tiers.

## 5. Instance Management & Memory

- `memoryresident_1_general.archive` (15 MB, Phase 2 inventory) — a dedicated **memory-resident content archive**: small hot assets loaded entirely into RAM and never streamed (candidates: core UI atlases, default materials/shaders). Supports doc-04's memory-tier model.
- `EMeshStreamType`, `ERenderMeshStreams` (71799016 region) — mesh stream type enums; meshes arrive in typed streams (geometry/skinning/etc.).

## 6. Open Questions for Runtime Verification

1. Capture a Downtown frame in Nsight Graphics: enumerate compute passes before the lighting pass → confirm what runs between `Vis/Broadphase_Rasterize` and draw submission.
2. Measure indirect-draw usage: only grass? Check draw-call args buffers (`DrawIndexedInstanced` + grass path) vs CPU-issued draws for everything else.
3. Verify broadphase rasterization mechanism (GPU readback vs fixed-function coarse pass).
4. Correlate `AddSceneBatch` counts with final draw call counts → batch compression ratio per frame.

## Source Index

| String | Offset | File |
|---|---|---|
| `DrawIndexedInstanced` | 77509328 | part4:66 |
| `FEATFLAG_IndirectInstancedGrass` | 71777072 | part3:202 |
| `AddSceneBatch`, `AllowBatchedMeshRender`, `m_useBatchedRender` | 77429568, 77277872, 72661712 | part3:47, 61, 495 |
| Distant shadow batch knobs | 77270736–77270768 | part3:169–170 |
| `Vis/Broadphase_Rasterize` | 77281448 | part4:290 |
| `CameraShowOccluderBroadphaseRange` | 77486184 | part4:245 |
| VisibleObject families | 74843464–75218888 | part4:78–79, 89, 250–263 |
| `FlowAllocator_*Batch` | 77264256, 77274840 | part3:207–208 |

*All offsets are byte offsets into `bin\x64\Cyberpunk2077.exe`. Negative-result keyword list: pass-4 script `$keywords` §GPU-Driven.*