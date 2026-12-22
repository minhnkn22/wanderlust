# A sharp picture on Retina screens

The Mac app drew one pixel for every four on a Retina panel and let the
system stretch it. Signs, faces and the interface were soft whatever the
materials did. The window now has every pixel. The world is still drawn at
one pixel a point and MetalFX rebuilds the rest. The interface is drawn at
full resolution. The system is Atum World's
[display module](../godot/malibu/addons/anka_world/display/README.md).

![Before left, now right, MacBook Air](../records/runs/engines/sharp-picture/before-after.webp)

- `project.godot` sets `allow_hidpi` and the Mac export preset sets
  `high_res`. One without the other leaves the app stretched. The build with
  `MAC_EXPORT=1` checks both settings with Godot in the staged project and
  the named macOS preset. This checks configuration only. Verify the actual
  signed bundle and its window on hardware as well.
- [`main.gd`](../godot/malibu/main.gd) fits the player's window: 1280 x 720
  points, as before. Captures and trials keep their own sizes, so pictures
  stay comparable across machines.
- The log's first lines give the window size, 3D scale and mode (3 is MetalFX
  spatial, 0 is none).
- On an ordinary screen alone nothing changes. With multiple screens,
  Godot on macOS uses the highest backing scale present at launch even
  after a move to a less dense screen. The fitting fix
  is in the pinned Atum World b845931. The 0.3.1 package predates it.

## Smooth edges

Playing 0.3.1 showed stair steps on the pier rail and outlined glitter on the
sea. MetalFX spatial sharpens whatever it is given, steps included, and the
first version gave it only 2x multisampling. The game now uses 4x and SMAA
smooths what is left before the upscale. Economy uses 2x and SMAA. Atum World's
panel turns SMAA on by itself for a game that has not chosen.

![Before above, now below, pixels doubled](../records/runs/engines/sharp-picture/edges.webp)

M2 mini, 2560 x 1664, milliseconds per frame.
[`sharpness.gd`](../godot/tests/sharpness.gd) draws each mode.

| Mode | Pier rail | Driver's seat |
| --- | --- | --- |
| 2x, as in 0.3.1 | 13.5 | 14.2 |
| 2x and SMAA | 13.9 | 14.2 |
| 4x and SMAA, now | 14.7 | 16.8 |
| MetalFX temporal at half size | 16.6 | 19.2 |

Temporal lost about 40% of the fine detail while moving and left faint ghosts
behind leaves, so it stays out. The costs below were measured before this
change.

## Cost on the MacBook Air

M2, 16 GB, uncapped offscreen, with other work running. These are the
[corrected measurements](../records/runs/engines/sharp-picture/cost.txt)
in milliseconds per frame. Each cell is the middle of three 30-frame
means. Before is 1280 x 720. Now is 2560 x 1664 rebuilt from 1280 x 832,
so the difference includes the taller view. This comparison excludes the
player HUD and does not measure presentation in a visible window.

| View | Before | Now | Economy before | Economy now |
| --- | --- | --- | --- | --- |
| Station on foot | 17.2 | 19.6 | 11.4 | 13.7 |
| Driver's seat | 27.2 | 29.0 | 19.8 | 21.9 |
| Café counter | 19.2 | 22.3 | 10.5 | 12.1 |
| Pier | 21.5 | 25.0 | 18.9 | 20.7 |

All four full-quality means exceed the 16.7 ms budget for 60 frames a
second. The driver's seat is slowest. Moving from 2x to 4x multisampling
added 1.1 to 3.6 ms at full quality and did little for bright edges.

The first run suggested calmer edges but softer type and faces with
MetalFX temporal. Neither temporal nor native-resolution rendering was
remeasured with the corrected timer. Their earlier costs are provisional.

## Where the driver's seat goes

M2 mini, 1280 x 720, full quality, from
[`frame_parts.gd`](../godot/tests/frame_parts.gd). The mean frame is 23 to
24 ms on the road and 25 at the wheel.
[Numbers](../records/runs/engines/sharp-picture/seat-parts.txt).

| Switched off | Saves |
| --- | --- |
| Scenery | 10 ms |
| Sun shadow | 4 to 7 ms |
| Three quarters of the pixels | 5 ms |
| Mirrors | 5 ms |
| Cabin | 2 to 3 ms |
| Multisampling | 1.5 ms |
| Lamps | 1 ms |
| People | under 0.5 ms |

**Correction.** The first version of this section, on 23 December, said the
sun in the mirrors cost 8 ms. That was wrong. With Godot's render loop off,
the main loop sometimes draws a second whole frame, and medians of that mix
misled. Atum World's `lab/pace.gd` now draws each frame once.
Removing the mirror sun changed the middle of three mean times from
23.3 to 23.1 ms on the road and from 24.7 to 24.7 ms at the wheel.
The trials give no evidence of an 8 ms saving. Smaller effects are hard
to distinguish from run variation. The corrected study also measured a
3.6 ms saving with the café lamps off indoors.

The [mirror and cabin trials](../records/runs/engines/sharp-picture/seat-trials.txt)
showed small or inconsistent savings. No changes were adopted.

- On the road, the median of three turns was 17.8 ms without mirrors, 19.7 ms
  with empty mirrors and 23.7 ms with the normal view. Halving mirror
  pixels, omitting screen effects or limiting sight to 120 m changed
  that last figure to 23.3, 22.8 or 22.6 ms. The spread between turns
  was larger than those differences.
- One shadow-only copy of the cabin's 3,218 fixed parts. The mean across
  four turns fell by 0.7 ms at the wheel and rose by 0.4 ms on the road.
  Disabling cabin shadows entirely saved 1.6 ms at the wheel.
- Fewer shadow slices and a smaller map in Economy make shadow edges grainy.
  Their saving was timed the old way and is not trusted.

Scenery and shadow quality are candidates for the next controlled study.

**Open: hitches.** Now and then one frame takes 80 to 290 ms. In a minute of
play on the road and the pier there were two after arrival. In both, the
game's own work took 1 to 3 ms, no shader compiled and the time went on
waiting for the frame. Other work was running on the same Mac. The cause
remains unknown. Repeat it in a visible window on an idle MacBook before changing the game.

## Checks

`anka_display` (headless plans, and a real window with a display),
`anka_pace.gd` (each
timed frame drawn once), `sharpness.gd` (cost and stills of every mode), `player_window.gd` (the
window a player gets, with its interface).

Not checked: frame pacing in a visible window, dragging between screens, and
shimmer in motion.
