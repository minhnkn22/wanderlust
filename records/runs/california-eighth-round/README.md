# Seventh and eighth rounds of the engine under California

2 January 2027. Playtest `v-a20965e82c39`, Atum World `b35a4242` (from `2dd1484d` through [#157](https://github.com/anka-ventures-labs/atum-world/pull/157) and [#158](https://github.com/anka-ventures-labs/atum-world/pull/158), landed on Atum World `main`). Pure pin upgrade plus refreshed pre-recorded shader list; no California game script changes were needed.

## What `b35a4242` brings

- **Browser save protection:** `interface/keep.gd` mirrors writes synchronously to `localStorage` with deletion tombstones and `sync_status()`, and `tools/play/web/pack.mjs` patches Godot 4.7.2's `GodotFS.sync()` into a serialized queue exposed as `window.atumSyncFS`.
- **Web rendering and budgets:** Chrome ANGLE/NVIDIA near-wall unroll (`fronts/front.gdshaderinc`), faster scanned turf (`planting/lawn.gd`, `lawn.gdshaderinc`), browser-ready sliced `environment/skyline.gd` (`FORMAT_RGH`), explicit `textureGrad` gradients (`paving/sward.gdshaderinc`, `shore/beach.gdshader`), `pictures.gd` `packed.json` MD5 fallback, `shelf.js` desktop opt-in (desktop stays in memory by default), and `light_rig.gd` / `canyon.gd` / `paving.gd` / `finish.gd` hardening.

## Shaders

Rounds 7 and 8 modified `front.gdshaderinc`, `lawn.gdshaderinc`, `sward.gdshaderinc`, `laid.gdshader`, `beach.gdshader` and `still.gdshader`, causing 91–120 missed shaders before re-recording. `tools/story_programs.json.xz` was recorded on top of the previous list across both pixel densities (`1×` and `2×`), all direct starts (`mugu`, `coast`, `sunset`, `night`), the ordinary start with both travellers, Bubuey's, and all seven road/town scenes across day, dusk and night: `1,636` programs became `2,079` (`204,408` bytes compressed).

After updating `programs.json` on the built page:
- Ordinary start (`?nofilm`): `0` missed shaders (`ready` in `8.6 s`).
- `?nofilm&drive=night`: `5` missed shaders (down from `98`).
- `?nofilm&drive=coast`: `11` missed shaders (down from `120`).

## Checks

- **Engine pin:** `python3 places/bixby/engine.py landed` and `engine.py check` pass on `b35a4242` (`1,412` pinned files, `30` addon modules).
- **Headless suite:** all 64 tests of `tests/checks.json` passed on Linux (`0` failures).
- **Browser save protection in Chrome on the M2 MacBook Air:**
  - Confirmed `typeof window.atumSyncFS === "function"` and `window.atumShelf === false`.
  - Saving on `south_000` synchronously mirrored both the trip (`atum-keep:user://story-preview-v1.auto`, `4,628` bytes) and the road journal (`atum-keep:user://story-preview-v1.prints.0`, `95,844` bytes) to `localStorage`.
  - Completely wiping IndexedDB (`/userfs`) while leaving `localStorage` intact and reloading `/?nofilm` recovered the exact saved trip (`south_000`, `8:08 AM`, `berkeley`, seated) with no chooser.
- **Frame timings (`180` frames in Chrome on the M2 MacBook Air):**
  - Dewey Street (town): `p50 16.7 ms`, `p95 16.7 ms`, `max 16.8 ms` (improved from `p95 33.4 ms / max 50.1 ms` in `v-162d4fd6d029`).
  - Southern coast: `p50 16.7 ms`, `p95 16.8 ms`, `max 16.8 ms`.
  - Fort Point: `p50 16.7 ms`, `p95 16.8 ms`, `max 33.4 ms`.
- **`?drive=night`:** crossed smoothly from `city_nob_hill` onto Bush Street and parked outside the Golden Gate Hotel (`speed: 0`, `cruiseMph: 0`, `0` console/page/WebGL errors).
- **Visual review (Claude Opus 5.6, two passes):** GO for publishing. Checked Dewey bedroom, Dewey Street, Bubuey's courtyard on foot, southern coast, Fort Point, Bush Street day and night, and night hotel arrival against the Round 6 baseline; no rendering regressions found.

## Known pre-existing defect logged during review

- **Modelled front-lawn grass blades in Santa Monica (`lawn.gdshaderinc`):** not verified visually and likely buried underground. `turf.gd` and `lawn.gd` pass `reads`, `weedy`, `uneven`, `heights`, and `level`, which `lawn.gdshaderinc` stopped declaring in commit `760e382e` (already present in `v-162d4fd6d029`). Reported upstream to Atum World to restore those five uniforms and re-verify on foot at `(372, 1266)` / `(396, 1290)`.
- **Chrome/NVIDIA near-wall fix:** M2 Apple hardware confirms no regression, not NVIDIA-specific behavior.
- **Whole coast:** not driven end-to-end again.
