# 15 — Transparency & Overdraw

Phase 3 area: how REDengine 4 manages the two classic fill-rate killers — alpha-tested translucency and blended overdraw (decals, particles, volumetrics) — plus the CDPR-specific **SIGMA shadow translucency** technique.

## Data sources

- `exe-matched-strings-part5.txt` (pass-5 keyword scan: Overdraw/Translucenc/BlendMode/DitherFade/TransparentSort family)
- `exe-matched-strings-part2.txt`: `CRenderNode_*` inventory, render stages
- `exe-matched-strings-part3.txt`: decal system strings (see docs 08/12)

---

## §1 — Overdraw is a first-class budget with named metrics

REDengine treats overdraw as a *measured quantity*, not just an artifact. Four **EMM_** ("effect/material metric"?) enums exist specifically for it:

| String | Offset | Meaning |
|---|---|---|
| `EMM_Overdraw` / `EMM_OverdrawSeethrough` | 71800160 | Global overdraw + seethrough (transparent-sort) variants — likely TweakDB enum values for quality presets |
| `EMM_DecalOverdraw` | 71800280 | Decal layer budget separately from geometry overdraw |
| `EMM_LightOverdraw` | 71800256 | Light-volume (clustered-lighting, doc 06) overlap cost tracked apart from surface overdraw |
| `EMM_ParticleOverdraw` | 71800136 | Particle blend budget |

Each has a matching **render stage** and **debug material**:

- Render stages: `renderstage_overdraw` @77224304, `renderstage_decal_overdraw` @77264784, `renderstage_particle_overdraw` @77264848 (same block as `renderstage_skin_translucency` 77264752)
- Debug materials: `engine\materials\debug\overdraw.mt` and `overdraw_seethrough.mt` @72726192–240 — shader-model debug views for counting layers per pixel
- Feature flag: `FEATFLAG_Overdraw` @71777016 (doc 12's feature-flag system has a dedicated overdraw flag)

**Interpretation.** CDPR separates the three fill-rate consumers (surfaces, decals, particles) into individually tunable budgets and can visualize each. The EMM enums being TweakDB-adjacent suggests quality presets adjust per-category overdraw limits. **Label: Strong inference**; strings Verified. **Runtime target**: `renderstage_*` names should appear in Nsight/PIX GPU captures as pass groupings, and the debug `.mt` materials confirm an in-engine counter exists (Phase 6 profiling hook).

## §2 — Translucency pipeline

| Evidence | Offset | Role |
|---|---|---|
| `CRenderNode_RenderSkinBackDepthForTranslucency` | 77221640 | Dedicated pre-pass writing back-faces of skin for correct subsurface/translucent shading — avoids double-shading and sorts translucency against itself |
| `renderstage_skin_translucency` | 77264752 | Named stage for the above |
| `EMM_SurfaceTranslucency` / `CharacterSubsurfaceTranslucency` | 71800560 / 71787480 | Translucent character shading is budgeted and separated from general translucency |
| `MarkTransparentReflection` @77216448, `MarkTransparentShadow` @77216368 (part2) | — | Transparent objects are *marked* into reflection/shadow lists only if needed — i.e. translucents participate in RT reflections/shadows selectively instead of by default |
| `DLSSDTransparentGuide` / `DLSSDSeparateParticleColor` | 77220832 / 77220856 | DLSS-D guide inputs fed from transparency and particles — the upscaler is told where transparent content is so reconstruction doesn't smear it (ties to doc 19) |

**Interpretation.** Translucency isn't a brute-force back-to-front mega-pass: shadow/reflection participation is opt-in per object via marking, skin gets its own depth prepass, and the DLSS-D path explicitly guides transparent pixels. **Label: Strong inference**.

## §3 — SIGMA shadow translucency (the big find)

A complete named compute shader pipeline for rendering light through translucent shadows (foliage, stained glass, cloth), with tile classification to avoid shading empty space:

| Shader | Offset |
|---|---|
| `SIGMA_ShadowTranslucency_SplitScreen.cs` / `- Split screen` | 77567488 / 77567528 |
| `SIGMA_ShadowTranslucency_ClassifyTiles.cs` / `- Classify tiles` | 77567568 / 77567952 |
| `SIGMA_ShadowTranslucency_Blur.cs` / `- Blur`, `- Post-blur`, `- Smooth tiles`, `- Temporal stabilization`, `- Copy` | 77567488–77567904 block |

**Interpretation.** This is CDPR's tile-based translucency-shadow technique: split the screen, classify tiles for translucency shadow presence (skip empty ones — same idea as clustered-lighting culling in doc 06), then blur/smooth/stabilize temporally. Six named passes means it's a tuned production feature, not an experiment. It reuses the tile classification philosophy seen across REDengine (light grids, occlusion tiles). **Label: Strong inference** on exact algorithm shape; shader names Verified static.

## §4 — Blend-mode data model (PSO-level)

From doc 12's material/PSI system, blend state is fully described in PSO descriptors: `PSODescBlendModeDesc/Factor/Op/WriteMask` @71738320–71738560 and serialized fields `m_blendMode(Desc)` @71740552. Decal materials carry extra blend masks (`m_blendModeColorIsIgnore`, `HeightIsNormal`, `HolesIsIgnore` @72695008–168) — decal blending is per-channel configurable, which pairs with the overdraw budgets: holes/height ignore modes exist to reduce wasted alpha-testing.

**Negative results**: no `DitherFade*` or `TransparentSort*` class strings in pass 5 — dithered/TOT (temporal occult map) fades may live inside shader code or TweakDB data rather than C++ names. Transparent sort is presumably distance-based per renderstage; needs runtime confirmation via Nsight pass order.

## §5 — Open questions for runtime verification

1. Capture the `renderstage_overdraw` / `_decal_` / `_particle_` groupings in a GPU profiler and measure pixel-quads vs layers in a dense market scene (Kitaba Bazaar, Jig-Jig Street).
2. Check whether `EMM_*` enums map to settings-JSON quality presets (`SettingsQualityLevels` — doc 13) via TweakDB dump of gamedata archive.
3. SIGMA_ShadowTranslucency: verify tile-classify hit rate under dense foliage (Clouds/Arasaka district rooftop gardens).
4. Compare `MarkTransparentShadow/Reflection` on/off cost by disabling RT shadows for translucents.

## Source index

- part5: EMM_* 71800136–280, renderstage_* 77224304/77264752–848, debug .mt materials 72726192–240, SIGMA block 77567488–77567952, DLSS-D transparent guide 77220832–856
- part2: RenderSkinBackDepthForTranslucency 77221640, MarkTransparent* 77216368/448
- Related: [12-shader-material-performance.md](../docs/12-shader-material-performance.md) (PSO blend descriptors), [06-clustered-lighting.md](../docs/06-clustered-lighting.md) (tile classification analogy, EMM_LightOverdraw), [19-post-processing-and-reconstruction.md](../docs/19-post-processing-and-reconstruction.md) (DLSS-D guide inputs)