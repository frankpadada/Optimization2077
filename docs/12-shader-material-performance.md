# 12 — Shader & Pipeline State (PSO) System

**Phase:** Roadmap Phase 3.4 (HIGH priority)
**Data source:** `Cyberpunk2077.exe` static string scans, passes 1–4 ([search-exe-strings.ps1](../scripts/search-exe-strings.ps1) … [search-exe-strings4.ps1](../scripts/search-exe-strings4.ps1)) → all four `exe-matched-strings*.txt` data files in the project root.
**Note on noise:** pass 4's short keywords `PSO`, `pso`, `tlas` also matched substring false positives (`PSObject`, `Atlas`) — those are excluded below. Genuine hits remain.

---

## 1. Shader Cache Architecture: Pooled + Read-Only Layers

From part3/part4 shader-cache strings:

| String | Offset (exe) | Meaning |
|---|---|---|
| `PoolShaderCache` | 71729168 | Memory-pool allocator for the whole shader cache subsystem (part of the 14-pool hierarchy from doc 04/08) |
| `PoolShaderCacheData`, `PoolShaderCacheData_ShaderBinaries` | 71729256 | Pool entry types: cache data + raw binary blobs kept separately |
| `PoolPSOCache` | 71813208 | **Dedicated PSO cache pool** — pipeline state objects pooled independently of shader binaries |
| `ShaderCacheReadOnly` | 77490496 | A read-only cache layer (persisted/on-disk variant, never written at runtime) |
| `AllowShaderCacheReload` | 77261512 | Runtime toggle to reload cached shaders from disk |
| `ShaderCacheReloadTimeCheck` | 77261480 | Time-budgeted reloading — cache load is spread across frames rather than blocking startup |

**Interpretation (Strong inference):** CDPR ships a persistent shader cache; the engine can validate/reload it at runtime with a per-frame time budget (`ShaderCacheReloadTimeCheck`), and read-only + read-write pools separate shipped binaries from runtime-generated ones. This is the mechanism behind CP2077's post-launch PSO stutter mitigation (patch-era known behavior) — **Hypothesis** to verify by watching for disk I/O during first minutes of gameplay.

## 2. Async Pipeline Compilation & Default PSOs

- `CompilePSOAsync` (77512952, part4:52) — asynchronous PSO compilation path exists; the engine does not block rendering while compiling state objects.
- `CreateDefaultPSOs` (77265080, part4:55) — a set of engine default PSOs created at init (likely for UI/debug/blit passes).
- `Overlay/Stats/GPU_PSOs` (72710144, part3 line 184 region / part4:184) — an in-engine stats overlay counter for **GPU PSO count**, indicating the runtime tracks live pipeline objects as a metric.

## 3. Serialized PSODesc Format (Engine-Internal Descriptor Language)

The exe contains a complete serialized descriptor grammar used by the shader database (redscript/scenecooked serialization):

```
PSODescRenderTarget / PSODescRenderTargetSetup     (71740184, 71740504)
PSODescBlendModeDesc: BlendModeFactor              (71738536)
                     BlendModeOp                   (71738560)
                     BlendModeWriteMask            (71738320)
PSODescDepthStencilModeDesc: ComparisonMode        (71739872 / 71738496)
                            StencilOpMode          (71738456)
PSODescRasterizerModeDesc: CullMode                (71738384)
                          FrontFaceWinding         (71738416)
                          OffsetMode               (71738352)
PSODescPrimitiveTopologyType                       (71738584)
PSODescStencilFuncDesc                             (71739792)
```

- `PipelineState` / `SetPipelineState1` (77511168, 77511360) — engine-level PSO type + DX12 API wrapper.
- `AppendVertexShaderCustomSlotParams` (77257472) and MSH types `MSH_VertexShader` / `MSH_PixelShader` (71774800, 71774784) — mesh-shader-style vertex/pixel shader slot abstraction with custom parameter slots.
- `m_enablePixelShader` (71820880) — pixel shading can be toggled per draw object (likely for shadow-only/masked passes).

**Why it matters:** PSOs are described **declaratively in cooked content**, so the engine can hash/lookup PSOs from serialized descriptors instead of ad-hoc creation — this enables the PSO cache (§1–2) and stable PSO keys across sessions. Evidence: **Verified static**; caching rationale = **Strong inference**.

## 4. Batching / Command List Submission (Shader-side CPU cost)

Adjacent command-submission strings found alongside shader work:

- `CloseAndSubmitCommandLists_ReleaseBatch_Graphics` (77501960, part3:99)
- `CloseAndSubmitCommandLists_ReleaseBatch_Compute` (77501735, part3:35)
- `CRenderNode_CleanupBatchDataAllocator` (77218416, part3:115)
- `AddSceneBatch`, `AllowBatchedMeshRender`, `BatchSize`, `m_useBatchedRender` (part3:47, 61, 84, 495)
- `FlowAllocator_PreConsume_Batch` / `FlowAllocator_Resolve_AllocBatch` (part3:207–208) — frame-scoped flow allocator with batch pre-consumption for render-side GPU memory.

These tie shader/PSO state to the **batched rendering submission path**: command lists are closed and released per batch, graphics vs compute tracked separately (see also async-compute doc 16 later). Evidence: **Verified static** names; behavior = **Strong inference**.

## 5. Job-System Adjacent Findings (feeds doc 09)

While scanning for shader keywords, these job/GPU scheduling strings surfaced and are recorded here because they complete the picture:

- `?CloseAndSubmitCommandLists_ReleaseBatch_*` — RTTI mangled names at 775017xx–775019xx.
- `::SIsMainThread()` (71409920) and `::SIsMainThread() && !g_tls_IsDispatcherThread` (77462344) — main-thread guards with a thread-local dispatcher-thread flag (`g_tls_IsDispatcherThread`).
- `WorkerThreadStackSizeKB` (77462128) — configurable worker stack size for job workers.
- `PoolJobs2ParallelForJobEntries`, `PoolJobs2ParallelForSharedCounterEntries` (77461464, 77461496) and `PoolJobs2Dispatcher` mangled name (part3:34, offset 77461269) — the **job dispatcher** ("Jobs2" = REDengine's job system namespace) with pooled ParallelFor entry descriptors.
- `SubmitFenceWaitEvent` (77501072) — GPU fence wait submission events (GPU→CPU sync instrumentation).

## 6. Open Questions for Runtime Verification

1. Does `CompilePSOAsync` block the render thread on first use of a PSO, or fall back to a default state? (Nsight Graphics: watch pipeline-state-creation stalls in first-run capture.)
2. What lives in `ShaderCacheReadOnly` vs writable pool — shipped `.bincache` style files? Check archive/pc/content/basegame_1_engine for cache blobs.
3. PSO count distribution per frame (`Overlay/Stats/GPU_PSOs`) → churn analysis during scene transitions.
4. Whether batched submit paths correlate with the `DistantShadowsMaxBatchSize` / `DistantShadowsMaxTrianglesPerBatch` knobs (part3:169–170) for distant shadow geometry batching.

## Source Index

| String | Offset | File |
|---|---|---|
| `PoolShaderCache*` family | 71729168–71729256 | part4:194–197 |
| `PoolPSOCache` | 71813208 | part4:193 |
| `ShaderCacheReadOnly`, `AllowShaderCacheReload`, `ShaderCacheReloadTimeCheck` | 77490496, 77261512, 77261480 | part4:265–266, 25 |
| `CompilePSOAsync` | 77512952 | part4:52 |
| `CreateDefaultPSOs` | 77265080 | part4:55 |
| `Overlay/Stats/GPU_PSOs` | 72710144 | part4:184 |
| `PSODesc*` grammar (×15) | 71738320–71740504 | part4:198–212 |
| `AppendVertexShaderCustomSlotParams`, `MSH_*` shaders | 77257472, 71774784–71774800 | part4:27, 179–180 |
| `CloseAndSubmitCommandLists_ReleaseBatch_Graphics/Compute` | 77501960, 77501735 | part3:99, 35 |
| Job system strings (Jobs2 dispatcher, WorkerThreadStackSizeKB, tls) | 77461269–77462344 | part4:18, 298; part3:34 |

*All offsets are byte offsets into `bin\x64\Cyberpunk2077.exe`.*