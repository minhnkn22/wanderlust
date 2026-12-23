# Getting in and out of the car, before and after

23 December 2026. Native Godot game, M2 Mac mini, Metal, rendered offscreen at 11 AM. Each sheet shows the old motion on top and the new one below, from the same side camera. The label is seconds since the door sequence began, after any walk to the car. The driver carries a cup. How it works and what is still wrong is in [the boarding notes](../../../../docs/godot-boarding.md).

| | Getting out | Getting in |
| --- | --- | --- |
| pf at Moonbucks | [Sheet](pf-out.jpg) | [Sheet](pf-in.jpg) |
| pm at the pier | [Sheet](pm-out.jpg) | [Sheet](pm-in.jpg) |

The old motion is commit dd170ce. These are small copies. Full-size sheets stay outside the repository.

## Results

- Native suite, three shards: pass.
- Boarding test, both characters at both stops: pass. No skin or cup through the driver door, no skin through the roof or the car side.
- Largest slide of a planted shoe 0.12 cm. Smallest roof clearance 12.9 cm for pf and 7.1 cm for pm. Largest jump between clips 1.9 cm.
- The left hand met its point on the door on every sampled frame of every hold.
- `npm test` commands: 114 pass. The other 11 need a Playwright browser that is not on this Mac and were not run.
- A car with a higher sill, lower roof and moved handle, ledge and seat baked for both characters from data alone. It was not rendered.

## Repeat

```sh
node godot/build.mjs <output folder>
node godot/check.mjs <output folder>/MalibuOne --shard 1/3   # and 2/3, 3/3
"$GODOT" --path "$P" --audio-driver Dummy --script "$PWD/godot/tests/boarding_views.gd" -- --capture-trial "$OUT"
```

P is a disposable copy of the built project and OUT an empty folder.
