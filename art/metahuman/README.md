# MetaHuman Hero Pipeline (Player Characters → Three.js)

Owner decision (18 December 2026): **use Unreal MetaHumans for the hero player characters first**—default woman (`pf`) and default man (`pm`), authored from owner-supplied reference photos—while keeping **Microsoft Rocketbox (MIT, ~1 MB/avatar)** for passers-by, guests, staff, and the Light-graphics / offline fallback. Companion can follow the same pipeline once the player pair is proven.

Read `AGENTS.md`, `HANDOFF.md`, `lab/people.md`, and `src/cast.js` before implementing.

## Licensing & provenance (must follow)

- **Permitted in Three.js, $0 UE royalties**: Under the **Unreal Engine 5.6+ EULA**, exported MetaHuman meshes, textures, skeletons, and animations qualify as **Non-Engine Products** (no Unreal Engine runtime code ships in the browser), so they can be used inside Wanderlust's Three.js WebGL build without UE runtime royalties.
- **Not MIT / CC0**: MetaHuman assets remain proprietary Epic-licensed content (UE EULA; Fab EULA if Fab outfits/grooms are used).
  - Never label MetaHuman files as MIT or CC0.
  - Keep raw Unreal projects, `.mhpkg` / DNA source archives, and personal reference photos **out of Git** under `art/metahuman/source/` (gitignored).
  - Record UE version, EULA notice, export settings, triangle counts, and SHA-256 hashes of every shipped runtime file in `src/data/metahuman.json`, `DATA.md`, and `ASSETS.md` (mirroring `src/data/rocketbox.json`).

## Division of work (UE machine vs. Codex / Claude)

### Stage 1 — Author & raw export (Unreal Engine 5.6 / 5.7, owner or GPU desktop)
*Unreal Engine (~30–60 GB, GUI + Epic account login) cannot run inside a headless Codex/Claude cloud container.*

1. In **Unreal Engine 5.6 or 5.7** (Apple Silicon Mac or a short rented GPU Windows desktop), create the two hero characters (`pf` woman, `pm` man) from the owner's reference photos using MetaHuman Creator / Mesh to MetaHuman.
2. Dress each hero in their default California road-trip outfit (matching or updating the `cabin` colours in `src/data/rocketbox.json` / `src/data/metahuman.json`).
3. Set minimum LOD to **LOD2 or LOD3** (forces **hair cards** instead of strand grooms, ~20k–40k triangles total).
4. Export each hero's head, body, hair-card meshes, clothing, skeleton, and base textures (albedo, normal, roughness/cavity/AO, hair-card alpha/ID, eye maps) as `.fbx` or `.glb` into `art/metahuman/source/<id>/`.

### Stage 2 — Headless Blender reduction & packing (Codex / Claude)
*Blender runs headlessly (`blender --background --python art/metahuman/pack.py`) in cloud Codex/Claude sandboxes and on macOS.*

Build a deterministic, repeatable `art/metahuman/pack.py` + `art/metahuman/inputs.json` that converts `art/metahuman/source/<id>/` into browser-ready runtime assets under `src/assets/metahuman/` and writes `src/data/metahuman.json`:

| Budget / Spec | Target | Why |
| --- | --- | --- |
| Geometry | **20k–40k triangles** (LOD2–LOD3) | Sharp close-ups in creator & cutscenes without tanking laptop GPUs |
| Payload size | **6–15 MB per hero** (lazy-loaded) | Full 51-ARKit MetaHuman GLBs are 40–80 MB; stripping morphs saves ~75% |
| Blendshapes | Strip UE's 858 RigLogic morphs; keep **0–6 lightweight shapes** (blink/smile) or drive eyes/jaw skeletally | Keeps GLB small and avoids RigLogic runtime dependency |
| Textures | **1024 px WebP** (albedo sRGB; normal/roughness linear; hair/lash alpha) | Fast decode, low VRAM; keep eyelash/hair alpha sharp |
| Coordinate frame | **Metres, Y-up, facing +Z, soles at Y = 0** | Matches `src/cast.js`, `src/walker.js`, and `art/rocketbox.py` |
| Compression | Meshopt or Draco `.glb` + external `.webp` maps | Matches `src/cast.js` lazy asset loading |

Reference pipeline for UE 5.7 → Blender → Three.js hair/material conventions: `creategamecharacters/metahuman-to-glb` (MIT script reference).

### Stage 3 — Three.js integration (reuse `src/cast.js`, no parallel character stack)

1. **Bone mapping in `src/cast.js`**: Extend `standIn()` / `performer()` to accept a skeleton map so UE MetaHuman bone names (`pelvis`, `spine_01`–`spine_05`, `neck_01`, `head`, `clavicle_l`, `upperarm_l`, `lowerarm_l`, `hand_l`, `thigh_l`, `calf_l`, `foot_l`, fingers, etc.) drive from the exact same Rocketbox clips (`clip_f_*`, `clip_m_*`) and two-bone IK (`plant`, `reach`, `relax`) as Rocketbox's `Bip01_*` bones.
2. **Material & shader pass in `src/cast.js`**:
   - **Hair cards**: Enable `alphaToCoverage = true` (WebGL 2 MSAA) with an alpha-test fallback when MSAA is off, plus subtle root-to-tip darkening and anisotropic/soft specular so hair reads cleanly against the sunset creator backdrop.
   - **Eyes**: Tune cornea/iris specular roughness and eye-occlusion alpha so eyes don't read flat or milky.
   - **Skin & cloth**: Tune PBR roughness (and subtle sheen if needed) so skin doesn't look glossy/plastic under Wanderlust's direct sun and `src/film.js` post-processing.
3. **First-person cabin & fallbacks**:
   - Wire each hero's `cabin` colours/bare-arm flag into `src/identity.js` (`dress()`).
   - Keep `skin.material.visible` gating intact so legacy garments never overlap a loaded hero.
   - Fall back cleanly to Rocketbox (`pf`/`pm`) on Light graphics (`trip.graphics === 2`), `?cast=off`, or offline `Wanderlust.html` if MetaHuman chunks are absent.

### Stage 4 — Verification required before shipping (per `AGENTS.md`)

1. Add `lab/metahuman.test.mjs` to `npm run lab:check`: verify EULA notice, pinned byte sizes, triangle budget (≤ 45k), total hero payload (≤ 15 MB/hero), bone-map coverage against all motion clips, and soles at Y = 0.
2. Capture fixed-view before/after comparisons in `lab/people.md`:
   - Character creator close-up (front & side) vs. Rocketbox `pf`/`pm`
   - In-world beside the Model Y (Dewey Street / Malibu)
   - Seated café cup grip & car door boarding (verify bridged hands & IK)
   - Dawn, noon, dusk, and night lighting check
3. Measure real integrated-GPU FPS (Apple M2 or equivalent laptop iGPU at 1280×720) confirming ≥ 60 FPS with a MetaHuman hero on screen.
4. Run full `npm test` and `npm run build` cleanly.
