# 06 — Clustered Lighting & Rendering Pipeline

Cyberpunk 2077 uses a clustered forward lighting architecture with extensive shader variant management. Evidence from string analysis of `Cyberpunk2077.exe`.

---

## 1. Clustered Forward Lighting

The renderer uses cluster-based light culling for efficient many-light scenarios:

### Key Strings
| String | Purpose |
|--------|---------|
| `CRenderNode_ClusteredLightsCull` | Dedicated render node for clustered light culling |
| `Rendering/Debug/Lighting/ClusteredForwardLightsCount` | Debug: count forward-clustered lights |
| `Rendering/Debug/Lighting/ClusteredDeferredLightsCount` | Debug: count deferred-clustered lights |
| `worldEClusteringModel` | Clustering model enum (tile size, hierarchy) |

### Light Blocker Variants
The clustered lighting system has separate shader paths for light blockers and contact shadows:
```
m_shaderLightsComputeGlobalOnly_Clustered_                          → Base forward cluster path
m_shaderLightsComputeGlobalLocalShadows_Clustered_                   → With local shadow maps
m_shaderLightsComputeGlobalLocalContactShadows_Clustered_            → With contact shadows
m_shaderLightsComputeGlobalLocalShadowsRT_Clustered_                 → With ray-traced shadows
m_shaderLightsComputeGlobalOnly_Clustered_LightBlockers_             → Forward + light blockers
m_shaderLightsComputeGlobalLocalShadows_Clustered_LightBlockers_     → Local shadows + blockers
m_shaderLightsComputeGlobalLocalContactShadows_Clustered_LightBlockers_ → Contact + blockers
m_shaderLightsComputeGlobalLocalShadowsRT_Clustered_LightBlockers_   → RT shadows + blockers
```

This reveals **8 distinct shader permutations** for the clustered lighting compute pass.

---

## 2. Proxy Instance Management

### Clustered Proxy System
| String | Purpose |
|--------|---------|
| `RenderProxyCustomData_ClusteredProxyDisabledInstances` | Track disabled proxy instances per cluster |
| `DisableClusteredProxyInstances` / `SkipClusteredProxies` | Disable entire clusters of proxies |

---

## 3. Full Render Node Pipeline (170+ Nodes)

From the exe strings, the complete render pipeline includes these notable nodes:

### Scene Preparation & Present
| Node | Purpose |
|------|---------|
| `CRenderNode_StartRender` / `_EndRender` | Frame start/end markers |
| `CRenderNode_PrepareSceneRendering` | Prepare scene for rendering (culling, sorting) |
| `CRenderNode_Synchronize` | CPU-GPU synchronization point |
| `CRenderNode_Present` | Final present/swap chain |
| `CRenderNode_Epilogue` | End-of-frame cleanup |

### Resource Declaration & Management
| Node | Purpose |
|------|---------|
| `CRenderNode_DeclareCommonResourceAllocs` | Standard resource allocation |
| `CRenderNode_DeclareCommonResourceAllocs_SafeMode` | Safe-mode (low VRAM) allocations |
| `CRenderNode_DeclareCommonResourceAllocs_FinalOnly` | Final-only resources (skip intermediate) |
| `CRenderNode_DeclareCommonResourceAllocs_GBufferOnly` | G-Buffer only mode |
| `CRenderNode_DeclareCommonResourceAllocs_HitProxy` | Ray-tracing hit proxy allocations |
| `CRenderNode_FlushBufferGrabs` / `_TextureGrabs` | Flush grabbed buffers/textures |
| `CRenderNode_CleanupBatchDataAllocator` | Clean up batch data allocator |

### Lighting & Shadow Passes
| Node | Purpose |
|------|---------|
| `CRenderNode_ClusteredLightsCull` | Cluster light culling |
| `CRenderNode_RenderLightsIntegrate` | Light integration pass |
| `CRenderNode_MarkTransparentShadow` | Transparent shadow marking |
| `CRenderNode_MarkTransparentReflection` | Transparent reflection marking |

### Ray-Tracing Passes
| Node | Purpose |
|------|---------|
| `CRenderNode_RenderRayTracedGlobalShadow` | RT global (sun) shadows |
| `CRenderNode_RenderRayTracedReSTIRGI` | RT ReSTIR global illumination |
| `CRenderNode_RenderRayTracedReflections` | RT reflections |
| `CRenderNode_RenderRayTracedAmbientOcclusion` | RT ambient occlusion |
| `CRenderNode_AccelerationStructureUpdateEpilogue` | BLAS/TLAS update completion |

### Upscaling & Output
| Node | Purpose |
|------|---------|
| `CRenderNode_ApplyDLSS` | NVIDIA DLSS upscaling |
| `CRenderNode_ApplyXESS` | Intel XeSS upscaling |
| `CRenderNode_ResolveDistortion` | Distortion resolution (refraction, etc.) |

### Scene-Specific Passes
| Node | Purpose |
|------|---------|
| `CRenderNode_RenderSkyScattering` | Atmospheric sky rendering |
| `CRenderNode_RenderElementsTodvis` | Time-of-day visibility elements |
| `CRenderNode_PrepareHitProxyRendering` | Hit proxy preparation (RT) |
| `CRenderNode_PrepareBlankRendering` | Blank/clear rendering setup |
| `CRenderNode_ComputeShadingRateImage` | Shading rate image computation (VRS) |
| `CRenderNode_RenderFogOverlay` | Fog volume overlay pass |

---

## 4. Batched Physics Queries

### Key Strings
| String | Purpose |
|--------|---------|
| `Batched_RaycastN_Preprocessing` / `_Processing` | Batch raycast queries (physics) |
| `Batched_SweepN_Preprocessing` / `_Processing` | Batch sweep queries (physics) |
| `m_useBatchedRender` | Enable batch rendering mode |

---

## 5. Compute Shading Rate (Variable Rate Shading)

### Key Strings
| String | Purpose |
|--------|---------|
| `CRenderNode_ComputeShadingRateImage` | VRS shading rate image computation pass |
| `PSODescRasterizerModeCullMode` | Rasterizer state including cull mode per PSO |

---

## Source Locations

### Files Analyzed
- **Primary**: `bin/x64/Cyberpunk2077.exe` — 170+ `CRenderNode_*` strings extracted
- **Settings**: `r6/config/settings/platform/pc/options.json` — Ray tracing toggles (line ~1463+)

### Key Upscaling DLLs Found in `bin/x64/`
| DLL | Technology |
|-----|-----------|
| `nvngx_dlss.dll` | NVIDIA DLSS |
| `nvngx_dlssd.dll` | NVIDIA DLSS Denoiser |
| `nvngx_dlssg.dll` | NVIDIA DLSS Frame Generation |
| `libxess_dx11.dll` / `libxess.dll` / `libxess_fg.dll` | Intel XeSS (DX11, core, frame gen) |
| `amd_fidelityfx_*.dll` | AMD FSR (upscaler, loader, frame gen) |
| `sl.interposer.dll` / `sl.dlss*.dll` / `sl.reflex.dll` | NVIDIA Streamline framework |

### Architecture Notes
The render pipeline is fully data-driven through render nodes, with:
1. **Clustered forward lighting** as the primary light dispatch method (8 shader permutations)
2. **Ray tracing** integrated at multiple stages (shadows, GI via ReSTIR, reflections, AO)
3. **Three upscaling paths**: DLSS, XeSS, FSR — all with frame generation support
4. **Variable Rate Shading** for adaptive shading rate per pixel region