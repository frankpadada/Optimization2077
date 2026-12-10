# 07 — Proxy Mesh System

Cyberpunk 2077 uses an extensive proxy mesh system where world geometry is represented by simplified "cooked" proxies at distance. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. Proxy Node Types (World Cooking)

The world cooking pipeline generates typed proxy nodes for different content categories:

### Cooked Proxy Nodes (from exe strings)
| Node Type | Purpose |
|-----------|---------|
| `worldCookedBuildingProxyMeshNode` | Buildings (walls, roofs, interiors) |
| `worldCookedRoadProxyMeshNode` | Road network surfaces |
| `worldCookedDecorationProxyMeshNode` | Decorations, props, clutter |
| `worldCookedQuestProxyMeshNode` | Quest-specific geometry |
| `worldCookedWaterPatchProxyMeshNode` | Water surface patches |
| `worldCookedTerrainProxyMeshNode` | Terrain heightmap/patches |
| `worldCookedPrefabProxyMeshNode` | Prefab instances (modular buildings) |
| `worldCookedAreaProxyMeshNode` | Area trigger/boundary geometry |
| `worldCookedGenericProxyMeshNode` | Unclassified/generic proxy meshes |
| `worldCookedInvalidProxyMeshNode` | Invalid/placeholder proxy (error state) |

### Runtime Proxy Nodes (non-cooked)
| Node Type | Purpose |
|-----------|---------|
| `worldBuildingProxyMeshNode` | Runtime building proxy |
| `worldRoadProxyMeshNode` | Runtime road proxy |
| `worldDecorationProxyMeshNode` | Runtime decoration proxy |
| `worldQuestProxyMeshNode` | Runtime quest proxy |
| `worldWaterPatchProxyMeshNode` | Runtime water patch |
| `worldTerrainProxyMeshNode` | Runtime terrain proxy |
| `worldAreaProxyMeshNode` | Runtime area proxy |
| `worldInvalidProxyMeshNode` | Runtime invalid/placeholder |

---

## 2. Proxy Build Parameters

### Key Strings
| String | Purpose |
|--------|---------|
| `m_proxyMeshBuildParams` | Configuration for how proxies are built/cooked |
| `MVT_ProxyMesh` | Mesh vertex type flag indicating proxy mesh |
| `m_isProxyMeshOnly` | Entity is represented only by proxy (no full mesh) |

---

## 3. Proxy Prefab Types

### Resource-Only vs Node-Only Proxies
| String | Purpose |
|--------|---------|
| `Prefabs/Proxy/ResourceProxyMeshOnly` | Proxy that provides resource data only (geometry reference) |
| `Prefabs/Proxy/NodeProxyMeshOnly` | Proxy that provides scene node data only |

This suggests two proxy modes:
1. **Resource Proxy**: Carries mesh/material references for loading but no render data
2. **Node Proxy**: Carries scene graph positioning/transformation data

---

## 4. Entity-Specific Proxy Meshes

### Appearance System Integration
The entity appearance system uses proxy meshes as simplified representations:
| String | Purpose |
|--------|---------|
| `m_proxyMesh` | Per-entity proxy mesh reference |
| `gameImpostorComponent` / `gameImpostorComponentSlotListener` | Impostor component (2D billboard substitute) |

---

## 5. Proxy LOD Integration

Proxy meshes work with the LOD system:
| String | Purpose |
|--------|---------|
| `ForceLODForProxies` / `ForceLODForProxy` | Force specific LOD for proxy rendering |
| `LODLevelScalesForProxy` | Per-LOD-level scale adjustment for proxies |
| `InstanceFlagForceOMM2StateOnLODXAndAbove` | Force OMM2 (optimized mesh material?) state at certain LOD levels |

---

## 6. Clustered Proxy Management

Proxies participate in the clustered lighting system:
| String | Purpose |
|--------|---------|
| `RenderProxyCustomData_ClusteredProxyDisabledInstances` | Track disabled proxy instances per cluster cell |
| `DisableClusteredProxyInstances` | Disable all proxies in a cluster cell |
| `SkipClusteredProxies` | Skip proxy rendering entirely (debug/perf) |

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — 65+ proxy-related strings extracted
- **Naming Convention**: Follows the pattern `world[Category]ProxyMeshNode` consistently across 10+ categories

### Architecture Notes
The proxy system reveals a clear separation between:

```
World Cooking Pipeline (Editor/Build Time)
├── worldCookedBuildingProxyMeshNode    ← Buildings get specialized proxies
├── worldCookedRoadProxyMeshNode        ← Roads get road-specific tessellation
├── worldCookedTerrainProxyMeshNode     ← Terrain gets heightmap-based proxy
├── worldCookedDecorationProxyMeshNode  ← Props get simplified collision+visual
├── worldCookedPrefabProxyMeshNode      ← Modular buildings assembled from parts
└── ...

Runtime System (Game Time)
├── worldBuildingProxyMeshNode          ← Loaded from cooked data
├── worldRoadProxyMeshNode              ← With streaming + culling integration
└── ...
```

The "cooked" vs runtime distinction means the editor bakes proxy meshes into the archive files, and at runtime they're loaded as lightweight representations. The `Invalid` node type suggests error handling during cooking/loading.

### Relationship to World Streaming
Proxy meshes are likely the primary content that gets streamed — when a sector loads, its proxies become available; when it unloads, proxies are released. This connects directly to:
- **Sector-based streaming** (doc 04)
- **Streaming culling** (doc 01) 
- **Auto-hide distance** for occluded proxies (doc 03)