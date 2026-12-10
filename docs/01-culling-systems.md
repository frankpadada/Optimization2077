# 01 — Culling Systems

Cyberpunk 2077 / REDengine 4 implements multiple culling layers to reduce draw calls and rendering overhead. Evidence extracted from string analysis of `Cyberpunk2077.exe`.

---

## 1. Camera Frustum Culling

The primary visibility test: objects outside the camera view frustum are culled before rasterization.

### Key Strings (from exe)
| String | Offset | Context |
|--------|--------|---------|
| `CFrustum` | 71388816 | Core frustum class |
| `IsInCameraFrustum` | 75480184 | Camera frustum test function |
| `enableCameraFrustumCulling` | 75441336 | Tweak: enable/disable per-entity |
| `m_ignoreFrustumCheck` | — | Per-entity override to skip frustum test |
| `SetForcedVisibleOnlyInFrustum` | — | Force visibility only within frustum bounds |
| `visQuerySingleFrustum` | — | Single-frustum visibility query |
| `visQueryMultiFrustum` | — | Multi-frustum (e.g., mirror/Split-screen) query |
| `VisibilityFrustumOffset` | 77268... | Frustum offset for visibility calculations |
| `Rendering/Visibility/CascadesFrustums` | — | Debug path: cascade-specific frustums |

### Check Functions
- `CheckIfVehicleIsInFrustum` (offset ~75660632) — Vehicle-specific frustum test
- `TargetingSystemUser::BroadphaseFrustumTests` — Targeting broad-phase uses frustum tests
- `OutOfFrustum` / `UseFrustum` — State flags for frustum membership

### Nameplate Frustum Ranges (UI optimization)
Nameplates use distance-based frustum range config:
```
NameplateConfig.FrustumRangeClosest.min
NameplateConfig.FrustumRangeClosest.max
NameplateConfig.FrustumRangeClosest.distance
NameplateConfig.FrustumRangeFurthest.min
NameplateConfig.FrustumRangeFurthest.max
NameplateConfig.FrustumRangeFurthest.distance
```

---

## 2. Render Node Culling Pipeline

The culling pipeline is executed through a series of `CRenderNode_DoCulling` sub-phases, visible as debug/trace strings:

### Key Strings (from exe)
| String | Offset | Purpose |
|--------|--------|---------|
| `DoCull_MainScene` | 77210312 | Main scene culling pass |
| `DoCull_SceneLayer` | 77210360 | Per-layer culling |
| `DoCull_Cascades` | 77210432 | Shadow cascade-specific culling |
| `DoCull_LocalShadowMaps` | 77210336 | Local shadow map culling |
| `DoCull_RayTracedObjects` | 77210488 | Ray-traced object culling (BLAS) |
| `DoCull_QueryOnlyBoxes` | 77210464 | Query-only box intersection test |
| `DoCull_PrepareSceneQuery` | 77210432 | Scene query preparation |
| `CRenderNode_DoCulling` | 77219272 | Main culling render node |
| `CRenderNode_ClusteredLightsCull` | 77217304 | Clustered light culling node |

### Pipeline Order (inferred)
```
DoCull_PrepareSceneQuery → DoCull_MainScene → DoCull_SceneLayer 
→ DoCull_Cascades → DoCull_LocalShadowMaps → DoCull_RayTracedObjects 
→ DoCull_QueryOnlyBoxes
```

---

## 3. Shadow Culling

### Global Shadow Culling
| String | Offset | Purpose |
|--------|--------|---------|
| `EnableGlobalShadowCulling` | 77266936 | Toggle global shadow culling |
| `LocalShadowCullingRadius` | 77266768 | Radius for local shadow culling |
| `LocalShadows_CullAndCollect_PerLight` | 77266584 | Per-light shadow collection with culling |
| `CascadeFrontCullingPlaneDistance` | 77275296 | Front culling plane distance for cascades |
| `CascadeUseBackfacesAsCullingPlanes` | 77275384 | Use back faces as additional culling planes |

### Debug Visualization
- `Rendering/Debug/Mirror/CullingBox` — Mirror debug draw for culling boxes

---

## 4. Streaming Culling System

A dedicated streaming/culling subsystem that works with the world sector grid:

### Key Strings (from exe)
| String | Offset | Purpose |
|--------|--------|---------|
| `Streaming/Culling` | — | Root streaming culling path |
| `Streaming/Culling/AutoHideDistanceNear` | — | Near auto-hide distance for streaming |
| `Streaming/Culling/StaticDecals` | — | Static decal streaming cull |
| `Streaming/Culling/DynamicSphere` | — | Dynamic sphere-based culling |
| `Streaming/Culling/Fallback` | — | Fallback culling mode |
| `Streaming/Culling/SecondaryRefPoint` | — | Secondary reference point for culling |
| `Streaming/Culling/NonAirVehicle` | — | Vehicle-specific culling (ground) |
| `Streaming/Culling/NonAirVehicle/RoadInterpolation` | — | Road interpolation for vehicles |
| `Streaming/Grid/Culling` | — | Grid-based sector culling |

---

## 5. Distance-Based Culling

Entity-level distance culling parameters:

### Key Strings (from exe)
| String | Offset | Purpose |
|--------|--------|---------|
| `CullingDistanceVehicle` | 74130312 | Vehicle culling distance |
| `CullingDistanceCharacter` | 74130336 | Character culling distance |
| `m_cullingBoxOffset` | 74218312 | Culling box offset vector |
| `m_cullingBoxExtents` | 74218344 | Culling box extents (AABB) |
| `CullingAngleDegrees` | 72783352 | Angular culling threshold |
| `RoughCullingRejectionRange` | — | Early rejection range for rough cull |

---

## 6. Entity-Level Culling Controls

Per-entity flags and overrides:
| String | Purpose |
|--------|---------|
| `m_forceCulledPeripheralColor` | Force color when culled peripherally |
| `m_forceCulledAlwaysColor` | Force color when always culled |
| `worldDebugColoring_StreamingCullingFlag` | Debug: visualize streaming cull state |
| `entdismembermentCullObject` | Dismemberment parts get own cull objects |
| `CullMesh` / `CullObject` | Basic mesh/object cull markers |

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — string extraction at ASCII offsets listed above
- **Settings**: `r6/config/settings/platform/pc/options.json` — LOD preset (line 1425) affects culling distances
- **Config**: `engine/config/base/rendering.ini` and `engine/config/platform/pc/rendering.ini`

### Extraction Method
Strings extracted from the executable binary using ASCII printable character scanning (min length 8 chars). Offsets are byte positions within `Cyberpunk2077.exe`.

### Tool Reference
- **rea project** (`C:\APPS\Coding\Github Projects\rea`): General reverse engineering toolkit with PE analysis, Frida integration, and binary inspection tools. Useful for deeper runtime analysis of the culling functions at their respective offsets.