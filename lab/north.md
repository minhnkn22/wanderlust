# Northbound · 15 December 2026

[Start in the lobby](/?hotel) · [Take the wheel](/?north) · [Approach Fort Point](/?gate) · [Inspect the Tokyo tile](/?lab=tokyo)

![The view through the lobby doors](north/lobby.webp)
![The roadbook with Ragged Point selected](north/roadbook.webp)
![Fort Point in the evening after the accelerated route test](north/gate.webp)

## What the route test covers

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
