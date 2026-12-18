# Wanderlust Engine Lab · Bush Street

Use `/compare/` on the same static server as Wanderlust. The lab is a separate build with no script, scene or engine download on the main game route. The full game link opens the production Three.js hotel scene. Both test renderers use a smaller common scene to isolate differences in rendering.

## Try it

* **1** frames the Golden Gate Hotel. Drag or use the arrow keys to look. WASD takes you to street level.
* **2** puts the walker opposite reception. Walk forward through the open entrance. The camera changes to first person near the door. Back out and go right toward the Model Y. Shift speeds up walking. Space jumps.
* **3** starts in the car uphill. W accelerates, A and D steer, S slows and reverses, and Space brakes. F gets out at a stop and gets back in near the car. R resets the selected view.
* **4** starts inside the lobby. **5** looks uphill. L cycles the three lighting setups.
* Split shares the camera and game state. The solo buttons retain the pose and unload the other canvas. A new timed test resets to the hotel preset. Esc cancels it.
* For a fresh solo load use `/compare/?engine=three&view=2` and `/compare/?engine=godot&view=2` in separate fresh sessions, one at a time. The same view numbers work in split mode.

## Reproduce

Use the pinned npm dependencies, Node 24, Chromium and [Godot 4.7.2 stable](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable) with its matching export templates. The only template used here is `web_nothreads_release.zip`. Optional environment variables are GODOT and CHROMIUM_PATH. From the project root run the following.

```sh
npm ci
npm run build
npm run build:compare
npm run test:compare
python3 -m http.server 3000 --directory dist
```

From another terminal run `npm run lab:compare` for Chromium screenshots and the solo pass. Set OUT for another evidence directory or URL for a different server. The browser needs WebGL 2, WebAssembly and same-origin access between the host and iframe. The single-thread template works on a plain static server. The host decompresses the three GLB files once and the Godot frame streams its gzipped WebAssembly on browsers with DecompressionStream. Older browsers fetch raw files. Scripts, fonts, geometry and licenses are local.

For renderer iteration, `node lab/engines/extract.mjs ../scratch/my-scene` followed by `SCENE_CACHE=../scratch/my-scene npm run build:compare` separates the two build steps. Regenerate the cache for any asset or game change. Keep generated exports outside Git. Rebuild the optional lab explicitly after changing its inputs.

## Scope and provenance

The extraction harness follows the existing north lab's private Playwright injection. It starts a clean SF district, takes the live twin-bay kit and authored terrace, rebases to the entrance, and exports three glTF 2.0 assets. Units are metres, Y up, +X into the lobby and +Z uphill at the district's inferred 4.7% grade. The 148 m driving range is a finite test fixture. Parking, trees and dimensions come from the district. The far skyline, opposite buildings, pavement and end markings provide synthetic context. No new geographic survey is implied.

The hotel, terrace, canopy, street cars, Model Y and actor come from the existing Wanderlust source and asset notices. The skinned actor uses 65 bones and a sampled one-second walk cycle. The portable materials bake clothing colors and window imagery, cap textures at 1024 pixels and drop custom shader logic. Three's GLTFExporter and GLTFLoader share the project's existing MIT Three.js dependency. The Godot web export uses its own GLTFDocument, AnimationPlayer, camera, sky, shadows and lights. Licenses and upstream notices ship as GODOT.txt and NOTICES.txt. No purchased assets or new npm dependencies.

One browser controller sends the camera, poses, walk phase and lighting index to both renderers. Steering and cornering reuse the production rack and tire code. Acceleration, jump, room bounds and contact tests are simplified. Body and wheels move as one rigid visual. The player can switch between walking and driving without a boarding animation. No NPC interactions, streaming, traffic, cockpit, sound, account state or saves are involved. This experiment leaves the engine decision open for those systems.

## Reading the numbers

Split FPS measures browser callback cadence with competing renderers. Benchmark runs Three.js then Godot separately, warming up for 1.8 seconds before each 15-second pass. It moves the same camera, walker and car against elapsed time. It rejects mismatched viewport resolutions and stops on resize or a hidden tab. FPS is the reciprocal of mean frame time. Slow frames are p95 callback intervals. These are browser timings, without GPU timestamp queries. Ready measures activation to the first engine callback. Timed passes reuse the decoded scene bytes and may use a cached runtime. Cold starts should be checked separately.

Runtime sizes cover the Three renderer chunk with its loader or the Godot JS, WebAssembly, HTML and project pack. The common host and shared scene are separate. No reliable per-renderer memory metric is exposed by this page. The two loaders, sky models, shadow filters, lighting units and anti-aliasing differ. The comparison can reveal integration costs and artifacts. It cannot establish native physics quality, full-journey performance or a winner on another device.
