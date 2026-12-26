# The real surface of Malibu's highway

Until now one scanned square of asphalt lay on the whole road. It repeated every two metres, with the same crack each time.
Now the lanes carry the real road's own marks: where it was patched and trenched, where tyres have darkened it, where oil has
dripped, where the shoulders are pale. The paint was read again too, and says KEEP CLEAR where it does.

## Where it comes from

NOAA photographed the coast from the air on 28 January 2025, three weeks after the Palisades fire, at 7.4 cm a pixel, ten times
finer than the pictures used before. [DATA.md](../DATA.md) has the source. It belongs to the public.

| File in `godot/regions/` | What it holds | How it was got |
| --- | --- | --- |
| `malibu_road/road.json`, `make.py` | what to read, and how to read it again | our plan for `tools/streets/worn.py`, in Atum World since its #82 |
| `malibu_road/worn.webp`, `worn.json` | how light the tar is, every 10 cm for 2.7 km, one grey sheet of 0.5 MB | read by the tool |
| `malibu_road/asphalt_floor.webp` | stones, close to | a scan by Poly Haven without cracks in it |
| `malibu_highway/markings.json` | lines, crossings, arrows, words | traced again on the new photograph |

No picture of anybody, of a car or of a burnt house is in the game or in this repository. The photograph itself is not kept here.

- **54 % of the road was seen in the sun,** 5 % was read in the shade. The rest lay under cars, shadows and paint and is filled from the
  same lane close by. So a patch that a car hid is missing here.
- **The photograph was moved by up to 1.8 m** so that its painted lines lie on the game's.
- **It ends at 17,840 m.** The last 160 m of the drive are the mirror image of what came before.
- **Tones** of lanes, paint, pavement and the car park by the pier are to each other as in that photograph. The whole is as light as worn
  asphalt is known to be. The lanes are twice as light as they were.

## The paint

There are six ladder crossings, and one of them, at 17,471 m, is newer than all the pictures used before. The yellow zigzag bars
that the old plan had are gone. KEEP CLEAR stands before the car park, PED XING and SIGNAL AHEAD before crossings, WAIT HERE at five of them
and a row of yield teeth on either side of the sixth, and 45 MPH on the lanes. Cars that an older photograph shows where the new crossing is are gone. The letters' places and size were traced. Their shapes are Atum World's `letters.json`,
strokes in the manner of American road letters, and no font's.

## In the rain

The road used to turn into something like ice. It gets the same rain now as the yards beside it: a dark film, a few shallow puddles,
and rings where drops fall.

Something else came to light there. **Malibu's far trees had no haze at all, in any weather.** Beyond a hundred metres they stood black in white mist, and
in sunshine a little too dark. Their shader brought its own air, which nobody had turned on here, and so got none of the scene's. They have the
same air as the hills now.

## Check

```sh
node godot/check.mjs PROJECT --only road_surface
node godot/check.mjs PROJECT --only highway
cd godot/regions/malibu_road && python3 make.py WORK ATUM_WORLD --look    # reads the sheet again, fetches 0.6 GB the first time
```

[Pictures and costs](../records/runs/engines/road/README.md).

## Known gaps

- It is the road three weeks after a fire. What was swept, patched or painted since is not in it.
- The crossing at 17,471 m has a signal in reality. Here it is only painted, and cars do not stop at any crossing by themselves.
- Lids and drains are marks in the picture and cannot be felt. The road is flat across.
- Red and lowered kerbs can be seen in this photograph and are not read yet.
- Puddles lie by chance, not where the real road holds water.
