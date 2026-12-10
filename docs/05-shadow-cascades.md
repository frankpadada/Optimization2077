# 05 — Shadow Cascade System

Cyberpunk 2077 uses cascaded shadow maps with per-cascade configuration, blend ranges, and culling integration. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. Cascade Configuration Structure

### Core Settings
| String | Purpose |
|--------|---------|
| `ShadowCascadeConfig` | Root cascade configuration struct |
| `EnableShadowCascades` | Toggle cascaded shadows on/off |
| `CascadeShadows` | General cascade shadow toggle/path |
| `CascadedShadowsResolution` | Resolution of the cascade texture |
| `CascadedShadowsRange` | Total range covered by all cascades combined |

### Per-Cascade Parameters (0-3)
Each cascade has its own range, filter size, blend range, and depth bias:

| Parameter | Cascade 0 | Cascade 1 | Cascade 2 | Cascade 3 |
|-----------|-----------|-----------|-----------|-----------|
| Range | `CascadeRange0` | `CascadeRange1` | `CascadeRange2` | `CascadeRange3` |
| Filter Size | `CascadeFilterSize0` | `CascadeFilterSize1` | `CascadeFilterSize2` | `CascadeFilterSize3` |
| Blend Range | `CascadeBlendRange0` | `CascadeBlendRange1` | `CascadeBlendRange2` | `CascadeBlendRange3` |
| Depth Bias | `CascadeDepthBias0` | `CascadeDepthBias1` | `CascadeDepthBias2` | `CascadeDepthBias3` |

### Night-Time Cascades (Separate Configuration)
The engine uses different cascade ranges at night vs. day:

| Parameter | Cascade 0 (Night) | Cascade 1 (Night) | Cascade 2 (Night) | Cascade 3 (Night) |
|-----------|-------------------|-------------------|-------------------|-------------------|
| Range | `CascadeRangeAtNight0` | `CascadeRangeAtNight1` | `CascadeRangeAtNight2` | `CascadeRangeAtNight3` |

This suggests the cascade ranges are dynamically adjusted based on sun/moon position — tighter cascades at night when the light direction changes.

### Receiver Bias
| String | Purpose |
|--------|---------|
| `CascadeShadowReceiverBiasAlongNormal` | Per-pixel normal-biased shadow reception to reduce acne |

---

## 2. Cascade Culling Integration

Cascaded shadows have their own culling pipeline:

### Key Strings
| String | Offset | Purpose |
|--------|--------|---------|
| `DoCull_Cascades` | 77210432 | Dedicated cascade culling phase in the render node |
| `CascadeFrontCullingPlaneDistance` | 77275296 | Front-plane culling distance per cascade |
| `CascadeUseBackfacesAsCullingPlanes` | 77275384 | Use shadow volume back faces as additional cull planes |
| `CascadesHeuristicForceRefresh` | — | Force-refresh heuristic (avoid stale cascades) |

---

## 3. Foliage Shadow Cascade Integration

Foliage has special cascade gradient handling to avoid harsh shadow boundaries:

### Key Strings
| String | Purpose |
|--------|---------|
| `m_foliageShadowCascadeGradient` | Enable/disable per-foliage gradient |
| `m_foliageShadowCascadeFilterScale` | Filter scale for foliage shadows within cascades |
| `m_foliageShadowCascadeGradientDistanceRange` | Distance range over which the gradient fades |
| `FoliageShadowConfig` | Foliage-specific shadow configuration struct |

---

## 4. Local Shadow Maps (Non-Cascaded)

In addition to cascaded sun shadows, there's a local shadow system:

### Key Strings
| String | Purpose |
|--------|---------|
| `CRenderNode_RenderLocalShadowMaps` | Render node for local (point/spot) shadows |
| `DoCull_LocalShadowMaps` | Culling phase specifically for local shadow maps |
| `LocalShadowCullingRadius` | Maximum radius from observer for local shadow rendering |
| `LocalShadows_CullAndCollect_PerLight` | Per-light culling and collection of local shadow casters |

---

## 5. Ray-Traced Shadows

### Key Render Nodes
| String | Purpose |
|--------|---------|
| `CRenderNode_RenderRayTracedGlobalShadow` | RT global (sun) shadows |
| `m_useRayTracingShadowLODBias` | LOD bias for RT shadow quality |
| `ForceShadowLODBiasUsage` / `ForceShadowLODBiasValue` | Force specific RT shadow LOD bias |

---

## 6. Shadow Marking & Resolution

### Transparent Shadow/Reflection Markers
| String | Purpose |
|--------|---------|
| `CRenderNode_MarkTransparentShadow` | Mark transparent objects that cast shadows |
| `CRenderNode_MarkTransparentReflection` | Mark transparent objects for reflection probes |

---

## 7. Settings Integration

From the game's graphics settings, shadow-related options feed into cascade configuration:
- Shadow quality preset affects `CascadedShadowsResolution` and cascade ranges
- RT shadows toggle switches between traditional cascade maps and ray-traced approach

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — string extraction at listed offsets
- **Render Pipeline**: Identified through `CRenderNode_*` naming convention (170+ render nodes found)

### Key Internal Paths Revealed
```
CRenderNode_RenderRayTracedGlobalShadow     → RT shadow pass
CRenderNode_RenderLocalShadowMaps           → Local shadow pass  
DoCull_Cascades                              → Cascade culling phase
DoCull_LocalShadowMaps                       → Local shadow culling phase
```

### Architecture Notes
The cascade system appears to use **4 cascades** (indices 0-3) with:
1. Exponential range distribution (nearest cascade = tightest resolution)
2. Separate night-time ranges (suggests sun-angle-dependent calculation)
3. Per-cascade blend zones for smooth transitions between levels
4. Foliage-aware gradient to soften shadow edges on vegetation