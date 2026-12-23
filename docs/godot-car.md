# The player's car

A 2025 Tesla Model Y Performance, built from published sizes and 43 photographs.
It replaced the browser game's car, which was plain up close.

[How it was built, what it is true to and how to build it again](../godot/vehicles/juniper/README.md).

| Part | Where |
| --- | --- |
| Shapes | `godot/vehicles/juniper.glb`, `juniper-cabin.glb` |
| Data sheet: moving parts, finishes, seats, mirrors, hand holds | `godot/vehicles/juniper.json` |
| Fabric and leather | `godot/vehicles/scans`, from Poly Haven |
| Paint, glass, trim, lamps, cabin light | Atum World `vehicles/` |
| Joining it to the game | `scenery.gd` `dress()`, `windshield.gd`, `vehicle_lights.gd`, `mirrors.gd`, `dashboard.gd` |

The game knows no shapes. It moves what the sheet names: `door-fl`, `steer`, the wheels,
the pane that sinks into the door, two wiper blades.

## What to know

- **Light in the cabin** is traced once, through the real glass, as two shares for each
  vertex: sky and ground. The game multiplies them by the light of the hour.
- **Reflections** come from one picture of the surroundings taken from the car's place.
  It is taken again when the car has moved or the light has changed.
- **Hands** follow the sheet: `entry` (door handle, ledge, elbow) and `rests` (window ledge,
  cup). `node godot/people.mjs DATA` bakes the poses again after a change.
- **The window strip** under the side glass belongs to the front door as far as its rear
  edge. The frame round the glass stays on the body.

## Checks

| Test | Holds |
| --- | --- |
| `coachwork.gd` | Tesla's length, height and widths; wheels, panes, lenses and door where the sheet says |
| `sealed.gd` | No gap to the outside from any head position with the windows up |
| `boarding.gd` | Getting in and out without a limb through the door, roof or side |
| `window.gd` | Hand on the ledge and on the rim within 5 mm |
| `wipers.gd`, `vehicle_lights.gd`, `mirror_dip.gd` | Blades, lamps and mirrors |

## Still wrong

- The man sits with his shoulder at the ledge's height, so his sleeve sinks a few
  centimetres into the door while his arm rests on it. He needs a higher seat and eye.
- No rear touchscreen or rear vents, simple boot, rough "TESLA" lettering, no tyre text.
- The other cars on the road are still the simple ones.
