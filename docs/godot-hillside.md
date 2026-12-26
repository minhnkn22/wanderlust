# The houses on the hill side of the highway

Across from [the row on the beach](godot-beach-houses.md) stood long blocks of the browser game,
the same few fronts again and again, on true footprints but with invented heights. The native game
now has the bodies of what is really there: shops, inns and flats beside the road, villas above
them, 202 in all, from the first bend to the last.

## What is real and what is not

| | Where it comes from |
| --- | --- |
| Where a house stands, its outline | Los Angeles County's building outlines |
| Heights and roofs of 191 of them, half within 0.54 m | the USGS laser survey of 2023, public domain |
| The colour of 187 roofs | the aerial photograph of 2022 by the US Department of Agriculture (NAIP), public domain |
| The hill they stand on | the game's own. From 40 m beside the road on half of it lies within 0.2 m of the USGS model, nine tenths within 0.6 m |
| Eleven houses below trees or newer than the survey | a stock height on the true outline |
| **What is a shop, how many storeys a height holds, windows, doors, balconies, finishes and the colours of walls** | **invented**, in the manner of the place. No house looks like the one at its address, and none is meant to |

Of the county's layer only the ring and the row number are asked for, and only they are in
`outlines.json`. It also holds addresses and tax data, which nobody needs here.

Moonbucks and its forecourt are ours, and the houses that really stand there are left out (`open` in
`survey.json`). Two outlines of a few square metres are left out by hand (`gone`), and one that
holds two houses is cut (`split`).

## How it is made

```sh
python3 godot/regions/malibu_hillside/make.py WORK ATUM_WORLD PROJECT/data
```

goes from the surveys to every file in that folder in 21 seconds and gives the same bytes each time.
It wants Atum World's #77 or later. The game itself is pinned to an older one, whose addon reads these records as they are.
`PROJECT/data` is that of a native build, for its hills. It uses `tools/houses/scattered.py` of Atum
World, with three words that this side of the road brought there: `wings`, for an inn that bends;
`roofs`, for a coast without steep ones; and `fewer`, for walls too short for a whole pattern of
windows. `style.json` lies over the styles of the beach and says what looks like what.

`node godot/fronts.mjs DATA`, a step of `godot/build.mjs`, makes room on both sides of the road.
On this one it takes out:

- the browser's houses, 40,000 pieces with those of the beach, and the walls one bumped into there
- bushes that stood on their balconies and terraces, more than a metre over the bare hill
- the timber fence wherever a shop or an inn looks at the road. It stays along the open hill
- plants that would stand in a house. A palm goes or stays as a whole. Some crowns had stood up to 5 m
  beside their trunks since the road was [made as wide as it is](godot-highway.md), and sit on them again

Their gardens stay. `beach_houses.gd` shows both sides, one instance each.

## What the game does with it

- Whatever comes nearer than 90 m to the middle of the road is as solid as it looks. Nobody gets further.
- Lamps burn over garages and doors at night, and rooms are lit.
- A trip saved where a house stands now goes on beside it.
- The pavement is free from end to end, and so is the way to the café.

`godot/tests/hillside.gd` holds all of this, and `godot/tests/roadside.mjs` what is left of the older sections:
nothing in the air, whole palms, walls for every house beside the road.

## Shops

79 shops have a name over the window, out of the 24 in [`malibu_shops/signs.json`](../godot/regions/malibu_shops/signs.json). **All of them are invented**, and
none of the real shops is shown. The letters are six free fonts, whose licences lie beside them and in the game's notices. The nearest two of one name
hang 169 m apart, and the test asks for 150, which is how far one reads along this road. Boxes of light and letters shine in the evening, painted boards do not.

By night lit windows of both rows light the pavement, hedges, cars and people before them (`fronts/glow.gd` of Atum World). The lamps are six times as strong as the
windows look, because a picture has to show a lit shop far darker than it is beside a road by night. Shops are lit more often than homes (`lit` in `style.json`).
At most 118 lamps burn at once in the views that were timed, and a frame takes 0.2 to 0.8 ms more with them, on an M2 Mac mini. By day there are none. The low setting (`economy`) goes without.
[Pictures](../records/runs/engines/shops/README.md).

## Cost

Whole frames got 0.4 to 1.8 ms shorter in six views, of 18 to 23 ms, on an M2 Mac mini at 1280 × 720. One frame more or
less is about 1 ms here, so it is safe to say only that nothing got slower. Meshes hold 369 MB instead of 400, textures
1,185 MB as before. [Numbers and pictures](../records/runs/engines/hillside/README.md).

## Known gaps

- No yard before any shop: the ground there is that of the hill, and bushes stand before some windows. The real ones have car parks.
- What stands in the shops is coloured boxes on shelves, not goods. Atum World has no pictures of goods yet.
- Light from windows has no shadow, so a wall or a hedge does not stop it.
- One round house has a flat roof. Atum World knows pointed ones by now, and this house has not been made again with one.
- Fronts of houses that people know by sight are not theirs. They need photographs that may be used.

## What is shared

`tools/houses` and `fronts/` are Atum World's. Here stay the outlines, the rules in `survey.json` and
`style.json`, and `fronts.mjs`, which takes houses out of the browser game's bake. A second game with
such a bake would be the reason to move it.
