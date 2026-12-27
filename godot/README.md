# Malibu One in native Godot

The native Mac game on the 2,900 m corridor from route metre 15,100 to 18,000. The [shared engine](../docs/atum-world.md) is pinned for offline use. The native game has its own profile and does not read or overwrite browser saves. The Godot project is generated outside the checkout. Opening the template directory directly skips the required data export.

## Play

**Second playtest** · O opens the clock and rain controls. Drag the clock to hold the chosen minute. Comma and period step by one minute, or 15 with Shift. Toggle Hold time to resume. Move toward a low roadside guardrail or the side of your parked car and press Space. To leave the roof, face a clear landing and press movement plus Space. See [contact and camera tests](../docs/player-contact.md).

**Carbon Beach Studio** · F5 saves the current trip. Press Shift+6 for a fresh morning at the apartment, or take the dune trail route from Moonbucks. The front slider opens on approach. Walk up to the bed, light switch, kitchen, bathroom, curtains or seats and press E when prompted. Press 4 to sip. First person is automatic near the room. F9 restores your manual save. [Directions and scope](../docs/beachfront-home.md).

Use the locally built Mac app or launch the generated project in Godot 4.7.2. On a first visit you start parked in the white Model Y. Press G to ride to the pier, or take the wheel with WASD. F steps out when stopped. On return, F walks a clear path to the door before boarding. Press a movement key again to skip the motion. G can queue departure. At Moonbucks, walk around the car to a charger, press E to connect and E again to disconnect. Walk through the sliding doors. E at the till orders a cold brew, confirms payment and picks it up in three separate presses. Walk back to the driver’s door, F to board and G to head to the pier. Walk through the entrance to a bench. E sits or stands. Press 4 to sip.

- Y cycles Sunset Keys, Night Drive and Off. U pauses or resumes. The bracket keys adjust volume. Music starts off each launch. [Offline music](../docs/godot-music-controls.md) uses the original game score.
- The status bar, map, guide, speed and buttons are described in [the screen](../docs/godot-interface.md). A button does what its key does.
- C changes camera. Drag or use the arrow keys to look. Shift runs. Space jumps or brakes. Walking has momentum, the jump crouches and tucks, the car body pitches and rolls, and a shallow kerb touch scrapes instead of stopping. See [motion, ground contact and street light](../docs/godot-motion-feel.md).
- S backs up. In the driver's seat the [rear camera](../docs/godot-parking.md) replaces navigation in reverse. W returns to drive. When stopped, X toggles reverse and drive without moving. R still resets the car on the road. I toggles [automatic side mirror tilt](../docs/godot-mirror-dip.md) in reverse. This preference stays separate from saved trips.
- T shows where one can go and cycles through it, a number from 1 to 4 sends the car there. A new trip starts with this list. G starts or cancels assist. Minus and equals set cruise speed. N changes traffic density.
- L advances through dawn, morning, noon, golden hour, sunset, blue hour and night. Shift+L keeps the driver lean. See [California Light](../docs/california-light.md). V changes rain. [Side windows, roof and hatch](../docs/godot-cabin-rain.md) show droplets. J lowers the driver window with its rain layer. [Windshield refraction](../docs/godot-rain-glass.md) follows the swept glass and [external blades](../docs/godot-exterior-wipers.md) share the same cycle. Press / to cycle [wipers](../docs/godot-wipers.md) through Auto, Off and speeds I–IV. M toggles sound.
- J moves the driver glass and changes cabin sound. K rests the arm on the sill. Shift+L leans out. [Window controls and checks](../docs/godot-window.md) require refreshed people data and the window shader.
- F6 switches between the two default drivers. B opens the bag. Esc pauses. F5 saves a manual slot and F9 loads it. Some keyboards require Fn with the function keys.
- Press ? for every key. 1 eats, 2 drinks water and 4 sips coffee, seated, driving or walking. H is the horn, Q and E signal, \ sets the hazards, 5 turns the headlight switch, 7 saves a photo to Pictures/Wanderlust and Tab hides the display.
- Shift with 1 to 6 starts a fresh scene. Save manually first. 1 starts in the car, 2 by the shop door, 3 on the road, 4 on the pier, 5 on a bench and 6 at home.

## Visual comparison

The [lighting and materials guide](../docs/godot-visual-parity.md) describes the 15-view capture check. Compare.html lets you switch the left reference between Three.js and the previous Godot build. Cached scenery predating the material change needs a [cockpit refresh](../docs/godot-visual-material.md#checks-and-assembly). The native suite requires those normal and roughness maps. A cache from before 24 December 2026 is refused, because it holds [reefs that never were](../docs/godot-boulders.md): build without MALIBU_CACHE once and keep the new one. Regenerate Pacific data to include the [distant ridges](../docs/godot-coastal-depth.md).

## Rebuild

Use Node 24, npm ci, Playwright Chromium and the official Godot 4.7.2 editor. On macOS use the signed Godot editor binary for GODOT. The optional release uses the macos.zip file inside the matching official export template pack. Leave MAC_EXPORT unset for just the project. Choose a new writable output directory. No export writes into the browser game.

```sh
export GODOT=/path/to/Godot.app/Contents/MacOS/Godot
export OUT="$HOME/Wanderlust-native"
dev-server run --name malibu-build -- node godot/build.mjs "$OUT"
node godot/check.mjs "$OUT/MalibuOne"
"$GODOT" --path "$OUT/MalibuOne"
```

To repackage without repeating browser extraction, set MALIBU_CACHE to the generated scenery folder only if the source content, scene exporter and dependencies have not changed. To export the app set MAC_TEMPLATE to the absolute path of the matching macos.zip. The app is ad hoc signed, without notarization. Use the editor on systems that block the app.

```sh
MAC_EXPORT=1 MALIBU_CACHE="$OUT/scenery" node godot/build.mjs "$OUT"
mkdir -p "$OUT/shots"
"$GODOT" --path "$OUT/MalibuOne" --audio-driver Dummy -- --capture "$OUT/shots"
python3 godot/tests/verify_views.py "$OUT/MalibuOne/data/views.json" "$OUT/shots" --require-landscape --require-flora
"$GODOT" --path "$OUT/MalibuOne" --audio-driver Dummy --script "$PWD/godot/tests/render.gd" -- --capture-trial
"$GODOT" --path "$OUT/MalibuOne" --audio-driver Dummy --script "$PWD/godot/tests/play.gd" -- --capture-trial
```

The first drive test renders every half second of simulation and checks arrival. The second uses regular game timing with isolated saves. The game itself runs entirely in Godot. Chromium and Vite are only used to extract original assets and contact fields during preparation.

## Shared data and limits

[The browser extractor](export.mjs) uses the same Vite and Playwright technique as the [Bush Street fixture](../lab/engines/README.md). [The baker](bake.js) rebases the live geometry at (-15000, 0, -3000) metres and exports glTF 2.0 meshes with stable section names, material references, and moving-part roles. Textures are stored once per image and loaded from bytes in Godot. The native project uses GLTFDocument, the same axle, steering, door and mirror pivots, the two detailed and exterior vehicle levels, and the source forecourt paint recipe. The limited native route imports GLBs during startup and switches their visibility by distance to section bounds. Generated assets, export templates and editor binaries stay out of git. [Source notices](../DATA.md), the Rocketbox, Three.js and Godot notices accompany the project.

[Gameplay](../docs/godot-malibu-gameplay.md), [people](../docs/godot-malibu-people.md) and [Pacific](../docs/godot-malibu-pacific.md) cover the individual ports. The assembled build also samples the production walking mask and height over three beach strips on a half-metre grid and closes the deep-water edge. It animates the lead and shop doors, uses a live schematic dashboard and mirror cameras, stores driver identity and adds tyre and EV sound. No installed service, browser renderer or paid asset is needed to play.

**Parity remains open.** The source game has richer UI, CarOS and media, interactions, traffic, activities, contacts, facial and hand animation, rain and atmospheric effects. The native highway ends at the corridor boundaries. No full California route, accounts or browser-save conversion. Beach walking is limited to sampled areas. The moving water, grading, reflections, sand, clouds, vegetation and light response differ from the browser. This is an evaluation build, not a replacement for the browser edition.

## Native parity checks

The build now bakes `data/footing.bin` from the section meshes so a walker stands on the drawn slab, kerb and shoulder. The standard runner adds `locomotion`, `avatars`, `lamp_glow` and `footing`: frame rates from 30 to 144 fps, real key events, both avatars, kerb, sand and a moved footing grid. Windowed measurements use `motion_trial.gd` and `walker_stills.gd`. See [motion, ground contact and street light](../docs/godot-motion-feel.md).

[Boarding checks and captures](../docs/godot-boarding.md) require regenerated people data, including people-boarding.json. The standard runner now checks the imported player skin against the moving door and roof at both stops. It also checks that planted shoes stay put, the left hand stays on the door and no clip jumps into the next. The choreography is `people/boarding.json` and the captured clips are in `people/motion`.

The next native candidate builds [turn indicators and passing](../docs/godot-traffic.md), [two-phase surf and backwash](../docs/godot-shore.md) and the [cold-brew pickup](../docs/godot-counter.md) on the same corridor. The native check runner now includes the 80-approach matrix and the counter save tests.

Run the following with the generated project in OUT, one command at a time. Create the two screenshot folders first.

```sh
mkdir -p "$OUT/waves" "$OUT/counter"
"$GODOT" --path "$OUT/MalibuOne" --audio-driver Dummy --script "$PWD/godot/tests/shore.gd" -- --capture "$OUT/waves" "$PWD/records/runs/engines/photoreal-light/shore-native"
"$GODOT" --path "$OUT/MalibuOne" --audio-driver Dummy --script "$PWD/godot/tests/counter_views.gd" -- --capture-trial "$OUT/counter"
```

## Original native drive test on Apple M2

[Timing log](../records/runs/engines/malibu/driving.log) at 1280 × 720 on macOS, Godot 4.7.2 Forward+ and Metal. Both runs kept the default camera, actors, traffic, mirrors and visible HUD, with the dummy audio device and no persistent save. The same assisted 2.26 km drive starts after the camera is ready and ends at the pier stop. These are wall-clock intervals between post-draw callbacks. They are not GPU timestamps or proof on another machine.

| Section policy | Wall time | Rendered callbacks | p95 interval | Worst | Over 100 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Import while driving | 126.63 s | 7,253 | 20.87 ms | 1,131 ms | 19 |
| Prepare before driving | 123.72 s | 7,440 | 20.30 ms | 116 ms | 2 |

The second run spent 8.95 seconds preparing the 175 sections before driving. The OS reported a peak memory footprint of 1,569,343,072 bytes. The playable edition uses that policy only for this finite stretch. It is not suitable for preloading California. The native assist follows traffic more conservatively and took longer than the prior browser run. Matching route length alone cannot establish parity. Earlier [rendered samples](../records/runs/engines/malibu/render.log) and [controller tests](../records/runs/engines/malibu/native-checks.log) are separate from the timing evidence.

## Coastal lighting

The café and canopy have [bounced light and an adapting eye](../docs/godot-room-light.md). Launch with `-- --no-bounce` to compare.

On a Retina screen the window [uses every pixel](../docs/godot-sharp-picture.md). The first log lines report its size.

The players, staff and locals have [skin, hair, eye and cloth shading](../docs/godot-people-look.md). Launch with `-- --economy` for the plain materials.

Anything drawn in stages must wait for drawn frames. Check a window hidden at launch with [hidden_window.gd](../records/runs/engines/hidden-window/README.md).

The native Forward+ build uses screen-space reflections and indirect lighting by default. On a slower Mac, quit the app and launch its executable with `-- --economy` to keep the same weather, surface textures, contact shading and sky reflections while skipping those two effects. This setting is per launch and leaves saved trips unchanged. See [the native art direction and measured costs](../docs/native-light.md).

For a tour, use C to compare the cockpit and exterior, V for rain, L to change time and G for the pier trip. The comparison reel uses controlled camera motion at a fixed time step. It cannot show frame pacing.

## Living Coast

From Moonbucks, use T to select The dune trail and G for assistance. Once parked, press F. Go around the parked car and cross through the opening in the rail toward the ocean. At Surfrider Beach, the opening is about 100 metres back toward the pier on the ocean side. Watch for passing traffic. Look back along the sand to see your last steps. V changes the weather. See [Living Coast](../docs/living-coast.md) for the controlled film and both walking routes.

For a signed Mac build with street detail, use a fresh output directory
and run `godot/tests/mac_environment.sh "$BUILD" "$OUT" --architecture`.
This compares packaged records and renders the same views with and
without the façade pass. See [street detail](../docs/godot-architecture-detail.md).
