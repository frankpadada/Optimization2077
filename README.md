# Cyberpunk 2077 — Reverse Engineering: Optimization Analysis

Reverse engineering analysis of **Cyberpunk 2077** (REDengine 4) to identify and document the game's optimization techniques — culling, LOD, streaming, occlusion, shadows, clustered lighting, jobs, ray tracing, memory pools, crowds/traffic, animation, post-processing/upscaling, and a full profiling strategy.

## Game Location
```
C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077
```

## Project Structure
```
Optimization2077/
├── README.md                          # This file
├── exe-matched-strings.txt            # Pass 1: optimization strings (587 matches)
├── exe-matched-strings-part2.txt      # Pass 2 (1080 matches)
├── exe-matched-strings-part3.txt      # Pass 3: crowd/decal/foliage/pool families
├── exe-matched-strings-part4.txt      # Pass 4: job system / RT AS / PSO deep-investigation strings (300 matches)
├── exe-matched-strings-part5.txt      # Pass 5: transparency/overdraw, async compute, animation, post-processing (550 matches)
├── exe-string-search.txt              # Raw search output
├── archive-name-samples.txt           # Content samples from basegame_4_gamedata.archive scan
├── docs/
│   ├── 01-culling-systems.md          # Frustum, distance, shadow culling
│   ├── 02-lod-systems.md              # Mesh LOD, entity LOD, animation LOD
│   ├── 03-occlusion-systems.md        # Hardware & streaming occlusion
│   ├── 04-streaming-systems.md        # World streaming, prefetch, resource loading
│   ├── 05-shadow-cascades.md          # Cascaded shadow maps
│   ├── 06-clustered-lighting.md       # Clustered forward lighting
│   ├── 07-proxy-meshes.md             # Cooked proxy mesh system
│   ├── 08-other-optimizations.md      # Decals, foliage, grass, impostors, batching
│   ├── 09-cpu-job-system.md           # PoolJobs dispatcher, ParallelFor fork points (Phase 3.1)
│   ├── 10-gpu-driven-rendering.md     # Batching, indirect draws, broadphase rasterization (3.2)
│   ├── 11-ray-tracing-structures.md   # BLAS/TLAS split update, NVAPI prebuild, ReSTIR (3.3)
│   ├── 12-shader-material-performance.md # Shader cache pools, async PSO compile (3.4)
│   ├── 13-memory-and-vram.md          # Pool inventory, archive tiers, anim compression (3.6)
│   ├── 14-physics-collision.md        # PhysX 3.4.2, batched queries, broadphase tiers (3.8)
│   ├── 15-transparency-and-overdraw.md # Overdraw budgets, SIGMA shadow translucency (3.9)
│   ├── 16-gpu-scheduling-async-compute.md # Render-node scheduler, async compute passes (3.7)
│   ├── 17-ai-crowd-simulation.md      # Crowd tiers, traffic pools, CommunitySystem (3.5)
│   ├── 18-animation-and-skinning.md   # Anim graph nodes, tick-rate LOD, GPU skinning
│   ├── 19-post-processing-and-reconstruction.md # Upscaler matrix DLSS/XeSS/FSR, tonemap/exposure
│   └── 20-profiling-and-measurement.md # Phase 6 plan: in-engine instrumentation + A/B experiments
├── scripts/
│   ├── search-symbols.ps1             # Address file symbol extractor
│   ├── search-exe-strings.ps1         # Pass 1 string extraction
│   ├── search-exe-strings2.ps1        # Pass 2 string extraction
│   ├── search-exe-strings3.ps1        # Pass 3 string extraction
│   ├── search-exe-strings4.ps1        # Pass 4 deep-investigation extraction
│   ├── search-exe-strings5.ps1        # Pass 5 extraction (transparency/anim/post-FX keywords)
│   ├── audit-evidence-framework.ps1   # Phase 4: offset integrity + structure audit across docs
│   ├── scan-archive-header.ps1        # Archive hex dump + content name scanner
│   └── extract-lod-json.ps1           # LOD JSON reference extractor
├── Plan/
│   └── Roadmap.md                     # Phases, priorities, evidence framework
└── raw-data/
    └── (tweakdb, archive analysis)
```

## Data Sources Analyzed

| Source | Path | Description |
|--------|------|-------------|
| **Executable** | `bin/x64/Cyberpunk2077.exe` | 83.5 MB, main game binary — strings reveal class names, settings keys, debug paths |
| **Address Map** | `bin/x64/cyberpunk2077_addresses.json` | 134 MB linker map, ~1M hash+offset entries (only 76 have readable symbols) |
| **Engine Config** | `engine/config/base/*.ini`, `engine/config/platform/pc/*.ini` | INI configs for rendering, LOD, scene system |
| **Graphics Settings** | `r6/config/settings/platform/pc/options.json` | Player-facing settings including LOD preset (Low/Medium/High) |
| **TweakDB** | `r6/cache/tweakdb.bin` | Compiled game data database |
| **Archives** | `archive/pc/content`, `archive/pc/ep1` | Tiered content archives (~80 GB total); gamedata archive scanned for compression/format evidence |

## Key Findings Summary

### Culling Systems
- **Camera Frustum Culling**: `enableCameraFrustumCulling`, `CFrustum`, `IsInCameraFrustum`, `visQuerySingleFrustum`/`visQueryMultiFrustum`
- **Render Node Pipeline**: `DoCull_MainScene`, `DoCull_SceneLayer`, `DoCull_Cascades`, `DoCull_LocalShadowMaps`, `DoCull_RayTracedObjects`, `DoCull_QueryOnlyBoxes`, `DoCull_PrepareSceneQuery`
- **Shadow Culling**: `LocalShadowCullingRadius`, `EnableGlobalShadowCulling`, `CascadeFrontCullingPlaneDistance`
- **Streaming Culling**: Dedicated streaming/culling pipeline with grid-based sector culling, auto-hide distance system

### LOD Systems
- **Mesh LOD Hierarchy**: `CMeshLOD`, `CMeshLODLevelExplicitMesh`, `CMeshLODLevelCustomMesh`, `CMeshLODLevelHide`, `CMeshLODLevelBaseMesh`
- **Entity LOD**: Distance-based presets (`entDistanceLODsPresets`), cinematic/console/background distance overrides
- **Animation LOD**: 4-tier tick rate system with bucket sizes, pose LOD, bone masks
- **Visual Controller LOD**: External JSON config (`visual_controller_lod_distances.json`)

### Occlusion Systems
- **Hardware AO**: Screen-space + ray-traced ambient occlusion
- **Streaming Occlusion**: Dedicated visibility system with `PoolVisibilitySystem`, occluder meshes, XRay mode
- **Audio Occlusion**: Wwise integration for acoustic occlusion/obstruction

### Streaming System
- **World Streaming**: Sector-based world streaming with block index, sector descriptors
- **Prefetch System**: Container prefetch, appearance prefetch, event prefetch
- **Resource Pools**: Dedicated pools for decals, foliage, visibility scenes, animations

### Deep-Investigation Findings (Passes 3–4 — Phase 3)
- **CPU Jobs** → doc 09: `PoolJobs2Dispatcher` RTTI + pooled ParallelFor entries with shared counters; fork points labeled per subsystem (`[ParallelForWithLock]`, `StreamInParallelFor_Epilogue`); dedicated dispatcher thread via TLS flag. Negative result: no generic "JobSystem/TaskGraph" names — search must target the Jobs2 namespace.
- **GPU-Driven** → doc 10: No meshlets/Hi-Z strings (negative result) — pipeline is CPU-culled batched forward rendering; GPU-driven pockets are indirect instanced grass, compute lighting passes, and `Vis/Broadphase_Rasterize` coarse occlusion culling.
- **Ray Tracing** → doc 11: Split **static / dynamic / epilogue** acceleration-structure update render nodes (frame-budgeted builds via `AccelerationStructureBuildNumMax`); BLAS instance indexing with shared meshes; NVAPI-assisted prebuild sizing; separate emissive TLAS; RT shadow LOD bias.
- **Shaders/PSO** → doc 12: Pooled shader + PSO caches with a read-only shipped layer and time-budgeted reload (`ShaderCacheReloadTimeCheck`); `CompilePSOAsync`; fully serialized PSODesc descriptor grammar enabling cacheable pipeline objects.
- **Memory** → doc 13: Expanded pool inventory (item factory, Wwise stream pools), CSV-driven pool budgets, 15 MB memory-resident archive tier, quantized 8-bit skeletal animation compression confirmed in cooked content samples.
- **Physics** → doc 14: PhysX 3.4.2 version pin from dev path leak; two-phase batched raycast/sweep pipeline (also used by audio + AI targeting broadphases); speed-scaled vehicle collision broadphase.

### Deep-Investigation Findings (Pass 5 — remaining Phase 3 areas)
- **Transparency/Overdraw** → doc 15: per-category overdraw budgets (`EMM_Overdraw/DecalOverdraw/LightOverdraw/ParticleOverdraw`) with debug materials + render stages; six-pass `SIGMA_ShadowTranslucency` tile-based compute pipeline; opt-in transparent reflection/shadow marking; DLSS-D transparency guides.
- **GPU Scheduling** → doc 16: ~170 render nodes run as CPU jobs (`RunRenderNodeJobs`); positive async-compute evidence (`AsyncComputeDuringShadowmaps`, `BloomUseCompute`, `UseAsyncComputeFFT`, dedicated skinning compute node).
- **AI & Crowds** → doc 17: three cost tiers (full agent / stub controllers / BlobCrowd instanced), 16+ `PoolTraffic*` pools, CommunitySystem distant-crowd pipeline with priority scheduling, MTA_* animation command vocabulary, appearance-load cap (`MaxLoadedCrowdAppearancesThreshold`).
- **Animation** → doc 18: ~280 serialized anim-graph node types (IK/facial/physics helpers), explicit `LOD0–3TickRate` reduced-rate ticking for distant characters, GPU skinning + tangent updates in one compute pass over pooled instance data.
- **Post-Processing** → doc 19: full upscaler matrix — DLSS incl. Multi-Frame-Gen X2–X6/Dynamic, XeSS (+FG DLLs), FSR2/3/**4**; Streamline middleware bindings; fused bloom+tonemap with LUT; scripted effect-context layer for cinematics.

### Phases 4–6 (evidence framework, bookkeeping, profiling plan)
- **Phase 4** → `scripts\audit-evidence-framework.ps1`: every sampled exe offset in docs 01–20 resolves against the five string files; canonical evidence labels defined in doc 20 §7.
- **Phase 5** → this README + Roadmap status table maintained per new doc; remaining stubs: 21 (World Rendering, runtime-dependent), 22 (Regression Testing, needs benchmark harness).
- **Phase 6** → doc 20: in-engine instrumentation inventory (Overlay/Stats, post-debug views, overdraw debug materials, anim profiler, built-in frame-stats string) + benchmark scene matrix + per-question A/B toggle experiments.

### Archive Layout (Phase 2 inventory)
`archive/pc/content`: tiered archives — `basegame_1_engine` (1.7 GB), `basegame_3_nightcity{,_gi,_terrain}` (9.0 / 11.8 / 3.0 GB world split), `basegame_4_{animation,appearance,gamedata}` (1.1 / 7.0 / 3.6 GB), `memoryresident_1_general` (**15 MB fully RAM-resident**), audio (~9 GB soundbanks) + per-language text/voice; plus the `archive/pc/ep1` expansion tier mirroring the layout → docs 04, 13.

See individual docs for full details and source locations (every finding records `keyword|exe byte offset|string`).