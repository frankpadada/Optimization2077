# 08 — Other Optimization Systems

Additional optimization techniques beyond culling, LOD, streaming, and lighting. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. Decal System Optimization

### Distance-Based Hiding
| String | Offset | Purpose |
|--------|--------|---------|
| `DecalsHideDistance` | 71790696 (exe) / `engine/config/base/rendering.ini`: 30m | Base decal hide distance (base config) |
| `DecalsHideDistance` | 40.0 (`engine/config/platform/pc/rendering.ini`) | PC platform override: 40m |
| `DynamicDecalsHideDistance` | 71790800 | Dynamic (projected/bullet) decal hide distance |
| `EMATMOD_AutoHideDistance` | 71805176 | Material-level auto-hide distance for decals |

### Decal Budget & Management
| String | Purpose |
|--------|---------|
| `MaxDynamicDecals` | Hard limit on dynamic decal count |
| `PoolDecals` | Memory pool for decal resources |
| `PESO_Decal` | Decal pool entry type flag |

### Decal Rendering Modes
| String | Purpose |
|--------|---------|
| `EDecalRenderMode` | Enum: blend mode / projection mode per decal |
| `EMM_DecalOverdraw` | Material flag for overdraw-heavy decals |
| `ERenderDynamicDecalProjection` | Projection type enum (planar, volumetric) |
| `ERenderDynamicDecalAtlas` | Atlas-based vs individual decal textures |
| `RenderDecalNormalsBlendingMode` | Normal blending mode for decals |
| `RenderDecalOrderPriority` | Sort priority for overlapping decals |

### Decal Spawn Priority & Skipping
| String | Purpose |
|--------|---------|
| `EDynamicDecalSpawnPriority` | Per-decal spawn priority (budget management) |
| `MCF_SkipDynamicDecalGeneration` | Material flag: skip decal generation entirely |
| `FEATFLAG_DecalsOnStaticObjects` / `_DynamicObjects` / `_AllObjects` | Feature flags per object type |

### GPU Buffer
| String | Purpose |
|--------|---------|
| `GPUM_Buffer_Decals` | GPU memory buffer for decal data (module/buffer allocation) |

---

## 2. Foliage System Optimization

### Configuration & Materials
| String | Purpose |
|--------|---------|
| `m_useFoliageSystem` | Toggle foliage system on/off per world area |
| `m_foliagePaletteTag` | Palette tag for foliage material grouping |
| `m_foliageMaterialName` | Material reference for foliage instances |
| `audioAudioFoliageMetadata` / `_Material` / `_Dictionary` | Audio interaction metadata per foliage type |

### LOD & Shadow Integration
| String | Purpose |
|--------|---------|
| `PoolFoliage` | Dedicated memory pool for foliage instance data |
| `m_foliageShadowCascadeGradient` | Per-foliage shadow cascade gradient softening |
| `m_foliageShadowCascadeFilterScale` | Shadow filter scale for foliage within cascades |
| `m_foliageShadowCascadeGradientDistanceRange` | Distance range for shadow gradient fade |

### Mesh Optimization
| String | Purpose |
|--------|---------|
| `PT_FoliageProfile` | Foliage profile type (tree, bush, grass cluster) |
| `m_minFoliageMeshVolumeThreshold` | Minimum mesh volume to render (skip tiny foliage) |
| `m_maxFoliageMeshHeight` | Maximum height constraint for foliage meshes |

---

## 3. Grass System

### Key Strings
| String | Purpose |
|--------|---------|
| `FEATFLAG_IndirectInstancedGrass` | Feature flag: grass uses indirect instancing (GPU-driven) |
| `ROT_Grass` | Render object type for grass |
| `Rendering/Debug/AutoGrass/TerrainTextures` | Debug: auto-grass terrain texture visualization |
| `Rendering/Debug/AutoGrass/RenderTerrainEachFrame` | Debug: force per-frame terrain rendering for grass |
| `Rendering/RenderMask/AutoGrass` | Render mask flag for auto-generated grass areas |

### Architecture Notes
The `IndirectInstancedGrass` flag combined with `AutoGrass` suggests GPU-driven grass placement using compute shaders — likely:
1. Compute shader determines where grass spawns based on terrain material/type
2. Indirect draw calls render pre-defined grass mesh batches
3. Render mask controls which areas have grass enabled

---

## 4. Crowd System Optimization

### Density & LOD Control
| String | Purpose |
|--------|---------|
| `CrowdDensity` / `VehiclesCrowd` | Crowd density parameter |
| `Overlay/Stats/CrowdDensity` | Debug overlay: current crowd density count |
| `m_useAnimCommandsForCrowd` | Use animation commands (lighter weight) for crowd members |
| `m_isCrowd` | Per-entity flag marking as crowd member |

### Crowd Locomotion System
Multiple movement states optimized for different scenarios:
| String | Purpose |
|--------|---------|
| `MTA_CrowdMove` / `_Slopes` / `_Stairs` | Basic locomotion on flat/slope/stairs |
| `MTA_CrowdRelaxedStop` / `_Start` | Relaxed movement transitions |
| `MTA_CrowdHardStop` / `_SprintStop` | Emergency stopping variants |
| `MTA_CrowdFlee*` variants (6+) | Flee-specific animations with start/stop directions |

### Crowd Rendering Optimization
| String | Purpose |
|--------|---------|
| `animAnimFeature_CrowdLocomotion` / `_Crowd` | Dedicated animation features for crowd mode |
| `HasCrowdStaticLOD` | Check if crowd member uses static physics LOD |
| `BlobCrowd` | Blob representation (simplest LOD: shadow blob only) |

---

## 5. Impostor System

### Key Strings
| String | Purpose |
|--------|---------|
| `gameImpostorComponent` | Core impostor component on entities |
| `gameImpostorComponentSlotListener` | Slot listener for dynamic impostor swapping |
| `gameImpostorComponentAttachEvent` | Attach event for impostor activation |

### Architecture Notes
Impostors are likely 2D/2.5D billboard representations of complex geometry (buildings, vehicles) used at extreme distances where full 3D rendering is wasteful. The slot-based system suggests they can replace specific entity attachment points.

---

## 6. Billboard System

### Particle & Effect Billboards
| String | Purpose |
|--------|---------|
| `PSM_Billboard` | Particle system billboard mode flag |
| `CParticleDrawerBillboard` | Dedicated billboard drawer class for particles |
| `m_billboardCutoffAlpha` | Alpha cutoff threshold for billboards |
| `m_billboardDepthScale` | Depth scaling factor (for soft particles) |
| `m_billboardRoughnessBias` | Roughness bias applied to billboard shading |
| `BillboardsGlobalBleed` | Global color bleed from billboards (light integration) |

---

## 7. Batch Rendering

### Physics Batching
| String | Purpose |
|--------|---------|
| `Batched_RaycastN_Preprocessing` / `_Processing` | N-ray batch preprocessing/execution |
| `Batched_SweepN_Preprocessing` / `_Processing` | N-sweep batch preprocessing/execution |
| `Audio/BatchRaycastResolverCall` / `_GetResults` | Batch audio raycasts (occlusion) |

### Rendering Batching
| String | Purpose |
|--------|---------|
| `m_useBatchedRender` | Toggle batch rendering mode |
| `UpdateUseBatching` | Update batching state at runtime |
| `CRenderNode_CleanupBatchDataAllocator` | Clean up batch allocator per frame |
| `FlowAllocator_PreConsume_Batch` | Pre-consume allocations for batch operations |

---

## 8. Entity Visibility Optimization

### Per-Entity State Tracking
| String | Purpose |
|--------|---------|
| `GetTimeSinceLastEntityVisible` | Track visibility gaps (used to delay expensive updates) |
| `m_setEntityVisibleWhenMountFinish` | Defer visibility until mount/vehicle entry completes |
| `OnUpdateVisibility` / `ResolveVisibility` | Visibility update chain |

### AI Visibility System
| String | Purpose |
|--------|---------|
| `AIVisibility` / `PlayerVisibility` | Per-entity-type visibility state |
| `physicsMaterialTagAIVisibility` | Physics material tag for AI line-of-sight |
| `physicsMaterialTagVisibility` | General physics-based visibility tag |

---

## 9. Memory Pool Infrastructure

### Pool Hierarchy (from exe strings)
```
PoolRoot / PoolDefault          ← Base pool infrastructure
├── PoolEngine                  ← Engine-level allocations
├── PoolFrame                   ← Per-frame transient data
│   └── PoolDoubleBufferedFrame ← Double-buffered frame allocations
├── PoolRefCount                ← Reference-counted resources
├── PoolBackend                 ← Backend (GPU) resource pool
├── PoolDebug                   ← Debug allocation tracking
├── PoolDecals                  ← Decal instance data
├── PoolFoliage                 ← Foliage instance data  
├── PoolVisibilityScene         ← Visibility computation data
├── PoolVisibilitySystem        ← Visibility system state
├── PoolOccluderShapes          ← Occluder geometry shapes
├── PoolAudioAcousticStreaming  ← Audio streaming buffers
├── PoolAnimBufferStreaming     ← Animation buffer pool
├── PoolAnimStreaming           ← General animation pool
└── PoolStreamingQuery          ← Streaming query results
```

---

## 10. Shader Cache Files

### Cache Files in `engine/` Directory
| File | Purpose |
|------|---------|
| `shader_final.cache` | Compiled shader cache (PSO pipeline state objects) |
| `staticshader_final.cache` | Static/pre-compiled shader variants |

These caches eliminate runtime shader compilation stutter by pre-compiling PSO pipelines.

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — 1372+ strings across three extraction passes
- **Config INI files**: `engine/config/base/rendering.ini`, `engine/config/platform/pc/rendering.ini`
- **Shader caches**: `engine/shader_final.cache`, `engine/staticshader_final.cache`

### Key Internal Paths Revealed
```
Rendering/Debug/AutoGrass/TerrainTextures              → Grass debug system
Rendering/RenderMask/AutoGrass                         → Render mask integration
Rendering/Debug/Lighting/ClusteredForwardLightsCount   → Clustered light debug
Rendering/Visibility/CascadesFrustums                  → Cascade frustum debug
base/streaming/test/benchmark/benchmark.gamedef        → Streaming benchmark test definition
```

### Summary Statistics
| Metric | Count |
|--------|-------|
| Total optimization-related strings (all passes) | ~2,500+ |
| Distinct `CRenderNode_*` entries | 170+ |
| Proxy mesh node types | 18 |
| Memory pool names identified | 14 |
| Shadow cascade levels | 4 (with night variants) |
| Clustered lighting shader permutations | 8 |
| Upscaling technologies supported | 3 (DLSS, XeSS, FSR) |