# Wanderlust

## Native foundation · 21 December 2026

[Anka World](docs/anka-world.md) is the shared Godot engine. Develop reusable systems upstream and pin tested revisions in each game. Malibu is the proving ground. Target AAA photorealism against reality in motion. Preserve Three.js as historical work and an independent playable edition. Its appearance and implementation are not acceptance criteria.

## Native direction · 20 December 2026

Godot is the foundation for new playable worlds. Aim for a place worth lingering in, with cinematic natural light and credible materials at walking and driving scales. Use real-world light, materials, motion and human playtests to judge quality. Three.js is historical reference only. Judge the whole journey in motion.
## A trip you can live in

**Product direction agreed 15 December 2026.** Start with a free, browser-native game. Prove it in Malibu. Keep the assets and world data portable so future destinations can share the same simulation.

The player opens a desktop browser, takes the wheel and decides where the day goes. Driving is the heart of the experience. Getting out should feel as rewarding as staying in the car. There is no required story, mission list, level grind or destination. A quiet hour watching the Pacific is a successful session.

### The coast is the main attraction

Begin a new trip at a place the player is staying. The first journey starts in a guest room on Dewey Street, stops for breakfast at Bubuey's and follows the coast to Fort Point. The Mariner Hotel remains an alternate start. A destination is an invitation. Keep detours, manual driving, clearing a pin and returning south available at every stage. Preserve a continuous road through both terminal approaches. Offer a shortcut to see a highlight without replacing the drive. Reuse this structure for future coasts and cities.

Build the Los Angeles to San Francisco coastal drive first. Protect the view, sound, traffic, road continuity and freedom to stop along the way. Use real highway alignments, junctions, local roads, landscape and visitor references. Make deviations visible in the project records. Connect towns directly wherever the data supports it. Let a player pull over without a quest, meet a local, discover a lookout, photograph the changing light and take a leisurely meal. Every small activity should carry its state back onto the road. Prioritize the quality of this trip before expanding to other regions.

### The scene to build toward

Morning fog hangs over Malibu. Walk from a waterfront hotel to your white Model Y, open the door, settle into the seat and choose music. Set a destination along the coast. Take the wheel or let the car cruise. Pull in at Moonbucks, plug in, hear the door chime, order coffee and carry it to the pier. Sit down. Let the traffic recede behind the surf. Return to the car, put the half-full cup in the holder, lower the window and continue north. When you come back tomorrow, the car, cup and trip should be where you left them.

The [morning coffee trip](lab/malibuTrip.mjs) now covers part of that scene. Drive from Moonbucks to Malibu Pier, walk to a bench and sip. A browser restart preserves the seat, parked Model Y, two remaining sips, wallet and onward pin. The continuous walk from a Malibu hotel, arbitrary prop placement and full physical contact on every vehicle remain open work.

### What to protect

- **Freedom.** Start with keyboard and mouse on everyday laptops. Support real-distance travel, optional fast travel, adjustable cruise and traffic down to zero. Make hunger, thirst, restrooms, tiredness, fuel and charging adjustable. Offer a relaxed drive, a balanced road trip and a more demanding simulation.
- **Presence.** Target photographic realism in motion and at arm’s length. Prioritize light, scale, surface wear, coherent weather, sound and physical contact. A convincing view must survive turning around, stepping outside and returning at night. Use original art and fictional businesses with recognizable visual identities.
- **Embodiment.** A complete driver, articulated hands, third-person walking, natural inertia, planted feet and believable collisions. Cars yield, pass and signal. Vehicles are collected in the world. People have places to go and contextual things to say.
- **Continuity.** Purchases, inventory, parking, lodging, rentals, battery and weather have lasting effects. CarOS handles navigation, driving controls and media through supported integrations. Preserve a playable offline core. Network features should fail gracefully.
- **Place.** Follow real geography and local character. Distinguish measured, inferred and fictional elements in the source notes. The simulated map and driver assistance are entertainment only.

## Malibu One

Concentrate effort within about 2 km of Pacific Coast Highway around Carbon Beach and Malibu Pier inside the existing survey area. Start with the shore, the walkable pier, the first roadside stop and the links between them. Keep the longer California route working while refining this stretch.

| Checkpoint | Evidence to collect |
| --- | --- |
| Road to pier | From the default start, navigate, park, exit and reach the railing without a collision trap. Check against survey data and place references. |
| Life on foot | Pick up a drink, pay, carry it, sit at a bench, take a sip, stand up and keep it. Test both sides of the pier and resuming a save. |
| Driver’s seat | Turn through 360°, steer, take a sip, look back through an open window. Check seat, wrists, hands and glass contact. |
| Weather and sound | Repeat at midday, sunset, night and in rain. Compare exterior and cabin audio with the window open and closed. |
| Performance | Record resolution, device, load size, frame times and stalls. Target 30 fps on an integrated-GPU laptop at 720p and 60 on stronger hardware at 1080p. Software-rendered screenshots alone do not prove either target. |

Before expanding, walk and drive the scene in both directions. Resolve visible gaps, repeated close-up props, camera clipping, traffic overlap and lost state. Preserve matched screenshots and test results. Ask whether an improvement is noticeable at normal speed and whether it still holds up on foot.

## How we build

The [engine decision](ARCHITECTURE.md) explains why we use Three.js, when to re-evaluate Godot or Unreal and how to separate the game from its renderer.

1. **A · Free first, active now.** Retain Three.js and WebGL 2, local data and the standalone edition. Evaluate WebGPU selectively with a working fallback. Use licensed free assets first. No purchases or paid infrastructure are approved by this plan.
2. **B · Selective upgrades.** Replace an asset only after showing the current shortfall, comparing at the same pose and light, checking browser redistribution rights, measuring impact and agreeing a budget. First candidates are the car, hands and motion. Keep physics and interactions independent of the art.
3. **C · Optional engine experiment.** If the benchmark shows a rendering limit, trial the same scene in Unreal. Compare client frame rate, input latency, bandwidth, hosting costs, asset terms and implementation effort. Expect engine-specific rendering, UI and physics work. Keep native and streamed delivery as options.

Keep source assets or reproducible fetch instructions, creator, license, units, transforms, checksums and derived files together. Use interchange formats such as glTF, standard textures and JSON. Maintain the [asset register](ASSETS.md), [source notices](DATA.md) and [build guide](README.md). Review this document when changing direction. Record the reason and any tradeoff.

## One simulation, many destinations

After Malibu proves the experience, extend along the California coast toward San Francisco. Future destinations include Tokyo, Seoul and Australia’s Gold Coast. Each location should be recognizable by the streets, landscape, people, food, weather and sound.

Keep metres and seconds in the simulation. Put coordinates, time zone, handedness, traffic rules, signs, display units, currency, language, local vehicles, buildings, plants and business catalogs in destination data. Support left- and right-hand traffic and independently specify steering side for each car. Keep original geographic data and licensing boundaries intact. Test the same trip actions in a second region before assuming every California rule transfers.


### California Morning as the repeatable opening benchmark

Test the journey from waking up to the first long coastal view. A player can linger over a real menu, recognize a regular, read or listen to the story of a place, and return to the road. A second player can sit back and let G handle the same route. Preserve both choices as the world grows. Every district should reuse the same furniture contacts, schedules, saved memories, service, audio and guide systems. Track differences from real places and captured human motion in the Realism Lab.
