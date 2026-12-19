# Bush Street field test

Fixture `b3d9ad0e95e1d7cffaaa` from the Golden Gate Hotel block, Godot 4.7.2 stable and Three.js r187. See [instructions and limitations](../../../../lab/engines/README.md). These are Linux verification captures, with no Apple hardware measurements.

| Native Cinematic view | Position in scene | Submitted primitives across render passes |
| --- | --- | ---: |
| [Hotel](hotel.jpg) | Hotel at 4 s | 938,784 |
| [Door approach](walk.jpg) | Lobby walk at 1.45 s | 678,978 |
| [Drive](drive.jpg) | Drive at 5 s | 834,026 |
| [Street](crowd.jpg) | 24 pedestrians at 6 s | 2,262,826 |
| [Reception](lobby.jpg) | Lobby walk at 6 s | 306,800 |

Godot rendered the 1280 × 720 captures on Vulkan with Mesa llvmpipe. Framebuffer checks followed all six native presets from 720p to 1440p and back. The submitted primitive count includes extra passes for effects such as shadow maps. It is workload evidence, independent of visible mesh triangle count.

[The linked camera](web.jpg) shows the actual WebGL 2 renderers in Chromium with SwiftShader. Separate [Three.js](three-crowd.jpg) and [Godot Web](godot-crowd.jpg) captures used an isolated 48-actor warm-up placed first for the screenshot. The software renderer was too slow for meaningful FPS comparisons. [Payload sizes](sizes.json) include the five-model scene and layout. The field test also fetches a shared 309,332-byte course file. The 10.17 MB compressed Godot WebAssembly payload is additional to the 22.11 MB compressed scene. The browser and native projects share byte-identical model files and course.

## Checks

- Production build, extracted assets, comparison build, universal macOS export, archive integrity, arm64 and x86_64 slices. The engine loaded the Mac archive's project pack headlessly on Linux and logged the same course ID. Mac launch, Gatekeeper, Metal and real laptop timing remain unverified.
- `npm run test:compare` verified both slopes, movement, driving, the four replay segments, frame statistics and malformed reports.
- `native-check.gd` checked the independent controls, the crowd, focus interruption and report generation under a synthetic clock. `field-check.mjs` exercised the browser UI with simulated callbacks at device scale factor 2, both orders, all three target sizes, the four-pass sweep, cancellation, native sweep import and combined export. These timing fixtures are excluded from the recorded results.
- The broader `LOGIC_ONLY=1 npm test` reached the main game's hand-pose tests before the 420-second limit on software rendering. Rerunning from that point passed the hand-pose test. The entire game suite is unconfirmed. The optional lab changes no files under src.
