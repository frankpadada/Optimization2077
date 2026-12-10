# 02 — LOD (Level of Detail) Systems

Cyberpunk 2077 uses multiple LOD subsystems spanning mesh geometry, entity representation, animation complexity, and shadow rendering. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. Mesh LOD Hierarchy

The core mesh LOD system defines how individual meshes switch between detail levels based on distance.

### Key Classes (from exe strings)
| Class | Offset | Purpose |
|-------|--------|---------|
| `CMeshLOD` | 71412528 | Root mesh LOD container |
| `IMeshLODLevel` | 71412584 | Interface for a single LOD level |
| `CMeshLODLevelExplicitMesh` | 71412632 | LOD with explicit (authored) mesh per level |
| `CMeshLODLevelCustomMesh` | 71412664 | LOD with custom procedural mesh |
| `CMeshLODLevelHide` | 71412688 | LOD that hides the mesh entirely |
| `CMeshLODLevelBaseMesh` | 71412712 | Base/lowest LOD using base mesh reference |

### LOD Mode & Switching
| String | Offset | Purpose |
|--------|--------|---------|
| `m_renderLODs` | — | Number of render LOD levels |
| `m_lodMask` | — | Bitmask for which LODs are active |
| `m_forceLOD0` | 71743450 | Force use of highest detail (LOD0) |
| `forceLOD0` | — | Per-entity force LOD0 flag |
| `m_lodSwitchDistance` | — | Distance threshold for LOD switching |
| `GetLodsCount` / `GetLodsCountResponse` | 77431808/24 | Query function for total LOD count |

### LOD Preset (Player Settings)
From `r6/config/settings/platform/pc/options.json` (line 1425):
```json
{
    "name": "LODPreset",
    "display_name": "UI-Settings-Video-Basic-LODPreset",
    "type": "string_list",
    "values": ["Low", "Medium", "High"],
    "default_index": 1
}
```

---

## 2. Entity LOD System

Entity-level LOD controls how entire entities (characters, vehicles, objects) switch between representations at distance.

### Distance-Based Presets
| String | Offset | Purpose |
|--------|--------|---------|
| `entDistanceLODsPresets` | 74062608 | Entity distance-based LOD preset definitions |
| `entLODDefinition` | 74062544 | Core entity LOD definition data |
| `entAppearanceLODsDistanceOverrideEvent` | 74062632 | Event override for appearance at distances |
| `entForcedLodDistance` | 74062816 | Force a specific LOD at given distance |

### Context-Specific Distance Overrides
The entity LOD system uses different distance thresholds depending on context:
| String | Offset | Purpose |
|--------|--------|---------|
| `m_cinematicDistanceLODs` | 74062424 | Cinematic camera distances |
| `m_consoleDistanceLODs` | 74062632 | Console (low-spec) distances |
| `m_backgroundDistanceLODs` | 74062472 | Background/off-screen distances |
| `m_cinematicVehicleDistanceLODs` | 74062728 | Vehicle cinematic distances |

### LOD Flags & Modes
| String | Offset | Purpose |
|--------|--------|---------|
| `m_compiledEntityLODFlags` | 73890872 | Compiled per-entity LOD flags |
| `entMeshComponentLODMode` | 73977488 | Mesh component LOD mode selection |
| `ChangeSceneForcedLOD` | 77257128 | Force scene LOD change |
| `ChangeEntityLOD` (via EntityScene/) | 74142416 | Change entity LOD at runtime |
| `IgnoreLODChange` | 75470568 | Skip LOD transition for this frame |

### Forced LOD Controls
| String | Purpose |
|--------|---------|
| `ForceLod` / `ForcedLod` | Force a specific LOD level |
| `m_clientForcedLod` | Client-side forced LOD |
| `Components/ForceLod0Area` | Area trigger to force all entities in region to LOD0 |
| `GlobalDisableLOD` / `DisableLOD` | Global toggle for LOD system |

---

## 3. Animation LOD System

4-tier animation update frequency reduction based on entity distance/importance:

### Tick Rate Configuration
| String | Offset | Purpose |
|--------|--------|---------|
| `LODUpdatePeriod` | 75910584 | Base LOD update period |
| `LOD0TickRate` / `LOD0BucketSize` | 75910632/168 | Highest detail: tick rate + bucket size |
| `LOD1TickRate` / `LOD1BucketSize` | 75910616/170 | Medium-high tier |
| `LOD2TickRate` / `LOD2BucketSize` | 75910600/172 | Medium-low tier |
| `LOD3TickRate` | 75910648 | Lowest detail tier (no bucket size found) |

### Animation LOD Components
| String | Offset | Purpose |
|--------|--------|---------|
| `animAnimNode_LODBegin` | 72166800 | LOD transition begin node in anim graph |
| `animAnimNode_LODEnd` | 72166776 | LOD transition end node |
| `Components/Animation/LOD` | 72716048 | Animation LOD component path |
| `m_poseLOD` | — | Current pose LOD level |
| `m_lodBoneMask` | — | Bone mask per LOD (fewer bones at lower LOD) |

### Skinning LOD
| String | Purpose |
|--------|---------|
| `UseSkinningLOD` | Toggle skinning computation LOD reduction |
| `m_turnOffLOD` | Turn off LOD for specific entity |
| `m_isConsoleLOD0` / `MCF_ConsoleLOD0` | Force console/low-spec entities to LOD0 |

---

## 4. Visual Controller LOD

The visual controller manages per-entity LOD decisions, driven by an external JSON configuration file.

### Configuration File
Found at exe offset ~74007383:
```
engine\systems\visual_controller_lod_distances.json
```

This is referenced by the `worldRuntimeSystemEntityVisualController` runtime system and controls:
- Distance thresholds for LOD transitions per entity type
- Shadow mesh switch distances (`ShadowMeshSwitchDistanceSquared`)
- Per-entity-type LOD distance overrides

### Runtime System Path
| String | Purpose |
|--------|---------|
| `worldRuntimeSystemEntityVisualController` | Runtime system managing visual controller updates |
| `[U]/EntityVisualController_Update` | Main update tick (trace path) |
| `EntityVisualController_UpdateCloth_Job` | Cloth simulation job per entity |
| `EntityVisualController_UpdateController_Job` | Controller update job |

---

## 5. Proxy LOD System

Proxy entities use simplified representations at distance, with their own LOD controls:

### Key Strings
| String | Offset | Purpose |
|--------|--------|---------|
| `ForceLODForProxies` / `ForceLODForProxy` | 77257392/416 | Force proxy LOD level |
| `LODLevelScalesForProxy` | 77257368 | Per-level scale factors for proxies |
| `InstanceFlagForceOMM2StateOnLODXAndAbove` | 77259336 | Force OMM2 state at LOD X+ (mesh optimization) |
| `RenderProxyCustomData_ClusteredProxyDisabledInstances` | — | Disable clustered proxy instances |
| `DisableClusteredProxyInstances` / `SkipClusteredProxies` | — | Skip proxy rendering entirely |

---

## 6. Shadow LOD

Separate LOD control for shadow mesh quality:

### Key Strings
| String | Offset | Purpose |
|--------|--------|---------|
| `ForceShadowLODBiasUsage` | 77259256 | Enable forced shadow LOD bias |
| `ForceShadowLODBiasUseMax` | 77259224 | Use max bias value |
| `ForceShadowLODBiasValue` | 77258768 | Specific bias value to apply |
| `m_useRayTracingShadowLODBias` | — | RT shadow-specific LOD bias |

---

## 7. Physics LOD

### Key Strings
| String | Purpose |
|--------|---------|
| `m_phxLodSwitchData` | Physics LOD switch configuration data |
| `m_phxNumLodSwitchData` | Number of physics LOD switch entries |
| `HasCrowdStaticLOD` | Check if crowd member uses static LOD for physics |

---

## 8. Emissive & Material LOD

### Key Strings
| String | Offset | Purpose |
|--------|--------|---------|
| `EmissiveLOD` | 71792760 | Emissive material LOD switching |
| `EMM_LODColoring` | 71801712 | Material LOD coloring mode (debug viz) |
| `engine\materials\debug\lod_coloring.mt` | 72726904 | Debug material for visualizing LOD levels |

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — string extraction (offsets listed above)
- **Settings**: `r6/config/settings/platform/pc/options.json` line 1425 — LODPreset setting
- **Config**: `engine/config/base/rendering.ini` and `engine/config/platform/pc/rendering.ini`

### Key External References Found in Binary
```
E:\R6.Release\dev\src\common\world\src\runtimeSystemWorldStreaming.cpp  (offset 72775280)
E:\R6.Release\dev\src\common\world\src\worldStreamingTester.cpp         (offset 72761600)
engine\systems\visual_controller_lod_distances.json                      (offset ~74007383)
```

### Build Paths Revealed
The binary contains CDPR internal build paths like `E:\R6.Release\dev\src\common\...` which reveal the source tree structure. This confirms the LOD system is implemented in:
- `common/world/` — World streaming and entity management
- Entity visual controller runtime system
- Mesh LOD definition/cook tools (editor-side)