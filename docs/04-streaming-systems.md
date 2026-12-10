# 04 — Streaming Systems

Cyberpunk 2077 uses a sector-based world streaming system with prefetch mechanisms, resource pools, and container-level I/O management. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. World Streaming Architecture

### Core Runtime System
| String | Offset | Purpose |
|--------|--------|---------|
| `worldRuntimeSystemWorldStreaming` | — | Main world streaming runtime system |
| `InitializeWorldStreaming` | 74524200 | Initialization function |
| `LoadStreamingWorld` | 72775072 | Load a streaming world instance |
| `LoadStreamingWorldResource` | 72775712 | Load streaming world resource data |
| `RuntimeSystemWorldStreaming does not exist!` | — | Error message (confirms runtime system pattern) |

### Internal Source Paths (Revealed in Binary)
```
E:\R6.Release\dev\src\common\world\src\runtimeSystemWorldStreaming.cpp  (offset 72775280)
E:\R6.Release\dev\src\common\world\src\worldStreamingTester.cpp         (offset 72761600)
```

These paths confirm the streaming system lives in `common/world/` and includes a dedicated tester.

---

## 2. Sector-Based Streaming Grid

The world is divided into sectors/blocks for streaming:

### Sector Data Structures
| String | Purpose |
|--------|---------|
| `worldStreamingSectorDescriptor` | Descriptor data for each sector |
| `worldStreamingBlockIndex` | Index lookup for streaming blocks |
| `worldStreamingBlock` | Individual block within a sector |
| `worldStreamingSectorVariant` | Sector variant (different content states) |
| `worldStreamingSectorCategory` | Category classification for sectors |
| `worldStreamingSectorInplaceContent` | In-place content updates within sectors |
| `worldStreamingSector` | Base sector structure |

### World Streaming Data Groups
| String | Purpose |
|--------|---------|
| `worldStreamingDataGroup` | Grouping of streaming data for batch operations |
| `worldStreamingWorld` | Top-level world streaming state |

### Query Interfaces
| String | Purpose |
|--------|---------|
| `worldStreamingQueryRoadData` | Road network query from streamed sectors |
| `worldStreamingQueryDataResource` | General data resource query interface |

---

## 3. Streaming Culling Integration

The streaming system has its own culling pipeline (documented in detail in [01-culling-systems.md](01-culling-systems.md)):

### Key Paths
| String | Purpose |
|--------|---------|
| `Streaming/Culling` | Root path for streaming-specific culling |
| `Streaming/Grid/Culling` | Grid-based sector culling |
| `Streaming/Culling/AutoHideDistanceNear` | Near-range auto-hide distance |
| `Streaming/Culling/StaticDecals` | Static decal culling within streams |
| `Streaming/Culling/DynamicSphere` | Dynamic sphere test for streaming |
| `Streaming/Culling/Fallback` | Fallback when primary cull fails |

---

## 4. Prefetch System

A multi-layer prefetch system that pre-loads content before it's needed:

### Container Prefetch
| String | Purpose |
|--------|---------|
| `AddContainerStreamingPrefetch` | Add a container to the prefetch queue |
| `RemoveContainerStreamingPrefetch` | Remove from prefetch queue |

### Appearance Prefetch (Entity)
Pre-loads entity visual appearances before they become visible:
| String | Purpose |
|--------|---------|
| `PrefetchAppearanceChange` | Initiate appearance prefetch for an entity |
| `Entity/PrefetchAppearanceChange` | Entity-level appearance prefetch path |
| `Entity/FinalizePrefetchAppearanceChange` | Complete the appearance swap |
| `m_prefetchAppearance` | Per-entity prefetch state flag |
| `questCharacterManagerVisuals_PrefetchEntityAppearance` | Quest system integration |

### Position-Based Prefetch
The streaming observer uses a prefetch position (separate from camera):
```
Player at [%.2f, %.2f, %.2f], prefetch position at [%.2f, %.2f, %.2f], 
isTeleporting=%d, isCloseEnoughToPrefetchPosition=%d, isPrefetchReady=%d
```

| String | Purpose |
|--------|---------|
| `m_prefetchPositionRef` | Reference point for prefetch calculations |
| `PrefetchStreamingPosition` | Get the current streaming/prefetch position |
| `FreeCameraIsStreamingContentObserver` | Free camera acts as content observer |
| `AdjustableStreamingRangeTarget` | Adjustable range based on movement speed |
| `AIAdjustableStreamingRangeTarget` | AI-specific adjustable range |

### Event Prefetch (Audio)
| String | Purpose |
|--------|---------|
| `event_prefetcher` / `questAudioEventPrefetchNode` | Audio event prefetch node in quest system |
| `AddEventPrefetch` / `RemoveEventPrefetch` | Manage audio event prefetch list |
| `m_prefetchEvents` | Prefetched audio events storage |

### Streaming Parameters Structure
| String | Purpose |
|--------|---------|
| `StreamingPrefetchParams` | Legacy prefetch parameters struct |
| `StreamingPrefetchParamsNew` | Updated prefetch parameters struct |

---

## 5. Resource Pools

Dedicated memory pools for different resource types:

### Known Pools (from exe strings)
| Pool Name | Purpose |
|-----------|---------|
| `PoolRoot` / `PoolDefault` | Base/legacy pool infrastructure |
| `PoolEngine` | Engine-level allocation pool |
| `PoolFrame` / `PoolDoubleBufferedFrame` | Per-frame transient data |
| `PoolDecals` | Decal rendering resources |
| `PoolFoliage` | Foliage instance data |
| `PoolVisibilityScene` | Visibility scene computation data |
| `PoolVisibilitySystem` | Visibility system state |
| `PoolOccluderShapes` | Geometric occluder shapes |
| `PoolAudioAcousticStreaming` | Audio streaming buffers |
| `PoolAnimBufferStreaming` | Animation buffer for streaming |
| `PoolAnimStreaming` | General animation streaming pool |
| `PoolStreamingQuery` | Streaming query result pool |

---

## 6. Streaming Distance & Range Control

### Distance Parameters
| String | Offset | Purpose |
|--------|--------|---------|
| `defaultStreamingDistance` | 71798440 | Default streaming distance for entities |
| `m_applyMaxStreamingDistance` | 72796024 | Apply maximum streaming distance cap |
| `m_alphaHackStreamingDistanceOverride` | 74509352 | Alpha hack override (likely dev/debug) |
| `CullingDistanceVehicle` | 74130312 | Vehicle-specific culling/streaming distance |
| `CullingDistanceCharacter` | 74130336 | Character-specific streaming distance |

### Streaming Monitor System
| String | Purpose |
|--------|---------|
| `gameIStreamingMonitorSystem` / `gameStreamingMonitorSystem` | Game-level streaming monitor (telemetry/debug) |
| `IsStreaming` / `IsStreamingTestFinished` | Test/monitor query functions |
| `gsmState_SessionStreamingAware` | Game session state: aware of streaming status |

---

## 7. Animation Streaming

### Key Strings
| String | Purpose |
|--------|---------|
| `PoolAnimBufferStreaming` / `PoolAnimStreaming` | Dedicated animation streaming pools |
| `SAnimationBufferStreamingOption` | Streaming option configuration struct |
| `m_streamingOption` / `m_streamingContext` | Per-entity streaming state |
| `StreamingAnimation` | Animation streaming toggle/path |
| `UseFakeStreamingDelay` | Debug: fake delay for testing stream timing |

---

## 8. Streaming World Observer Modes

The streaming system uses different observer positions depending on game mode:
| String | Purpose |
|--------|---------|
| `m_streamingObserverMode` / `rendEStreamingObserverMode` | Observer mode enum (camera, player, vehicle) |
| `streamingReferencePosition` | Reference position for streaming calculations |
| `streamingBoundingBox` | Bounding box of currently streamed content |

---

## 9. Wwise Audio Streaming Integration

### Archive Files
From the game's archive directory:
- `audio_1_general.archive` — General audio (includes streaming metadata)
- `audio_2_soundbanks.archive` — Sound banks for audio streaming
- `memoryresident_1_general.archive` — Memory-resident audio (preloaded, no streaming needed)

### Wwise Integration Points
| String | Purpose |
|--------|---------|
| `E:\R6.Release\dev\src\common\soundEngine\src\wwiseContainerStreaming.cpp` | Wwise container streaming source file |
| `MonitorStreamingDeviceDestroyed@Monitor@AK` | Streaming device monitoring |
| `m_drivingStreamingAmbientEmittersDistanceRolloff` | Ambient emitter distance rolloff for streaming audio |

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — string extraction at listed offsets
- **Archives**: `archive/pc/content/*.archive` — audio and content archive structure
- **Config**: `engine/config/base/scenesystem.ini` — scene system interrupt distances

### Key Internal Paths Revealed
```
E:\R6.Release\dev\src\common\world\src\runtimeSystemWorldStreaming.cpp
E:\R6.Release\dev\src\common\world\src\worldStreamingTester.cpp
E:\R6.Release\dev\src\common\soundEngine\src\wwiseContainerStreaming.cpp
base\streaming\test\benchmark\benchmark.gamedef
```

### Archive File Naming Convention
The archive system uses a tiered naming scheme:
| Tier | Example | Content Type |
|------|---------|-------------|
| 1 (general) | `audio_1_general.archive` | General/metadata audio |
| 2 (soundbanks) | `audio_2_soundbanks.archive` | Sound bank data |
| 3 (world) | `basegame_3_nightcity*.archive` | World/terrain/GI/night city |
| 4 (data) | `basegame_4_gamedata.archive` | Game data definitions |
| 5 (video) | `basegame_5_video.archive` | Video content |

Higher numbers = larger/more specialized archives. The split suggests different compression or access patterns.