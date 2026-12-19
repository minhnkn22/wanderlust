# Wanderlust Engine Lab · Bush Street

Use `/compare/` on the same static server as Wanderlust. The lab is a separate build with no script, scene or engine download on the main game route. The full game link opens the production Three.js hotel scene. Both test renderers use a smaller common scene to isolate differences in rendering.

## Try it

* **1** frames the Golden Gate Hotel. Drag or use the arrow keys to look. WASD takes you to street level.
* **2** puts the walker opposite reception. Walk forward through the open entrance. The camera changes to first person near the door. Back out and go right toward the Model Y. Shift speeds up walking. Space jumps.
* **3** starts in the car uphill. W accelerates, A and D steer, S slows and reverses, and Space brakes. F gets out at a stop and gets back in near the car. R resets the selected view.
* **4** starts inside the lobby. **5** looks uphill. L cycles the three lighting setups.
* Split shares the camera and game state. The solo buttons retain the pose and unload the other canvas. A new timed test resets to the hotel preset. Esc cancels it.
* For a fresh solo load use `/compare/?engine=three&view=2` and `/compare/?engine=godot&view=2` in separate fresh sessions, one at a time. The same view numbers work in split mode.

## Test a MacBook Air

Plug in, switch off Low Power Mode, use the same display and keep other 3D windows closed. Give the machine time to cool between the native and browser sweeps. Leave the tab or window visible, focused and at a constant size. Allow about ten minutes plus loading.

1. **Native**. Open the Mac release or import the generated BushStreet/project.godot in Godot 4.7.2 and press F5. The exported app is ad hoc signed without Apple notarization. If macOS blocks it, use the official editor and project. Editor debugging can affect timing, so record which build you used. Press **M** after loading. At the end press **O** to reveal the JSON in Finder, then quit. The HUD shows the final pass. The file contains all six.
2. **Browser**. Open `/compare/?engine=three&lab=1` in a desktop browser. Under Run order select **M2 sweep** and start. The lab runs both engines separately at 720p with 24 pedestrians, then reverses their order at 1080p with 48. **Import results** accepts the native JSON. **Save JSON** exports the reports together. Import is local and results in memory clear on reload. The files include browser or GPU information and raw callback intervals.
3. **Try a single configuration**. Native **Q** switches quality, **P** cycles 720p, 1080p and 1440p, **C** selects 8, 24 or 48 actors, **B** runs once and **H** hides controls. The field test menu supports individual browser runs, paired runs and reversed order. Esc cancels the current test. On native Esc exits when idle.

| Native pass | Profile | Resolution | Pedestrians | What changes |
| --- | --- | --- | --- | --- |
| 1 | Forward+ | 720p | 24 | Baseline |
| 2 | Cinematic | 720p | 24 | Lighting and shadows |
| 3 | Cinematic | 1080p | 24 | Pixel count |
| 4 | Cinematic | 1080p | 48 | Animation load |
| 5 | Cinematic | 1440p | 48 | Highest pixel count |
| 6 | Forward+ | 720p | 24 | Repeat baseline after sustained use |

Forward+ uses 2× MSAA and a 2048 shadow atlas. Cinematic enables 4× MSAA, four shadow cascades at 4096, screen-space reflections, indirect light, ambient occlusion, glow, fog and ACES. Both use a fixed render target scaled to the window. The Web build uses Compatibility. Native requests uncapped rendering and records the actual VSync mode. Browser refresh can cap throughput.

Each pass uses one 60 Hz camera and animation timeline. A hotel sweep, entrance walk, downhill drive and blue-hour crowd each get two seconds of warm-up and twelve seconds of measurement. The last scene animates all requested actors even when some are off camera. They follow scripted paths. The crowd count describes animation workload. Culling changes visible geometry. The native and browser controllers are bypassed during replay. The browser also pays its WebAssembly integration costs.

Check the slowest scene first. A 95th percentile interval at or below 33.3 ms in every scene meets the lab's 30 FPS target. Also inspect p99 and intervals over 50 ms. Compare like settings, repeat borderline runs and check how pass six compares with pass one. A slower repeat alone cannot diagnose thermal throttling. Compare details like glass, character movement and shadows during free play. This single block cannot establish how the full road trip, traffic, physics, memory use or streaming would perform.

## Reproduce

Use the pinned npm dependencies, Node 24, Chromium and [Godot 4.7.2 stable](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) with its matching export templates. Use `web_nothreads_release.zip` and, for a universal Mac app, `macos.zip`. Optional environment variables are GODOT and CHROMIUM_PATH. From the project root run the following.

```sh
npm ci
npm run build
npm run build:compare
npm run test:compare
python3 -m http.server 3000 --directory dist
```

From another terminal run `npm run lab:compare` for Chromium screenshots and the solo pass. Set OUT for another evidence directory or URL for a different server. The browser needs WebGL 2, WebAssembly and same-origin access between the host and iframe. The single-thread template works on a plain static server. The host decompresses the three GLB files once and the Godot frame streams its gzipped WebAssembly on browsers with DecompressionStream. Older browsers fetch raw files. Scripts, fonts, geometry and licenses are local.

For renderer iteration, `node lab/engines/extract.mjs ../scratch/my-scene` followed by `SCENE_CACHE=../scratch/my-scene npm run build:compare` separates the two build steps. Regenerate the cache for any asset or game change. Keep generated exports outside Git. Rebuild the optional lab explicitly after changing its inputs.

To also generate a runnable Godot project set `NATIVE_OUT` to an empty directory outside the repository. Add `MAC_EXPORT=1` for BushStreet.zip. The native project embeds the same models as raw binary files. Its independent GDScript controls use a simplified bicycle model, grade and local contact tests. Production steering remains in the browser.

```sh
NATIVE_OUT=../field MAC_EXPORT=1 npm run build:compare
godot --headless --path ../field/BushStreet -s "$PWD/lab/engines/native-check.gd"
node lab/engines/field-check.mjs
```

The last two checks use synthetic timestamps to test replay and reporting. Keep smoke reports separate from hardware data. Pass the path to the synthetic native sweep as the first argument of field-check.mjs to verify report import. Run the static server for this check and supply CHROMIUM_PATH if needed. The build fingerprints the course and all five models. Different fingerprints and incomplete runs are rejected on import.

For fixed-view captures and real framebuffer checks, create an output directory and run with a graphics display. This bypasses the HUD and leaves timing reports untouched.

```sh
mkdir -p ../frames
OUT="$(cd ../frames && pwd)" godot --path ../field/BushStreet -s "$PWD/lab/engines/capture.gd"
```

## Scope and provenance

The extraction harness follows the existing north lab's private Playwright injection. It starts a clean SF district, takes the live twin-bay kit and authored terrace, rebases to the entrance, and exports five glTF 2.0 assets. Units are metres, Y up, +X into the lobby and +Z uphill at the district's inferred 4.7% grade. The 148 m driving range is a finite test fixture. Parking, trees and dimensions come from the district. The far skyline, opposite buildings, pavement and end markings provide synthetic context. No new geographic survey is implied.

The hotel, terrace, canopy, street cars, Model Y and actor come from the existing Wanderlust source and asset notices. The three Microsoft Rocketbox actors (pm, f01, m05) use the project's MIT assets, captured idle poses and walk clips normalized to a one-second cycle. The two crowd-only texture sets are capped at 512 pixels. The portable materials bake clothing colors and window imagery, cap textures at 1024 pixels and drop custom shader logic. Three's GLTFExporter and GLTFLoader share the project's existing MIT Three.js dependency. The Godot web export uses its own GLTFDocument, AnimationPlayer, camera, sky, shadows and lights. Licenses and upstream notices ship as GODOT.txt and NOTICES.txt. No purchased assets or new npm dependencies.

During free play one browser controller sends the camera, poses, walk phase and lighting index to both renderers. Steering and cornering reuse the production rack and tire code. Acceleration, jump, room bounds and contact tests are simplified. Body and wheels move as one rigid visual. The player can switch between walking and driving without a boarding animation. No NPC interactions, streaming, traffic, cockpit, sound, account state or saves are involved. This experiment leaves the engine decision open for those systems.

## Reading the numbers

Split FPS measures browser callback cadence with competing renderers. Quick test runs Three.js then Godot separately, warming up for 1.8 seconds before each 15-second pass. It moves the same camera, walker and car against elapsed time. It rejects mismatched viewport resolutions and stops on resize or a hidden tab. FPS is the reciprocal of mean frame time. Slow frames are p95 callback intervals. These are browser timings, without GPU timestamp queries. Ready measures activation to the first engine callback. Timed passes reuse the decoded scene bytes and may use a cached runtime. Cold starts should be checked separately.

Runtime sizes cover the Three renderer chunk with its loader or the Godot JS, WebAssembly, HTML and project pack. The common host and shared scene are separate. No reliable per-renderer memory metric is exposed by this page. The two loaders, sky models, shadow filters, lighting units and anti-aliasing differ. The comparison can reveal integration costs and artifacts. It cannot establish native physics quality, full-journey performance or a winner on another device.
