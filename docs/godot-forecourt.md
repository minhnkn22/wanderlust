# Pumps, charging posts and the cable

The station had boxes for pumps and chargers, and a cable that ran through the air. Now a petrol pump and a charging post stand there that were
built from measures of photographs, and the cable hangs and lies. [Evidence](../records/runs/engines/forecourt/README.md).

![Before and after](../records/runs/engines/forecourt/before-after.webp)

| Layer | Where | What |
| --- | --- | --- |
| Shared assets | [`godot/fixtures`](../godot/fixtures), Atum World's `assets/forecourt` | A charging post and a fuel dispenser, 21,000 and 26,000 triangles, with what is measured and what is a guess in their README |
| Shared engine | `props/fixture.gd`, `props/cable.gd`, the finish `print` | Stands such a thing with a place's own pictures and parts. A cable that falls and comes to rest |
| Place | [`godot/regions/malibu_forecourt`](../godot/regions/malibu_forecourt/forecourt.json) | What stands where in the station's own frame, prices, grades, colours and name |
| Adapter | [`forecourt.gd`](../godot/malibu/forecourt.gd), [`lead.gd`](../godot/malibu/lead.gd) | Every station gets the lot. Night, rain, and which post's plug is at the car |

- The browser game keeps its boxes. `godot/export.mjs` leaves them out of the native scenery and cuts the chargers' plinths down to a kerb. A scenery
  cache from before this day still has them, and `build.mjs` refuses it: build once without `MALIBU_CACHE`.
- The game stops people and cars at the same rectangles as before. They reach at most 28 cm past a post, which is its plinth, and the island past a pump.
- The plug goes into the Model Y's own port, the front piece of the left tail lamp, as [Tesla's manual](https://www.tesla.com/ownersmanual/modely/en_ca/GUID-BEE08D47-0CE0-4BDD-83F2-9854FB3D578F.html)
  has it. The browser's port was 20 cm further forward and stood 10 cm off this body.
- Tesla's name is on the posts, as it is on the car. `"without": ["mark"]` in the place's file takes it off.

## Another station's prices

Change `pictures` in the place's file and draw them again, once for each pump:

```sh
python3 ~/anka-world/recipes/forecourt/fuel_dispenser/picture.py godot/regions/malibu_forecourt/pump-1 PLACE.json
```

`PLACE.json` is that pump's entry under `pictures`.

## Still wrong

- Nobody can fill up: there is no petrol car to drive. The pumps are for looking at.
- The cable is 7 to 10 m long because the bay lies along the posts and the port is on the far side. A real one is about 2 m, and cars back up to it.
- The port's door does not open, and the cable passes through whoever stands on it.
- The sides of the pump mirror the sky, although a canopy is over them.
- The pump's height is within about 5 cm: no drawing of it was found.
