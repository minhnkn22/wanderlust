# The Golden Gate Bridge from Fort Point: the facts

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

MLLW at San Francisco lies about 0.02 m and MHHW about 1.80 m above NAVD88's zero (I, from memory of NOAA station 9414290; to be read from NOAA before it is relied on).

**The roadway at midspan** hung 0.9 m lower on the day of the survey than the District's figure. The deck rises and falls with warmth and load by metres, so the laser is one day's truth and the District's the drawing's. The model follows the laser, as the slice asks ("within 0.3 m of surveyed samples").

**Clearance.** The District's own two numbers leave 13.7 m between the road's surface and the clearance line, and the truss is 7.6 m deep: the 220 ft are the promise to ships with the deck at its lowest and a traveller under it, not the steel's place on an ordinary day. The model's lower chord will stand where the laser has it. This is the one of the four numbers that the model will not meet within 1 %, and it is said here rather than bent.

## Shapes (M from the laser unless marked)

- **Road's surface**: 60.4 m at s −560, 66.3 at the south pylon, 74.9 at both towers, 81.65 at midspan; the whole line every 40 m in `measured.json` (`deck`).
- **Cable**, upper side: 230.6 at the towers' saddles, 86.1 at midspan, 72.2 at the pylons. Sag 144 m (I had 470 ft = 143 m in memory; the District prints none). 4.5 m above the road at midspan. Every 20 m in `cable_top`.
- **Truss**: lower chord 6.5 to 7 m below the road's surface, panels of half a hanger's step with a diagonal each (I, read from `laser_south.png`); 25 ft = 7.62 m deep (I). Lamp posts every 45.7 m (150 ft), 9 to 10 m above the road.
- **Towers**: two legs, middles 27.4 m apart, outer faces 35.3 m apart to 160 m. Along the bridge a leg is 13.8 m to the first strut above the road (121 m), 11.4 m to the second (160 m), 9.6 m to the third (192 m), 7.6 m above; across it is 7.6, 7.6, 5.5 and about 3.3 m, stepping on both faces. Struts above the road at 110–121, 149–160, 183–192 and 214–222 m, each deeper at the legs (corbels); below the road two panels of crossed bracing between 14 and 74 m. Ribbing on the struts and the legs' fluting: I, from HAER CA-31-11.
- **Pier** of the south tower: a block 19.7 × 40.7 m at 13 m, on a base, in an oval fender 47 × 90 m that stands 6 m out of the water. The north pier stands on the shore's rock.
- **South end**: pylon S1 at s −348 … −340, top 76.0 m; pylon S2 at −456 … −448, top 72.7 m; between them the steel arch over the fort, its top chord at 57.9 m under the road, the rib rising from about 8 m at the pylons to about 54 m at the crown (rib's own line still to be traced for the maker); viaduct on steel bents south of S2 to the anchorage housing at about s −640 … −700.
- **Fort Point**: brick walls with tops at 18 to 21 m on ground at 5 m, a court inside, the light on the roof; an apron at 5 m to its north and east, the sea wall dropping to the water at 0 m. Outline to be traced from the one-metre grid in step 3.
- **Bluff**: rises from the road at 5 m to 37 m within 80 m south of the fort.

## Colour

International Orange. The District prints only a formula for print: C 0, M 69, Y 100, K 6, and names the nearest paints (PMS 173, 174, Pantone 180, Sherwin Williams "Fireweed" SW 6328). Turned to sRGB by the plain rule this is `#F04A00`, which is brighter than the steel reads in any photograph. The paint's albedo will be set beside free photographs in Chrome and recorded as I.

## Not yet known

- The laser strip ends 260 m east of the bridge; Marine Drive east of that needs its own cut (step 3).
- Anchorage housings, the arch's rib and the pylons' stepped faces in detail: from the points and the HAER photographs in step 2.
- Tide datums from NOAA.

Nothing here is about people or private homes.
