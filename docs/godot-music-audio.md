# Malibu One original music · 20 December 2026

## Integration

Run `node godot/music.mjs <project>/data` with Node 24.18. The two generated files are `data/music1.bin` and `data/music2.bin`. The existing native export filter covers both. Stage [music.gd](../godot/malibu/music.gd) at the project root. Add its Node once and call `sync(track, volume, paused, muted)` each frame, including while paused.

- Pass 0 until explicit selection, 1 for Sunset Keys or 2 for Night Drive. Zero stops both players, including a fading track. Reselecting after stop starts at the beginning.
- Volume is linear from 0 to 1 with default 0.72. [media.js](../src/media.js#L82) scales by 1.85 and [sound.js](../src/sound.js#L176) supplies the 0.43 master level. Both factors apply only to these players. Mute keeps the clock running. Pause freezes the stream and the fade.
- Switching starts the new track with the original 40 ms pickup. The old track decays with a 40 ms time constant and stops at 440 ms. Volume changes use the original 80 ms time constant. Off, mute and zero volume take effect through Godot's mixer ramp. The runtime has no bus, profile or network operations.

## Source and cost

The [bake](../godot/music.mjs) runs the game's own [music function](../src/sound.js#L413) in Node on a fixed 85 ms scheduler clock. It records only the Web Audio operations used by these originals. The adapter renders sine and triangle tones, the kick frequency sweep, attack and decay envelopes, 2100/7600 Hz high-pass noise, equal-power stereo and the 0.21 delay send for keys 55 and higher. No new recordings, third-party code, dependencies or licence terms. Keep the source extraction boundaries and graph recorder in sync with future Web Audio edits.

As in [Pacific sound](../godot/malibu/pacific_sound.gd#L45), native AudioStreamWAV players do the looping. Loading both tracks when the node enters the tree avoids synchronous file reads on driving inputs. A preliminary on-demand read took 123 ms. The [two recorded runs](../records/runs/engines/music-audio/check.log) loaded both clips in 13.621 and 45.750 ms. First selections took 0.025–1.012 ms. The first cold editor launch exceeded the 90-second check timeout on the release volume. The recorded runs used a signature-verified temporary copy and then the original editor on that volume. These are individual M2 observations. Cold storage and package costs may differ.

| Original | BPM | Events per 16 bars | Echo | Loop frames | File bytes | Dummy RMS left / right |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Sunset Keys | 82 | 368 | 510 ms | 2,065,171 | 9,293,280 | 0.044491 / 0.045214 |
| Night Drive | 118 | 384 | 303 ms | 1,435,119 | 6,458,048 | 0.045652 / 0.046749 |

Each MUS1 header stores rate and loop start as little-endian uint32 fields. Together the clips retain 15,751,304 bytes of signed 16-bit stereo PCM at 44.1 kHz, excluding engine overhead and temporary copies. Two opening bars play once, then the 16-bar rotation loops with prior chord and echo tails overlaid across the wrap. Mixing proceeds on the audio clock. Gain transitions advance on game frames.

## Verification and limits

From the checkout, use a disposable test project and the signed Godot 4.7.2 editor.

```sh
stage=$(mktemp -d)
printf '[application]\nconfig/name="Music test %s"\n' "$$" > "$stage/project.godot"
mkdir "$stage/tests"
cp godot/malibu/music.gd "$stage/"
cp godot/tests/music_audio.gd "$stage/tests/"
node godot/music.mjs "$stage/data"
node godot/tests/music_audio.mjs "$stage/data"
"$GODOT" --headless --audio-driver Dummy --path "$stage" --script res://tests/music_audio.gd
```

Two bakes matched byte for byte. The [Node check](../godot/tests/music_audio.mjs) found all 160 percussion starts at the expected samples. Across each phrase, every 251st left-minus-right sample matched a separate calculation from the JS events within one PCM unit. The last 1,024 frames matched the frames preceding loop entry exactly. The [isolated Dummy test](../godot/tests/music_audio.gd) temporarily taps its test mixer with AudioEffectCapture. It measured both channels, stereo separation and the first three percussion transients per track within two samples of the eighth-note grid. It also exercised silent startup, repeated sync, pause and resume, muted playback, volume, seek through loop wrap, switching and rapid stop.

The browser uses fresh random noise and continues the melody pan sine indefinitely. Native playback seeds the noise and repeats the first 128 pan positions. Triangle harmonics, fractional delays, kick scheduling jitter and gain ramps can differ from a browser implementation. The checks compare against JS scheduling and mathematical waveforms. Browser output, listening quality, the assembled cabin mix, hardware playback and package performance remain unverified.
