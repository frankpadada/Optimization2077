# 11 — Ray Tracing Acceleration Structures (RT / BLAS / TLAS)

**Phase:** Roadmap Phase 3.3 (CRITICAL priority for RT modes)
**Data source:** `Cyberpunk2077.exe` static string scan, pass 4 ([search-exe-strings4.ps1](../scripts/search-exe-strings4.ps1)) → [exe-matched-strings-part4.txt](../exe-matched-strings-part4.txt) (offsets are byte offsets in the exe image; keyword|offset|string format).
**Evidence labels:** per Plan/Roadmap.md framework — Observed / Verified static / Strong inference / Hypothesis / Unknown.

---

## 1. Headline Finding: Split Static vs Dynamic Acceleration Structure Update

The strongest single finding of this pass: REDengine 4 does **not rebuild acceleration structures monolithically**. It splits the work into at least three phases, each with its own render node and update path:

| Render node | Exe offset | Purpose (inferred) |
|---|---|---|
| `CRenderNode_AccelerationStructurePrepare` | 77217096 | Pre-build pass — prepares per-frame AS build inputs |
| `CRenderNode_AccelerationStructureUpdateStatic` | 77217048 | **Static geometry** (world, buildings) — infrequent rebuilds |
| `CRenderNode_AccelerationStructureUpdateDynamic` | 77217000 | **Dynamic geometry** (vehicles, NPCs, destructibles) — per-frame refit-style update |
| `CRenderNode_AccelerationStructureUpdateEpilogue` | 77216576 | Finalize/build-info commit after dynamic updates |

Matching CPU-side update entry points:

- `AccelerationStructure_UpdateDataGPU` (77259032)
- `UpdateAccelerationStructureStatic` / `UpdateAccelerationStructureDynamic` / `UpdateAccelerationStructureEpilogue` (77258624–77258728)
- `AccelerationStructuresUpdateDynamic` / `AccelerationStructuresUpdateEpilogue` (77222920, 77222960)

**Why it matters:** classic REDengine-style optimization — static scene geometry lives in the world/streaming system and only changes when sectors stream in; per-frame cost is confined to updating dynamic instances. The epilogue stage suggests deferred build-info emission (see §3).

- Evidence: **Verified static** (render node + function names); phase semantics = **Strong inference**.

## 2. Dedicated TLAS Build Path & BLAS Instance Indexing

- `BuildTopLevelAccelerationStructure` (77258896)
- `BuildTopLevelAccelerationStructure_Emissive` (77258944) — a **second, emissive-specific TLAS**, so emissive objects (screens, signs, lights) are traced against a separate structure rather than tagging instances per-object.
- `BuildTopLevelAccelerationStructureEpilogue` (77258896 region)
- `RayTracing/TLAS` settings category (77259120)
- `m_instanceBLASIndices` (77260296) — per-instance array of BLAS indices, confirming the classic **one-BLAS-per-mesh + instance-index TLAS** model. Instances reference shared geometry BLASes instead of duplicating BVHs.
- `RayTracing/DynamicInstance` settings category (77259848)

- Evidence: **Verified static**; one-BLAS-per-mesh sharing = **Strong inference** from `m_instanceBLASIndices`.

## 3. D3D12 / NVIDIA-Specific Build Plumbing

Source-path leak and error strings pin the platform implementation:

- Source path: `E:\R6.Release\dev\src\common\gpuApi\src\dx12\gpuApiDX12AccelerationStructure.cpp` (77502302) — the engine has a per-API gpuApi layer with DX12 AS backend.
- `BuildRaytracingAccelerationStructure` (77508880), `CopyRaytracingAccelerationStructure` (77508736) — wrapper command names over D3D12 API calls.
- `EmitRaytracingAccelerationStructurePostBuildInfo` (77508680) — uses the DXR post-build-info emit step; pairs with the Epilogue render node in §1 to confirm **deferred post-build info** after all instance updates.
- NVIDIA-specific path: `NvAPI_D3D12_GetRaytracingAccelerationStructurePrebuildInfoEx failed, NvAPI_Status: %d ...` (77502672) — prebuild sizes are first estimated via the **vendor NVAPI extension**, with a fallback to standard `GetRaytracingAccelerationStructurePrebuildInfo()` (error string at 77502400 includes `[MaxSize, ScratchDataSize, UpdateScratchData]`).
- Budget knob: `AccelerationStructureBuildNumMax` (77259936) — a cap on AS builds per frame → **frame-budgeted build queue** for streamed geometry.
- Memory pool: `RayTracing/BlasCache` settings category (77259512) — BLAS caching/pooling so re-streamed meshes reuse cached bottom-level structures.

- Evidence: NVAPI prebuild path = **Verified static**; frame-budgeted queue = **Strong inference** from the max-per-frame knob.

## 4. Render Graph / RT Pipeline Structure (settings categories)

The exe contains a full set of `RayTracing/*` settings categories revealing pipeline stages:

| Category | Offset | Role |
|---|---|---|
| `RayTracing/Collector` | 77266992 | GBuffer/ray payload collection (`m_shouldCollectWithRayTracing` @ 74109456) |
| `RayTracing/Diffuse` | 77268648 | Diffuse GI rays |
| `RayTracing/Reflection` | 77268600 | Reflection rays |
| `RayTracing/LocalLight` | 77268760 | Local light ray queries (replaces clustered lighting path) |
| `RayTracing/LocalShadow` | 77262232 | RT shadow rays |
| `RayTracing/Multilayer` | 77262232 region | Multilayer material tracing (hair/cloth/foliage layers) |
| `RayTracing/NRD` | 71786576 | NRD integration settings (ReSTIR/ambient occlusion denoise library) |
| `RayTracing/Debug` | 77259744 | Debug visualization |
| `GPUM_TG_System_RayTracing` | 71811424 | Render thread-group system node for RT |

Supporting render nodes: `CRenderNode_GlobalIllumination` (77217760), `CRenderNode_RenderRayTracedReSTIRGI` (77216408), `CRenderNode_RayTracingFilterOutput` (77216696), `CRenderNode_PrepareStereoRayTracing` / `CRenderNode_MergeStereoRayTracing` (77221992, 77221952 — stereo/super-sampling merge pass).

ReSTIR GI specifics: `Editor/ReSTIRGI` (71793368), `m_rayTracedPathTracingEnabled` (72760880), photo mode variant `RayTracingForPhotoMode` / `PathTracingForPhotoMode` (71787256) and full path-tracer settings under `Editor/PathTracing`, `Gpu/PathTracing`.

Quality tiers with distinct RT settings: `UI-Settings-Video-QualitySetting-RayTracing{Low,Medium,Ultra,Overdrive}` (71808664–71808936) → presets named **RayTracingLow / Medium / Ultra / Overdrive** ("Overdrive" = path-traced mode; `RayTracingLow` @ 71808865 etc.).

RT-tuned parameters found: `m_rayTracingContactShadowRange` (74058032), `m_rayTracingLightSourceRadius` (74058064), `m_rayTracingIntensityScale` (74058032 region), `rayTracingAmbientOcclusionRayNumber` (72708512), and critically:

- **`m_useRayTracingShadowLODBias`** (72646904) — shadow ray tracing respects an LOD bias, i.e. RT shadows use coarser geometry at distance. Direct tie-in with doc 02/05 LOD + cascades research.
- `disableRayTracing` / `forceRayTracing` / `noRayTracing` (72708584, 77501240, 77501256) — per-frame RT override switches used by the culling system (`DoCull_RayTracedObjects` from doc 01 feeds these structures).

- Evidence: **Verified static** (names); stage semantics = **Strong inference**.

## 5. Culling / Visibility Interaction

- `Rendering/Visibility/CameraShowOccluderBroadphaseRange` (77486184) and `Vis/Broadphase_Rasterize` (77281448) — the visibility broadphase rasterizes occluders with a camera-show range knob; broadphase output gates what enters TLAS.
- `VisibleObjectComponent` / `senseVisibleObject*` family (74843464–74855584) — entity-level visible-object sensing (distance/type events) that feeds gameplay + culling decisions.

## 6. Open Questions for Phase 3 Runtime Verification

1. BLAS refit vs rebuild on DX12 without vendor op: does `UpdateAccelerationStructureDynamic` use D3D12 AS update/compact, or instance-only transform updates in TLAS? (Nsight Graphics capture of `CRenderNode_AccelerationStructureUpdateDynamic`.)
2. Actual value of `AccelerationStructureBuildNumMax` per platform → how many static AS builds happen per frame during sector streaming.
3. BLAS cache eviction policy (`RayTracing/BlasCache`).
4. Which meshes get emissive-TLAS instances vs standard TLAS (signs/screens inventory).

## Source Index

| String | Offset | File |
|---|---|---|
| `E:\R6.Release\dev\src\common\gpuApi\src\dx12\gpuApiDX12AccelerationStructure.cpp` | 77502302 | exe-matched-strings-part4.txt:19 |
| `CRenderNode_AccelerationStructure*` (×4) | 77216576–77217096 | part4:56–59 |
| `UpdateAccelerationStructureStatic/Dynamic/Epilogue` | 77258624–77258728 | part4:285–287 |
| `BuildTopLevelAccelerationStructure(_Emissive)` | 77258896, 77258944 | part4:46–47 |
| `m_instanceBLASIndices` | 77260296 | part4:132 |
| `RayTracing/BlasCache`, `/TLAS`, `/DynamicInstance` | 77259512, 77259120, 77259848 | part4:222, 234, 226 |
| `NvAPI_D3D12_GetRaytracingAccelerationStructurePrebuildInfoEx` | 77502672 | part4:182 |
| `AccelerationStructureBuildNumMax` | 77259936 | part4:21 |
| `m_useRayTracingShadowLODBias` | 72646904 | part4:172 |
| `CRenderNode_RenderRayTracedReSTIRGI` | 77216408 | part4:64 |

*All offsets are byte offsets into `C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077\bin\x64\Cyberpunk2077.exe`.*