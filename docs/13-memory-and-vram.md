# 13 — Memory & VRAM Management

**Phase:** Roadmap Phase 3.6 (HIGH priority)
**Data sources:** `Cyberpunk2077.exe` string scans passes 1–4; [exe-matched-strings-part3.txt](../exe-matched-strings-part3.txt) pool/foliage/decal families; Phase 2 archive inventory (`archive/pc/content`, `archive/pc/ep1`).
**Cross-refs:** doc 04 (streaming pools), doc 08 (pool hierarchy tree).

---

## 1. Memory-Pool Inventory Expansion (Verified Static)

Pass 3 surfaced pool families beyond the original 14 streaming pools:

### Render/GPU-side pools
| String | Offset | Role |
|---|---|---|
| `CommandPool` | 77510864 | Command allocator pool (paired with batched submit path, doc 12 §4) |
| `GPUM_TG_System_RenderTargetUI_Pool` / `_Atlas` | 71811552 / 71811264 | Render-thread-group target/atlas memory for UI |
| `PoolShaderCache` (+ Data/Binaries/Shaders) | 71729168–71729256 | Shader binary storage pools (doc 12 §1) |
| `PoolPSOCache` | 71813208 | PSO object pool (doc 12 §1) |

### Game-side resource pools (TweakDB/resource-system)
| String | Offset | Role |
|---|---|---|
| `Game/ItemFactorySystemPool` / `gameItemFactorySystemPool` | 75342632, 75342520 | Item factory pooling — spawned entities recycle through the pool instead of alloc/free churn |
| `gameObjectPoolSystem` | 75279336 | Generic game-object recycling system (`[U]/ObjectPool/Tick`, 75279360) |
| `GamepadObserverPool` | 72329464 | Input observer pool |
| `base\gameplay\factories\items\object_pool_budgets.csv` (path string @ 75279384) + `InitialPoolSize` (75279440), `breakOnPoolDefault`, `m_spawnPoolSize` | — | **CSV-driven pool budgets** with initial-size config: pools are data-tuned per platform, not hardcoded |

### Audio memory pool (Wwise integration)
- `SetMemPool@WriteBytesMem@AK@@QEAAXH@Z`, `HasValidMemPool@WriteBytesMem@AK@@QEAA_NXZ` (80450993, 80439141) — Wwise stream-memory pool interface; audio writes go through a pooled memory layer.
- `BatchSize` for Wwise IO: `AK IODevice BatchOpen/BatchRead/BatchWrite` (70641096–70641144) — batched audio disk IO.

### Test/diagnostic pools
- `FunctionalTestsDataMemoryPoolRuntimeData/StaticData` (77392160, 77392360), `<Unknown Pool>` (71357008), pool info arrays `m_poolsCurrentInfo/m_poolsRuntimeInfo/m_poolName` (77390776–77392328) — runtime tracks per-pool name+info for diagnostics.

## 2. Streaming Distance & Memory Tiers (Verified Static + Inventory)

- `m_streamOutPrefabProxyMeshesWithStreamingDistanceMoreThan` (7772416 region: offset 72772416, part3:493) — proxy meshes stream OUT above a distance threshold; memory reclaim tied to streaming distance, not just view.
- `IsNavmeshStreamedInLocation` (74184664) — navmesh streams with location-based residency.
- Archive tiering (Phase 2 inventory): content split so **hot data sits in small always-loaded archives**:

| Archive | Size | Interpretation |
|---|---|---|
| `memoryresident_1_general.archive` | **15 MB** | Fully RAM-resident hot assets — never streamed from disk |
| `basegame_2_mainmenu.archive` | 0.3 MB | Menu-only content |
| `basegame_1_engine.archive` | 1.7 GB | Engine/shaders/core systems (vs 9 GB world) |
| `basegame_4_gamedata.archive` (+ep1_2, 5.8 GB) | 3.6–5.9 GB | TweakDB/scenecooked game data — loaded once at startup, stays resident |
| `basegame_4_animation` / `_appearance` | 1.1 / 7.0 GB | Animation + appearance streams (per doc-04 prefetch layers) |
| `basegame_3_nightcity{,_gi,_terrain}` | 9.0 / 11.8 / 3.0 GB | World geometry split: meshes / GI lightmaps+probes / terrain |

**Interpretation:** the archive layout itself is a memory-management device — the engine can mmap/prefetch by tier, keep gamedata permanently resident (TweakDB queries never hit disk), and stream only world/appearance/animation tiers. Evidence: **Verified static** (sizes+names); residency behavior = **Strong inference**.

## 3. Animation Memory Compression (from basegame_4_gamedata scan)

Raw content samples from [archive-name-samples.txt](../archive-name-samples.txt) reveal the animation serialization/compression stack inside cooked resources:

- `durFloatBufferICompressed`, `durFlou...BufferISimd`, `numFramesJoints16TracksKeysRawConstisScaleant` — duration/track key buffers with **compressed and SIMD variants**, quantization (`AlignedToquantizits`).
- `OABOCM_As_XYZSignedWInLastBit` — an octahedral-ish orientation compression method name (position vector4 + orientation quaternion streams: `posiData`, `orientdataAddrFallbscale`, `CMethod`, `Int8` markers) → **per-track quantized 8-bit compression** with address/offset tables.
- `bonesCount`, `trajectoryBoneIndex` — trajectory bones stored separately from main skeleton.
- `facialshead8TypeAdditiveFromRefPoseCompressed` — facial animation compressed additive-from-ref-pose.
- Foley/audio event data interleaved in animation resources (`FoleyAction`, `animAnimEvent_Sound`) — footstep sync shipped with the anim clips (no runtime search).

**Why it matters for memory:** quantized 8-bit skeletal tracks + additive facial compression shrink the resident animation footprint dramatically, enabling `basegame_4_animation` to stay at ~1 GB while covering all NPCs. Evidence: **Verified static** (compression method names in content); decode pipeline details = Unknown → W2OLR/CyberAnim 5 parser target for Phase 3.

## 4. Decal & Foliage Memory Budgets

- `GPUM_Buffer_Decals` (71812960) — dedicated GPU buffer for decal instances; `EDynamicDecalSpawnPriority`, `ERenderDynamicDecalAtlas`, atlas dims (`MaskAtlasDims`) — decals rendered via atlases + priority spawn budget.
- `m_defaultDecalsPerAppearance` (75635136), `characterSurroundingDecalsCountMax/Min` (part3:94–98) — per-appearance and count caps → hard memory ceilings for dynamic decals.
- Foliage: `m_minFoliageMeshVolumeThreshold`, `FoliageProfileMap`, `/auto_foliage_mapping.fb2tl` (@72799768) + `[U]/FoliageSystem` ([U] = cooked-resource marker) — foliage mesh culling by volume, profile-driven material dedupe.

## 5. Open Questions for Runtime Verification

1. Enumerate live pools at runtime (process dump or RE hook on pool info arrays `m_poolsCurrentInfo`) → full residency table per scene.
2. Measure RSS + VRAM during: startup, driving loop through Watson/Kabuki, fast travel → attribute deltas to tiers above.
3. Confirm `memoryresident_1_general` contents (needs W2OLR parse — small file, good first target for the Phase 2 parser).
4. Verify streaming-out reclaim actually frees pool memory vs deferring to frame-end (`m_streamOutPrefabProxyMeshes...`).

## Source Index

| String | Offset | File |
|---|---|---|
| Pool family strings (×20+) | various | part3:1–77, 96–114, 184, 237–238 |
| `object_pool_budgets.csv` path + pool sizes | 75279384–75279440 | part3:78, 400, 489 |
| Wwise mem-pool mangled names | 80439141, 80450993 | part3:36–37 |
| `m_streamOutPrefabProxyMeshes...` | 72772416 | part3:493 |
| Animation compression names | (content samples) | archive-name-samples.txt:43, 71–80, 130–139, 165–183 |
| `GPUM_Buffer_Decals` + decal caps | 71812960, 75635136 | part3:390, 449 |

*Offsets are byte offsets into `bin\x64\Cyberpunk2077.exe` unless noted as archive samples.*