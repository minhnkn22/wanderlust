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
while other work ran on the machine. [All modes](../records/runs/engines/sharp-picture/cost.txt).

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

M2 mini, 1280 x 720, full quality, measured with
[`frame_parts.gd`](../godot/tests/frame_parts.gd).
[Numbers](../records/runs/engines/sharp-picture/seat-parts.txt). The whole
view takes about 27 ms. The CPU's share is 2 to 6 ms, so the GPU sets the
pace.

| Switched off | Saves |
| --- | --- |
| Mirrors | 8 ms |
| Sun shadow | 6 to 9 ms |
| Three quarters of the pixels | 6 ms |
| Cabin | 2 to 4 ms |
| Multisampling | up to 2 ms |
| People, lamps | about 0 |

**The mirrors are the target.** Their cost does not change with resolution,
sky, screen effects or any one kind of scenery. Without the sun they cost
almost nothing. A sun with no shadow still costs about 6 ms. Godot keeps one
buffer for the directional light and rewrites it for each view, so the mirror
and the main view probably cannot overlap on the GPU. That cause is inferred
from Godot's source and these timings, not seen in a GPU trace.

Taking the sun out of the mirrors leaves them
[too dark](../records/runs/engines/sharp-picture/seat-mirrors.webp) (right).
Next step: put the sun on its own layer, hide it from the mirror cameras and
let the shared surface shaders add its light there, using the field's baked
shade. The limit is about 8 ms. Mirrors would lose exact cast shadows, so it
needs matched mirror pictures by day, dusk, night and in rain before it ships.
The home mirror, parking camera and field captures must keep the real sun.

Tried and left out:

- Joining the cabin's 3,151 fixed meshes into 10. Draw calls fell from 17,405
  to 4,706 with the same picture, but frames were no faster and loading took
  1.2 to 1.7 s longer. Large joined meshes lose culling.
- Fewer shadow slices and a 2048 shadow map in Economy. They save 1 to 4 ms
  together, but shadow edges turn grainy.
- Drawing the mirrors after the main view. No gain.

## Checks

`anka_display` (headless plans, and a real window with a display),
`sharpness.gd` (cost and stills of every mode), `player_window.gd` (the
window a player gets, with its interface).

Not checked: frame pacing in a visible window, dragging between screens, and
shimmer in motion.
