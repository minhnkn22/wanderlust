# Where the surf comes from at Malibu Pier

At the [saved morning coffee bench](../records/runs/malibu/continuity.log), the tide map places the player 10.69 m seaward of the waterline. In `06385e2`, the bright foam and the lower wash both sounded from the ocean side. The game marked the deck for occasional timber effects, but [the waterfront lookup](../src/waterfronts.js) only supplied piling exposure for Pismo and Santa Cruz. Malibu therefore missed the existing crest-driven pier mix. On the road, the game used the road normal even where the coast curved away from it.

## What changed

[The sound adapter](../src/surfSound.js) reads the same [signed tide field](../src/tide.js) used by the beach. It samples two 4 m cells on each side of the player along X and Z and projects the seaward gradient onto the camera's horizontal right axis. As survey coverage falls from 1 to 0.65 or the sampled difference falls from 12 to 2 m, it blends back to the original road bearing. That covers clipped distances far offshore. The old distance and [swell timing](../src/swell.js) remain independent of the camera.

Only an on-foot player on the existing walkable pier gets deck exposure from this field. It rises smoothly from zero 16 m inland to one 16 m offshore. The dry approach skips random piling thumps. Farther along, [the existing wharf mix](../src/wharfSound.js) moves the wash under the listener, pans foam back toward the beach, reduces passing traffic and schedules water against the piles on a crest. A seated player keeps the same position for audio. Dedicated waterfront volumes and the cliff and bay mixes retain priority. Town decks keep their own effects.

## Parameter measurements

The [Node probe](../lab/spatialSound.mjs) uses the game's tide sampler and tracks target values on the actual mixer graph with a stub audio context. Negative pan is left and positive is right. The bench fixture uses the recorded foot position, yaw 4.58596 radians, 20 seconds of simulation time and dry weather. The earlier inputs are replayed through the unchanged mixer.

| Measurement | Before | Now |
| --- | ---: | ---: |
| Bench exposure | 0 | 0.927 |
| Bench wash pan | +0.415 | +0.072 |
| Bench foam pan | +0.608 | −0.438 |
| Surfrider Beach, station 17,965 m, facing perpendicular to the road toward water, seaward pan before layer scaling | 0 | +0.352 |

At Surfrider the sampled direction differs from the road normal by about 21°. Turning through 180° reverses the signs without changing gain. At the same road position with the driver's window closed, the mixer retains 18% of open-window wash gain and 2.7% of foam gain. On foot the window position has no effect. Full rain multiplies the breaker gain by 1.52. The master target stays at 0.43 while playing and zero during mute or pause.

## Reuse and limits

The [existing audio review](../lab/wharfSound.md) covers Web Audio, Three.js point sources, Howler and free sound assets. This gap was in the listener inputs. The game already has the noise, stereo panners, gain ramps, crest scheduler and capture bus. It adds no dependency, recording, persistent audio node, buffer, network request or save field. The survey path takes five scalar samples per update, including the centre. Runtime source grew by 1,145 bytes, or 609 bytes with each file gzipped separately using Node 24 against `06385e2`.

The smoothing distances and exposure curve are listening estimates. The game still uses the player position during sitting and third-person views. It has horizontal stereo cues only, with no head tracking, building occlusion or measured pier acoustics. The tests measure parameter targets. The [integrated run](../records/runs/malibu/coast-release.log) verified channel balance and the offline master. Perceived loudness and audio-specific frame cost remain unmeasured.

## Verification

With Node 24 and the project dependencies installed, run `node lab/wharfSound.mjs` to include the spatial probe, or run `node lab/spatialSound.mjs` alone. The probe checks 5° turns, a moved and rotated shore, clipped and absent coverage, five window positions, rain, the two existing waterfronts, gesture unlock, mute and pause. Both passed locally along with `node lab/coffeeSound.mjs`, `node lab/midwaySound.mjs`, `node lab/cliffLife.mjs`, `node lab/bayLife.mjs` and `node lab/californiaMorning.mjs`.

### Browser listening procedure

1. Use a disposable profile and stereo headphones at a comfortable level. Start the game, click to unlock sound and leave music off. Use **T** to fast travel to Malibu Pier. Stop and select **Tab → Driver**.
2. Turn slowly through a full circle with the mouse. Hold each side for a wave cycle. Compare **J** closed and open, then repeat under **Drive → Rain**. The bright wash should be much quieter behind glass. Return to clear weather.
3. Press **F** at a standstill. Walk from the entrance past the first benches to the second row around 46 m along the pier. Press **E** to sit. Face along the shoreline, then turn around. Listen for the brighter foam on the beach side and lower wash closer to centre. Try the opposite bench and the outer deck. Check that turning alone cannot trigger a burst of impacts.
4. Toggle **M** twice, pause and resume with **P**, then walk back to the car. Confirm the window affects the cabin again. Repeat a turn at Surfrider Beach and on Pismo Beach Pier. Check the standalone game offline with the same controls.

### Integrated channel check

Run `SOUND=1 dev-server run --name wanderlust-foam -- npm run lab:malibu-trip` after the performance lab releases the browser. The optional probe connects a channel splitter and two analysers to the existing foam panner in the disposable browser only. It compares left and right RMS after the sound has settled on each side of the pier. This checks the actual Web Audio signal upstream of master volume, not perceived loudness. The original purchase, navigation, manual save, automatic resume and return drive assertions still run.
