# The room on Dewey Street, and the bend outside

The first place of the road trip: a guest room behind a house in Santa Monica, its porch and forecourt, and some 130 m of the street it
stands on. The story wakes the player here at 8:06.

It is somebody's home. Only what a public survey, a published aerial photograph or a passer-by shows is used of the street. The inside follows
pictures that the room's host has published, which the owner of this project asked to use as a reference. They were looked at and measured, and
are neither in this repository nor in the game, as a file, a texture or a colour picked point by point. No name, face, review, number plate or
personal thing is here, and none was sent anywhere.

## Making it again

```sh
PY=~/Wanderlust-native/tools/py/bin/python3; ATUM=path/to/Atum-World   # with tools/interior/guest.py
cd places/bixby
$PY sources/venues/sm_dewey/surfaces.py SCANS MAPS                              # 20 s: floor, wood, plaster, cloth, tile, stone, two pictures
$PY sources/venues/sm_dewey/room.py $ATUM MAPS game/story/places/sm_dewey       # 100 s, with "draft" 20 s: geometry, light, what mirrors see, sm_dewey.tscn
```

`SCANS` holds one folder for each scan of Poly Haven and ambientCG named in `surfaces.py`. Axes: metres, y up from the oak floor. Seen from the bed, -x is
out of the door and -z out of the window. The house stands 31.9 degrees off north.

| File | Has |
| --- | --- |
| `room.py` | Walls, openings, joinery, furniture and where each thing stands; the kit's `Scene` draws it |
| `build.py` | Sky, bake of its light and the lamps' (Atum World `tools/roomlight`), four small panoramas for what shines, `sm_dewey.tscn`, import settings |
| `surfaces.py` | Finishes, from free scans or drawn |
| `plan.py` | The street, traced in metres |
| `plants.json` | Four kinds of plants, grown by `tools/planting/grow.py` |

## The room: from which picture each part is

The pictures are called after what they show: bed 1 to bed 4, bath 1. The camera of each was solved from corners of the window, the door and the
ceiling, with a queen mattress (1.52 m), the 55-inch screen (1.21 m) and the door (2.03 m) as the measure. Laid over them, edges fall within
2 to 4 cm near the camera and some 8 cm at the far wall.

| Part | Size | From |
| --- | --- | --- |
| Room | 3.52 x 3.23 m, ceiling 2.50 | bed 1, 2, 3 |
| Entry in its recess, smoke detector | x -0.26 to 1.05, z 3.08 to 3.95 | bed 1, 3 |
| Room door with lever, lock and hook | 0.76 x 2.03 | bed 1, 3, 4 |
| Closet: two sliding doors, shelf, rail, hangers, organiser, shoe rack | opening 1.78 x 2.04 | bed 1, 2, 3 |
| Window of two sashes, wooden blinds | 2.09 x 1.30, sill at 0.80 | bed 2, 3 |
| Screen, vent, switch, outlets | 55 in, centre at 1.49 | bed 1, 2, 3 |
| Chest of four drawers | 0.82 x 0.50 x 1.04 | bed 1, 2, 3 |
| Bed, duvet, pillows | 1.67 x 2.15, headboard 1.00 | bed 1, 2, 3 |
| Table, task chair, lamp, tower heater | 1.00 x 0.60 x 0.73 | bed 1, 2, 3 |
| Tray table with vase, carafe and a red cloth | 0.45 across | bed 2 |
| Picture over the bed: its size and that it shows an elephant. The painting is our own | 1.02 x 0.78 | bed 2 |
| Ceiling lamp | 0.33 across | bed 1, 2, 3 |
| Bath: door, cabinet, mirror, bar of light, toilet, where they stand | cabinet 1.18 x 0.53 x 0.84 | bed 1, 3 |
| Bath: stone top, oval basin, tap, tiles with a dark course, glass, towels, bottles | | bath 1 |

**Inferred:** how deep the shower is and its fittings, the porch (x -1.80 to -0.38) and its ceiling, all backs of things, the light: sky through a window to
the north-north-west, no sun indoors at any hour. **Invented:** the alarm clock, the picture on the screen (our own Big Sur), the print in the bath.

## Sources and licences

| What | Licence |
| --- | --- |
| Oak, cherry, plaster, cotton, concrete, stucco: [Poly Haven](https://polyhaven.com/license) and [ambientCG](https://docs.ambientcg.com/license/), named in `surfaces.py` | CC0 1.0 |
| Tiles, stone top, basket, both pictures | drawn here |
| Leaves of the plants: ambientCG LeafSet013, 022, 024 | CC0 1.0 |
