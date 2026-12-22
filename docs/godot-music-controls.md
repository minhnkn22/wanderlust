# Malibu One · offline music controls

Music starts off at 72% each launch. **Y** selects Sunset Keys, then Night Drive, then Off. Each new selection clears a manual pause. **U** pauses or resumes the selected track. **[** and **]** change music volume by four percentage points per press, including at the endpoints of 0% and 100%. Only Y selects music. **M** mutes all audio. **N** still changes traffic. Cruise speed retains minus and equals.

The controls work in the car, on foot and on the pause screen. Esc suspends playback until the game resumes. A separate U pause survives Esc. The trip display shows the title, level, manual pause and global mute in text, with a three-second shortcut reminder separate from driving prompts. Pause help lists the shortcuts. The dashboard footer leaves the route, rear camera, distance and gear readouts in place.

## Integration

[Game](../godot/malibu/game.gd) handles key presses through its existing input path. It keeps track, level, pause and mute in session memory through boarding, presets and trip loads. The v1 snapshot is unchanged. [Main](../godot/malibu/main.gd) attaches the separately supplied `music.gd` node and calls `sync(track, volume, paused, muted)` every gameplay frame, including while paused. IDs 0, 1 and 2 follow the order above starting with Off. Volume is normalized from 0 to 1. Pause combines Esc and U. M also drives the Pacific mixer. The dashboard receives a zero-time update while paused so that controls can redraw without advancing the world.

The titles and starting volume follow [browser media](../src/media.js). [Browser N](../src/console.js) is occupied by traffic here. The native solution reuses the [HUD](../godot/malibu/hud.gd), fallback font and [dashboard](../godot/malibu/dashboard.gd) drawing and redraw cache. The play and pause marks and level bar use Godot primitives. The four scripts grew by 2,395 bytes combined. No new assets, dependencies, network sources, file imports or persistent preferences.

## Focused verification · 20 December 2026

[Headless results](../records/runs/engines/music-controls/head.log) cover viewport key presses, echo and release, the physical-key fallback, bounds, Off, mute, pause combinations, navigation, wipers, reverse prompts, exit and re-entry at both stops, and snapshot equality. The mirror regression also passed. Tests disable autosave and open the input gate only for synchronous simulated events.

[Metal results](../records/runs/engines/music-controls/metal.log) used Godot 4.7.2 Forward+ on an Apple M2 with a disposable clone of the 9e52bd1 comparison project, isolated user directory, Dummy audio and a scratch-only node logging changes to the sync arguments. The test cycled all three N settings and checked Pacific mute. Six fixed 1280 × 720 views were recorded. The counters describe individual frames and do not measure frame time.

- Moonbucks at 11:00 had 3,025 whole-frame calls both [off](../records/runs/engines/music-controls/shop-off-panel.png) and [playing](../records/runs/engines/music-controls/shop-sunset-panel.png). The upper 768 × 409 pixels matched exactly. [Esc and volume down](../records/runs/engines/music-controls/shop-pause.jpg) sent pause and 68% together.
- Malibu Pier at 22:00 in rain had 1,886 calls in each sampled frame. The [rear view](../records/runs/engines/music-controls/pier-reverse-panel.png) retained the guides with Night Drive paused. [Resuming under M](../records/runs/engines/music-controls/pier-muted.jpg) retained the reverse prompt and mute indicator.

For a rerun, use a disposable generated project with a unique custom user directory and the assembled music node. From the checkout with GODOT and PROJECT set, supply an empty output directory in VIEWS.

```sh
"$GODOT" --headless --audio-driver Dummy --path "$PROJECT" --script "$PWD/godot/tests/music_controls.gd" -- --capture-trial
"$GODOT" --rendering-driver metal --audio-driver Dummy --path "$PROJECT" --script "$PWD/godot/tests/music_controls_views.gd" -- --capture-trial "$VIEWS"
```

The [controls test](../godot/tests/music_controls.gd) needs only the existing game test fixture. The [visual trial](../godot/tests/music_controls_views.gd) requires the full project. The original controls trial used a recording stand-in. The following checks used the real music player.

## Integration checkpoint

The native runner includes both the controls and the [audio checks](godot-music-audio.md). The full scene uses the real music node. Run [music_playback.gd](../godot/tests/music_playback.gd) with the headless command above in place of music_controls.gd. The test silences only the environmental players in the test mixer to avoid false positives. It measures stereo output after actual viewport key events without using the system speakers or a player profile. The assembled rehearsal passed at both tracks, with silence for startup, manual pause, game pause, mute and Off.

## Mac comparison at 6f45de0

Opus cleared the runtime including separate 44.1 and 48 kHz runs, entry and exit, rapid switching and v1 save restoration. The [native suite](../records/runs/engines/cabin-music/checks.log) passed. The [signed archive](../records/runs/engines/cabin-music/SHA256.txt) grew from 231,752,325 to 245,625,318 bytes. Both tracks load locally. No browser build, network station, personal file or video integration was added.

The [scene test](../records/runs/engines/cabin-music/playback.log) and [exported pack test](../records/runs/engines/cabin-music/pack-test.log) reported stereo output for both tracks and exact silence when stopped, paused or muted. For the latter use the 4.7.2 editor with --headless --audio-driver Dummy --main-pack pointing to the extracted app's .pck and the music_playback.gd command above. Passing the test script directly to the release executable did not produce results and that process was stopped. The [six Metal views](../records/runs/engines/cabin-music/metrics.json) retained the [map](../records/runs/engines/cabin-music/shop-sunset-panel.png) and [rear view](../records/runs/engines/cabin-music/pier-reverse-panel.png). The packaged launch produced black frames at the boardwalk, bench and rain views on the first run. A fresh launch of the identical signed binary produced all 15 nonblank frames used for Compare.html. Cause unknown.

Run [music_mix.gd](../godot/tests/music_mix.gd) with the Metal command above and an empty output directory. It captures 10 seconds of the complete stereo mix at each stop and times 240 post-draw intervals per state after 45 warm-up frames. The [first recording](../records/runs/engines/cabin-music/mix.log) included five Metal fence timeouts. The [internal-disk repeat](../records/runs/engines/cabin-music/mix-repeat.log) measured p95 of 17.82 ms with Sunset Keys at the shop and 14.89 ms with Night Drive at the wet pier. Maximum intervals reached 256 ms during playback and 401 ms with music off. The results do not establish a causal effect or smooth performance. Samples are from the Dummy mixer with short fades for preview. No hardware listening comparison was performed.

The repeat recorded both files and all six timing windows but did not exit promptly after recording. It was terminated during teardown. Treat the figures as observations only. The first run exited normally with the Metal errors above. Both signed app capture runs exited normally.
