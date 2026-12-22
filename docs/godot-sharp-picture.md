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
  `MAC_EXPORT=1` refuses that.
- [`main.gd`](../godot/malibu/main.gd) fits the player's window: 1280 x 720
  points, as before. Captures and trials keep their own sizes, so pictures
  stay comparable across machines.
- The log's first lines give the window size, 3D scale and mode (3 is MetalFX
  spatial, 0 is none).
- On an ordinary screen nothing changes.

## Cost on the MacBook Air

M2, 16 GB, 2560 x 1664, median milliseconds a frame, uncapped and offscreen,
while other work ran on the machine. A second run with the corrected timer
gave means within 2.5 ms of these. [All modes](../records/runs/engines/sharp-picture/cost.txt).

| View | Before | Now | Every pixel | Economy before | Economy now |
| --- | --- | --- | --- | --- | --- |
| Station on foot | 17.8 | 20.5 | 47.4 | 11.3 | 13.9 |
| Driver's seat | 29.5 | 31.1 | 56.2 | 22.0 | 23.8 |
| Café counter | 19.3 | 22.2 | 56.1 | 10.5 | 12.3 |
| Pier | 23.2 | 24.8 | 52.4 | 18.8 | 20.7 |

These are the first frame times from this machine. None of the full quality
views holds 60 frames a second, before or after. The driver's seat is the
slowest, near 32. See below.

MetalFX temporal has calmer edges but costs 5 to 6 ms and was softer on type
and faces. Four times multisampling adds about 1 ms and helps little.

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
misled. Atum World's `lab/pace.gd` now draws each frame once. Measured that
way, the sun in the mirrors costs nothing, and mirrors that light themselves
would save nothing. The Retina costs above and the café lamps (3.6 ms
indoors) were measured again and hold.

No single change saves much.
[Trials](../records/runs/engines/sharp-picture/seat-trials.txt), none adopted:

- Mirrors: drawing an empty one costs 2 ms and its scenery nearly 4, spread
  over many kinds of object. Fewer pixels save nothing. Leaving out screen
  effects saves about 0.7 ms and seeing only 120 m saves about 0.8.
- One shadow-only copy of the cabin's 3,218 fixed parts. The picture matches,
  but it saves 0.6 ms at the wheel, nothing on the road, and adds 1.5 s to
  loading. No cabin shadows at all would save 1.6 ms at the wheel.
- Fewer shadow slices and a smaller map in Economy make shadow edges grainy.
  Their saving was timed the old way and is not trusted.

A faster driver's seat has to come from lighter scenery and shadows, a little
at a time, or from quality settings the player chooses.

**Open: hitches.** Now and then one frame takes 80 to 290 ms. In a minute of
play on the road and the pier there were two after arrival. In both, the
game's own work took 1 to 3 ms, no shader compiled and the time went on
waiting for the frame. Other work was busy on the same Mac, so the machine is
the likely cause, but that is unproven. Repeat it in a visible window on an
idle MacBook before changing the game.

## Checks

`anka_display` (headless plans, and a real window with a display),
`anka_pace.gd` (each
timed frame drawn once), `sharpness.gd` (cost and stills of every mode), `player_window.gd` (the
window a player gets, with its interface).

Not checked: frame pacing in a visible window, dragging between screens, and
shimmer in motion.
