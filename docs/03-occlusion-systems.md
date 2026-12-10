# 03 — Occlusion Systems

Cyberpunk 2077 implements three distinct occlusion subsystems: hardware/screen-space ambient occlusion, a dedicated streaming visibility system with geometric occluders, and audio (Wwise) acoustic occlusion. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. Hardware Ambient Occlusion (Screen-Space + Ray-Traced)

### Screen-Space AO
| String | Offset | Purpose |
|--------|--------|---------|
| `EnableAmbientOcclusion` | 71786304 | Toggle screen-space AO on/off |
| `AmbientOcclusionRayNumber` | 71786464 | Number of rays per pixel for SSAO |
| `Editor/Denoising/ReBLUR/AmbientOcclusion` | 71794040 | Denoiser integration path (ReBLUR) |

### Ray-Traced AO
| String | Purpose |
|--------|---------|
| `CRenderNode_RenderRayTracedAmbientOcclusion` | RT AO render node |
| `rayTracingAmbientOcclusionRayNumber` | Configurable ray count for RT AO |

### AO Distance/Transition Parameters
| String | Offset | Purpose |
|--------|--------|---------|
| `AmbientOcclusionRadiusNear` | 77268704 | Near radius (full-strength AO) |
| `AmbientOcclusionRadiusFar` | 77268296 | Far radius (fading AO) |
| `AmbientOcclusionTransitionNear` | 77268264 | Transition start distance |
| `AmbientOcclusionTransitionFar` | 77268232 | Transition end distance |
| `DisocclusionThreshold` | 71793952 | Threshold for disocclusion detection (temporal) |
| `SpatialNumDisocclusionBoostSamples` | — | Boost samples during disocclusion |

### Settings UI Integration
From `r6/config/settings/platform/pc/options.json` (line ~1331):
```json
{
    "name": "AmbientOcclusion",
    "display_name": "UI-Settings-Video-Advanced-AmbientOcclusion"
}
```

---

## 2. Streaming Visibility Occlusion System

A dedicated geometric occlusion system that determines which world objects are visible (not hidden behind geometry) for streaming and rendering purposes.

### Core Components
| String | Purpose |
|--------|---------|
| `PoolVisibilityScene` | Memory pool for visibility scene data |
| `PoolVisibilitySystem` | Memory pool for the visibility system |
| `VisibilityResolver` | Resolves final visibility state per entity |
| `TimeOfDayVisibilityResource` | Time-of-day dependent visibility settings |

### Occluder System (Geometric)
The engine uses dedicated occluder meshes placed in the world:

#### Key Classes & Resources
| String | Purpose |
|--------|---------|
| `PoolOccluderShapes` | Memory pool for occluder shape data |
| `visOccluderMeshResource` | Occluder mesh resource handle |
| `visIOccluderResource` | Interface resource for occluders |
| `visWorldOccluderType` | World-level occluder type enumeration |
| `meshMeshParamOccluderData` | Mesh parameter data for occluders |

#### Occluder Configuration Hierarchy
```
Occlusion/
├── Source/
│   ├── OccluderComponent       # Component-based occluder source
│   ├── InstancedOccluderNode   # Instanced occluder (GPU-driven)
│   ├── OccluderNode            # Base occluder node
│   └── MeshNode                # Mesh-based occluder source
├── Occluder/
│   ├── OnlyFlatMeshes          # Restrict to flat meshes only
│   ├── Volume                  # Volume-based occlusion test
│   ├── Outline                 # Outline rendering for debug
│   └── XRayMode                # X-ray (透视) visualization mode
```

#### Built-in Occluder Meshes
Found in the binary:
| Path | Purpose |
|------|---------|
| `engine\meshes\editor\plane_occluder_twosided_xz.mesh` | Two-sided XZ plane occluder |
| `engine\meshes\editor\plane_occluder_twosided_yz.mesh` | Two-sided YZ plane occluder |
| `engine\meshes\editor\box_occluder.w2mesh` | Box occluder mesh |

#### Occluder Node Types (World Cooking)
| String | Purpose |
|--------|---------|
| `worldStaticOccluderMeshNode` | Static mesh occluder node |
| `worldStaticOccluderConvexMeshNode` | Convex mesh occluder node |
| `entStaticOccluderMeshComponent` | Entity static occluder component |

### Occlusion Parameters
| String | Purpose |
|--------|---------|
| `m_occlusionEnabled` | Enable/disable streaming occlusion per entity |
| `m_ignoreOcclusionRadius` | Radius within which to ignore occlusion tests |
| `m_overHeadVisibilityMaxOcclusion` | Max occlusion for overhead visibility markers |
| `m_overHeadVisibilityMaxObstruction` | Max obstruction for overhead markers |
| `m_occlusionRatio` | Calculated occlusion ratio (0-1) |
| `m_ignoreMeshEmbeddedOccluders` | Skip mesh-embedded occluder checks |
| `m_ignoreAllOccluders` | Bypass all occluder tests for this entity |

### Streaming Occlusion Integration
The streaming system uses occlusion to decide what to load/unload:
| String | Purpose |
|--------|---------|
| `StreamingOcclusion` | Root toggle for streaming occlusion |
| `StreamingOcclusionMaxLoadingThreads` | Thread count limit during occlusion-based loading |
| `m_streamingOcclusion` | Per-entity streaming occlusion flag |
| `m_streamingOcclusionOverride` | Override streaming occlusion decision |
| `worldPrefabStreamingOcclusion` | Prefab-level streaming occlusion |
| `worldOcclusionCompilationAreaNode` | World area where occlusion data is compiled |

### Auto-Hide Distance (Occlusion-Driven)
Entities hidden behind geometry use an auto-hide distance system:
| String | Offset | Purpose |
|--------|--------|---------|
| `m_autoHideDistance` | 72636272 | Calculated hide distance when occluded |
| `autoHideDistance` | 71798472 | Base auto-hide distance setting |
| `nearAutoHideDistance` | — | Near-range auto-hide threshold |
| `m_nearAutoHideDistance` | — | Per-entity near auto-hide value |
| `autoHideDistanceBoost` | 72647480 | Boost factor for hide distance |
| `m_autoHideDistanceScale` | — | Scale multiplier for hide distance |
| `m_constrainAutoHideDistanceToTerrainHeightMap` | — | Constrain to terrain height |
| `calculatedAutoHideDistance` | 72805832 | Final calculated value after all modifiers |
| `m_occluderAutoHideDistanceScale` | — | Occluder-specific scale for hide distance |
| `ForceAutoHideDistanceMax` | 72779424 | Maximum forced hide distance |
| `worldEditorForceAutoHideDistance` | — | Editor override for auto-hide |
| `m_minAutoHideDistance` | — | Minimum floor for hide distance |
| `m_forceAutoHideDistance` / `forceAutoHideDistance` | 7825666/72779424 | Force specific value |
| `secondaryAutoHideDistance` | — | Secondary (fallback) hide distance |

---

## 3. Audio Occlusion (Wwise Integration)

### Wwise API Functions (from exe exports)
| Function | Offset | Purpose |
|----------|--------|---------|
| `GetObjectObstructionAndOcclusion` (SoundEngine::AK) | ~80451543 | Query obstruction & occlusion for an object |
| `SetMultipleObstructionAndOcclusion` | 80451180 | Batch-set obstruction/occlusion values |
| `MonitorStreamingDeviceDestroyed@Monitor@AK` | 80441014 | Wwise streaming monitor device destroy |

### Audio Occlusion Parameters
| String | Purpose |
|--------|---------|
| `Audio/DrawOcclusion` / `Audio/UseOcclusion` | Debug draw toggle for audio occlusion paths |
| `game_acoustic_occlusion` | Acoustic occlusion game tag |
| `game_raycast_occlusion` | Raycast-based occlusion game tag |
| `game_occlusion` | General occlusion game tag |
| `vehicle_occlusion` / `VehicleNpcOcclusionDecorator` | Vehicle NPC-specific occlusion |
| `audioVehicleNpcOcclusionMetadata` | Vehicle occlusion metadata configuration |
| `m_applyAcousticOcclusion` | Apply acoustic occlusion to entity audio |

### Acoustic Occlusion Metadata Structure
```
audioVehicleNpcOcclusionMetadata → defines how vehicle NPCs affect sound occlusion
vehicle_occlusion → game tag for vehicle-specific paths
game_acoustic_occlusion → general acoustic path calculation
```

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — string extraction at listed offsets
- **Settings**: `r6/config/settings/platform/pc/options.json` — AmbientOcclusion setting (line ~1331)
- **Export Functions**: Wwise SoundEngine API functions found via demangled C++ symbols

### Key Internal Paths Revealed
```
E:\R6.Release\dev\src\common\world\src\runtimeSystemWorldStreaming.cpp  (offset 72775280)
Occlusion/Source/OccluderComponent                                       (editor/cook path)
engine/meshes/editor/plane_occluder_*.mesh                               (built-in meshes)
```

### RE Analysis Notes
The visibility occlusion system appears to be a **hybrid approach**:
1. **CPU-side**: Geometric occluder queries against world geometry (for streaming decisions)
2. **GPU-side**: Screen-space AO for rendering quality
3. **RT-side**: Ray-traced AO for high-quality mode (path traced through `CRenderNode_RenderRayTracedAmbientOcclusion`)

The auto-hide distance system suggests entities that are fully occluded don't just disappear — they get a progressively shorter hide distance, allowing partial visibility as the camera moves laterally.