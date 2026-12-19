# Malibu One · offline music controls

Music starts off at 72% each launch. **Y** selects Sunset Keys, then Night Drive, then Off. Each new selection clears a manual pause. **U** pauses or resumes the selected track. **[** and **]** change music volume by four percentage points per press, including at the endpoints of 0% and 100%. Only Y selects music. **M** mutes all audio. **N** still changes traffic. Cruise speed retains minus and equals.

The controls work in the car, on foot and on the pause screen. Esc suspends playback until the game resumes. A separate U pause survives Esc. The trip display shows the title, level, manual pause and global mute in text, with a three-second shortcut reminder separate from driving prompts. Pause help lists the shortcuts. The dashboard footer leaves the route, rear camera, distance and gear readouts in place.

## Integration

[Game](../godot/malibu/game.gd) handles key presses through its existing input path. It keeps track, level, pause and mute in session memory through boarding, presets and trip loads. The v1 snapshot is unchanged. At assembly [Main](../godot/malibu/main.gd) attaches the separately supplied `music.gd` node and calls `sync(track, volume, paused, muted)` every gameplay frame, including while paused. IDs 0, 1 and 2 follow the order above starting with Off. Volume is normalized from 0 to 1. Pause combines Esc and U. M also drives the Pacific mixer. The dashboard receives a zero-time update while paused so that controls can redraw without advancing the world.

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

The [controls test](../godot/tests/music_controls.gd) needs only the existing game test fixture. The [visual trial](../godot/tests/music_controls_views.gd) requires the full project. This controls checkpoint needs the separate audio implementation before launch. Actual playback, the assembled regression run and packaging remain with integration.

## Integration checkpoint

The coordinator reran the music and mirror input tests against 9e52bd1 data and added music_controls to the native runner. The controls-only checkpoint omits the music preload, add_child and sync lines from 6433503 until music.gd is present. No stand-in ships. The [full playback check](../godot/tests/music_playback.gd) is syntax-checked only. Run on the generated project with --headless --audio-driver Dummy --script and -- --capture-trial. It routes the Pacific players to a muted test bus and measures both output channels after key events. Verify it against the real music node before accepting playback.
