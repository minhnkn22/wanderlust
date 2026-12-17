# Coffeehouse acoustics

The neighborhood rooms share [one Web Audio layer](../src/coffeeSound.js) and the existing game's master volume, early reflections, mute and capture bus. The layer is independent of place IDs and Three.js meshes. All source material is original synthesis. No speech samples, music, external assets or network calls are involved.

## Placement

In the [sound mix](../src/sound.js), supply `coffee` between zero and one for an open shop. At zero, there is no coffeehouse bed. At the threshold, use 0.5. Inside, increase toward one as street sound falls behind. If available, set `coffeePan` from −1 to +1 by projecting the direction to the machine on the horizontal right axis of the camera. An omitted pan centers the machine. Use the same entrance, opening hours and enclosure as gameplay. The mix ignores the room while driving.

The arrival chime reuses the gameplay cue. When the game already announces room entry, the sound mix skips its own chime. For entries with no room flag, the mix waits until the listener backs away below 0.36 before rearming. The two coffeehouse sound systems are mutually exclusive here. Existing venues continue to use their original ambient effects.

## Sound and cost

Eight overlapping synthetic voices excite resonances resembling vowels, with independent syllable timing, pitch and stereo placement. A cup and saucer, burr grinder and steam wand follow the audio clock with varied intervals and playback pitch. The grinder and steam sounds are ambient activity, independent of individual orders. The mechanical sounds use one stereo panner. Conversation remains spread across the room.

The first audible approach builds four short 12 kHz buffers, one voice or effect per update over 11 ticks. The buffers take 1,047,840 bytes of PCM data. One gain, one panner, one conversation loop and at most one scheduled machine or ceramic source are needed in steady state. Leaving or muting fades the bus and stops the loop. Re-entry reuses the same buffers. The game clock does not rely on the completion of synthesis.

## Checks

The following Node probe checks gating, the threshold latch, pan reversal, mute, cache reuse and the sample bounds without requiring a browser. Also run `node lab/californiaMorning.mjs` for the earlier café flow.

Run `node lab/coffeeSound.mjs`. The probe is also included in `npm run lab:blocks`.


The synthetic buffer probe does not establish real device loudness, speaker balance or frame performance. For listening checks, compare a quiet street and a coastal location with passing traffic, pause and resume while seated, and leave the shop during a machine sound.
