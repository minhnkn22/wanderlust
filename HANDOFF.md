# Handoff
## Malibu from surveys and photographs · 26 December 2026

Three days of work took the browser's scenery out of the native Malibu and put the real place in: [the highway at its width](docs/godot-highway.md) and with [its own surface](docs/godot-road-surface.md), [lights, lamps and people who cross](docs/godot-signals.md), [kerbs](docs/godot-kerbs.md), [houses by the sea](docs/godot-beach-houses.md) and [on the hill side](docs/godot-hillside.md), [trees](docs/godot-trees.md), [yards](docs/godot-yards.md) and [people on the beach](docs/godot-beach-day.md). [PROJECT_STATE.md](PROJECT_STATE.md) has each step. Every tool behind them is in Atum World.

Work goes: a branch here and one of its own in Atum World, `node godot/engine.mjs candidate` for its pushed commit, build, tests, one review, the engine merged first, `node godot/engine.mjs update`, build, tests, merge. Both games are played over the owner's tailnet ([how](docs/godot-stream.md)).

Paused by the owner on 27 December 2026, with the sweep switched off. Next is in PROJECT_STATE.md. Waiting for the owner: whether trees look right in passing, whether the surf at Bixby Creek does and whether a bridge still feels bumpy.

## A real car, real sound and never stuck · 23 December 2026

Branch feat/real-sources, with Atum World's branch of the same name. The player's car is now [a Model Y measured from photographs](docs/godot-car.md), every sound but the music is [a recording](docs/godot-sound.md), and [nothing leaves the player stuck](docs/godot-recovery.md). [Evidence](records/runs/engines/real-sources/README.md).

Next: the owner is starting Hanoi, so [what is still only here](docs/atum-world.md#still-only-here--23-december-2026) moves into Atum World first, proved by a small street built from data. Then small props from scans, the man's seat height (his sleeve sinks into the door while his arm rests on it), the other cars on the road, mouths and expression, and the remaining browser activities.

## First playtest of the coast · 23 December 2026

Landed through #57, with Atum World #13. Everything the owner listed after playing 0.3.1 is [answered here](docs/godot-playtest.md): sky, sea, boats, benches, boarding, cabin, steering, café camera and the missing controls. [Evidence](records/runs/engines/playtest/README.md).

Reviewed, fixed and [packaged as 0.3.2](records/runs/engines/playtest/README.md#the-package), which is on the MacBook in place of 0.3.1. The owner's saved trip loads in it.

Next: the owner plays 0.3.2, then sound recorded on location, the car's outside, mouths and expression, and the remaining browser activities (surfing, fishing, bicycle, meals, roadbook).

## Sharp picture on Retina, and a new MacBook build · 23 December 2026

Branch feat/sharp-picture, stacked on feat/people. The Mac app had drawn one pixel for every four on a Retina screen. It now [fills the panel](docs/godot-sharp-picture.md) with MetalFX for an additional 1.8 to 3.5 ms in four full-quality views, through Atum World's new `display/` module. M3 0.3.1 with the café light, people and this work is installed on the MacBook beside M2. [Evidence](records/runs/engines/sharp-picture/README.md).

Corrected MacBook offscreen means ranged from 19.6 to 29.0 ms at full quality and 12.1 to 21.9 ms in Economy with other work running. The driver's seat was slowest.

Edges, after the owner played 0.3.1: the upscaler had sharpened stair steps on rails and sea glitter. Full quality now uses 4x multisampling and SMAA, Economy 2x and SMAA, for 1 to 3 ms on the mini. Atum World's panel turns SMAA on by default. [Comparison](docs/godot-sharp-picture.md#smooth-edges). Hidden windows and people are merged on main.

Independent review found a mixed-display sizing and rendering regression. Atum World b845931 fixes it and corrects median and p95. It is published and pinned here. A clean build with the signed Mac export passed the native suite, 116 npm checks and the 15 views in both tiers. The 0.3.1 package on the MacBook predates the fix, which matters only with a second, ordinary monitor. The next package carries it. [Review evidence](records/runs/engines/sharp-picture/README.md#independent-review--23-december).

## Skin, hair, eyes and aprons · 23 December 2026

Branch feat/people, stacked on fix/hidden-window. The players, café staff and pier locals have [skin, hair and eye shading](docs/godot-people-look.md), and staff wear cloth aprons. Normal maps on every person had pointed about 90 degrees the wrong way because the importer invents tangents. Cost on the M2 mini is 1.1 ms with a face filling the view and 0.6 ms on the pier. [Evidence](records/runs/engines/people/README.md).

Reviewed and pinned at Atum World 5843fce. Next: landing in order (#10, #54, hidden window, people), then a fresh package for the MacBook. #10 and #54 wait for the owner's approval.

## M3 on the MacBook and hidden windows · 22 December 2026

The [M3 package](records/runs/engines/m3-package/README.md) is rebuilt with the sky, mirror and room work, tested on both Macs without a Metal timeout in either quality mode, and installed on the MacBook beside M2 with its own saves. Portrait captures then exposed black ground after a [hidden window](records/runs/engines/hidden-window/README.md). The fix is in Atum World on fix/hidden-window, stacked on feat/bounce-light, and pinned here on fix/hidden-window. #10 and #54 wait for the owner's approval.

Next: land the room light, then this fix, then people, starting with the player and barista.

## Room light at the café · 22 December 2026

Branch feat/cafe-light. The café and its canopy have [bounced light, real lamp levels and an adapting eye](docs/godot-room-light.md). The system is new in Atum World and the café is one data record. The bounced light costs under 1 ms, the 20 lamps about 3 ms indoors on the M2 mini. [Evidence](records/runs/engines/room-light/README.md).

Next: review and landing, a fresh package for the MacBook test, then people. The old M3 package is gone from this Mac.

## Clear sky and working mirrors · 22 December 2026

Branch fix/mirror-and-clouds. The native cloud map is lossless and captures refresh mirrors after settling. [Evidence](records/runs/engines/mirror-cloud/README.md). Next: café and canopy bounced light, the capture repeatability gap at Carbon Beach, and the MacBook test once that machine is idle with disk space.

## Landing · 22 December 2026

Atum World #9 merged. The pin c0286f0 is on engine main. Wanderlust #51 consolidates the full game stack and the CI workflow from #29. Branch new work from main. Opus leads the visual pass, with Astra reviewing assembled batches. Next: M3 on the MacBook Air, the black parked mirror, the blocky sky above the pier, then café bounced light and materials, then people. See the [development log](DEVELOPMENT_LOG.md).

## Atum World · 22 December 2026

[Atum World](docs/atum-world.md) is the physical simulation foundation for Atum. The GitHub repository retained its ID and owner. Its local folder and Godot resource namespace remain unchanged. The candidate pin in godot/atum-world.lock.json is c0286f0 on feat/atum-world. It landed on engine main on 22 December. Standalone and offline pin tests passed. No engine runtime or save data changed.

Every meaningful improvement should become reusable wherever physically appropriate. Use the [shared playbook](https://github.com/anka-ventures-labs/atum-world/blob/c0286f04853ca6a75b6ea1ab93e09b2777006bf9/PLAYBOOK.md). Record upstream work or a local reason and extraction trigger each cycle. This pass returns a manual world-building and contribution workflow. The pack validation evidence stays local to the game.

The renamed pin has not been packaged. The [signed Mac recheck](records/runs/engines/window-light/atum-recheck.log) passed both architecture sets and Cinematic on the existing window-light package. Balanced still reported Metal timeouts. Keep the twilight experiment opt-in. Next compare repeated same-profile controls before interpreting pixel variance. No scale-out before the owner assesses the complete Malibu slice.
## Moving dusk · 22 December 2026

Both 489-frame runs finished without Metal errors. The exact night control failed in 16 moving frames. The largest single-channel difference was 3/255. Peak frame-to-frame luma changes did not improve on foot or in the car. Keep the existing lighting default. Repeat the same profile twice to isolate render variance before attributing tiny differences to the curve. See [motion evidence](records/runs/engines/dusk-study/README.md) and [reuse boundaries](docs/atum-world.md). Signed package checks remain separate.
## Fixed dusk comparison · 22 December 2026

The [Metal study](docs/godot-dusk.md) measured a 24% smaller peak six-minute fall at one house, partly through earlier darkening. Day and night controls matched exactly. Five offline tests passed. Nine Metal fence timeouts invalidated the separate moving baseline, so the trial motion capture did not run. Keep the original lighting. Repeat package and motion checks under lower load before approval.

## Paired dusk capture checks · 22 December 2026

Use the [matched dusk procedure](docs/godot-dusk.md) on a quiet Mac. Regenerate both reports to record the lighting profile and camera direction. Five offline validation tests passed and the headless clock check passed. The retained fixed-clock walk was rejected at frame zero (18.3 instead of 18.2). The 489-frame comparison is still outstanding. No change to gameplay or default lighting.

## M3 twilight experiment · 22 December 2026

The [dusk study](docs/godot-dusk.md) traced the rapid fall to both modelled twilight and the ambient blend. Anka World 8e95533 retains the existing default. Use `--twilight-study` after the Godot argument separator to try the new response. The standalone suite, two-region CPU sweep and four headless visual_light runs passed on the staged project, testing both curves with and without Economy. The intentional legacy water fallback warning appeared in each. No new Metal or package result. Repeat the window light validation under lower load, then compare both twilight curves in motion before choosing a default.

Independent review found no blocking issue for an opt-in study. Both directions of the endpoint assertion passed across 1,338 samples. The architecture harness now supports `--advance-dusk` and passed `--verify-dusk` headless. The matched GPU comparison remains open.

## M3 window lighting validation · 22 December 2026

The [street lighting build](docs/godot-window-light.md) uses Anka World e68e5ea. Review found dim red-biased emission. The corrected sRGB conversion passed the warm Metal fixture and engine CI. [Package results](records/runs/engines/window-light/assembly.log) include 15 valid enabled views. Hold for isolated validation. Different control frames came back black on repeat, Metal reported a fence timeout and the traffic matrix ran out of time. Heavy swap activity coincided with these failures. Cause unknown. Recheck under lower load before more visual work. No laptop installation or release.

## M3 built environment · 22 December 2026

[Architecture](docs/godot-architecture-detail.md) is assembled with the weather shelter and Anka World aff3cc0. The native build derived 9,164 framed openings from 9,179 panes, with the 15 already cased pier windows excluded. Street-level detailing is visual only.

The signed Mac package passed [file and render checks](records/runs/engines/architecture-detail/check-package.log). The full native suite exited 0. Cinematic and Balanced each produced 18 verified frames across six views. [Roof trials](docs/street-shelter.md) passed on M2 Metal. The MacBook install remains on M2 lighting. Check thin frames in motion and doorway transitions on the laptop before judging street realism. The façade dimensions are inferred and the entry lamps do not cast shadows.

## Beach surface · 22 December 2026

[Beach pass](docs/godot-beach.md) integrates Anka World 7348f33 with the two beach approaches, tide deposits and pose-driven footprints. The new texture relief affects light, not collision geometry. Review the low-sun grade and motion in play.
## M3 beach approaches · 22 December 2026

[Beach step camera](docs/beach-steps.md) is staged on feat/beach-ground. The assembled signed export passed 45 captures and the cinematic study passed 18 frames. Footprint pixel controls passed for both avatars. The 24 camera paths and five adjacent focused checks passed headlessly.

## M3 near vegetation · 22 December 2026

[Vegetation pass](docs/godot-vegetation.md) uses Anka World 0abf186 after the slope culling correction. The signed export passed all 15 captures with plant and exclusion mask counts. Both study tiers passed 18 samples. The first build at a 0.5 m step on the driving pass cost 2.33 ms extra per unpresented frame. The main open issues are the transition to distant cards, cost in motion and lack of interaction with feet or tyres. No expansion.
## M3 · Malibu environment · 21 December 2026

[Lighting and landscape](docs/godot-environment-art.md) integrates Anka World 1480c48 and the [six-location study](docs/m3-environment-study.md) on top of the crossing fix. The signed Mac app passed all 15 standard captures offscreen. 48 native checks, 18 matched views, 18 balanced samples and the rendered pier stop passed. Shrubs and hills are the biggest change. Beach detail, thin walls, contact for people and moving transitions remain open. No map expansion.

## Crossing contact · 21 December 2026

[Crossing supports](docs/crossing-contact.md) now block cars and pedestrians using the original sign placement. All 45 native entries passed, including 80 assisted arrivals and the crossing replay. Regenerate native route data before the M3 package and recheck the rendered reverse and pier approach.
## Atmospheric lighting · 21 December 2026

[M2](docs/godot-photoreal-light.md) adopts the Anka World atmosphere candidate, native AgX, shared sky and water lighting and relit cloud panoramas. Keep the engine and game draft stack in dependency order. Browser appearance is historical only. 44 native checks, sampled drive and direct shadow control passed. First packaged coast frame was black. Three clean repeats and 120 transition frames passed. Cause unknown. Use verify_views.py for every capture. Historical bench contrast and ridge visibility checks remain open.

## Engine landing order · 21 December 2026

[Integration guide](docs/atum-world.md#candidate-pins-and-landing-order). Anka World is a published candidate. Land the engine before integrating the game into main. Verify ancestry after fetch and refresh the game pin after a squash or rebase. The existing signed M1 trial predates the license heading change.

## Native foundation · 21 December 2026

[Anka World](docs/atum-world.md) is the shared Godot engine. Develop reusable systems upstream and pin tested revisions in each game. Malibu is the proving ground. Target AAA photorealism against reality in motion. Preserve Three.js as historical work and an independent playable edition. Its appearance and implementation are not acceptance criteria.

## Exterior optics · 21 December 2026

[Vehicle finish](docs/godot-coachwork.md) restores the roof, rear tint, moving door optics and paint. Runtime aa1226e passed 43 native checks, seven Metal poses on both cache formats and 15 packaged views. Local reflections and the recorded pier lamp collision remain open.

## Parking geometry · 21 December 2026

[Manual arcs](docs/godot-parking-arc.md) anchor low-speed turns at the rear axle and roll tyres along separate paths. Runtime 738d32c also fixes handbrake stop creep and passed 15 exported views. Both baseline and candidate drive through the pier lamp on a tight reverse. The next step is street fixture collision from shared placement data. Compare parking feel on hardware before expanding.

## Road wheels · 21 December 2026

[Wheel rendering](docs/godot-tyres.md) follows the simulated turn, uses both rolling radii and keeps tyre shadows on the ground. Runtime 8017dbc passed 41 native entries, six wheel views, the assisted pier arrival and 15 packaged views. Independent review prompted a steering limit at assisted stops. Manual driving feel still requires owner assessment.

## Third playtest · 21 December 2026

[Grounded motion](docs/grounded-motion.md) covers the slab edge, separate leg support, depleted Shift, door movement and daylight street shading. Runtime 5ebb092 passed 40 native checks, eight crossing trials and 15 packaged views. The reviewed heel hover was corrected and the replacement app verified on the laptop. Keep the previous app for comparison. Continuous contact and final motion quality still need playtesting.

## Second playtest follow-up · 21 December 2026

[Player contact](docs/player-contact.md) covers personal space, short stopping distance, kerb camera smoothing, assisted roadside guardrail and parked-car jumps, and precise lighting control. The signed build and film are in `~/Wanderlust-native/Contact-171b3ca`. O opens the clock and rain panel. The separate 171b3ca app and its game data were verified on the MacBook Air. Fable identified pier gridlock on extended play. The correction passed 30 minutes at both 30 and 60 Hz, with eight walkers making 11 to 13 turns each. Ask the owner for a hands-on retest. Keep the 90-minute sweep focused on the current slice. Further work includes authored vault poses, traffic-aware landing rechecks, wheel contact, visual depth and eliminating stalls.

## MacBook playtest follow-up · 21 December 2026

[Motion and contact changes](docs/godot-motion-feel.md#integrated-playtest--c6889d3) and the [reality-source adapter](docs/reality-sources.md) are assembled at c6889d3. All 36 native checks passed on the new export. The reviewed parallel-kerb fix is included. Camera, ground and timing changes need hands-on feedback. Keep the 90-minute sweep focused on the existing slice. Prioritize tyre contact against the actual drawn surfaces, full-speed stride timing, low obstacles, frame stalls and material realism. The next evaluation is a playtest, not a scale-out decision. Keep personal screenshots out of the repository.

## A Day in Malibu · Carbon Beach Studio · 21 December

[Home preview 627598e](docs/beachfront-home.md) lives in `~/Wanderlust-native/Studio-627598e`. Use 6 for a fresh morning or park at The dune trail and walk in. The furnished apartment uses real connected terrain, a working bathroom mirror, automatic entry, switches and two usable seats. Kitchen, shower, WC and sleep actions update state immediately. The native suite and cross-process home saves passed. Opus cleared the runtime. There was a Metal timeout on the wet drive. Prioritize continuous frame pacing, smoother entry and physical routines. Continue the active 90-minute sweep against the [golden slice brief](docs/golden-slice.md), preserving the working browser edition.

## Active direction · 21 December 2026 · Human Presence

The owner resumed the 90-minute T3 sweep at 11:06 ICT. This supersedes the earlier pause notes. Follow [the golden slice brief](docs/golden-slice.md) until Malibu is ready for owner evaluation. Prove reusable foundation changes in real play. Preserve the browser edition and separate saves. No automatic expansion, merge or public deployment.

[Human Presence](docs/human-presence.md) at 27ab494 removes frozen portrait fragments, adds near-field expressions and reuses the existing actor assets. The Mac package, comparison gallery and fixed-step film are in `~/Wanderlust-native/Presence-27ab494`. Rebuild old scenery caches. The 31 native checks passed. Opus approved the runtime. The follow-up narrows the scenery filter. See the [off-axis gaze limits](docs/human-presence.md#independent-review--21-december). Continue with human motion, framing and performance in ordinary gameplay. The remaining notes below are historical.

## California Light · 21 December 2026

[Preview 9ed699d](docs/california-light.md) adds marine mist, cloud movement and a shared solar response on water, sky and shore. L now includes dawn, sunset and blue hour. Shift+L retains the cabin lean. All 30 native checks, 15 packaged captures and both shoreline motion checks passed. Opus found no blocking issues. The 18-second film, matched gallery and app are in `~/Wanderlust-native/CaliforniaLight-9ed699d`. The wet drive reached the pier with six pauses over 100 ms. No automatic sweep or public deployment.

## Living Coast · 21 December 2026

[Native preview e1b9f45](docs/living-coast.md) adds wind, rain on rock, less uniform sand and temporary sandal marks. Both beach approaches passed from the car. All 30 native checks passed. The signed Mac build and 16-second film are in `~/Wanderlust-native/LivingCoast-e1b9f45`. Opus reviewed 5cfc606 before the sandal and distance reset refinements. The latest wet drive reached the pier with two gaps over 100 ms. Continue profiling before claiming smooth performance. The automatic sweep stays paused.

## Coastal architecture · 21 December 2026

[Native preview bc8a80e](docs/native-architecture.md) adds continuous views through grouped window panes, curtains, glazing and stucco. Reused existing panoramas, scans and layouts. The [import change](docs/native-import-memory.md) cuts temporary allocations. The native suite and packaged captures passed. A 532 ms wet-drive stall remains. Local build in `~/Wanderlust-native/Architecture-bc8a80e`. Opus approved d739d38 with no blocking findings. The follow-up adds build-time glazing validation and a three-box regression. Keep the sweep paused and the existing editions intact.

The ca4a8c9 Mac comparison is in `~/Wanderlust-native/Light-ca4a8c9`. Both pier drives arrived but intermittent stalls and one Metal timeout remain unresolved. See [evidence](docs/native-light.md).

## Native art direction · 20 December

The automation stays paused. Window clearance was packaged at 4d6fdc8 and cleared by review with the silhouette test correction in 4c1df3d. The next visual work follows [native art direction](docs/native-light.md). The prior pending assembly note below is historical.

## Owner backlog · 20 December 2026

**Driver window clearance · 20 December · In progress.** [Clearance checks](docs/godot-visual-parity.md#driver-window-clearance) use the 02d517f package. Astra owns camera and driver clipping with exclusive Metal access. The [cabin pane](docs/godot-glass-clearance.md) is integrated. Its three projected masks matched the retained evidence. The coordinator owns the independent visible glass mask in cabin_rain.gd and cabin_rain.py at assembly. Preserve the open window and other negative controls. Rerun the two-site exit checks on Metal and obtain one combined review.

**Cabin rain · 20 December · Packaged locally.** [Six new wet panes and accumulated travel](docs/godot-cabin-rain.md#assembled-cabin-rain--02d517f) in ~/Wanderlust-native/Native-02d517f with CabinRain.mp4. Opus cleared the runtime. Combined tests passed for lowered glass, outward lean, front sweep and speed changes. The driver-side B-pillar gap, inward lean clipping, transparent optics and sustained performance remain open. The wet run had three pauses above 100 ms, worst 584 ms.

**Rain glass · 20 December · Packaged locally.** [Refraction](docs/godot-rain-glass.md#combined-package--c38abf1) and [exterior blades](docs/godot-exterior-wipers.md#combined-metal-verification) are in ~/Wanderlust-native/Native-c38abf1 with Rain.mp4. Opus cleared 6b606fb. The subsequent 8 cm depth margin passed the native suite, Metal and package checks. Transparent objects cannot refract in this snapshot. One wet-drive frame took 435 ms. Both workers and reviewer returned.

**Ridge visibility · 20 December · Packaged locally.** The [combined comparison](docs/godot-ridge-visibility.md#combined-mac-comparison--15ac1fa) is in ~/Wanderlust-native/Native-15ac1fa. Opus cleared the runtime. The four-site Metal test recovered road and car samples. Low roadside walls and sightlines beyond 600 m remain uncertain. Real-time dry p95 was 21.74 ms with a 540 ms maximum. No browser or save changes.

**Coastal depth · 20 December · Packaged locally.** [Measured comparison](docs/godot-coastal-depth.md#combined-coastal-package--1306c08) and [rock shading](docs/godot-coastal-rock.md) in ~/Wanderlust-native/Native-1306c08. Both builders returned and Opus cleared the runtime. Investigate distant road and mirror occlusion from compressed ridge depth, softened dark rock detail, and two pauses above 100 ms on the real-time replay. Keep the browser and previous packages available.

**Pier resident pauses · Trace complete, ordinary gameplay unresolved.** [Thread evidence](docs/godot-crew-activation.md#one-traced-wet-drive) links 99.3% of Nico’s update and 98.7% of Lou’s to swap faults in one heavily instrumented drive. All 22 file-backed faults were in Godot executable code. Two Metal timeouts and 54 long frames limit inference. Keep the controller unchanged. If investigating again, measure residency under normal load before proposing a runtime fix.

**Night detail · 20 December · Packaged locally.** The [combined build](docs/godot-driver-light.md#combined-mac-package--8fe2a3a) is in ~/Wanderlust-native/Native-8fe2a3a. Both builders and the independent reviewer returned. Residual differences include warm outer fingers, left glass brightness and dark paint saturation. Keep browser and native profiles independent. The wet replay recorded 144 and 452 ms frames just as Nico and Lou became visible. The subsequent trace does not establish the cause of those earlier frames. Distant terrain and the daylight pillar remain open.

**Cabin shading and mirrors · 20 December · Packaged locally.** The [combined comparison](docs/godot-interior-light.md#combined-package--b42c824) is in ~/Wanderlust-native/Native-b42c824. Opus cleared the runtime. Both driver views improved. Remaining concerns include the dark night hand and glass, daylight pillar and a 391 ms night frame. Both workers and the reviewer returned. No change to the private web release or either save format.

**Visual parity · 20 December · Packaged locally, partial.** The [combined pass](docs/godot-visual-parity.md#packaged-results) is in ~/Wanderlust-native/Native-c31f636 with Compare.html and the Mac archive. Both the browser reference and 6f45de0 remain available. All six broad RGB comparisons improved. All first-pass workers returned. Opus found no blockers at ef2b322. Fixed the normal direction, withdrawal lighting and test coverage afterwards. Keep visual quality ahead of gameplay expansion. Remaining concerns include visor and night mirror detail, distant landscape, intermittent pauses, moving frame cost and the separate browser and native profiles. No engine replacement or merge approved.

**Cabin music · 20 December · Packaged locally.** [Both originals and controls](docs/godot-music-controls.md#mac-comparison-at-6f45de0) passed native, stereo, save and independent checks. The signed Mac app, archive, gallery and two audio previews are under ~/Wanderlust-native/Native-6f45de0 on the internal disk. Y cycles tracks, U pauses and brackets adjust volume. Keep the earlier release-volume app. Investigate intermittent black captures and Metal timeouts before claiming parity.

**Reverse visibility · 20 December · Packaged locally.** The [assembled camera and mirrors](docs/godot-parking-motion.md#combined-reverse-visibility--9e52bd1) passed four moving trials, two exterior cuts, the native suite and independent review. Signed app, ZIP and Compare.html are in /Volumes/AtumRelease57/Wanderlust-Malibu/Native-9e52bd1. First-use stalls, shop contrast loss and stale mirror edges remain open. Browser and prior native builds are intact.

**Reversing camera · 19 December · Packaged locally.** The [reverse view](docs/godot-parking.md) passed the native suite and independent review at ab80f37. The signed app and ZIP are in /Volumes/AtumRelease57/Wanderlust-Malibu/Native-ab80f37. S backs up, W drives forward, X toggles the selector at rest. The parked test found higher reverse p95 at both sites. Night scenery is dark and the guides assume level ground. Stationary saves resume in Park. Compare moving and low-light views before claiming parity.

**Rain and wipers · 19 December · Packaged locally.** [Windshield](docs/godot-wipers.md) at fbb6987. App, archive, Compare.html and Wipers.mp4 are in /Volumes/AtumRelease57/Wanderlust-Malibu/Native-fbb6987. Use V for rain and / to cycle Auto, Off and I–IV. Full native suite, Opus review, eight Metal windshield views and 15 packaged views passed. The reel uses a fixed clock. The real-time trip passed with 72 cycles but stalled once for 667 ms. The [follow-up drives](records/runs/engines/wipers/pause.log) found four pauses over 100 ms in dry weather, zero and two in wet weather. The [update probe](docs/godot-wipers.md#wet-update-timing) isolated one people stall near 17,593 m and one stream stall adding r61. The final thread sample missed all six pauses. Close this pass. Future profiling should cover the whole drive because the location varies. The 667 ms pause remains unexplained. Browser refraction, animated exterior blades and nighttime comparison remain open. Keep the browser as reference and do not merge without owner approval.

**Native driver window · 19 December · Packaged locally.** [Glass and arm motion](docs/godot-window.md) at 718e0bf. The isolated Mac app, archive and preview are in /Volumes/AtumRelease57/Wanderlust-Malibu/Native-718e0bf. Opus cleared the window implementation. The two follow-up camera and tint fixes passed Metal checks. The full native suite, signature verification and packaged launch passed. The earlier clip demonstrates the same exterior motion. Shoulder deformation and up to 8.19 mm of sampled overlap remain.

**Native boarding · 19 December · Packaged locally.** [Synchronized driver, door, camera and cup](docs/godot-boarding.md) at eba33f5. The Mac app, archive and 17.6 s Boarding.mp4 are in /Volumes/AtumRelease57/Wanderlust-Malibu/Native-eba33f5. Native checks and packaged capture passed. The browser and prior builds remain intact. Close-contact detail and continuous clearance remain open.

**Godot · 19 December.** “port Malibu one, with zero loss of gameplay or visual quality. See how it looks” is partially delivered. The [second native package](records/runs/engines/native-parity/README.md) is available locally at /Volumes/AtumRelease57/Wanderlust-Malibu/Native-52fbec8. The original Mac comparison remains available with [15 captures and run evidence](records/runs/engines/malibu/README.md). On this mini the app and comparison are in /Volumes/AtumRelease57/Wanderlust-Malibu/release/Play. Rebuild elsewhere from [the guide](godot/README.md). The live browser edition remains the reference. Next close visible material, traffic, contact, interactivity and save gaps. Neither switching engines nor merging the stack is approved.

**Malibu One · 19 December.** [Road replay and timing](docs/malibu-traffic.md) reached Fort Point with no recoveries and positive needs throughout. A real-time Moonbucks to pier run completed with 12 stalls over 100 ms on M2. [Counter and camera](docs/malibu-contact.md) passed in the assembled game. Opus cleared the assembled 3abb9b6 after reconnection. Full npm test, the five-launch restart, the beach walk, five shore views, production build and both live drivers plus offline acceleration passed on the Mac mini. Published to the private game link.

**Malibu shore · 19 December.** [Wet sand, foam and reflection study](docs/malibu-shore.md) on the existing tide field. The integrated beach walk passed after measuring the waterline crossing and waiting for the door. Terrain now uses 16 samplers at peak. Live with the road changes.

**Malibu One · “Go” · 19 December 2026.** Continue the approved milestone on Astra. Keep the following rows open until verified in play.

- Road and contact fixes live. [Real-time streaming](docs/malibu-performance.md) live at 29ba04d. The independent M2 repeat peaked at 154.6 ms with five gaps over 100 ms. Ordinary M2 replay went from six gaps above 100 ms to two, with a 131.8 ms maximum at 16,704 m. [Terrain preparation](docs/malibu-terrain.md), the queue release fix and [overnight water planning](docs/malibu-overnight.md) are live at b14eef8. The two modeled trips pass with 38.22 water. Profile the separate 675.5 ms pause before attributing it to terrain. A full real-time drive remains open and requires uninterrupted browser capacity.
- Shoreline pass live. Slope planting and [directional sound](docs/malibu-spatial-sound.md) are live.
- [Roadside surfaces and light](docs/malibu-roadside.md) are in PR #11 and the native experiment. Opus cleared 95a07e9. Browser regression and isolated build and standalone drive passed. The existing browser deployment was left intact while evaluating Godot.
- Living town work remains open. Improve routines, recognition, interactions, motion and continuity, then replay the waterfront hotel to Moonbucks and pier trip across a restart.

T3 coordination sweep `scheduled-task:command:mcp:18303fd1-ced2-4257-912c-3d0fa5294456:schedule-task:wanderlust-malibu-one-sweep-20261219` last checked 20 December at 17:00 ICT (10:00 UTC). Disable on completion or cancellation.

- **California Morning · 19 December 2026 · Verified in accelerated Chromium.** [One continuous drive](records/runs/california/fort-point.jsonl) reached Fort Point at 461 miles with one press of G. Two steered recoveries, no relocation. The later Malibu One run above supersedes these baseline faults.

- **Malibu continuity · 19 December 2026 · Live.** [Five Chromium launches](records/runs/malibu/continuity.log) covered both benches and both save paths. The published game kept the Surfrider pin after reopening. The sunset pier check passes after waiting for the player to stand.

“yes. And lets get Astra on the rest” — PR #4 merged at `4e439dc`. PR #5 at `332936a` passed review, npm test, release build, live driving with both defaults and offline driving. [Hand evidence](lab/people.md#19-december-2026--food-and-shore-gear-after-pr-4) covers the driver's view, thumb contact on both defaults, Pismo promenade and fishing station, Pacific Grove paddle and both player casts. The later Malibu One set-down fixed the 12 cm reach gap in the sampled handoff.

## Coordination · 20 December 2026, 17:00 ICT

All earlier callbacks returned. Opus cleared 02d517f. Its ZIP and signature passed again. Reproduced the [15-view report](records/runs/engines/visual-parity/cabin-rain/report.json) byte for byte and rechecked the live private entry, JS, CSS, icon and browser cabin lab. The [wet drive](records/runs/engines/visual-parity/cabin-rain/drive.log) had three gaps above 100 ms, worst 584 ms. No new release this sweep.

- PRs #5–26 remain open at 332936a, 1eb1ac4, 3a5f530, a9522ae, 06385e2, bfde4bf, 95a07e9, 0eacabf, 819649c, b76d990, 110f8e2, 105dcdc, 2cdfc10, f6a1bc8, 6ebc09a, 92bbf60, 98f70b1, 63eaba1, cb44624, c5abae3, 018c812 and 73644b4. No hosted checks or unresolved review threads. Only #5 conflicts with main 22c3e14 in DEVELOPMENT_LOG.md. No merge or public release approved.
- Driver window coverage and lean clearance are active. Daylight pillar shading, rock detail, distant wall occlusion and ordinary-load profiling remain stalled behind the shared renderer and Metal slot. Media expansion, town activity and wider travel remain deferred under the visual priority. Preserve separate profiles.
- Two Astra builders and one Metal slot. Mini internal disk about 3 GiB free, release volume 19 GiB, Air 3.7 GiB. Use the release volume for additional staging if required. Two superseded temporary ZIPs were archived with verified digests. No paid capacity. The sweep remains active.

## Historical handoff

Written 18 December 2026 at the end of a working session. Read AGENTS.md, PROJECT_STATE.md and the top of DEVELOPMENT_LOG.md first; this file says where the work stopped and what to do next.

## Where the work is

- Branch `claude/trusting-feynman-81sk4d`, open as draft pull request #1 on minhnkn22/wanderlust. `main` (Engine Lab, `ee0fa3d`) is merged into the branch. `npm run backup:github` was not run because it pushes `main`; merge the pull request (or run the backup) when you accept the work.
- `claude/people-wardrobe` is already merged into the branch and can be deleted.
- A separate session that was building male and female body shapes was stopped before it pushed anything. That approach is superseded.

## Decision taken: ready-made people on captured motion

The hand-built body, garments and pose formulas looked awkward. People are moving to Microsoft Rocketbox avatars (MIT) driven by its captured clips, with the old pose system kept only for actions no clip covers.

| Who | Now |
| --- | --- |
| Passers-by | Rocketbox avatar; captured idle, walk, run, seated idle; bridged old pose for other actions |
| Player | Chosen character: default `pf` (woman) or `pm` (man), any street avatar, or the generated Custom figure |
| Apron staff with a fixed face | Street avatar with a painted apron in the shop colour |
| Other staff, companion | Old generated figure, unchanged |
| First-person cabin body | The chosen avatar, seated and solved onto the wheel (`src/cabinBody.js`); hand-built (`src/grip.js`) for the Custom figure, while loading and offline |

Add `?cast=off` to the game URL for the old passers-by. `?lab=rocketbox` is the comparison page (`&set=street`, `&sit=1`, `&run=1`, `&bridge=idle|walk|sit`, `&cast=off`).

## How it is built

- `art/rocketbox.py` with `art/rocketbox-inputs.json` converts avatars (FBX to GLB, textures to WebP) and packs clips. It needs a checkout of github.com/microsoft/Microsoft-Rocketbox at the recorded commit and the FBX2glTF binary from the godotengine/FBX2glTF releases. Outputs: `src/assets/rocketbox/`, `src/data/rocketbox.json`.
- `src/cast.js`: `avatar`, `clip` (loaders); `standIn` (bridge that copies the old rig's pose onto an avatar); `performer` (clip blend by gait and sit weight, stride matched to distance, pelvis matched to the seat); `plant` (two-bone leg correction).
- `src/walker.js`, end of `walker()`: wraps `pose` so qualifying people call the performer after the old pose runs.
- Checks: `node lab/rocketbox.test.mjs` (in `lab:check`), `node lab/rocketboxView.mjs <url> <dir>` for fixed views.

## Known faults

1. Everything held is solved on the avatar's own arm (`src/hold.js`) from one shape per thing (`userData.hold`, `holds` in `src/stock.js`), on foot and in the driver's seat; `npm run lab:hands`, `npm run lab:cabin-hands` and `npm run lab:get-out` measure it. In the cabin the chosen avatar now drives (`src/cabinBody.js`), from a seat set 12 cm closer to the wheel (`driverSeat` in `src/cabinSystems.js`): the watch is gone and looking straight back shows the inside of the collar. Full list at the end of lab/people.md.
10. Avatars are skinned relative to their own mesh (`steady()` in `src/cast.js`) because world-space bone matrices tore the skin 300 km from the origin. Any new skinned model placed along the route needs the same call; the generated figure does not.
2. Guests ease over a third of a second between the seated clip and the bridged drinking pose; not yet captured in motion.
3. Foot sliding is argued from measured stride, not measured on screen. No foot placement on slopes for walking people (street callers pass no ground function).
4. Eight street avatars only, so repeats show. Avatars load after the first frames; about 10 MB in all, fetched on demand, not in the offline cache.
9. A ready-made player character has no hair or clothes to change, so the barber and clothes shops offer a switch to the custom figure; the courier pack still hangs on the hidden rig and can sit off the avatar's body.
5. Turn, start and stop clips are not used: the pose interface carries no intent.
6. The library has no café or shop uniforms.
8. Only `src/people.js` passes who a named person presents as (`presents` in the regional pack, values invented); other callers pick any avatar.
7. First real-hardware pass measured on Apple M2 (Chrome ANGLE Metal, 1280×720, uncapped): Bush Street (454 m) **118.4 FPS** (303 calls, 2.40M tris), Santa Monica Jacarandas + Rocketbox **111.0 FPS** (435 calls, 1.82M tris; faster than legacy passers-by `cast=off` at 104.7 FPS / 469 calls), Santa Monica Rose Ave **106.8 FPS**, Highway 1 coast **71.1 FPS** (501 calls, p95 31.8 ms, CPU/draw-call bound). Still unmeasured on Windows/Intel integrated GPUs.

## Next steps, in order

1. Capture the eased clip-to-bridge change in motion.
2. Pass `presents` from the other callers (regulars, guests, crosswalk, beach and cliff life).
3. Staff: apron staff now wear avatars with a painted apron (mask baked per avatar). Still to do: look at them in the game, staff without a fixed face, caps and name tags.
4. Convert more avatars (40 adults available) and add idle variety.
5. Player: done as a chosen character (`character` in the saved look; defaults `pf`, a repainted Female_Adult_03, and `pm`, a repainted Male_Adult_07; Custom figure keeps the generated one). Fixed `dress()` in `src/identity.js` re-enabling legacy garments (`coat`/`crew`/`blazer`/`sport`) over an already-loaded Rocketbox player avatar. **Owner decision taken for heroes:** port **Unreal MetaHumans (UE 5.6/5.7)** for the default woman (`pf`) and man (`pm`) player heroes first from owner-supplied reference photos (keeping Rocketbox MIT for crowds/staff and Light fallback; UE 5.6+ EULA allows Non-Engine export to Three.js with $0 UE royalties, proprietary Epic terms). Follow [art/metahuman/README.md](art/metahuman/README.md) once the owner provides reference photos / raw UE LOD2–LOD3 exports. Companion follows after the player pair.
6. Retire `?body=legacy`, the measured figure and wardrobe once nothing uses them.

## Reference region (Santa Monica and Malibu)

See `lab/region.md`. Added: slope understory, verge grass clumps, patchy verge ground, sand variation, and a terrain probe (`PROBE=ground` on `lab/benchmarks/capture.mjs`, or `&probe=ground`). The Malibu beach is a level shelf with no shore coordinate, so a tide line needs terrain data. Understory adds about 17 draw calls a view.

**Open decision for the owner: Santa Monica street trees.** 70% now use a baked Poly Haven Jacaranda (`art/trees/`, `src/treeCards.js`, step nine in `lab/region.md`). Form is clearly better; leaves are softer than the old ones up close, the green is deeper than its neighbours, no blossom, +8–14% draw calls and about 1.1 MB. Delete `species` and `speciesShare` under `streetTrees` in `src/builder/districts/sm.json` (and the matching asserts in `lab/treeCards.test.mjs`) to go back. No palm baked yet; other regions' roadside trees come from code with hardcoded plate numbers (`src/crossRoads.js`) and need moving to data before species can reach them.

Scanned brick and clay tile now reach generic buildings through façade family data (`src/builder/finishes.json`, `src/finishes.js`; step seven in `lab/region.md`). Plaster relief is barely visible, Malibu is unchanged, and no CC0 palm or browser-ready tree was found (step eight).

An audit of other hand-rolled visuals ranked the likely gains: (1) ambient occlusion, cascaded shadows and anti-aliasing from three.js addons, after confirming what `src/film.js` already does; (2) scanned façade, roof and paving materials on the existing building recipes; (3) real tree and palm models near the camera. No free realistic car set was found. Licences named in that audit were not verified except Poly Haven CC0.

## Verification state

- Passing at the last commits: `node lab/hands.test.mjs`, `node lab/cabinHands.test.mjs`, `node lab/getOut.mjs`, `node lab/hillRide.mjs`, `node lab/firstLook.mjs`, `node lab/rocketbox.test.mjs`, `lab/treeCards.test.mjs`, `lab/blockLandscape.mjs`, cabin, figure, wardrobe, express, frames, creator, opening, stride, outings, companion, Motion Lab, `node check.mjs`, `npm run build`.
- Every command in `npm test` passes on the merged branch, including `california.test.mjs` and `lab/districts.mjs`, on an Apple M2 with normal network access. `npm run build` passes. In the cloud workspace `lab/districts.mjs` stopped on a blocked external image host.
