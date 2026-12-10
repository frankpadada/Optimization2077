# 18 — Animation & Skinning

Phase 3 area: the animation evaluation pipeline (anim graph nodes, LOD tick rates) and how skinned meshes get deformed. This doc consolidates part5's `AnimNode`/`TickRate`/skin evidence with doc 13's compression findings and doc 17's crowd animation commands.

## Data sources

- `exe-matched-strings-part5.txt`: ~280 `animAnimNode_*` type names, TickRate fields, skinning pools
- Cross-refs: [13-memory-and-vram.md](../docs/13-memory-and-vram.md) §3 (compressed animation tracks), [16-gpu-scheduling-async-compute.md](../docs/16-gpu-scheduling-async-compute.md) (§3 GPU skinning node), [17-ai-crowd-simulation.md](../docs/17-ai-crowd-simulation.md) (MTA_* commands)

---

## §1 — CPU animation: a full node-graph evaluator

Pass 5 captured **~280 `animAnimNode_*` serialized types** (@71.9M–72.2M range, contiguous — one registration table). Highlights by category:

| Category | Examples (offsets in range) | Optimization relevance |
|---|---|---|
| Core playback | `SkAnim`, `SkFrameAnim`, `SkPhaseWithDurationAnim`, `SkSyncedMaster/SlaveAnim` 72136840–72146776 | Phase-driven anims allow sync without blending cost; master/slave sync for vehicles/riders |
| Blending | `BlendByMaskDynamic`, `BlendSpace*`, `Additive`, `Inertialization` 72007248, `MotionAdjuster` 72162120 | Inertialization node = pose-space blending instead of crossfade stacks (cheaper transitions) |
| Constraints/IK | `AimConstraint*`, `ParentConstraint`, `TwistConstraint`, `FloorIk(Base)`, `HumanIk`, `FootStepAdjuster/Scaling`, `LookAt*` family, `EyesLookAt` 71903456–72185224 | IK resolved inside graph; footstep adjusters pair with LOD systems (doc 02) |
| Physics helpers | `Dangle`, `Drag`, `SpringDamp`, `CriticalSpringDamp`, `SuspensionLimit`, `RagdollControl/RagdollPose` 72042680–72156920 | Cheap procedural physics in anim space (jiggle/hair) without full physics bodies; ragdoll handoff nodes tie to doc 14's PoseCacheInfo |
| Logic | `Switch/EnumSwitch/InputSwitch/RuntimeSwitch`, state machine family, `BoolLatch`, `Timer`, `MathExpression{Float,Pose,Quat,Vector}` | Graph VM — data-driven graphs cooked per character (matches gamedata archive anim content) |
| Facial | `Sermo` (@71935448), `FacialMixerSlot`, `FacialSharedMetaPose`, `animFacialSetup_OneSermoPoseBufferInfo` @71938504 | **SERMO** = CDPR's facial middleware (jaw visemes); pose buffer shared across faces |
| Distance/LOD hooks | `LODBegin/End` 72166776–800, `SetRequiredDistanceCategory(ByBone)` 72149624–672, `PoseLsToMs/PoseMsToLs` (long-short / master-slave space), `SkipPerformanceModeBegin/End`, `DisableSleepMode/LunaticMode` | Explicit in-graph LOD region markers and per-bone distance requirements — the graph itself knows it's on a distant LOD character |
| Source channels | 17× `animAnimNodeSourceChannel_*` (Socket/Static/Transform/Weighted × Quat/Vector/QsTransform) @72022xxx–23xxx | Channel-type system feeding values from sockets/tracks into the graph |

**Interpretation.** Every character evaluates a *cooked data-driven graph* on CPU; the graph contains its own LOD awareness (`SetRequiredDistanceCategoryByBone`, `LODBegin/End`) so distant characters can skip constraint subtrees. **Label: Strong inference**; type names Verified static (registration-table string block).

## §2 — Animation tick-rate LOD (the key optimization)

Explicit per-LOD tick fields, all adjacent @75910568–75910648:

```
LOD0TickRate  LOD1TickRate  LOD2TickRate  LOD3TickRate
VariableTickRateEnabled @75048032, m_tickRate / tickRateOverride @74555792 / 74244864
ClientTargetTickRate / ServerTargetTickRate @77468376 / 77468352 (photo/FreeCamera context)
```

**Interpretation.** Classic REDengine answer to "thousands of animated NPCs": **LOD0 characters tick the full graph every frame; LOD1–3 tick at reduced rates** (e.g. half/third frequency, pose held between ticks), with `VariableTickRateEnabled` allowing further per-character modulation. Combined with doc 02's mesh LODs and doc 17's stub controllers, a distant pedestrian costs: rare graph tick + GPU skinning of a coarse mesh. **Label: Strong inference** (field names are unambiguous); Verified static.

Also note `animNodeProfileTimerInfo/Mode` @71969800–721 — the engine has a built-in per-node profiler for anim graphs. Direct Phase 6 hook.

## §3 — GPU skinning & animation data plumbing

| Evidence | Offset | Role |
|---|---|---|
| `CRenderNode_ComputeSkinningAndTangentUpdates` | 77221904 | GPU compute skinning (already established in doc 16 §3) — CPU writes bone matrices only; vertex deformation is async-compute work |
| `PoolSkinningData` | 71730008 | Pooled per-instance skinning data buffers (doc 13 pool family) |
| `PS_InstanceSkinningData` | 71761760 | Per-instance constant buffer feeding the skinning compute — bone matrices live on GPU side, enabling instanced skinning |
| `m_useAnimCommands`, `m_useAnimCommandsForCrowd`, `PoolAnimCommands` | 71960032 / 71890512 | Anim-command path (doc 17 §3) bypasses full graph evaluation for crowds; commands are pooled |
| Doc 13 §3 recap | — | Cooked tracks are quantized/compressed (`durFloatBufferICompressed`, `OABOCM_As_XYZSignedWInLastBit`, Int8, facials additive-from-ref-pose) — decompression happens before CPU eval; memory-bandwidth optimization at the storage layer |

**Pipeline shape (Strong inference)**: compressed tracks → decompress to pose buffers → CPU graph tick at LOD-scaled rate → bone matrices uploaded via pooled instance data → `ComputeSkinningAndTangentUpdates` deforms vertices + recomputes tangents on GPU. Tangent regeneration in the same pass means morph/target weights (doc 17's additive facials) don't force a separate tangent pass.

## §4 — Negative results / notes

- No `LODBoneCount` string — bone-count reduction per LOD is presumably baked into mesh LOD data, not runtime-configured by name.
- No "AnimNode heap/job" names beyond the render-node cross-ref (doc 09): animation evaluation is job-driven but not separately named in strings; verify via `animNodeProfileTimerInfo` or CPU sampling of graph eval.
- Pass-5 keyword noise: many `Exposure*` hits are **AI cover exposure** (`SmartCoverManager::GetUsableExposureSpotsForCover`) — documented here so future searches exclude them from post-processing work (used in doc 19).

## §5 — Open questions for runtime verification

1. Set LOD0–3 tick rates via console/TweakDB and measure anim-thread ms at a dense plaza (Watson Market Street) — confirm the reduced-rate behavior.
2. `animNodeProfileTimerMode` toggle: dump per-node eval costs for V vs a background NPC.
3. Nsight capture: cost of `ComputeSkinningAndTangentUpdates` per frame; count how many characters are in it at 100+ NPCs on screen.

## Source index

- part5: animAnimNode block 71893368–72219776, TickRate fields 74244864/74555792/75048032/75910568–648, PoolSkinningData 71730008, PS_InstanceSkinningData 71761760, Sermo 71935448
- Related: [13-memory-and-vram.md](../docs/13-memory-and-vram.md), [16-gpu-scheduling-async-compute.md](../docs/16-gpu-scheduling-async-compute.md), [17-ai-crowd-simulation.md](../docs/17-ai-crowd-simulation.md)