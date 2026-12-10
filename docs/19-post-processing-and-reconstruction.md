# 19 — Post-Processing & Reconstruction

Phase 3 area: the end-of-frame pipeline — exposure, tonemapping, bloom, motion blur — and the upscaler/frame-generation matrix (DLSS / XeSS / FSR), plus DLSS-D denoiser integration for RT. Pass-5 provided a nearly complete inventory; render-node names come from part2/part4.

## Data sources

- `exe-matched-strings-part5.txt`: upscaler settings blocks, DLL import names, tonemap modes, effect-context functions
- `exe-matched-strings-part2.txt`/`part4.txt`: `CRenderNode_*` post-process and RT-filter nodes
- [06-clustered-lighting.md](../docs/06-clustered-lighting.md): HistogramUpdate adjacency; doc 13: upscaler DLL inventory

---

## §1 — Upscaler & frame-generation matrix (fully enumerated)

Settings fields live in one contiguous block @72760xxx–72761xxx, per vendor:

| Vendor | Super-resolution | Frame generation | Evidence offsets |
|---|---|---|---|
| **NVIDIA DLSS** | `m_DLSSEnabled/Quality/Preset` 72760480–496; presets incl. `DLSS_BackendPreset`, `DLSS_UNSUPPORTED` 71807472–496, `slDLSSGetOptimalSettings` 77252304 | **MFG X2–X6 + Dynamic** (`m_DLSSMultiFrameGenEnabled`, `...FrameToGenerate` 72760272; UI strings for X2/X3/X4/X5/X6/Dynamic 77252192–504); `DLSS_DynamicMultiFrameGeneration_TargetFPS` @71807776 | Full multi-frame-gen menu in exe — this build supports MFG up to 6× |
| **AMD FSR** | `m_FSREnabled/Quality` 72761072–136, `FSR2_Sharpness` 71807640 | `m_FSR3FrameGenEnabled`, `FSR3_FrameGeneration`; **`FSR4_FrameGeneration/Sharpness` @71807912–936** + UI `FSR4`/`FSR4_FrameGeneration` 71809440, 71810280 | FSR4 (RDNA4 ML upscaler) strings present — recent patch level |
| **Intel XeSS** | `m_XeSSEnabled/Quality/Sharpness` 72760656–712 | `m_XeSSFrameGenEnabled`, UI `XeSS_FrameGeneration` @71810328 | Via Streamline FG (doc 16 §4: `SetXessFgConstants`) |

**Middleware bindings** (import names, Verified static):
- FSR: `amd_fidelityfx_loader_dx12.dll` @80469690 (+ `/graphics/dlss` resource path 77204616)
- XeSS: `libxess.dll`, `libxess_fg.dll` + full ABI list `xessD3D12CreateContext/Init/Execute/SetVelocityScale/GetVersion/IsOptimalDriver...` @80468986–80470224
- Streamline/DLSS: `slDLSSSetOptions`, `slDLSSGSetOptions/GetState` (frame gen), `raslDLSSDSetOptions` (**DLSS-D denoiser**, 77252814)

**Render nodes**: `CRenderNode_ApplyDLSS` @77209432, `ApplyXESS` @77209408, `ApplyFSR2/FSR3` @77216888–912, plus part2's ApplyTXAA/FXAA/StaticUpscaling 77222176 and `InitUpscaledDepth` 77219000 (depth upscaled with color for RT effects — reconstruction-aware RT pipeline).

**Interpretation.** The post-process chain is vendor-agnostic by construction: each upscaler is a render node writing to the same present target; FG constants injected via Streamline. `InitUpscaledDepth` means motion vectors/depth are reconstructed at output resolution before RT denoise — consistent with DLSS-D usage for path/RTRT traces (doc 11). **Label: Strong inference** on dataflow; names Verified.

## §2 — Exposure, tonemapping, bloom

| Evidence | Offset(s) |
|---|---|
| `CRenderNode_GenerateTonemappingLUT` / `ApplyBloomAndTonemapping` | 77220000 / 77221160 — LUT generated occasionally (not per-frame), bloom+tonemap fused into one pass |
| Tonemap modes: `Linear, Lottes, LottesACES, ACES, ACESApprox` + `STonemappingACESParams{,HDR,SDR}` | 71769528–71770048 |
| Auto-exposure machinery: histogram → `HistogramUpdate` node (part2) → adaptation fields `m_exposureAdaptationSpeedUp/Down`, `Min/Max`, `PercentageThresholdLow/High`, `SkyImpact`, center importance, compensation offset | 72867104–72872608 area |
| Debug hooks: `Rendering/Debug/Postprocess/{ExposureLuminance, ExposureScaleBuffer, UnlockedExposure, PureBloom, DisableTonemapping}` @77482952–77484376 + `ExposureScaleBuffer` node 77220928 | In-engine post-debug views — Phase 6 targets |
| Sky compensation: `SkyRadianceExposureRatio/Scaling`, `ForcedPreExposure`, `ForcedInstantAutoExposure` @77268168–200, 77271048–096 | Auto-exposure corrected for sky radiance (prevents night-sky flicker) |

**Interpretation.** Textbook histogram-based auto-exposure with LUT tonemapping and fused bloom; the debug cvars double as profiling instrumentation. **Label: Strong inference**; strings Verified.

## §3 — Motion blur & effect layering

- `MotionBlurScale` 71790872, DoF-integrated motion blur `DoF_MotionBlur` @77224504 (motion blur evaluated with DoF circle-of-confusion weighting), particle-specific `CParticleDrawerMotionBlur` 72661104 / `MVF_ParticleMotionBlur` 71828608
- **Effect-context system**: paired Save/Restore/Update functions — `SaveTonemappingEffectContext`, `UpdateBloomnEffectContext` (sic), `UpdateChromaticAberrationEffectContext`, `UpdateExposureScaleEffectContext`, `UpdateMotionBlurScaleEffectContext`, `RestoreTonemappingEffectContext` @77256232–880, plus cutscene track items (`effectTrackItem{Bloom,Tonemapping,MotionBlurScale,ExposureScale,ChromaticAberration}` + PlayData types @73938xxx–73959xxx) — a scripted post-FX layer used by cinematics/photo mode that composes over the gameplay stack
- `CRenderNode_ApplyContrastAdaptiveSharpening` @77222128 (CAS after upscaler), lens flares 71795936, chromatic aberration settings family 72870xxx

## §4 — RT reconstruction & denoising integration

From part2/4 render nodes + this pass's DLSS-D find:
- Denoiser inputs: `raslDLSSDSetOptions` (Streamline DLSS-D), `UseCustomDenoiser` @71792464, `ExposureScaleBuffer`, transparency guidance `DLSSDTransparentGuide`/`DLSSDSeparateParticleColor` (doc 15 §2)
- RT filter chain nodes: RayTraced* family 77216xxx + `RayTracingFilterOutput`, `FilterRayTracedLocalShadow` (docs 10–11)

**Interpretation.** Denoising is hybrid: CDPR's own spatial/temporal filters for SSR/shadows and Streamline DLSS-D for RT GI/reflections, with transparency and particles fed as guide inputs so reconstruction doesn't bleed across them. **Label: Strong inference**.

## §5 — Negative results / notes

- No `TemporalAA` class string in pass 5 (TAA subsumed into upscalers; TXAA node seen separately) — no standalone TAA path at this patch level, or named differently internally.
- Many `Exposure*` hits are AI-cover exposure (SmartCoverManager) — excluded from this doc; noted in [18](../docs/18-animation-and-skinning.md) §4 to avoid future confusion.

## §6 — Open questions for runtime verification

1. Nsight frame capture: locate the upscaler node cost (DLSS vs XeSS vs FSR at same output res) and FG insertion behavior with MFG on/off.
2. `Rendering/Debug/Postprocess/*` toggles in-game: verify each debug view works → free instrumentation for Phase 6 doc.
3. Measure fused bloom+tonemap pass duration at native 4K vs upscaled — quantify the fill-rate win of upscaling the whole post chain.

## Source index

- part5: vendor settings block 72760xxx–72761xxx, UI strings 71809360–71810328, DLL names 80468986–80470224, Streamline symbols 77252192–856, tonemap modes 71769528–71770048, effect contexts 77256232–880
- part2/4: ApplyDLSS/XESS 77209408–432, GenerateTonemappingLUT 77220000, ApplyBloomAndTonemapping 77221160, CAS 77222128, InitUpscaledDepth 77219000
- Related: [06-clustered-lighting.md](../docs/06-clustered-lighting.md), [15-transparency-and-overdraw.md](../docs/15-transparency-and-overdraw.md), [16-gpu-scheduling-async-compute.md](../docs/16-gpu-scheduling-async-compute.md)