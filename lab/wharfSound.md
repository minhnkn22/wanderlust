# Listening from a pier

## Placement and behavior

Supply `mix.wharf` from the walkable pier footprint. Use zero on land outside the approach, a continuous blend toward the waterline and one over open water. Set `mix.wood` on timber. The same contact selects the plank footstep and suppresses sand, gravel and splashing from terrain below the deck. Keep the usual `mix.surf` from [surfMix](../src/swell.js) and the camera-relative `mix.seaPan` ranging from −1 to 1. The [mixer](../src/sound.js) leaves older decks without this field on their existing sound path.

The [pier layer](../src/wharfSound.js) centers the low breaker as water surrounds the listener. The brighter foam shifts toward land and the passing traffic level falls. A rising crest cues water drawing off the piles, spray draining toward the beach and occasional movement of timber. The existing Web Audio piling and gull effects use the same crest with their own longer cooldowns. Seating keeps the water audible. A room or car disengages the pier layer.

The wave group, shore distance and delay come from the existing simulation. Rain controls extra intensity as a proxy for wind, as it does in the shared wave model. The timbres, gain, direction and delay between individual effects are estimates. The simulation omits astronomical tide, measured pier acoustics and individual gull positions. The low sound is a stereo cue for water beneath the listener.

## Reuse and cost

* [Wanderlust acoustics](../src/acoustics.js) already supplies the filtered noise sweep, stereo placement, gull calls and transient scheduling. The existing master handles pause, mute and capture. This choice keeps the static edition offline and adds zero recordings, buffers or always-running nodes. Each eligible wave adds two or three short sweeps, four temporary Web Audio nodes each, ending within 2.61 seconds. A 3.4 second cooldown limits overlap. Raw source grew 2,526 bytes, or 1,158 bytes compressed using separate `gzip -nc` runs on each module. These are source costs before bundling.
* Three.js [PositionalAudio](https://threejs.org/docs/#PositionalAudio) is available with the installed [MIT license](https://github.com/mrdoob/three.js/blob/dev/LICENSE). Its source measures 6,126 bytes locally. A listener and point source would suit a specific bird or boat. The water is a broad front, and the existing engine already calculates camera direction.
* [Howler 2.2.4](https://registry.npmjs.org/howler/-/howler-2.2.4.tgz) supports local spatial playback. Its minified full distribution measures 36,173 bytes and [MIT](https://github.com/goldfire/howler.js/blob/master/LICENSE.md) requires keeping the notice. A second playback system would still need wave timing and integration with the master.
* [Luke.RUSTLTD’s wind sounds](https://opengameart.org/content/wind1) are [CC0](https://creativecommons.org/publicdomain/zero/1.0/), suitable for offline browser redistribution. The first minute-long WAV measures 5,291,948 bytes. The catalog describes synthesized wind. It could add an exposed gust, but offers no isolated wave or piling hits. No external code or sounds were imported.

## Verification

Run `node lab/wharfSound.mjs` for two minutes of simulated listening per fixture. It checks an offshore wooden deck and another location near the beach, opposing camera bearings, rain, mute, indoor and vehicle exclusion, legacy deck fallback, varying update rates and repeated crest crossings. Run `node lab/coffeeSound.mjs` and `node lab/californiaMorning.mjs` for neighboring systems. These probes test scheduling and parameters. Listening on actual speakers and headphones remains a manual check.
