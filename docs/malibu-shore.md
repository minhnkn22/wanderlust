# Malibu shore study · 19 December 2026

Carbon Beach already had a sloping bed, moving waves and a dark sand band. From Malibu Pier the foam looked like a continuous white border. The terrain sampled the swell at a constant −1.4 m everywhere, even as the visible water crossed several metres of beach. [The earlier flat-shelf finding](../lab/region.md#step-six-ground-probe-and-sand-variation) concerned Topanga. This study only covers the mapped Malibu shore.

## Fixed views in the game

Open each pair at full size. On the two daytime Carbon frames, watch the sand exposed below the rocks. At sunset look for the warm reflection running through the broken edge toward the pier. The white strip at the foot of the deck views is the near rail.

| View | Before · 3068384 | After | Calls before → after | Triangles before → after |
| --- | --- | --- | ---: | ---: |
| Carbon Beach, 11 am, 2 s | [Before](../records/runs/malibu-shore/before/carbon.webp) | [After](../records/runs/malibu-shore/after/carbon.webp) | 296 → 296 | 1,515,574 → 1,515,574 |
| Same eye, 4.6 s | [Before](../records/runs/malibu-shore/before/return.webp) | [After](../records/runs/malibu-shore/after/return.webp) | 254 → 254 | 1,515,070 → 1,515,070 |
| Carbon Beach, 5:30 pm, Light | [Before](../records/runs/malibu-shore/before/light.webp) | [After](../records/runs/malibu-shore/after/light.webp) | 228 → 228 | 905,399 → 905,399 |
| Pier rail, 5:30 pm | [Before](../records/runs/malibu-shore/before/pier.webp) | [After](../records/runs/malibu-shore/after/pier.webp) | 349 → 306 | 1,551,942 → 1,405,672 |
| Pier rail, 11 am, Light | [Before](../records/runs/malibu-shore/before/deck.webp) | [After](../records/runs/malibu-shore/after/deck.webp) | 252 → 252 | 919,632 → 919,632 |

[Before readings](../records/runs/malibu-shore/before/views.json) and [after readings](../records/runs/malibu-shore/after/views.json) use the same eyes, targets, clock, clear weather and modes. The lab starts in walking mode, moves to fixed viewpoints, hides the player and car, and renders the full game with grading at 800 × 450 and 54° vertical field of view. Counts cover presentation passes. Background streaming varied at the sunset pier, especially the distant buildings. The lower count there cannot be attributed to a shader saving.

## What changed

- The terrain reads the existing signed tide texture in world XZ metres. At each sand fragment it compares the interpolated terrain height with the same wave profile, time, wind, coastal drop and surge ceiling as the sea. A second sample 1.15 seconds earlier leaves a temporary sheen above retreating water. The neutral water datum at both sites is −2.4 m.
- Both materials use the same small GLSL function for the overlap. It moves the existing damp sand pattern with the wash, breaks the foam into patches and tints the thin film toward the sky. Farther out, existing spindrift, depth and wave phase open gaps in the returning foam. The beach normals break up the sun reflection. Timing, gloss and colour are artistic choices. The film has no stored history or physical tide simulation.
- The original road-safe displacement, beach triangles, player contact, collision, footprints and Light water settings remain in place. The sand uses the actual tile height. Offshore the existing water shader samples the four-metre triangular bed. The sea interpolates displaced vertices, so small differences from the analytic wave and faceted corners remain possible.

Three.js 0.187.0 already supplies the shaders and texture sampling. Its bundled Water2 uses a reflector and refractor. Neither pass supplies this game's beach contact data. Following the [reuse review](../lab/reuseReview.md), this change keeps the existing [Pacific water](../lab/oceanReview.md), [sand scans and original foam](../DATA.md#pacific-surf) and beach access registry. No new assets, packages, conversions, requests, geometry or render passes. The three changed runtime sources together grew by 2,912 bytes, or 940 bytes gzipped in breakers, environment, tide order. This is a source comparison before bundling.

The terrain adds one sampler for the already resident tide map. A trial binding spindrift on land reached 17 samplers and was discarded. The retained terrain programs peaked at 16, leaving no spare unit on devices with that limit. The edge adds one filtered read on each side in a narrow band. Wet sand evaluates two waves instead of one. The Light captures used fineWater = 0. No laptop frame rate, night, storm, production bundle or offline run was measured here.

## Verification

Run with Node 24 and Playwright Chromium. The first command captures to dist/malibu-shore by default. The second checks retained evidence without loading the game.

```sh
dev-server run --name wander-shore -- "$(command -v node)" lab/malibuShore.mjs
REVIEW=records/runs/malibu-shore/after node lab/malibuShore.mjs --check
node shoreline.test.mjs
node lab/ocean.test.mjs
```

- The [lab](../lab/malibuShore.mjs) samples 21 points at 0.2 m signed-distance intervals per view. The greatest difference between the streamed contact surface and bedAt was below 0.001 mm at Carbon and 3.58 mm beside the pier. The first submerged Carbon sample moved from −2.0 to −1.0 m over 2.6 seconds. That measures the CPU crossing, with the camera and wave clock fixed independently of the image test.
- All five frames rendered without WebGL errors on macOS arm64. An initial test assumed the dry patch's mean green would drift by less than four levels. It moved by 6.1, so the test stopped after writing the five frames. The after readings were transcribed from the capture output. Replaying the actual frames with the revised test gave mean absolute RGB changes of 33.18 at the wash and 6.13 on dry sand in equal 64 × 48 patches. The check requires three times the background variation and at least 15 levels of movement. Capture and replay were verified separately.
- Road clearance passed 648,000 cases with the highest sample at −0.209 m. Foot clearance, terrain triangles, tile continuity, compaction, slope response and 27 water profiles passed.
- The separate [walking test](../lab/beach.test.mjs) failed identically with these changes and with Vite serving all three original modules from 3068384. Both runs had zero maximum foot drop, successful boarding and exit, a final signed surf distance of +2.386 m against the expected maximum +0.141 m, and a gate offset of −9.662 m against the expected greater than −5 m. The test suppresses presentation. Investigate walking distance and the gate separately before revising those expectations.

## Integrated beach test

The older beach walk assumed the surf was a hard stop and pressed the accelerator two seconds into a door animation that takes at least 2.48 seconds. The test now measures the first crossing, requires further movement into the shallows and waits for each door transfer to complete within six seconds. The gate assertion, travel durations and foot clearance checks are unchanged. On the assembled branch the first crossing was +0.020 m, the walk ended at +2.386 m with no foot drop, and the car crossed the opening to −0.468 m. The on-foot exit reached −15.149 m. No walk or drive mechanics were changed for this check.

The combined 3abb9b6 game passed a fresh five-view capture and comparison, the five-launch Malibu restart, full npm test and production build. Both default drivers accelerated on the private live site and the network-disabled standalone file ran on Apple M2. Storm surge and night views remain unverified.
