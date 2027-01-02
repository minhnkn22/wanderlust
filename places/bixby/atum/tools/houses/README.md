# Houses from a survey

A map gives the outline of a house and rarely its height. A public laser survey has seen its roofs. From both, these three make the bodies of the real houses of a
street, and give them walls, windows and doors of a style that you write. Needs numpy, scipy, shapely, mapbox_earcut and Pillow.

```sh
python3 tools/measuring/lidar.py …                                    # the points, as for rocks and the ground: tools/measuring
python3 -m tools.houses.massing mass.json houses.json --sheets LOOK   # outlines and points to boxes with roofs
python3 -m tools.houses.tones along.json houses.json                  # the colour of each roof from an aerial photograph
python3 -m tools.houses.dress houses.json styles.json OUT             # records for addons/anka_world/fronts, and doors.json for entry_lights.gd
```

Each file says at its top what goes in and what comes out. 120 houses of a beach road took 13 seconds, then 50 for the colours, most of them for the photograph, then 3.

## In this order

1. **Outlines.** OpenStreetMap, or the footprints of the county. Take only the rings and an id. Tax rolls and addresses that come with them are about people: leave them where they are.
2. **`massing.py`**, then look at the `--sheets`: the heights that were seen, the boxes that were made, and how far one is from the other. A street of ordinary houses comes
   within 0.7 m of its roofs. `gone` for houses that were torn down since, `new` for those the map has not got, `keep` for a real tower.
3. **What the game already has.** Where a pier, a path or a house of your own stands, `open` keeps the survey away. `clear` keeps the pavement free. If your road is wider than
   the real one the houses in the way step back, and `moved` says how far. Up to a metre nobody sees. More means that the road is wrong.
4. **`edges`**: walls and hedges along the street, by [bounds.py](bounds.py). Give it a photograph with infrared, made ready like that for [growth.py](../landscape/growth.py), or it misses every clipped hedge: a laser takes one for a roof. Lay lines and
   outlines over the photograph before drawing any. `planting/hedges.gd` draws the hedges, `dress.py` the walls.
5. **`tones.py`**. The picture and the points may be years apart: a house younger than the photograph gets no colour from it.
6. **`dress.py`**. Its styles are those of [tools/fronts](../fronts/README.md) and a few words more, listed at its top. Pick the style by what was measured: height, roof, colour,
   size. `named` is for the houses that you have seen in a photograph you may use.

### Shops, offices and halls

`massing.py` finds every step of a roof, which is right for homes. A shop of one storey becomes thirty boxes that way, two metres wide, and no window fits on their walls. Give such a house `ring`, `holes`, `high`, `fronts` and `soil` in place of `parts` (`dress.py` has the words): one block
with straight walls. Ask the survey first whether it is one: Santa Monica takes those with seven tenths of the roof within a metre of one height, and finds 52 of 62. Styles are those of `tools/fronts`, with a `unit` of some seven metres for a row of shops, each with its own paint, window and name.

### Fronts that a camera comes close to

A front in one flat paint with outlines reads as a model however right its sizes are. Three things make it a wall:

- **The mesh says what the shader cannot know.** A house that is not `far`, or a whole street with `shaded: true` in its style, gives each point of its paint
  the height over its foot and the drop below the ledge above it, the place of its colour in the picture of the palettes, what the wall is rendered with
  (`skins`: `smooth`, `brick`, `stucco`, `boards`) and a seed of the house. Its glass is one quad a window that says its size, a seed, whether a lamp burns, and its kind.
  `row.build(mesh, houses, palettes, near=other)` puts those houses into `other`, and
  [architecture/painted.gd](../../addons/anka_world/architecture/README.md#paint-and-glass-for-a-street) shows them: two draws for a street.
- **`near`** lists the houses somebody walks up to: sashes with depth, rails of all their bars. `fixed` holds what was seen of one house on a photograph that may be
  looked at: `{"id": {"palette", "kind", "skin", "roof", "escape", "door", "ground", "awning"}}`. `skin_of` ties a palette to a skin (red paint is brick).
- **What is screwed to a front** (`fittings`: `pipe`, `meter`, `standpipe`, `plate`), doors in an alcove with a step (`recess`, `step`), garage doors of pressed
  panels, awnings, blocks under the cornice (`brackets`) and deeper reveals (`reveal`). `marks["garages"]` says where a driveway belongs.

`tests/terrace.py` builds two invented streets this way and two fitted houses, and reads the file back for the second coordinates and the colours.
A street of 43 fronts, all shaded, seven of them near, is 119,000 triangles and 1.2 MB.

## Houses that stand alone, each on ground of its own

Beside a country road there is no row and no level: one house stands above the road, the next below it, half of them under trees. `scattered.py` does all of the above for every house of a
map that [tools/streets](../streets/README.md) has built, in one go, and [onward](../../addons/anka_world/onward/README.md) shows them in place of the plain boxes of the town:

```sh
python3 -m tools.houses.scattered houses.json OUT --shifts            # which outlines lie beside their houses
python3 -m tools.houses.scattered houses.json OUT                     # points, bodies, colours, walls: all of it
```

1. **Ask for `--shifts` first.** Whoever draws a map from a picture taken at an angle draws what stands on a rock beside itself: by 5 to 7 m around a light station 100 m over the sea. What is right goes into
   the map's own `changes.json` as `shift`, and an outline that is wrong altogether as `outlines`. Where [straighten.py](../streets/straighten.py) writes that file they go into `changes` of its plan, or the
   next run forgets them. Then town, plants and houses agree. Build the streets again.
2. **Read what it says.** Of 358 houses beside 32 km of Highway 1 a survey saw 269 and two were measured by hand, off by 0.3 to 0.5 m in the middle. The others are under trees and get the stock house `unseen`.
3. **`given`** for the few that people know by sight and the points show well, but no rule makes right: a tower, a lantern on it. Measure them by hand in the points, not in a photograph.
   **`between`** names what `bounds.py` found along streets that climb. The walls then stand each on its own ground and are drawn with the houses; the hedges come along in `houses.json` for `planting/hedges.gd`. What is not two and a half times as long as it is
   broad is no hedge but a shrub: in Santa Monica 245 of 321 were.
4. **`choose` by `id`** where a group of houses has a look of its own: a station of white boards, a camp of concrete block.

An outline that is a circle, or several side by side, becomes as many towers with a flat roof or a cone (`rounds()` in `scattered.py`): tanks for water, and houses made of such tanks. The styles need a kind with `"body": "cone"`,
or the roof stays flat. `"choose": [{"round": true, "style": {"tank": 1}}]` is for those that are nothing but round. Corners of a house and a bay window lie on a circle as well, and are none: it takes seven points and half a turn.

The floor lies on the ground before the front, or a few steps higher. Uphill the wall is blind as far as the soil goes, downhill it goes on to the ground.
What is over 11 m (`most`) is taken for a tree.

**In a city** it works from the same plan: the town's own `slope` says how high each pavement lies. Give `most` for the tallest building, `wings` true, and `choose` by size, storeys and the street, since a city has shops, flats and halls side by side. The
town then needs `"houses": false` in its rules, or its plain boxes stand in front of the new walls. Their outlines stay in `walls.bin`, for whoever runs into them.

**Without a street map** it needs three things instead of `map` and `town`: `outlines`, a list of rings with an id, `ground`, a grid of heights from [ground.py](../measuring/ground.py) or read off what a game already draws, and `streets`,
the lines that houses look at. An outline may say its `use`, for `choose`.

**Where the country has large houses, shops and inns**, say three things more:

- `wings`: true. A house that bends is cut where it does, and each wing measured in its own frame. In one frame the second wing of an inn becomes a staircase of twenty boxes, each with a roof of its own. Look for it wherever a house has far more parts than its picture has roofs.
- `roofs`: {"steep": 0.6, "lean": 0.25, "eave": 2.3} for a coast of flat and low roofs. Without it a crown over an edge passes for a gable that rises a metre in a metre, with eaves at the knee and no room for a window. `eave` counts from the lowest ground that the house touches, where the survey is fitted:
  over a floor that stands higher up the slope the eaves come out lower.
- `most`: the height of the tallest house. A house of four storeys has shafts and machines on its roof, a few points of which are far off. It is taken all the same if the nearest nine tenths of them lie within 0.9 m, which boughs never do.

## A few houses that somebody stands before

`dress.py` writes records for a shader that draws a town's walls as cells. Before a house where a scene plays one sees that no window is set into its wall. `plain.build(mesh, house, base, look)` draws the same bodies from `massing.py`
as triangles: walls cut into squares so that baked shade can fall on them, casings, sills, panes seven centimetres deep, panelled doors, sectional garage doors, roofs with boards below and a fascia round them. `look` is listed at the top of
[plain.py](plain.py). `holes` leaves an opening for a room that is modelled on its own. [`yard.py`](yard.py) has what stands beside such a house and hangs on it. The meshes are those of [tools/kerbside](../kerbside/README.md),
and `tests/kerb_corner.py` tests them.

## A street of small houses with their true roofs

`massing.py` makes boxes, which is right for a survey of one or two points a square metre and for rows. A street of bungalows that somebody drives past, with the camera behind the car, needs more: hips, valleys, porches, and windows with sills.

```python
from tools.houses import homes, planes
found = planes.houses(x, y, z, ground, outlines)     # eight points a square metre or more. Every slope as a plane with straight edges, and the chimneys
drawn = homes.Drawn()                                # one for a square of the town
told = homes.draw(drawn, found[0], soil, dict(kind="bungalow", front=1, roof=("shingle", (.12, .11, .1)), wall=(.62, .58, .5)))
palette, picture = homes.paints([drawn])
drawn.write("homes.glb.bin", palette, picture.shape[0])
```

- `planes.py` takes the plane that most cells of a roof lie on, then the next, and cuts the house along its own walls and along the lines where two planes meet. `found[i]["true"]` says how much of the survey lies within 15 cm of the result: 0.94 in the middle of 81 houses of
  Santa Monica at 17 points a square metre. Take boughs away first, by the height that the map gives a house or by infrared. A house below 0.5 is a tree or hidden by one.
- `homes.py` puts walls below the eaves, a parapet round a flat roof, posts below a porch, and into the walls what `KINDS` says of a kind of house. Which kind, which side is the front, the paint and the gate of a garage are for you to say (`LOOK`), and so are porch, bay, shutters, awnings, brick up to the sills and the sides that another street runs by (`porch`, `bay`, `shutters`, `cloth`, `base`, `seen`). Only roofs, sizes and chimneys are
  measured, so call the rest inferred or invented.
- Two meshes a square: `base`, and `fine` for bars, gutters, vents and meters within some sixty metres. `architecture/homes.gd` draws them in at most three calls each: paint from one small picture of all colours, `roofing.gdshader`, and glass with rooms behind it.
- `told["outline"]` is where the house stands, its bay included. Give it to the town (`drawn` in tools/streets): then `homes.lacking(walls, outlines)` is what still belongs into `homes.json`, mostly nothing. Without such a town put all `walls` there, and `architecture/homes.gd` tells the ground.
- `planes.standing(shapes)` says which slopes belong to the house. The rest are bushes and bins.
- What `draw` tells of doors and gates is what [tools/streets/gardens.py](../streets/gardens.py) lays paths and drives from.
- 66 houses take 17 s with three processes, 850 triangles each from afar and 1,100 more from near, and 36 KB each in a packed download.

### Homes on piers

For a narrow home raised above the ground, pass these options to `homes.draw` with the measured roof and ground.

```python
look = dict(kind="mobile", skin="boards", overhang=0.12, eaves=True,
            skirt=("boards", (0.11, 0.23, 0.31)))
```

The preset puts the floor 0.62 m above the ground and spaces sliding windows along the sides. These are estimates. Set `eaves` for a fascia on a flat roof without a parapet. A `skirt` takes a finish and linear RGB colour. It adds panels and a trim strip to the existing base and fine meshes, leaving gate openings clear. The piers underneath are hidden and the crawl space is inaccessible. No extra material pass is required. See the flat and sloped fixtures in `tests/homes.py`.

## A house in a row

[`terrace.py`](terrace.py) draws what `plain.py` cannot: the house of an inner town of about 1900, of which one sees the front and little else. `terrace.build(mesh, plan, at, along)`
takes widths, storey heights, bays, windows, a ground storey and what hangs on the wall, all listed at the top of the file, and returns where the door, the porch's board and each window came to lie,
for a sign, a lamp and lit panes. Stand in the street and look at the house: `along` points to your right, and places along the front count from your left. `open` and a ground opening of kind `gap`
leave the wall out where a room is modelled on its own with [tools/interior](../interior/README.md). `sides` says how high each neighbour hides the party wall. `tests/terrace.py` builds three invented fronts
and checks that nothing is inside out, empty or outside the house's box, and that every window asked for is marked.

[`row.py`](row.py) writes such plans for a whole street: `row.plans(fronts, style, seed)` takes the `fronts` of a town's `buildings.json` (left end, right end, height, use, and the pavement's height at both ends)
and a style of the region: storey heights, how many metres of front one bay takes, how often a front is all bays, all plain windows or both in turn, what stands beside the door, how many fire escapes, the palettes.
`row.build(mesh, houses)` draws them into one mesh and names what takes paint after each house's palette (`wall@cream`); with `palettes=[...]` all paint is one finish whose texture coordinates point into a small picture, a column for each part (`row.PAINTED`) and a row for each palette, which made a street of nine palettes 40 draws instead of 200. A house keeps its plan while its id and the seed stay. Its floor lies on the pavement at its door;
further up the street an opening begins that much higher, and a garage is only put where a car gets in level. `detail` is "far" unless told otherwise: flat windows, rails of fewer bars, walls in one piece, about 2,100 triangles
a front instead of 7,800. `out: 0.32` sets the fronts as a skin before a town's own boxes, which then are the back of the rooms, the sides and the roof: cut the town's outlines back by as much.

Not yet: brick and shiplap as relief, corner houses whose two fronts belong together, steps up to a door on a falling street, a ground storey that steps with the street inside one long house.

A roof over a skewed plan is best measured by hand: draw the laser's heights as a picture, read eaves and ridge off it, and write three boxes. The fit of `massing.py` made nine of a bungalow with a wing.

## Far blocks of authored kit houses

[`far_blocks.py`](far_blocks.py) turns a kit of authored 3D buildings (detailed near mesh + solid hulls, `.glb` files with `mesh`/`solid` nodes, or declarative recipes via `build_kit_house()`) into one compact gzip-packed binary (`plain.bin`, 14 float32 per vertex) and index (`plain.json`) for [`architecture/blocks.gd`](../../addons/anka_world/architecture/blocks.gd).

```sh
python3 -m tools.houses.far_blocks art/city art/far      # writes art/far/plain.bin and plain.json
```

For each building it drops thin solids (`min_solid_dim`, 0.50 m) and tiny faces (`min_area`, 0.30 m²), culls interior faces and computes per-face sky occlusion with 40 Fibonacci hemisphere rays, probes the near mesh inward (9 samples per face, ignoring glass) for wall/roof linear colour and surface slice, and cuts detected window openings cleanly out of each facade polygon with zero coplanar overlap (no z-fighting in Forward+ or Compatibility). Uses `embreex` when installed and falls back automatically to pure NumPy raycasting. Requires only `numpy`.

## What is measured and what is not

Outline, height, roof and its colour, a low part before a high one, walls and hedges between houses are measured. **Storeys are counted from the height. What is a garage, windows, doors, finishes and the colour of walls are
guesses in the manner of the place.** Say so where the game says where things come from. For a house that people know by sight, read its front off a photograph
(`tools/fronts/read.py`) or build it on its own.

## Limits

- Boxes along the walls of the house. A skewed one becomes a few boxes, and so does a round one that is not `scattered.py`'s.
- A tree over a roof hides it. Such a house keeps the height that was seen around the tree, and one that is all under leaves is left out. What the laser finds on no map must show more roof than
  leaves, or it is a tree: of 17 such finds in Malibu ten were.
- A hedge under 0.75 m of breadth reads as a wall, and a wall that a hedge has grown over is not drawn there. Walls that run away from the street, between two yards, are not looked for.
- A pergola with a vine on it is a hedge.
- The ground is the street's level. On a steep hillside use `scattered.py`.
- `scattered.py` puts the floor of a house on one level. One built in steps down a slope stands on a high foot, and there are no piles, stairs or terraces.

`tests/houses.py` and `tests/anka_houses.gd` build two invented settings: a level row on a beach, and a village askew on a slope with steep roofs and a house on no map.
`tests/lone_houses.py` builds two more for `scattered.py`: a wooded hillside, and a plain whose map is wrong, and three round towers with a passage between them on another slope, and an inn that bends.
