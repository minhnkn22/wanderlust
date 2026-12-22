# Northbound · 15 December 2026

[Start in the lobby](/?hotel) · [Take the wheel](/?north) · [Approach Fort Point](/?gate) · [Inspect the Tokyo tile](/?lab=tokyo)

![The view through the lobby doors](north/lobby.webp)
![The roadbook with Ragged Point selected](north/roadbook.webp)
![Fort Point in the evening after the accelerated route test](north/gate.webp)

## One continuous California Morning · 19 December 2026

**Full result.** The [complete drive](../records/runs/california/fort-point.jsonl) started fresh on 19 December at 06:52 UTC with the 3328fcb game and c75f7a5 lab. One G press at Dewey took Alex through breakfast and both gateways to 5.27 m from Fort Point. The game awarded all 16 recorded stamps including Fort Point. Exit 0 after 270,264 frames, 27,026.4 simulation seconds and 950.56 wall seconds. The odometer read 741,795.43 m (461 miles), including local roads. Traffic was present on 256,295 highway frames. All 31 WebGL samples reported zero errors.

There were 12 service visits and three charges. The car steered through two recoveries lasting 3.9 and 4.9 seconds at simulation seconds 5,413.2 and 7,884.2. Neither required a reset or relocation. The cause is unknown. Minimum battery was 44.54%. Arrival left $106.37 and 62.4% charge, but food was 0.3, hydration and restroom comfort were zero and energy was 12.56. Review service timing before calling the journey comfortable. This run verifies assisted progression, not real-time rendering or manual driving.

**Earlier one-hour trial.** The [one-hour record](../records/runs/california/assisted.jsonl) starts at 06:45:59 UTC on 19 December. One G press carried Alex from Dewey through breakfast, two automatic service visits and a full charge. At frame 36,000 the car was moving at 30.23 m/s with Fort Point pinned. The odometer read 90,659.26 m and the highway station was 81,729.71 of 727,158.40 m. Traffic was active on all 27,295 highway frames. The three extended stops were signal waits. There was no observed recovery or relocation. [Event timings](../DEVELOPMENT_LOG.md#19-december-2026--continuous-assisted-drive-from-dewey) include the charger and return.

The run took 256.73 wall seconds after creation, 14.02× simulation speed, with five WebGL samples at 528 × 330 and zero reported GL errors. The 960 × 600 browser viewport used adaptive graphics. The configured time limit ended the run with exit 2. At the measured highway pace alone the remaining road would take about 22 more wall minutes, before the SF approach. Host load, service, terrain and traffic can change that estimate. That trial alone did not reach the later coast.

Run the [single trip](californiaTrip.mjs) from the repository root after `npm ci` and Chromium setup. Keep a new log for each attempt.

```sh
dev-server run --name wanderlust-california -- nice -n 10 npm run --silent lab:california-trip
# To reproduce just the recorded budget, expect exit 2 if still driving
TRIP_SECONDS=3600 dev-server run --name wanderlust-hour -- nice -n 10 npm run --silent lab:california-trip
```

Playwright creates one disposable browser context and opens the normal URL. It names Alex in the creator and presses G once at 0.8 simulated seconds. Reduced motion omits the opening film. The game chooses breakfast and the onward pin from [the roadbook](../src/builder/pacific.json). Services use the traveler's actual wallet. Only the loopback test page receives instrumentation.

As in [the Malibu lab](malibuTrip.mjs), the lab advances [frame](../src/play.js) by 100 ms at a time. The game substeps motion at up to 25 ms. Traffic, collision response, streaming, character and camera updates, the HUD, needs, payments and autosaves all run. No hidden-tab stepping or simulated service fixture. The presentation hook submits WebGL frames at patio seating, area changes, every 1,000 simulation seconds and arrival. It checks GL errors and counts all passes. Adaptive graphics still respond to the long step. This samples rendering and cannot establish smooth real-time driving, frame rate, audio timing, or visual quality. The clock is deterministic. Async asset loading and browser scheduling can vary.

JSON lines include simulation seconds, decimal game hour, area-local metres, route station and odometer in metres, speed in m/s, cash in cents, battery percentage and needs in food, water, comfort, energy order. Wall seconds are measured in Chromium at each event from the first step after the creator. Batches of up to 250 frames return to Playwright. Progress appears every 300 simulated seconds. `trafficFrames` counts highway frames with at least one enabled traffic vehicle.

Stops below 0.22 m/s lasting at least 3.2 seconds outside transfers are logged separately from recovery, including normal signal waits. An active recovery can steer back without relocating. The lab fails on a clear-lane restore, roadside relocation, reset, jump, non-gateway scene change, lost assistance or less than 10 m driven over 300 seconds. It also flags a car displacement above 5 m within one coordinate frame or a driven station change over 6 m in one step. Inspect the underlying geometry and event before diagnosing any flag as a game fault.

Exit 0 requires arrival in SF within 45 m of Fort Point, breakfast, the opening stamps, highway traffic, service and sampled renders. Exit 1 indicates a failed check or execution error. Exit 2 means the simulation budget expired. `TRIP_SECONDS` sets that budget (default 54,000). For a longer run, start again at Dewey with the full budget and a server lease covering the expected wall time. A resume, stitched legs or `SPINE=1` cannot complete this record.

## What the segmented route test covers

Run `SPINE=1 npm run lab:north` with Chromium installed. To collect renders, set REVIEW to an existing directory. Run `VIEWS=1 REVIEW=/tmp npm run lab:north` to check the arrival shortcut, a San Simeon night and the Chūō lab. Run `npm run lab:coast` to check existing lookouts and districts. The test uses game code and advances the frame clock directly. No extra control API is present in the build.

- Walked out through the glass doors, pressed F and queued G during the boarding animation. Reached the coastal route at 125 m with assist engaged.
- The optional long run advances the actual highway steering controller, needs and battery at a fixed 40 ms step without traffic, rendering or collision response in the middle. At 85 mph set speed this run took 555,304 steps and 31 automatic service breaks. It reached 519.54 m from the northern terminal. It checks for forward progress and remaining charge.
- The final approach test resets the car 520 m south of the terminal, with a defined battery and traffic setting, then drives into the city and along the directed street graph to Marine Drive. The car stopped approximately 5 m from the marker. The arrival UI recorded 456 mi including the city legs. The test selects Santa Monica, drives back out and separately starts 420 m north of the southern terminal to test the opposite transition. It does not render six hours of uninterrupted travel.
- Street tests found 2,713 Santa Monica nodes, 3,755 SF nodes and 314 Cross Creek nodes with exit routes. Mirrored obstacle courses exercise the bounded local planner. `npm run lab:contact` tests low-speed and fast continuous contacts against a synthetic barrier at both gateway frames in Rapier. These are experimental collision fixtures. Live controls still use the lightweight solver.
- The camera and rig fixes use a local transform for bone palettes and project ocean vertices in camera space before the perspective division. A synthetic pose translated by +411 km and −576 km stayed within 1e−6 per matrix element. This test checks the palette, not every combination of outfit and hardware. The game still changes internal resolution when frames run slowly.
- The game represents an interpreted highway alignment, mapped local blocks and hand-fitted endpoint connections. It does not reproduce every merge, multi-level interchange, building interior or street elevation. Nearby façades are generated in cells around the player. The entire local vector dataset ships in the offline file. The bridge is a viewing destination, with no crossing into Marin. Hybrid A* attempts a continuous low-speed maneuver, then retains the clear-lane reposition fallback if a bounded search fails.

## Fixed views and costs

| View | Draw calls | Triangles |
|---|---:|---:|
| Hotel lobby, first render | 454 | 2,167,751 |
| Fort Point, evening | 243 | 1,089,935 |
| Ragged Point deck | 99 | 250,750 |
| San Simeon area at 428,000 m | 325 | 1,116,636 |
| Canyon bend at 410,043 m | 231 | 989,090 |

Headless Chromium, software WebGL, 1200 × 760 for north and 1152 × 648 for art. Counts include auxiliary passes for the sampled frame. They are diagnostic, not a laptop frame-rate benchmark. The lobby and evening samples predate the final beacon point pass. The standalone file grew from 36,058,089 to 37,948,908 bytes. Main bundle gzip grew from about 25,432 to 26,081 kB. Production and offline packaging include the new map data.

Use `node art/light-view.mjs /tmp bluff raggedDrive simeon canyon canyon2 canyon3` for the ocean and road comparisons. No blue strips appeared in these fixed night views. The player's exact bend and client GPU were unavailable. Keep checking the actual drive.

| Previous finite ocean | New horizon |
|---|---|
| ![Ragged Point before](north/bluff-before.webp) | ![Ragged Point after](north/bluff.webp) |

![Night bend](north/canyon2.webp)
![Night near San Simeon](north/simeon.webp)

## Portability

The original PLATEAU Chūō district tile data3 supplied 928 building features, producing 944 exterior outlines. A neighboring input, data2, yielded 453 outlines from 446 features with the same conversion. Disconnected roofs can produce multiple polygons. The lab is a separate orbit view with inferred façades, without a road or traffic simulation. See DATA.md for provenance and ASSETS.md for the conversion command.

![Fort Point at sunset in the latest build](north/sunset.webp)
![At the bend in the latest build](north/night.webp)
![Chūō city data viewer](north/tokyo.webp)

The final shortcut test arrived from Marine Drive without a route reset. Sunset measured 244 calls and 1,142,403 triangles, and the gameplay night view measured 347 calls and 1,170,263 triangles. Both returned WebGL error code zero. The offline check reached the hotel lobby and opened the menu with all external network requests blocked.
