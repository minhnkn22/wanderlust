# Companion · 15 December 2026

[Walk to the car](/?hotel) · [Visit Bush Street](/?district=sf&stop=golden-gate) · [YouTube](/?app=youtube)

## Reproducible checks

- Run `node lab/companion.mjs` to check both travel directions, bypassing a parked car, rest and the background clock. Run `node sunlight.test.mjs` to check shadow grid snapping, forward extent, and gull body continuity through takeoff and landing in both coordinate frames.
- With Chromium installed, run `STAY=1 npm run lab:north`. This starts in the Santa Monica lobby, cancels and re-engages G, walks to the driver’s door and starts driving. The visibility test signals a hidden document to the simulation and checks that time advances while driving and stays still on the pause screen. It cannot simulate every OS suspension policy. The next phase starts at the SF gateway with low energy. Autopilot drives to Bush Street, exits, reaches reception and sleeps, then G returns to the car. Run `SPINE=1 npm run lab:north` separately for the accelerated highway controller test described in [Northbound](north.md).
- `LOGIC_ONLY=1 npm test` runs the regression suite. YouTube is mocked. The test verifies the same iframe on restore, the edge control with hidden HUD, docking, dragging and resizing, and that CarOS sends no pause command. Network playback, account sign-in, autoplay and background audio permissions depend on the provider and browser.

## Fixed views

Run `STREETS=1 REVIEW=/tmp npm run lab:north`. These 1200 × 760 Chromium captures use the same poses and time of day. The starting comparison includes the new hotel lot, road layer separation, updated HUD and map data, before the frontage, planting and shadow improvements. The counts are WebGL draw calls and triangles reported by the renderer across the captured frame. These are workload measurements, not hardware frame rates.

| View | Starting calls / triangles | Updated calls / triangles |
| --- | ---: | ---: |
| Highway station 45 m | 304 / 1,149,148 | 317 / 1,567,632 |
| Highway station 180 m | 253 / 1,083,691 | 263 / 1,409,665 |
| Bush Street façade | 277 / 1,036,808 | 280 / 1,295,436 |

![Avenue before](companion/avenue-before.png)
![Avenue after](companion/avenue-after.png)
![Merge before](companion/merge-before.png)
![Merge with added streetscape and the previous 39 m shadow half-width](companion/merge-short.png)
![Merge with forward shadows](companion/merge-after.png)
![Shared hotel façade](companion/exterior-before.png)
![Twin bay façade](companion/exterior-after.png)

The single sun shadow pass moves 32 m toward the view direction on level ground. Its half-width is 64 m in light space. The outer 20 m gradually soften. A 2560-pixel map retains about 5 cm per texel on devices supporting that size. Near the edge, the effective range depends on the sun angle and viewpoint. The previous half-width was 39 m on a 1536-pixel map. The larger map increases depth memory and caster workload. Explicit Cinematic retains full game scale. Adaptive remains the default. Review on a laptop before drawing performance conclusions.

The new gull anchors belong to fixed highway stations. Individual slots fade between 111 and 149 m, then wrap at 150 m. District birds use the local Z axis. Motion is procedural. A player, terrain or a building can still obscure a bird. The test follows the instance transform and cannot catch every visual occlusion.

## Delivery checks

Run `node lab/videoTab.mjs` for the popup search URL and drag-to-play fixture. Run `node lab/companionReview.mjs` after a production build to generate the interactive comparison in dist. All images are captures of this application.

The standalone file measured 40,460,946 bytes compared with 37,948,908 bytes in Northbound. The build embeds all 60 map sectors. The accelerated highway run advanced 558,943 controller steps with 38 automatic service stops and finished within 520 m of the terminal before the separate district approach checks. The SF test arrived with about 3% energy and left reception with about 100%. Manual pause froze the hidden simulation test clock. External streaming and authentication were not exercised.
