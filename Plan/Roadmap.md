# Cyberpunk 2077 Optimization — Reverse Engineering Roadmap

## Where We Are

We have completed a **static string analysis pass** across `Cyberpunk2077.exe` (83.5 MB), the engine INI configs, and the graphics settings JSON. This extracted ~2,500 optimization-related strings and produced eight documentation files covering the major subsystems: culling, LOD, occlusion, streaming, shadow cascades, clustered lighting, proxy meshes, and miscellaneous optimizations (decals, foliage, grass, crowd, impostors).

That work tells us **what REDengine 4 has**. The next phase of this project is to understand **how well it works** — what the actual costs are, where the bottlenecks sit, whether any techniques can be improved or replaced. This requires moving from static evidence (symbol names, config values) into runtime measurement and deep implementation analysis.

---

## Phase 1: Static String Analysis ✅ DONE

Extracted and documented optimization-related strings from the game binary and configs across three passes. Delivered eight docs in [`docs/`](../docs/):

| # | Document | Key Findings |
|---|----------|-------------|
| 01 | Culling Systems | Multi-phase pipeline (`DoCull_*`), camera frustum, shadow cascade, grid/streaming culling, distance-based entity culling |
| 02 | LOD Systems | 5-level mesh LOD hierarchy, entity distance presets with context overrides (cinematic/console/background), animation 4-tier tick rates, external JSON config |
| 03 | Occlusion Systems | Screen-space + RT AO, geometric occluder meshes driving streaming visibility and auto-hide distance, Wwise acoustic occlusion |
| 04 | Streaming Systems | Sector/block world streaming, multi-layer prefetch (container/appearance/event), 14 memory pools |
| 05 | Shadow Cascades | 4 cascaded shadow maps with separate night-time ranges, per-cascade blend/filter/bias, foliage-aware gradients |
| 06 | Clustered Lighting | Forward clustered lighting with 8 shader permutations, full render pipeline (170+ nodes), 3 upscalers + VRS |
| 07 | Proxy Meshes | 18 cooked proxy node types across world categories, resource-only vs node-only modes |
| 08 | Other Optimizations | Decal budgeting/spawning/skip flags, GPU-driven indirect grass, crowd blob LOD, impostors, batched physics queries |

**Tools used:** Custom PowerShell string extraction scripts ([`scripts/`](../scripts/)), manual config parsing.
**Data files:** [`exe-matched-strings.txt`](../exe-matched-strings.txt), [`exe-matched-strings-part2.txt`](../exe-matched-strings-part2.txt), [`exe-string-search.txt`](../exe-string-search.txt)

---

## Phase 2: Archive File Analysis 🔲 NEXT

Parse the game's `.archive` files to find optimization data in cooked resources — actual mesh LOD definitions, sector layouts, material configurations, and TweakDB records.

### Targets
| Archive | Content Relevance |
|---------|------------------|
| `basegame_3_nightcity*.archive` | World geometry, proxy meshes, streaming sector data |
| `basegame_1_engine.archive` | Engine meshes, materials, built-in shaders |
| `basegame_4_gamedata.archive` | TweakDB definitions (entity types, LOD presets) |
| `memoryresident_1_general.archive` | Pre-loaded content (no streaming latency) |

### Objectives
- [ ] Build or find an archive parser for the `.archive` format (W2OLR, Cyberscript, or custom)
- [ ] Extract and inspect mesh LOD definitions from cooked `.w2mesh` files — verify the 5-level hierarchy against actual data
- [ ] Examine sector/block layout to understand streaming grid dimensions and content density per sector
- [ ] Parse TweakDB records for rendering-related entries: `entDistanceLODsPresets`, culling distances, hide distances, foliage profiles

---

## Phase 3: Deep Investigation Areas 🔲 PLANNED

These are the research gaps that static analysis alone cannot answer. Each one represents a new doc (09+) and requires runtime tools, frame captures, or binary-level inspection.

### 3.1 CPU Job Scheduling & Multithreading — Priority: CRITICAL

The existing docs identify work-heavy systems (crowds, animation, streaming) but say nothing about **how their work is scheduled**. The main thread may be the bottleneck in many scenes.

**What to investigate:**
- Worker thread count and utilization across representative scenes (busy street vs interior vs driving)
- Which tasks stay on the main thread: are there long serial sections that prevent scaling?
- Distribution model for AI, animation, physics, visibility, streaming, and render preparation — how are they partitioned?
- Lock contention, fence waits, event stalls, and job dependency chains
- Load balance across workers: do some cores sit idle while others spike?
- CPU-GPU synchronization points where the main thread blocks on rendering/streaming/animation

**Potential optimization angles:** better task decomposition, reducing unnecessary sync barriers, work stealing for load balancing, moving safe independent work off critical threads, reducing per-entity update costs.

**Important caveat:** More threads ≠ faster. Synchronization overhead and memory contention can make parallel execution slower than serial if the granularity is wrong.

### 3.2 GPU-Driven Rendering & Visibility — Priority: CRITICAL

We know `FEATFLAG_IndirectInstancedGrass` exists and there are indirect draw references, but we don't know whether the **entire scene renderer** uses a GPU-driven pipeline or just grass/specific systems.

**What to investigate:**
- Is visibility determination CPU-driven (cull results uploaded), GPU-driven (compute shader culls on-device), or hybrid?
- Hi-Z occlusion: does REDengine 4 use hierarchical Z-buffer rejection?
- Indirect draw generation: are draw commands generated by compute shaders and submitted via `DrawIndexedInstancedIndirect`?
- Visible-object compaction: after culling, is the visible set compacted into a contiguous buffer?
- Meshlet-based rendering: does REDengine 4 use meshlets for cluster-level culling?
- GPU-side LOD selection: does the GPU choose LOD levels rather than the CPU?
- Visibility buffers for deferred shading

**What to be careful about:** The presence of grass indirect instancing flags doesn't prove all scene objects use GPU-driven rendering. Scope and workload must be measured separately per subsystem.

### 3.3 Ray Tracing Acceleration Structures — Priority: CRITICAL (for RT/PT)

The binary contains `DoCull_RayTracedObjects`, `AccelerationStructureUpdateEpilogue`, RT shadow nodes, ReSTIR GI, RT reflections, and RT AO — but we don't know the BLAS/TLAS update strategy.

**What to investigate:**
- **BLAS construction & reuse:** Which bottom-level structures are built once (static geometry), refitted per frame (animated objects), or rebuilt from scratch?
- **TLAS updates:** How is the top-level structure maintained as instances move in/out of view? Is there spatial partitioning?
- **BVH quality:** Construction algorithm, spatial splitting strategy, traversal efficiency measurements.
- **Geometry LOD for RT:** Does ray tracing use simplified meshes separate from render LODs? (Likely yes given `m_useRayTracingShadowLODBias`)
- **Instance culling:** Are objects excluded from TLAS when they can't materially affect RT results? (`DoCull_RayTracedObjects` suggests this exists)
- **Static vs dynamic handling:** Buildings and terrain likely stay resident. Characters/vehicles need frequent updates. Where's the boundary?
- **Memory footprint:** How much VRAM is consumed by acceleration structures?
- **Synchronization:** Do BLAS builds or TLAS updates stall ray dispatches?

**Key questions:** Which AS are rebuilt each frame vs refitted vs reused? Are static environment meshes kept resident? Does RT geometry use a separate simplified LOD? Is TLAS update or BLAS build the measurable bottleneck?

### 3.4 Shader & Material Performance — Priority: HIGH

We identified 8 clustered lighting shader permutations and `shader_final.cache` / `staticshader_final.cache`, but permutation count ≠ cost analysis. Two shaders can produce similar images with very different execution costs.

**What to investigate:**
- Instruction counts, register usage/pressure, occupancy per major shader class
- Texture sample counts and memory access patterns (coalesced vs random)
- Shader divergence in dynamic branching paths
- Expensive material functions: glass refraction, layered materials, emissive blending, foliage wind/opacity
- Pipeline state creation cost and PSO cache hit rate — does the game still compile PSOs at runtime?
- Cost of specific materials under controlled image comparison (simplify → compare screenshots)

### 3.5 Transparency & Overdraw — Priority: HIGH

Night City is full of glass, neon signage, particles, smoke, fog, rain, and volumetric effects. Overdraw may be a major GPU cost in dense areas that never shows up in aggregate benchmarks.

**What to investigate:**
- Overdraw measurement by screen region (dense streets vs interiors vs sky)
- Transparent object sorting: back-to-front per-object or per-pixel?
- Alpha-tested vs alpha-blended split — which materials use which, and why?
- Particle rendering budgets and whether particles render at reduced resolution
- Volumetric rendering cost (fog, god rays, volumetric clouds)
- Whether depth prepasses are used for transparent geometry, and whether they help or hurt
- Whether unnecessary transparent layers exist (e.g., fully opaque "transparent" materials that could be moved to the opaque pass)

**Measure separately:** dense commercial streets, interiors with heavy glass, exterior scenes with volumetric weather.

### 3.6 Memory, VRAM & Streaming — Priority: HIGH

Phase 1 identified streaming architecture and memory pools, but not actual resource behavior. A game can fit in available VRAM and still be limited by bandwidth, cache misses, or allocation fragmentation.

**What to investigate:**
- Texture residency model: what stays resident vs gets evicted? LRU, priority-based, or distance-based?
- Streaming bandwidth: MB/s during movement through dense areas — does it saturate PCIe?
- VRAM allocation patterns and fragmentation: are pools contiguous or scattered?
- Render-target memory consumption (G-buffer sizes, cascade shadow maps, RT structures)
- Memory compression formats used for textures and whether they cost decompression time
- Cache efficiency of streaming reads from archives
- Streaming stalls and frame-time spikes during rapid movement or teleportation
- Duplicate resource residency: the same texture loaded at multiple mipmap levels simultaneously

### 3.7 Async Compute & GPU Scheduling — Priority: HIGH

Investigate whether independent compute workloads (AS updates, light culling, denoising, particle simulation) overlap with graphics work, and whether sync unnecessarily serializes things.

**What to investigate:**
- Actual GPU timeline overlap between passes using Nsight Systems
- Contention: do async compute and graphics compete for CUs, memory bandwidth, or cache?
- Which compute passes could run in parallel but are serialized by barriers?
- Denoiser scheduling: does it wait for all RT work to finish before starting?

### 3.8 Physics & Collision — Priority: MEDIUM

**What to investigate:** Broadphase/narrowphase costs, collision LOD and simplified distant collision (the binary has `m_phxLodSwitchData`), batched query performance (`Batched_RaycastN_*`), spatial acceleration structure choice per subsystem, sleeping/inactive body management, vehicle/ragdoll cost in dense scenes, physics-animation sync overhead.

### 3.9 Animation & Skinning — Priority: MEDIUM

Extend the existing animation LOD findings into actual costs. CPU vs GPU skinning (which entities use which?), bone-count reduction by distance, animation evaluation frequency per entity, pose caching for off-screen characters, crowd animation sharing between similar NPCs, procedural animation cost (head tracking, foot placement), and whether off-screen animation work is actually culled or just cheap.

### 3.10 Post-Processing & Reconstruction — Priority: MEDIUM

Upscaler cost at different input/output resolution ratios, denoiser quality vs performance tradeoffs, motion blur implementation (per-object velocity buffer vs post-process), depth of field method, temporal accumulation stability under fast movement, volumetric reconstruction resolution choices, tone mapping pipeline. Measure each pass at multiple resolutions to understand scaling behavior.

---

## Phase 4: Evidence Framework & Methodology 🔲 ONGOING

Every finding in this project must clearly label its evidence strength. A reverse-engineering project that doesn't distinguish observed facts from reasonable guesses is just speculation with nice formatting.

### Evidence Labels

| Label | Meaning | Example |
|-------|---------|---------|
| **Observed** | Directly measured or confirmed in a captured runtime trace | "Nsight shows 4.2ms on `DoCull_MainScene`" |
| **Verified static** | Confirmed in executable strings, config files, or resource data | "`CMeshLODLevelExplicitMesh` exists at exe offset X" |
| **Strong inference** | Supported by multiple independent clues but not directly observed | "Proxy meshes are streamed per sector because both `worldStreamingSector` and proxy node types exist with matching naming conventions" |
| **Hypothesis** | Plausible interpretation requiring validation | "Static building BLAS structures are likely reused rather than rebuilt since they don't move" |
| **Unknown** | Insufficient evidence to classify either way | No data yet on actual cascade range values at runtime |

### Per-Finding Metadata
For every finding, record: game version, graphics mode (RT on/off), hardware specs, test scene/location, source of evidence, and confidence level.

---

## Phase 5: Proposed Repository Expansion ✅ STATIC PASS COMPLETE

Extend the docs folder from 01-08 into a broader performance research effort. Each new doc focuses on one deep investigation area with both static findings and measured runtime data.

**Status update (2026-12-11):** pass 4 + **pass 5** exe scans completed (300 + 550 matches → [exe-matched-strings-part4.txt](../exe-matched-strings-part4.txt), [part5](../exe-matched-strings-part5.txt)); docs 09–20 written from static evidence; Phase 4 audit script added ([scripts/audit-evidence-framework.ps1](../scripts/audit-evidence-framework.ps1) — all sampled offsets verified). Numbering note: as-built docs diverged slightly from the original plan — 12 = Shader & Material Performance, 13 = Memory & VRAM (plan had Transparency here), 14 = Physics (plan had GPU Scheduling). Remaining planned areas keep numbers ≥ 15; only 21/22 remain as runtime-dependent stubs.

| Doc | Topic | Core Questions | Status |
|-----|-------|---------------|--------|
| 09 | CPU Job System & Multithreading | Scheduling, synchronization, task dependencies, load balance | ✅ Static pass done (PoolJobs2 evidence; runtime verification pending) |
| 10 | GPU-Driven Rendering & Visibility | Indirect draws, GPU culling, meshlets, Hi-Z | ✅ Static pass done (negative result recorded: no meshlets/Hi-Z; broadphase rasterize found) |
| 11 | Ray Tracing & BVH Optimization | BLAS/TLAS strategy, refitting, traversal cost, RT geometry LODs | ✅ Static pass done (split static/dynamic AS update nodes; NVAPI prebuild) |
| 12 | Shader & Material Performance | Instruction cost, occupancy, register pressure, PSO cache | ✅ Static pass done (pooled caches, async compile; GPU instruction analysis pending Nsight) |
| 13 | Memory & VRAM Management | Residency, streaming bandwidth, allocation, fragmentation | ✅ Static pass done (pool inventory, archive tiers, anim compression) |
| 14 | Physics Optimization | Broadphase, collision LOD, batched queries, sleeping bodies | ✅ Static pass done (PhysX 3.4.2 pin, two-phase batched queries) |
| 15 | Transparency & Overdraw | Glass, particles, volumetrics, blending cost by region | ✅ Static pass done (EMM_* per-category budgets, SIGMA_ShadowTranslucency 6-pass pipeline, overdraw debug materials; runtime capture pending) |
| 16 | GPU Scheduling & Async Compute | Pass dependencies, overlap measurement, synchronization | ✅ Static pass done (render nodes as jobs, positive async-compute evidence: shadowmaps overlap, compute bloom/FFT); queue placement needs Nsight |
| 17 | AI & Crowd Simulation | NPC update frequency, traffic density, pathfinding cost | ✅ Static pass done (3 crowd tiers, PoolTraffic* ×16, CommunitySystem distant pipeline; churn rates need runtime) |
| 18 | Animation & Skinning | GPU skinning, bone reduction, pose evaluation, crowd sharing | ✅ Static pass done (~280 anim graph nodes, LOD0–3TickRate reduced ticking, GPU skinning confirmed) |
| 19 | Post-Processing & Reconstruction | Upscaling, denoising, motion blur, temporal stability | ✅ Static pass done (DLSS/MFG X2–X6, XeSS+FG, FSR2/3/4 matrix; Streamline bindings; per-pass cost needs capture) |
| 20 | Profiling & Bottleneck Analysis | Frame-time breakdowns, CPU/GPU traces, benchmark suite | ✅ Strategy doc written (in-engine instrumentation inventory, scene matrix, A/B experiments); execution pending |
| 21 | World Rendering & Visibility | Hi-Z efficiency, sector visibility computation, streaming grid performance | 🔲 Cross-ref docs 01/04/10; runtime capture pending |
| 22 | Performance Regression Testing | Repeatable benchmarks across game versions and updates | 🔲 After benchmark suite exists |

---

## Phase 6: Profiling & Measurement Strategy ✅ PLAN WRITTEN — EXECUTION PENDING

**Status update (2026-12-11):** formalized in [docs/20-profiling-and-measurement.md](../docs/20-profiling-and-measurement.md) — §1 lists seven in-engine instrumentation surfaces found in the exe, §3 defines a 6-scene benchmark matrix, §4 nine A/B toggle experiments mapped to open questions per doc.

This is the most important missing layer. Without profiling data, everything else is educated guessing about costs. We need to separate where frame time actually goes.

### Metrics to Capture
- CPU main-thread time (per-system breakdown)
- CPU worker-thread utilization and idle time
- GPU total frame time and per-pass timings
- GPU memory bandwidth and residency behavior
- VRAM allocation footprint over time
- CPU-GPU synchronization stall durations
- Frame-time variance, 1% lows, and spike sources

### Example GPU Breakdown (illustrative, not measured)
| Workload | Approximate Cost |
|----------|-----------------|
| BVH traversal & ray queries | ~5.0 ms |
| Path-tracing shading | ~4.0 ms |
| Denoising | ~2.0 ms |
| Geometry rendering | ~2.0 ms |
| Volumetrics | ~1.5 ms |
| Other | ~1.5 ms |
| **Total** | **~16.0 ms** |

If ray queries dominate, optimizing NPC simulation won't help GPU-limited performance. If the CPU main thread is the bottleneck, shader optimization may not move frame rate. The breakdown tells you where to invest effort.

### Recommended Tools
| Tool | Purpose | Link |
|------|---------|------|
| **NVIDIA Nsight Graphics** | GPU frame debug, shader analysis, draw call inspection, per-pass timings | [developer.nvidia.com/nsight-graphics](https://developer.nvidia.com/nsight-graphics) |
| **NVIDIA Nsight Systems** | CPU scheduling, GPU execution timelines, sync points, workload overlap | [developer.nvidia.com/nsight-systems](https://developer.nvidia.com/nsight-systems) |
| **Intel GPA** | Cross-vendor CPU/GPU performance analysis and frame-level bottleneck ID | [intel.com — GPA](https://www.intel.com/content/www/us/en/developer/tools/graphics-performance-analyzers/overview.html) |
| **CapFrameX** | Frame-time recording, FPS analysis, 1% lows, benchmark comparison | [github.com/CXWorld/CapFrameX](https://github.com/CXWorld/CapFrameX) |

Tool compatibility depends on game anti-tamper, driver version, GPU vendor, and whether the game exposes internal engine markers. Some data may only be accessible via external observation (GPU counters, frame timing APIs).

---

## Investigation Priority Order

| Rank | Area | Why This Matters Most |
|------|------|-----------------------|
| 1 | Ray-tracing acceleration structures | Direct cost driver in RT/PT scenes; likely the single most impactful optimization target if BLAS reuse isn't already optimal |
| 2 | CPU scheduling & synchronization | Can bottleneck frame time in dense scenes regardless of GPU headroom |
| 3 | GPU-driven visibility | Reduces CPU submission overhead and eliminates wasted work on invisible objects |
| 4 | Shader & material cost | May reduce GPU time without changing scene geometry — cheapest wins if a costly material can be simplified |
| 5 | Memory & streaming | Reduces stalls, improves frame-time consistency especially during fast movement |
| 6 | Transparency & overdraw | Dominant cost in dense neon-lit Night City scenes that aggregate benchmarks average away |
| 7 | Async compute overlap | Potential free performance if independent workloads are unnecessarily serialized |
| 8 | Physics & animation | CPU savings in crowded scenes; less impactful than GPU-side wins unless CPU-bound |
| 9 | Post-processing | Targeted per-pass reductions for specific bottleneck scenarios |

---

## Research Workflow Per Optimization

For each proposed investigation, follow this cycle:

1. **State the hypothesis** — Example: "Static environment BLAS structures are rebuilt more often than necessary."
2. **Gather evidence** — Find relevant symbols, configs, resource data, or runtime events that support or contradict it.
3. **Define a measurable prediction** — Example: "Reducing unnecessary AS builds should decrease the `AccelerationStructureUpdateEpilogue` pass time by >1ms in scene X."
4. **Capture a repeatable scene** — Same save file, location, camera position, time of day, weather, crowd density, and graphics settings every time.
5. **Measure baseline** — Record average FPS, frame times, 1% lows, per-pass GPU timings, CPU/GPU utilization, and VRAM usage. Run at least 3 times for variance.
6. **Change exactly one variable** — Don't toggle multiple settings simultaneously. Isolate the change.
7. **Repeat captures** — Multiple runs with the changed setting. Report mean ± standard deviation.
8. **Validate visual correctness** — Check for missing geometry, lighting leaks, ghosting artifacts, LOD popping, and shadow instability after each change.
9. **Report limitations** — State explicitly what was measured vs what remains inferred from symbols or config values.
10. **Re-test after game updates** — CDPR patches can shift function offsets, change streaming behavior, or alter LOD distances. Previous findings need re-validation.

---

## Assessment

Optimization2077 has a solid foundation in traditional REDengine rendering and world-management research. The Phase 1 static analysis mapped the terrain: we know what systems exist, what their parameters are, and where they live in the binary.

The largest opportunity now is to **move from identifying engine systems to measuring their implementation** — finding avoidable work, quantifying costs, and determining whether better approaches are feasible. The most promising investigation targets are ray-tracing acceleration structure reuse, CPU job scheduling bottlenecks, GPU-driven visibility scope, shader/material cost reduction, and memory/streaming behavior under load.

The discipline that separates a convincing optimization study from an interesting inventory is: **don't assume a technique is absent because it hasn't been documented, and don't assume a discovered system is efficient just because CDPR shipped it.** The goal is to establish what REDengine does, when it does it, how much it costs, and whether doing less would be better.