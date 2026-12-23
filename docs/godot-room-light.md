# Light in and under the roadside café

The café used to be lit by the open sky through its roof, plus a few lamps
that never reached the walls. It now has bounced light, its own lamps and an
eye that adapts at the door. The system is Atum World's
[rooms and canopies](../godot/malibu/addons/anka_world/environment/README.md#rooms-and-canopies).
Malibu adds one data record and a small adapter.

![Without and with the room, at 14:00 and 21:00](../records/runs/engines/room-light/before-after.webp)

| Layer | Where | What |
| --- | --- | --- |
| Shared engine | `environment/bounce.gd`, `room.gd` | Traced probes, lamps, adaptation |
| Recipe | [`roadside_cafe.json`](../godot/regions/roadside_cafe.json) | Two boxes of air, 22 lamps, four ground colours, in the station's own frame |
| Adapter | [`station_light.gd`](../godot/malibu/station_light.gd) | Stands the recipe at a station and supplies its baked meshes and mean colours |

## What changes in the game

- Floor, tables, counter and people take warm light from the lamps and the
  sunlit paving outside. The canopy soffit is lit from below.
- Menu, mural and counter signs were drawn at full brightness at every hour.
  Print inside the room is now lit like a wall. Signs on the façade, bulbs
  and screens still glow.
- Exposure opens over about a second on stepping inside by day, and settles
  back outside. A camera cut adapts at once.
- Actors read the same sky field, canopy shade and room light as the place.
- `--economy` and `--no-bounce` after the Godot argument separator keep the
  original two lamps and skip the room. A machine without a rendering device
  does the same.

## The forecourt at night · 24 December 2026

The canopy had three lit strips and one lamp, so its pumps stood in the dark. There is now a lamp under each strip, each 1.8 times as strong as the
single one was. Lighting guides that quote the IES give 10 to 15 footcandles (about 110 to 160 lux) under a petrol station's canopy
([BPA](https://bpa.gov/-/media/Aep/energy-efficiency/trade-ally-resources/trade-ally-network-nw/lighting-gas-station-led-retrofit.pdf)). At a Sunoco in Springfield
[738 lux were measured](https://www.lrc.rpi.edu/programs/delta/pdf/DELTAsnpCanopy.pdf). So it should be about as bright out there as in the café. How bright it is
here was judged by eye against the café beside it. The two lamps cost [0.4 ms](../records/runs/engines/forecourt/README.md#cost).

## Another building

Copy the record, draw boxes that end inside the walls, place the lamps where
the fittings hang and set `inside`. The recipe can stand at any position and
angle. One limit remains: a material follows one room at a time, so a second
café visible in the same corridor needs a volume that moves between them.

## Checks

`station_light` in the native suite places the recipe at the real station
and at an invented one, and checks lamps, boxes, print against glowing signs,
glass, the doorway and the fallback. `anka_room` covers the engine headless.
`node godot/check.mjs PROJECT --metal` adds the rendered form-factor check.
`--shard 1/3` splits the suite so three processes can share it.

## Cost and limits

Apple M2 with 8 GB, 1280 x 720, offscreen, another job running on the
machine. Modes alternate inside one process so drift cancels.
[Raw medians](../records/runs/engines/room-light/cost.txt).

| | Bounced light | Lamps |
| --- | --- | --- |
| Indoors, day | 0.0 to 0.4 ms | 3.0 to 3.4 ms |
| Indoors, night | 0 to 0.6 ms | 2.3 to 3.0 ms |
| Under the canopy | 0.2 to 0.9 ms | 1.2 to 1.4 ms |
| Across the road | 0.1 ms | 0.5 ms |

Lamps are the cost, spread evenly over their groups. The small ones could be
solved into the volume if a slower Mac needs the time back. Lamps cast no
shadows. Glass in the pastry case and fridges shows no real reflections.
Moving people do not darken the bounce.
