# Driver optics and controls

At rest press **Tab → Reverse**. The Model Y selects R and shows the steering guides before the wheels roll. With the brake released, **S** backs up and **W** brakes and returns to forward drive. Holding **Space** stops the car without dismissing the camera. The small P, R and D indicators on the in-world driver screen can be tapped at rest. Automated parking preselects R for 0.42 seconds before pulling out.

**Tab → Mirrors** or a click on the glass looks toward that mirror. Adjust horizontal and vertical view angles separately. Reset affects only the selected mirror. The two doors can optionally dip in reverse. **Done** returns the eye forward. Settings are stored per local player. Press **/** to cycle Auto, Off, intermittent I and II, continuous III and IV. The wiper motor continues while the camera moves outside. The car returns the blades to rest after switch-off.

## Data and scope

All code and glass optics here are original. Behavior references include [the Model Y manual](https://www.tesla.com/ownersmanual/modely/en_us/GUID-3EFBA9D5-76B6-468D-BBD0-9090C0E05F22.html) and the linked [vehicle study](reference.html). No third-party vehicle mesh or images are shipped by this feature. The travel times, lens offsets, automatic dip, field of view, steering guide width and dry intervals are fitted for play. The mirror rays respond to seat height. Each reflected view is approximated by a horizontally flipped rearward camera at its own mount, with a lens shader. The cabin is excluded from those passes. Self reflections and full head parallax remain future work. This is a game approximation. The WASD directional controls still shift automatically.

A vehicle profile owns optics in right/up/forward-negative metre coordinates. Mirror offsets are in degrees of reflected field. The backup angle is in radians. The supplier in src/cabinSystems.js is the initial shared fit. The main mirror target is 384 × 113 and the doors use 256 × 145 each. The 480 × 320 tailgate target refreshes only when reversing. Off-screen mirrors skip rendering. One due mirror refreshes per frame except for newly visible or dirty lenses. The low detail path limits refresh cadence further. There are no additional image downloads.

## Repeatable checks

Run `node lab/cabin.mjs` to test both default and relocated mirror mounts, parked and assisted reverse, switching off mid-sweep and intermittent dwell. Run `REVIEW=/tmp/cabin node lab/cabinRun.mjs` with an existing writable directory for the game replay. From the café, the test presses G and follows the character to the parked car. It cancels the queued automatic departure during entry, checks the driver door hinge, selects reverse at rest, confirms a tailgate render, adjusts only the left mirror, backs up, brakes and engages forward drive. Switching the weather to rain checks automatic wiping. The driver selects the highest speed and checks blade motion outside and inside. Browser checks on the software renderer do not measure consumer laptop performance.

### Browser record

The 1200 × 760 Chromium replay used software WebGL 2, quality level 1, morning light at the Bubuey's parking bay. The initial reverse frame submitted 770 draw calls and 3,069,035 triangles including render targets and shadow passes. Looking left with reverse still engaged used 551 calls and 2,288,100 triangles. The forward drive used 590 calls and 2,269,760 triangles. These are single-frame counts. They do not predict frame time. Reusing the initialized sun shadow target across cold mirror passes reduced submissions from 906 calls and 3,779,473 triangles at the same starting pose.

The first review caught the [guide blocking the backup display](driver/guide-obstruction.png). Guide display [now defers](driver/reverse.png) during driver-view reverse and while adjusting a mirror. The [left mirror study](driver/mirror.png) predates that guide fix. The [forward drive](driver/drive.png) shows the wipers after switching views.

The continuous approach replay covered 8.48 m from the café to the boarding sequence. The driver hinge reached −1.14 radians before closing. The stationary rear view took 785 calls and 2,970,260 triangles, the adjusted view 550 and 2,234,028, and the rainy driver view 628 and 2,175,137. The test checks the return to drive at the bay. It does not follow a full trip from there.
