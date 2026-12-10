# Cyberpunk 2077 — Reverse Engineering: Optimization Analysis

Reverse engineering analysis of **Cyberpunk 2077** (REDengine 4) to identify and document the game's optimization techniques, including culling, LOD systems, streaming, occlusion, shadow cascades, clustered lighting, and more.

## Game Location
```
C:\APPS\Games\Steam\steamapps\common\Cyberpunk 2077
```

## Project Structure
```
Optimization2077/
├── README.md                          # This file
├── exe-matched-strings.txt            # Part 1: optimization-related strings (587 matches)
├── exe-string-search.txt              # Part 1 raw output
├── docs/
│   ├── 01-culling-systems.md          # Frustum, distance, shadow culling
│   ├── 02-lod-systems.md             # Mesh LOD, entity LOD, animation LOD
│   ├── 03-occlusion-systems.md        # Hardware & streaming occlusion
│   ├── 04-streaming-systems.md        # World streaming, prefetch, resource loading
│   ├── 05-shadow-cascades.md          # Cascaded shadow maps
│   ├── 06-clustered-lighting.md       # Clustered forward lighting
│   ├── 07-proxy-meshes.md            # Cooked proxy mesh system
│   └── 08-other-optimizations.md      # Decals, foliage, grass, impostors, batching
├── scripts/
│   ├── search-symbols.ps1             # Address file symbol extractor
│   ├── search-exe-strings.ps1         # Part 1 string extraction
│   ├── search-exe-strings2.ps1        # Part 2 string extraction
│   ├── search-exe-strings3.ps1        # Part 3 string extraction
│   └── extract-lod-json.ps1           # LOD JSON reference extractor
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

See individual docs for full details and source locations.