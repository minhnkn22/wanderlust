# The kerb of a street that somebody stands on

(Which cars park along a kerb is found by [tools/measuring/kerbside.py](../measuring/kerbside.py), another thing.)

[tools/streets](../streets/README.md) builds the streets of a whole town. This draws one corner of it as seen by somebody on foot, from a plan of a few lines traced over an aerial photograph: paint that lies on the road's
own height, posts, poles with their wires, lamps, and with [plain.py](../houses/plain.py) and [yard.py](../houses/yard.py) the houses behind. Everything goes into one mesh by finish, with its light baked into the points, so that
a bend with fourteen houses costs a browser about eighty draw calls and no shadow map. Needs numpy, scipy, mapbox_earcut, and embreex for the light.

```python
from tools.kerbside import light, paint, things
from tools.kerbside.mesh import Mesh, write

m = Mesh()
kerb = paint.curve([(-60, 12.9), (-40, 9.6), (-20, -1.0), (0, -9.5)])      # metres, x east, z south, the road on its left
paint.ribbon(m, "paint.green", paint.stretch(kerb, (-41, 9.9), (-31, 5)), 0.45, 2.05, height)
paint.buffer(m, "paint.white", kerb, 1.35, 2.15, height)                   # two lines and the bars between them
paint.cyclist(m, "paint.white", at, ahead, height)
things.flex_post(m, x, y, z)
seats = things.pole(m, x, y, z, 18.9, arm=(1, 0), arms=((18.6, 2.6), (16.6, 2.4)))
things.wire(m, seats[0][0], others[0][0])
rays = light.Rays(triangles, latitude=34.0, declination=-10.0, hours=(8.1, 12.5, 16.8))
write("corner.glb", {"Corner": [(name, p, n, uv, faces, rays.light(p, n)) for name, (p, n, uv, faces) in m.merged().items()]})
```

`height(points)` gives the ground at an array of (x, z). A finish is only a name: the game gives it colour and roughness.

| File | What it draws |
|---|---|
| [mesh.py](mesh.py) | Sheets, faces, boxes, bars, round things and filled outlines, joined by finish and written as glTF. A point may carry more than its two map coordinates: columns 2 and 3 are written as a second layout (`UV2`), 4 to 7 as a colour, for shaders that are told things by the mesh. `plain(merged, colours)` folds all finishes of one plain colour into one surface whose points carry it: one draw instead of twenty, in the picture and in every shadow map |
| [paint.py](paint.py) | Lines, dashes, the hatched strip beside a cycle lane, arrows, the cyclist. Sizes follow the American manual for signs and markings (MUTCD, a federal document that anybody may use) |
| [things.py](things.py) | Posts that give way, wooden poles with cross-arms and insulators, transformers, wires that sag, street lamps. For a town's street: `strip` (kerb paint, a mended trench), `cover` and `lid` (iron in the road, boxes in the pavement), `apron` (a driveway over the kerb), `hydrant`, `parking_meter`, `sign`. What lies takes a `height(x, z)` of the ground it lies on. `tests/kerb_things.py` lays them on a hill and in a level yard |
| [rails.py](rails.py) | Rails and low walls along a line: a balustrade with round-headed openings, a barrier, bars of steel. Bridges for people, whose ramps may wind, and for trains, on columns or on earth between two walls |
| [light.py](light.py) | The sun of any three hours and the open sky at each point |

## What was learned

- **Lay every line over the photograph before building on it.** Half a metre is easy to reach by eye at 0.3 m a pixel, and the laser shows kerbs, poles and the roofs under trees.
- **A laser sees poles, not wires.** Look for returns more than ten metres high in a square of a metre. Join the poles by their cross-arms' direction.
- **Shadows need a finer ground than the picture does.** The drawn ground had a point every metre, and its edge threw teeth over the bank behind it. Give the rays the survey's own grid.
- **Three hours are enough for a story of one day** if the shader blends them. For a sun that wanders freely use shadow maps.
- **Shade is lit from below as well.** Walls that see only the sky came out nearly black beside a sunlit yard. `wall` and `ground` in `Rays` are what comes back.

- **A hole under a bridge is not closed from its rim.** The laser saw a freeway and nothing of the street below it. Filled in from what was measured round it, the street wore a hump of nearly three metres, for half of the rim was the freeway's. Close it along the street alone.
- **Measured places and drawn kerbs disagree by a metre.** Every third pole came to stand on the drawn asphalt, most in narrow alleys, and a signal stood in a lane. Keep what is measured, step behind the kerb where the drawn road runs over it, and let a car drive the whole way by itself among everything that is hard: it finds in seconds what no picture shows.
- **Poles tell which of them share a wire.** A wire runs square to the cross-arms that carry it. Two poles whose arms look at each other within a span have one between them; the rest have none.

## A whole street

```sh
python3 -m tools.kerbside.street PLAN.json TOWN OUT       # TOWN: what tools/streets built. OUT: street.glb.bin and street.json for addons/anka_world/kerbside/street.gd
```

PLAN has places in the metres of the town, and each list may be missing: `poles` ({"at", "along": the way of its arms, "high", "arms": [[height, breadth], ...]}), `wires` (pairs of poles), `lamps` ({"at", "to": below its head, "high"}), `stops` ({"at", "to": whom it looks at, "all"}), `buses`
({"at", "to": the road, "canopy", "bench", "bin"}), `bins`, `hydrants`, `decks`, `rails`, `footbridges` and `viaducts`, whose keys stand at the head of [street.py](street.py). `tests/kerb_street.py` has a plan with everything in it.

For a bridge with sound walls, a deck can specify `"joints": 0.05` and `"panels": {"long": 7.3, "wide": 0.02, "foot": 0.81}`. All dimensions are in metres. Joints mark the ends and each row of columns. Wall panels are spaced evenly between joints at approximately the requested length. The foot is a concrete plinth. Omit either option where the survey gives no reason to use it. The seams are shaded strips on the existing mesh. They add triangles, keep the same draw calls and leave the driving surface and collision walls continuous. The two bridge fixtures in `tests/kerb_street.py` check a straight and a skewed deck.

`python3 tests/kerb_corner.py` draws a bend in California and a straight quay in the dark of a northern winter and checks both.
