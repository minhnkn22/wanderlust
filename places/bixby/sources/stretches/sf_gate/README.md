# The Golden Gate Bridge from Fort Point: the facts

## Marin approach · 31 December 2026

From Marine Drive, the older deck ended in mid-air. It stopped at 1,900 m along the laser axis with its last height taken at 1,880 m. The installed hills are only about 22 m high at that end of the straight line. The updated bridge follows the bend into the headland. This is the view from the approach below the bridge. The playable car continues into the city.

- **Measured alignment.** [marin.py](marin.py) projects both carriageways in the [retained survey](../../through/lane_ways.bin) into the original tower frame. The northbound way is 1557712986. The other direction uses 1557712987 and 1321812310. The straight part places the mapped midpoint about 1.5 m off the laser axis. Subtract that offset before fitting the bend. Use the mean of the last two projected stations for the landing, 2,046.901 m along the axis and 65.815 m west of it. These are coordinates in the model, not claims of millimetre accuracy. © OpenStreetMap contributors, [ODbL](https://www.openstreetmap.org/copyright). The north query, timestamp and original response hash are in [the lane record](../../through/lane_counts.json).
- **Measured height.** Keep all deck observations through station 1,920. The next and final level is 74 m, rounded from three central samples on the upper highway bench. The [seven readings](marin_elevation.json) include the actual raster bounds, source URL and hash. The service expanded the requested north and south limits to give square pixels. Map services and data available from U.S. Geological Survey, National Geospatial Program. [National Map terms](https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map).
- **Inferred structures.** The [District's description of the north viaduct](https://www.goldengate.org/district/district-projects/seismic-retrofit/phase-1/) gives four support towers and five spans between the N2 and N11 supports. The [historic evaluation](https://www.goldengate.org/assets/1/6/suicide-deterrent-historic-resources-evaluation-report.pdf#page=128) supplies the 175 ft nominal span length and approximate dimensions of the anchorage. Follow this spacing around the bend. The second pylon, anchorage, concrete end supports and the north cable tail are approximations. Set their feet from the installed 64 m grid. Check both possible cell diagonals at the footprint so that the rendered supports reach the hillside even where it differs from the survey.

The regional sheet owns the survey fit. Atum World bends the slabs, railings, trusses and lamps together before writing the same five mesh groups. The new model has 22,920 triangles and 5,093 strands. It takes 2,470,988 bytes, an increase of 133,440 bytes before compression. The towers, hanger count and main span measurements stay unchanged.

From the place root with the pinned tools installed, regenerate and check the model offline. For an independent elevation comparison, add `--raster /path/to/the/original.tif` to the last command.

```sh
python3 -I sources/stretches/sf_gate/sheet.py
PYTHONPATH=atum python3 -m tools.streets.suspension sources/stretches/sf_gate/bridge.json game/data/story/sf_fort/bridge
python3 sources/stretches/sf_gate/check_marin.py
```

## Earlier measurements

Slice 11 of `docs/end-to-end.md`. What is known about the bridge and the shore below it, before anything is built.
Each number is **M** measured, **I** inferred or **V** invented.

## Sources

| What | From | Licence |
|---|---|---|
| Lengths, heights, widths, counts, colour | Golden Gate Bridge, Highway and Transportation District, goldengate.org: "Design & Construction Statistics", "Bridge Features", "Exhibits: International Orange", the FAQ. Each page read once; numbers only, no text or picture kept | facts |
| Shapes of the steel and concrete, the shore, the fort | USGS 3DEP laser survey `CA_SanFrancisco_1_B23`, streamed and cut to the box by `fetch.sh` (64 million points; class 17 is the bridge's deck) | public domain (USGS) |
| How the parts look | HAER CA-31, 55 photographs on Wikimedia Commons (`Category:Golden Gate Bridge (HAER images)`). The record there holds photographs only, no measured drawings. Eight looked at, none kept in Git | public domain (Library of Congress, HAER) |

The Library's own site refused a script and was left alone.

## How

- `fetch.sh`: the points into the work folder (590 MB there; nothing raw in Git).
- `frame.py`: the bridge's own frame. `s` runs along the bridge from the middle of the south tower, north positive; `t` across, east positive; heights are NAVD88. The towers' middles are found from the faces of the legs between the second and third strut above the road, where nothing else stands. Writes `frame.json` and, in the work folder, a one-metre grid of the south shore.
- `measure.py`: the measures along and across. Writes `measured.json` and three elevations drawn from the points alone in `views/`: `laser_side.png` (1 m a dot), `laser_south.png` (0.3 m), `laser_tower.png` (the north tower from the front, 0.25 m).

## The District's numbers against the laser

| Measure | District | Laser (M) | Off |
|---|---|---|---|
| Main span, tower to tower | 4,200 ft = 1280.16 m | 1280.44 m | 0.02 % |
| Side span | 1,125 ft = 342.9 m | the cable meets the south pylon's saddle at s −340 to −348 | within 1 % |
| Width (between the cables) | 90 ft = 27.43 m | 27.43 m (−13.74 … +13.69) | 0.0 % |
| Tower above the water | 746 ft = 227.4 m | steel ends at 227.0 m NAVD88; lamps and masts to 231.9 (south) and 233.3 (north) | 0.2 % |
| Tower above the roadway | 500 ft = 152.4 m | 227.0 − 74.9 = 152.1 m | 0.2 % |
| Roadway at midspan | 270.9 ft above MLLW = 82.57 m | 81.65 m NAVD88 | 1.1 %, see below |
| Clearance | 220 ft = 67.06 m above MHHW | lower chord about 73 m above MHHW | see below |
| Hangers | every 50 ft = 15.24 m | 15.2 m | 0.3 % |
| Cable | 36 3/8 in = 0.92 m | too thin to size from the points | – |
| Roadway between kerbs, sidewalks | 62 ft = 18.9 m, 10 ft = 3.05 m each | deck edge to edge 28.7 m | – |
| Leg at its base | 33 × 54 ft = 10.1 × 16.5 m | 8.0 m across × 13.8 m along just above the pier, flaring below | I: the District counts the flared foot |

At San Francisco (NOAA station 9414290, Crissy Field, datums of 1983 to 2001, read from NOAA's own tables on 28 December 2026) mean lower low water lies 0.018 m, mean low water 0.364 m, mean sea level 0.969 m, mean high water 1.612 m and mean higher high water 1.798 m above NAVD88's zero (M). Decided by the lead on 28 December 2026: the bridge is built to the laser; the District's 220 ft of clearance are a promised least, and its 270.9 ft at midspan are those of another day's load and warmth.

**The roadway at midspan** hung 0.9 m lower on the day of the survey than the District's figure. The deck rises and falls with warmth and load by metres, so the laser is one day's truth and the District's the drawing's. The model follows the laser, as the slice asks ("within 0.3 m of surveyed samples").

**Clearance.** The District's own two numbers leave 13.7 m between the road's surface and the clearance line, and the truss is 7.6 m deep: the 220 ft are the promise to ships with the deck at its lowest and a traveller under it, not the steel's place on an ordinary day. The model's lower chord will stand where the laser has it. This is the one of the four numbers that the model will not meet within 1 %, and it is said here rather than bent.

## Shapes (M from the laser unless marked)

- **Road's surface**: 60.4 m at s −560, 66.3 at the south pylon, 74.9 at both towers, 81.65 at midspan; the whole line every 40 m in `measured.json` (`deck`).
- **Cable**, upper side: 230.6 at the towers' saddles, 86.1 at midspan, 72.2 at the pylons. Sag 144 m (I had 470 ft = 143 m in memory; the District prints none). 4.5 m above the road at midspan. Every 20 m in `cable_top`.
- **Truss**: lower chord 6.5 to 7 m below the road's surface, panels of half a hanger's step with a diagonal each (I, read from `laser_south.png`); 25 ft = 7.62 m deep (I). Lamp posts every 45.7 m (150 ft), 9 to 10 m above the road.
- **Towers**: two legs, middles 27.4 m apart, outer faces 35.3 m apart to 160 m. Along the bridge a leg is 13.8 m to the first strut above the road (121 m), 11.4 m to the second (160 m), 9.6 m to the third (192 m), 7.6 m above; across it is 7.6, 7.6, 5.5 and about 3.3 m, stepping on both faces. Struts above the road at 110–121, 149–160, 183–192 and 214–222 m, each deeper at the legs (corbels); below the road two panels of crossed bracing between 14 and 74 m. Ribbing on the struts and the legs' fluting: I, from HAER CA-31-11.
- **Pier** of the south tower: a block 19.7 × 40.7 m at 13 m, on a base, in an oval fender 47 × 90 m that stands 6 m out of the water. The north pier stands on the shore's rock.
- **South end**: pylon S1 at s −348 … −340, top 76.0 m; pylon S2 at −456 … −448, top 72.7 m; between them the steel arch over the fort, its top chord at 57.9 m under the road, a rib of two chords with crossed bars between: the lower springs at 11 m and crowns at 44.5 m, the upper runs from 34.5 m to 49.5 m, posts every 7.7 m up to the truss; the cable's tail runs down through this span into the housing; south of S2 the anchorage housing, concrete to 54.5 m on its east side right under the truss (s −519 … −465), then the viaduct on steel bents.
- **Fort Point**: brick walls with tops at 18 to 21 m on ground at 5 m, a court inside, the light on the roof; an apron at 5 m to its north and east, the sea wall dropping to the water at 0 m. Outline to be traced from the one-metre grid in step 3.
- **Bluff**: rises from the road at 5 m to 37 m within 80 m south of the fort.

## Colour

International Orange. The District prints only a formula for print: C 0, M 69, Y 100, K 6, and names the nearest paints (PMS 173, 174, Pantone 180, Sherwin Williams "Fireweed" SW 6328). Turned to sRGB by the plain rule this is `#F04A00`, which is brighter than the steel reads in any photograph. The paint's albedo will be set beside free photographs in Chrome and recorded as I.

## The bridge alone (step 2)

`sheet.py` writes `bridge.json`, the sheet of measures for Atum World's `tools/streets/suspension.py` (engine branch `feat/golden-gate`), with M, D, I or V beside each number, and prints how it keeps to the District and to the laser:

| | Sheet | District | Off |
|---|---|---|---|
| Main span | 1280.44 m | 1280.16 m | +0.02 % |
| Side span | 343.0 m | 342.9 m | +0.03 % |
| Between the cables | 27.43 m | 27.43 m | 0.0 % |
| Tower above the water | 226.98 m | 227.38 m | −0.18 % |
| Tower above the road | 152.08 m | 152.40 m | −0.21 % |
| Hangers apart | 15.24 m | 15.24 m | 0.0 % |
| Road at midspan above MLLW | 81.63 m | 82.57 m | −1.14 % (the laser's day, see above) |
| Lower chord at midspan above MHHW | 72.45 m | 67.06 m promised | +8 % (see above) |

The road follows the laser's samples exactly (every 40 m, straight between). The cable follows the laser within 0.83 m at its worst place (0.16 m rms in the main span). 127 places with hangers on each side, 254 in all (District: 250 pairs).

Built: 20,700 triangles and 4,400 strands in one file of 2.1 MB. In Chrome (WebGL 2, 1280 × 720), the bridge alone over a plain sea, 4 spots × 3 hours: at most 19 draws, 47 MB of graphics memory, 16.7 ms at the median; the page's own pack travels as 1.7 MB, 10 MB with the engine. `views/chrome.jpg` is the sheet (rows: from the fort, under the arch, from Marine Drive 420 m east, from the shore 1.5 km east; columns: 8:06, 18:54, 22:00), `views/chrome_numbers.json` what each cost.

**Flicker.** Two pictures of the far view a step of 0.4 m apart, subtracted: of 40,000 dots among the hangers 10, 25 and 0 differ by more than a tenth of full brightness at the three hours. The first build, with boxed bars seen from 1.5 km, had 622 such dots in the picture; with strands for them it has 143, at the edges of solid things.

**Beside photographs** (`views/beside.jpg`), from Marine Drive east of the fort, the sun set as on the photographs' days:

| Kept as evidence in `views/photos/` | Author | Licence | Source |
|---|---|---|---|
| `fort_point_view_caryxz5_cc0.jpg` (25 November 2022, 9:52) | CaryXz5 | CC0 1.0 | commons.wikimedia.org/wiki/File:Fort_Point_View_of_Golden_Gate_Bridge.jpg |
| `gg_ftpoint_bridge_2_david_ball_cc_by_2_5.jpg` (30 December 2006, the last light; 48 dots cut off its left edge) | David Ball | CC BY 2.5 | commons.wikimedia.org/wiki/File:GG-ftpoint-bridge-2.jpg |

Neither is part of the game. What the pair shows still to be wrong: the camera stands some tens of metres from the photographers' spot (the shore is not built yet, so nothing says where it is); the anchorage housing is one plain block where the real one has piers and openings; the steel is a little lighter and more orange than in the photographs; the legs have no cells and rivets. No fort, shore, headlands or city yet: step 3.

How to make them again:

```sh
python3 -I sheet.py
ATUM=<atum-world on feat/golden-gate> WORK=<scratch> GODOT=<godot 4.7.2> TEMPLATE=<web_nothreads_release.zip> sh views/page.sh
ATUM=... node views/chrome.mjs $WORK/webpage OUT fort,under,drive,far,far_step 8.1,18.9,22
QUERY='?declination=-21' ATUM=... node views/chrome.mjs $WORK/webpage OUT shore 9.9,16.4
```

**Fog.** The rig's `haze` (tried at 1.0) thickens the air evenly and does not lay a bank at the deck. Fog with the towers standing out of it needs a layer with a top, which is step 3's to find in the engine's weather or to add there.

## The place (step 3)

Fort Point is one stretch of open country as `atum/tools/landscape` makes them, in `game/data/story/sf_fort`, so the engine's road brings its ground, streets, sea, hills and sound as it does on Highway 1. The place's own things, the bridge, the fort and the lights, are `game/story/places/sf_fort_point.gd`.

| Step | Tool here | From | Gives |
| --- | --- | --- | --- |
| Map | `atum/tools/streets/fetch.py` | OpenStreetMap by Overpass, box 37.8058, -122.4813, 37.8132, -122.4681, 28 December 2026, ODbL | `map/map.osm` |
| Laser | `fetch.sh`, `fetch_east.sh`, `grid.py` | USGS 3DEP CA_SanFrancisco_1_B23, public domain | `WORK/place.npz`: ground, tops and classes every 0.5 m, in metres east and north of 37.8105 N, 122.4770 W. No raw points are kept |
| Ground | `ground.py` | the grid; the bed from CoNED of the USGS (2017, 1 m, public domain) | `map/heights.npz` every 2 m and `map/frame.json`. Land is the laser's (M). The bed is CoNED's in 39 % of the sea (M) and deepens from there by 0.15 m a metre to -22 m (I): the channel is far deeper, and nobody sees its floor |
| Streets | `map/rules.json`, `map/changes.json`, `atum/tools/streets/build.py` | the map | Long Avenue down from Lincoln Boulevard, Marine Drive along the sea wall and the loop before the fort: 4 streets, 8 lanes, with `land.bin`. Everything else of the map goes. Lanes of 10 ft (I, from the laser's road) |
| Plans | `plans.py` | Microsoft's Planetary Computer | `aerial.json` (NAIP of 29 May 2024, USDA, public domain), `colour.json`, `far_ground.json` (USGS 3DEP at a third of an arc second), `far_photo.json` (Sentinel-2 of 14 July 2026, a day without fog; contains modified Copernicus Sentinel data 2026), `far.json` |
| Colour, hills | `atum/tools/measuring/aerial.py`, `ground.py`, `atum/tools/landscape/colour.py`, `far.py` | those plans | `fort_point/ground.webp`, `fort_point/far.*`: the Marin headlands, Angel Island, Alcatraz and the city out to 24 km |
| Bridge | `sheet.py`, `atum/tools/streets/suspension.py` | above | `bridge/` |
| Fort | `fort.py` | the map's outline of the fort and its yard (relation 5504536), heights of the laser | `fort/`: 3,966 triangles. Outline and heights M; 88 windows on the land face, 66 gun ports towards the water, the gate, the granite bands and the brick's colour I, counted and judged in the two free photographs. The yard shows its three tiers of casemates as dark openings 4.9 m apart, and the light on the roof is an iron tower of 27 ft on four legs with its gallery and lantern (both I) |

| Shore | `shore.py`, `atum/tools/measuring/stones.py` | the laser's edge of the land, its points between the water and the road | `shore/`: the wall where the tipped slope ends and the ground lies level (4.7 to 5.5 m, M): 601 m of it, a face of masonry, a coping, a strip of asphalt of 3.6 m, 200 stout posts 3 m apart and 0.85 m high with a heavy chain (I, from CaryXz5's photograph). 9,171 boulders as rows for the engine's scanned stones (`assets/stones/boulders`, Poly Haven, CC0), dark where the tide wets them: 1,502 as the laser saw them, each with its place, size and turn (M, kept in `map/riprap.json`), the smaller ones between them, those under water and 26 that stand alone made up from a seed (V) |
| What the photograph painted | `paint.py` | `map/heights.npz`, `map/deck.png` | `fort_point/ground.webp` out of colour.py's picture: the sea one calm colour, so that only the engine's swell breaks; the bridge and its morning shadow taken off the land; the toll plaza's paving on the bluff taken for ground; paving by the water darkened to what asphalt reflects. The engine has no tool that calms a photographed sea: this is local, and would go into `colour.py` with a second place that needs it |
| Plants | `ground.py` (`map/high.npz`), `growing.json`, `atum/tools/landscape/growth.py` | the laser's highest return over its ground, the photograph's green | `fort_point/growth.*`, `floor.webp`: 524 trees where the laser saw crowns, each its height (M), all taken for Monterey cypress (I), and scrub on a tenth of the ground, all of it coyote brush (a second kind would be a second picture of leaves in memory). The small white house by the cypresses is in `fort.py`: 5 by 9 m, eaves 3 m, ridge 4.6 m (M, the laser), white with a red roof (I). Drawn from `assets/plants/big_sur`, which Highway 1 has |
| Cars | `cars.py` | the road's line, the laser's level strip beside it | `fort_point/parked.json`: 6 cars along the last straight before the fort (V; that cars stand there is in both photographs) |

### The steel by numbers (second pass)

`views/sheets.py` measures the south tower's steel in `views/place_beside.jpg`, in both photographs and in the game's two pictures from the same spots: the brightest quarter of it, its middle and its darkest quarter, each as hue, as red over green in linear light (how pure the orange is) and as brightness beside the sky next to the tower. With the first pass's paint `#a8351f`:

| | hue lit / middle / shaded | red over green | beside the sky |
| --- | --- | --- | --- |
| CaryXz5, morning | 15 / 14 / 13 | 2.8 / 3.2 / 3.3 | 0.99 / 0.81 / 0.47 |
| game, 9.9 h | 15 / 15 / 13 | 3.8 / 4.4 / 6.5 | 0.84 / 0.69 / 0.50 |
| David Ball, last light | 10 / 7 / 3 | 4.0 / 4.0 / 3.9 | 0.47 / 0.22 / 0.10 |
| game, 16.4 h | 14 / 14 / 3 | 6.3 / 7.4 / 8.8 | 0.37 / 0.25 / 0.08 |

What this says. The game's steel was never lighter than the photographs': beside its sky it is as bright or darker. It was purer: up to twice the red over green, most of all on shaded faces, and that is what reads as too orange and too light. The hue was right in the morning.

- **The paint.** `#a8351f` has eleven times as much red as green. No face in either photograph has more than 4.4 times. The District's print formula turned to sRGB (`#F04A00`, 12.8 times) is purer still: it describes ink on paper, and paint that has stood in salt wind chalks. The paint is now `#8a3d2e` (5.5 times, hue 10, a fifth darker; I, from these two photographs). With it the morning reads 3.2 / 3.4 / 4.3 against the photograph's 2.9 / 3.3 / 3.5, hue 16 / 16 / 12 against 16 / 14 / 12, and 0.80 / 0.73 / 0.50 beside the sky against 1.00 / 0.82 / 0.46 (`views/place_numbers.json`, `_steel`).
- **The light.** In the morning the rig's sun and sky do what the photograph's do. At the last light they do not, and the paint was not bent to hide it: the game's steel stays 4 to 7 degrees more orange (15 / 13 / 6 against 10 / 6 / 2) and purer (6.2 / 6.7 / 4.7 against 4.4 / 4.2 / 3.9), and its brightest faces are darker beside the sky (0.31 against 0.48). In David Ball's picture the sun is nearly down and the tower's east faces are lit by a wide pink sky; the rig lights them with a deep orange sun from low in the south-west and a blue-grey sky that carries no afterglow. That is the rig's sky at dusk, an engine matter (`lighting/light_rig.gd`), and is left for the lead.
- Not known: how much of the photographs' greyness is the air of half a kilometre, the gloss of the paint under a bright sky, or the cameras. A measured colour of the real paint would settle it; the District publishes none, and the swatch of the paint it names nearest (Sherwin Williams "Fireweed") could not be read from the maker's page.

After the lead looked at step 2 the sheet changed: steel `#a8351f`, a little darker and redder; the south tower shows the seams of its cells (42 in wide, D; plates of 35 ft, I); the anchorage steps in twice towards its top, shows its pours in two greys and upright strips on its sides (I, from the photographs; its box M). In the second pass the strips went and the two greys came close together (`#a39b8c`, `#9d9585`): the housing is plain pale concrete in both photographs, and the strips with the bands had made a grid of panels.

`game/data/story/sf_fort/place.json` has the sea: still water at mean sea level, 0.97 m (M, NOAA); a swell of 0.4 m and 60 m from the west and the bay's silt in its colour (I, by eye beside the photographs). The aerial photograph shows cars as specks and no person; nothing of it tells who was there.

The town tool needs `npm ci` in the engine's `tools/streets`; the pinned copy in `atum/` has none, so `build.py` was run from an engine checkout.

### In Chrome (28 December 2026, after the second pass)

`views/place.gd` shows the place without the story: the stretch on the engine's road and `sf_fort_point.gd` beside it. `views/place_page.sh` makes its page, `views/chrome.mjs` asks it for pictures, `views/sheets.py` lays them out: `views/place_chrome.jpg` (six spots at 8.1 h, 18.4 h and 22 h: the wall, the heap, before the fort, the road with its cars, under the arch, from the car), `views/place_beside.jpg` (the two photographs, and below each the game from the photographer's spot at its hour, with a lens that sees as much) and `views/place_numbers.json`.

| | Measured | Budget |
| --- | --- | --- |
| A frame, median, 1280 by 720 | 16.7 to 31.3 ms at the eighteen pictures of `place_chrome.jpg` on the Mac mini that builds it (Chrome, WebGL 2, no threads): 16.7 to 20 at four spots, 23 to 31 at the wall and the heap at dusk and at night. Right after loading, the first spot shows 71 ms and more while the ground still comes in | 33 ms on a MacBook Air M2: not measured on one |
| Draws | 37 to 488 | 600 |
| Graphics memory | 247.9 to 250.0 MB | 250 MB |
| Triangles | 0.64 to 4.17 million: the sea's sheet, the far hills, 9,171 boulders, 524 trees and the scrub | |
| The place's own files | 8.7 MB in `game/data/story/sf_fort`: fort_point (streets, land, hills, plants) 4.2, bridge 2.2, shore 1.9, fort 0.4 | 40 MB more to download |
| With it, from the engine's shelves | boulders 5 MB (new to the game), the coast's plants 17 MB and two cars 9 MB (both in this game's `assets` already; whether the story's page has them by the time one reaches Fort Point is the page's matter) | |
| Ready | 7.8 s from a local server | |

How it came inside the budget, which it did not at first (336 MB, 819 draws):

- Pictures that are read at run time are packed for the graphics card, as the engine does it for a browser (`pictures_pack.gd`): the boulders', the plants', the fort's brick. 336 to 259 MB.
- The plants' picture for those that stand far off is halved at packing (768 by 1280): 251 MB. One kind of scrub, not two: 250 MB. It is at the limit, with nothing to spare.
- Boulders are drawn in squares of 48 m to 320 m (were 24 m to 500 m), and stand on a layer that the towers' floodlights and the glow under the deck leave out: in a browser every light draws all it may touch once more. 819 to 488 draws.
- A third model of car changed nothing and is gone all the same.

The page itself is 222 MB (146 MB travel as 87), since it brings the engine, five scans of the ground, the plants, the boulders and two cars whole; in the story those are there already or come as parcels.

### Still wrong or missing

- Beside the photographs (`views/place_beside.jpg`): at the last light the steel is more orange and purer than David Ball's, and its bright faces darker: the rig's dusk, see "The steel by numbers". The chain is a smooth rope, not links. Posts are plain tapered blocks without the photograph's iron caps and rust. The asphalt is dry: CaryXz5's is wet from spray and mirrors the sky. The scrub is the bright green of a photograph of May, where both pictures of December show dark green. The game's sky has no cloud. The arch has no sheeting over it, which David Ball's shows (works of 2006) and CaryXz5's does not.
- Surf: the sea's own, a white sheet over the shallows that comes and goes with each crest. It does not run up single boulders or throw spray over the wall.
- The wall's strip of asphalt lies up to 0.2 m over the ground, which the game draws every 2 m, with a skirt on its land side: a walker steps through its edge. Before the fort the ground between road and wall is the photograph's paving darkened, not asphalt with a kerb.
- Six cars, two models, one behind the other on the bay side of the road (V). Where cars really stand was not read off the photograph, which `colour.py` has cleaned of them.
- All trees are one kind, and the pack's cypress is a stand-in from Highway 1: a few of them are the tall narrow form, which the bluff does not have. Eucalyptus and pine are not told apart. The house has no windows or door and nobody is kept out of it.
- The fort's yard is dark openings without arches or stairs; the bastions have no quoins; the light's height is recalled, not read.
- No fog (a step of its own in the engine), no people, no Warming Hut, no wharf: the wharf is a spit of land, as the laser's ground has it.
- On the bluff the toll plaza is ground colour without buildings, and where its paving was the colour is smooth.
- The engine has `shade` and `bridges` in `colour.py` for shadows and for bridges that the map knows; here the bridge is not in the map (it is built from the laser), so `paint.py` uses the laser's own outline of the deck. Nothing in the engine calms a photographed sea; `paint.py` does it for this place.
- Floodlights and the glow under the deck are set by eye.
- In the story: `tests/story.gd` passes with the second pass (STORY OK, 131 checks, 28 December 2026; `python3 engine.py` finds the pinned engine untouched). Not run: `trip`, `saves` and the other checks of `tests/checks.json`, the regression suite, the production build, and the story's page in a browser. There the numbers above do not hold until `tools/story_web.py` packs the new parcels' pictures as `views/place_page.sh` does (`docs/story-slice.md`): unpacked the place takes 336 MB. Nothing was measured on a MacBook Air M2; on the Mac mini the heap at dusk and at night takes 30 to 31 ms, close to the 33.

## Not yet known

- The laser strip ends 260 m east of the bridge; Marine Drive east of that needs its own cut (step 3).
- The northern roadway alignment has been fitted. Support shapes and the internal arrangement of the anchorage are still inferred.
- Tide datums from NOAA.

Nothing here is about people or private homes.
