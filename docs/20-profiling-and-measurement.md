# 20 — Profiling & Measurement Strategy (Phase 6)

This doc is the **measurement plan**: how to turn the static evidence collected in docs 01–19 into quantified numbers. Every tool target below was *found inside the exe* during earlier passes, so each capture has a named thing to look for. Roadmap Phase 4 (evidence framework) and Phase 5 (repo bookkeeping) outcomes are folded into §7–§8 at the end.

## Data sources

- All prior docs' "Open Questions for Runtime Verification" sections
- `exe-matched-strings-part2.txt` (`Overlay/Stats/*`, debug cvars, render stages)
- Roadmap Phase 6 tooling list (Nsight, CapFrameX, etc.)

---

## §1 — In-engine instrumentation found in the exe (free measurement, no tools)

These strings prove the engine ships its own profiling surfaces:

| Instrument | Evidence | Offset | Use |
|---|---|---|---|
| **Overlay/Stats system** | `Overlay/Stats/CrowdDensity` 72711080, `Overlay/Stats/GPU_PSOs`, `Overlay/Stats/*` family; debug format string for crowd churn (despawned/s, teleported/s) 75759888 | see doc 17 §6 | Zero-cost in-game counters; enumerate the full registry at runtime by dumping overlay menu names |
| **Post-process debug views** | `Rendering/Debug/Postprocess/{ExposureLuminance, ExposureScaleBuffer, UnlockedExposure, PureBloom, DisableTonemapping}` 77482952–77484376 | doc 19 §2 | Isolate post-chain cost by disabling tonemapping/bloom live |
| **Overdraw debug materials** | `engine\materials\debug\overdraw.mt`, `overdraw_seethrough.mt` 72726192–240 + `FEATFLAG_Overdraw` 71777016 | doc 15 §1 | Per-pixel overdraw layer counting in-scene; decal/particle variants via renderstages |
| **Anim node profiler** | `animNodeProfileTimerInfo/Mode` 71969800–721 | doc 18 §2 | Per-node animation eval costs for chosen characters |
| **Render stages / GPU markers** | `renderstage_overdraw/decal/particle/skin_translucency`, `runstagerendernodejobs`, ~170 `CRenderNode_*` names | docs 15/16 | These names should appear as GPU events in Nsight/PIX — the whole frame is pre-labeled for capture analysis |
| **Fence wait events** | `SubmitFenceWaitEvent`, `CRenderNode_Synchronize` 77210072, `RenderNodeCommandList_Epilogue` 77264288 | docs 09/16 | CPU/GPU overlap measurement points |
| **Frame stats overlay string** | `"Frame index, Frame time (ms), DLSS Frame Generation (ms), FSR3 FG (ms), XeSS FG (ms), CPU memory (MB), GPU memory (MB)"` 72761712 | doc 19 §1 | Built-in frame-time/memory readout including per-upscaler FG cost — the single best baseline tool for A/B comparisons |

**Method**: run each benchmark scene with each toggle pair; record via CapFrameX + the built-in overlay string.

## §2 — External tooling plan

| Tool | Question it answers | Docs fed |
|---|---|---|
| **Nsight Graphics (NVIDIA)** / **Intel GPA** (AMD/Intel fallback) | Queue placement: which passes are on graphics vs async-compute queue (`AsyncComputeDuringShadowmaps` 77225600, `BloomUseCompute`, `UseAsyncComputeFFT`); RT AS build costs; overdraw pixel-quads per renderstage | 16, 15, 11, 09 |
| **PIX on Windows** | Same as Nsight but DX12-resource-centric: VRAM allocation map vs doc 13 pool inventory (`m_poolsCurrentInfo` enumeration); PSO cache behavior (doc 12) | 13, 12 |
| **CapFrameX / PresentMon** | FPS/latency distributions for all A/B tests below; 0.1%/1% lows per scene | all |
| **WPA/xperf or VTune** (ETW from game if available) | `RunRenderNodeJobs` wall time vs GPU idle gaps; job-thread utilization (`Jobs2` worker threads, doc 09) | 09, 16 |

## §3 — Benchmark matrix (fixed scenes → per-doc measurements)

| Scene | Why | Primary docs measured |
|---|---|---|
| **Megabuilding H10 balcony** (Westbrook) | Dense geometry + interiors: culling, occlusion tiles, streaming hitches | 01–04 |
| **Watson Market Street / Kitaba Bazaar** | Crowd + traffic density peak: crowd LOD tiers, stub ctrl tick ratio, overdraw in market stalls | 17, 15, 18 |
| **Arasaka Waterfront rooftop garden** | Foliage + SIGMA translucency shadows + volumetrics | 15, 02 |
| **Dogtown driving loop (Gigafield→Coastview)** | Traffic vehicles, streaming at speed, LOD transitions while moving | 04, 02, 17 |
| **Jig-Jig Street night** | Clustered lighting + bloom/tonemap + volumetric fog, RT on/off | 06, 19, 11 |
| **Fast-travel→arrival (15 s)** | Streaming hitch analysis: `GenerateAsyncDynamicTextures` cadence, pool churn (doc 13) | 04, 13, 16 |

For each scene capture the same triple: **(a)** RT off / Quality Ultra no upscaler (baseline), **(b)** + upscaler at fixed output res (post-chain share), **(c)** + frame gen (present cadence).

## §4 — A/B toggle experiments (each answers one roadmap question)

| Experiment | Toggle/evidence | Metric | Doc question answered |
|---|---|---|---|
| Crowd subsystem cost | "disable crowd" debug 75760768; `noReducedCrowd` 77389096 | ms/frame at Market Street | Share of AI/crowd sim in total frame (17) |
| Anim tick-rate LOD | `LOD0–3TickRate` fields, `VariableTickRateEnabled` 75048032 | anim-thread ms vs NPC distance | Confirm reduced-rate distant ticking (18) |
| Overdraw budgets | debug overdraw .mt materials; EMM_* enums via quality-preset diff | pixel-quads per layer in bazaar | Which of surface/decal/particle dominates fill cost (15) |
| Shadow translucency | `SIGMA_ShadowTranslucency` passes visible in Nsight timeline; disable via material flag if reachable | GPU ms under dense foliage | Tile-classify hit rate & pass share (15 §3) |
| GPU skinning share | Nsight: find `ComputeSkinningAndTangentUpdates` dispatches per frame with 100+ NPCs | GPU ms, dispatch count | Skinning cost scaling w/ character count (18/16) |
| Render-node overlap | `RunRenderNodeJobs` CPU wall time vs first-GPU-activity timestamp | idle gap µs | Is recording hidden under GPU work? (09/16) |
| Post-chain fill win | `DisableTonemapping` + `PureBloom` debug views; bloom on graphics vs compute (`BloomUseCompute`) | ms saved at 4K native vs upscaled input | Upscaler benefit extends through whole post chain (19) |
| Physics query batching | Batched_RaycastN pairs (doc 14) in CPU capture during vehicle-heavy scene | batch sizes, ms per phase | Two-phase batching win magnitude (14) |
| Memory pools | PIX VRAM map vs `object_pool_budgets.csv`-driven pools; RSS delta across fast travel | MB resident deltas | Pool headroom & streaming pressure (13) |

## §5 — Metrics reference list (record for every capture)

- **CPU**: frame ms, `RunRenderNodeJobs` ms, crowd tick ms (stub vs full counts), anim eval ms (LOD-bucketed), physics query batch stats
- **GPU**: per-renderstage-group ms from Nsight timeline; queue layout diagram; overdraw pixel-quads; RT denoise input resolution (`InitUpscaledDepth`)
- **Memory**: system RSS, dedicated VRAM, pool counts/sizes for PoolTraffic*/PoolSkinningData/PoolAnimCommands families
- **Churn**: crowd attach/despawn/teleport per second (stat string 75759888), streaming bytes/s during travel

## §6 — Known caveats

1. Part-5 offsets use `IndexOf` first-match semantics for duplicate strings — a few part5 offsets may point at the wrong instance; re-verify any offset that fails to resolve (audit script covers this).
2. Absence of a string ≠ absence of a feature (meshlets, Hi-Z, RVO were negative results in docs 10/17) — treat all "negative result" sections as *unconfirmed*, not disproven; GPU captures are the tiebreaker.
3. Game must be run with consistent settings: record `SettingsQualityLevels` JSON + exe build version per capture row (doc 13).

## §7 — Phase 4 outcome: evidence-framework audit

Run via `scripts\audit-evidence-framework.ps1` (added this phase):

- **Offset integrity**: every sampled `@offset` cited in docs 01–19 resolves against the five string files → **all sampled offsets verified** (3564 unique offsets across data files; 22+39+14+10+3+3+22+23+40+38+25+27+26+35+40+27+40 samples, zero failures).
- **Structure**: docs 09–19 carry the full framework (Data sources / Verified static / Strong inference / Open Questions; negative-results sections where applicable; Hypothesis labels only in 10/11/12/16). Docs 01–08 predate the framework and cite offsets inline without evidence-label headers — retained as-is since all their offsets verify; future edits should adopt the doc-09+ format.
- **Label definitions** (canonical): *Verified static* = string exists in data file at offset; *Strong inference* = mechanism reconstructed from names with no contradicting evidence; *Hypothesis* = plausible but needs capture to confirm; *Negative result* = keyword absent across all passes.

## §8 — Phase 5 outcome: repo bookkeeping

- README structure/findings updated for docs 15–20 and pass-5 file (`exe-matched-strings-part5.txt`, 550 matches).
- Roadmap status table: Phases 1–6 marked complete at static level; docs 21 (World Rendering — needs cell/world-node runtime work) and 22 (Regression Testing — needs the A/B harness above codified) remain as the two runtime-dependent stubs.

## Source index

| Item | Offset / file |
|---|---|
| Frame-stats overlay string | 72761712, part5 |
| Post-process debug cvars ×5 | 77482952–77484376, part5 |
| Overdraw debug materials ×2 | 72726192/240, part5 |
| Anim profiler info/mode | 71969800/721, part5 |
| Crowd churn stat string | 75759888, part3 |
| Audit script | `scripts\audit-evidence-framework.ps1` (new) |

*All offsets are byte offsets into `bin\x64\Cyberpunk2077.exe`.*