# Golden Gate Hotel · browser comparison

See [the test recipe](../../../lab/engines/README.md) and [payload measurements](sizes.json). Captures use headless Chromium 156 on Linux, WebGL 2, SwiftShader, no hardware GPU and a four-CPU quota. The browser viewport was 1280 × 760. Treat performance here as a smoke test only. The small number of frames makes the tail estimate especially unstable.

* Passed the game regression command `LOGIC_ONLY=1 npm test` and the independent production build `npm run build`.
* Ran the scene extractor with the project Chromium fixture, then the optional comparison build with SCENE_CACHE set to that extraction. Godot 4.7.2 stable, single-threaded Web release. The exporter sampled 65 bones. Three.js uses r187.
* Passed `npm run test:compare` for the hotel and a moved parking layout with the slope reversed. The checks include walking through the doorway, blocking an adjacent wall, entering and leaving the vehicle, steering, braking, jumping and reversing away from the end of the test block.
* Exercised the linked views and controls via Playwright. The hotel and drive images capture the build before enabling Godot texture mipmaps. The final walk image checks both renderers with mipmaps. These are test fixtures. The full game includes additional local shading and simulation.
* The sequential pass uses an animated pedestrian, moving vehicle and camera. The browser was already running the comparison when the updated Godot pack was published. The sequential pass reloaded the Godot frame after that publish. The Three renderer and scene assets were unchanged. No concurrent render test ran during the timed intervals.
