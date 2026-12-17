# Walking Malibu Pier

The pier uses the existing mapped axis at Highway 1 station 17,698 m. The local deck starts at Z = −7 m and ends at Z = 222 m. Y points up, +Z points to sea, +X is on the left while walking out. The gameplay stations, widths, names of the two offshore counters, existing service windows, seats, promenade and fishing range are preserved.

## Compare the architecture

These isolated software WebGL views use the same camera, fixed lighting, plain water and level ground reference across revisions. The empty background at the entrance isolates the structure from the highway. Use the full-world benchmark for the view from PCH.

| View | Earlier | Updated | Look for |
| --- | --- | --- | --- |
| Street side | [Entry](pierStudy/before/entry.jpg) | [Entry](pierStudy/after/entry.jpg) | Stepped enamel sign, white lookout, curved clay tile roof and gable restaurant |
| Cabana | [Shop](pierStudy/before/store.jpg) | [Shop](pierStudy/after/store.jpg) | Stripes, folded umbrellas, float rings and the display counter |
| Looking inland | [Deck](pierStudy/before/pier.jpg) | [Deck](pierStudy/after/pier.jpg) | Restaurant, low canopy, white timber pergola and outdoor furniture |
| Looking out | [Pavilions](pierStudy/before/towers.jpg) | [Pavilions](pierStudy/after/towers.jpg) | Chamfered upper floors, windows and portholes, balcony rails, lantern roofs, connecting gallery and flag |
| After dark | [Sign](pierStudy/before/night.jpg) | [Sign](pierStudy/after/night.jpg) | Letter illumination, light along the span and visible entrances |

## Field references

* [Pier operator, shopping](https://malibupier.com/shopping) and its [street photograph](https://cdn.prod.website-files.com/67bf8124e95083e50d8fbd99/689fa4e9315e966de6b29489_shopping%20hero%20photo.webp). The corner tower has a clipped plan, circular quatrefoil openings, red roof and narrow finial. A blue-and-white striped cabin sits below it.
* [Operator, inland view from the pier](https://cdn.prod.website-files.com/67bf8124e95083e50d8fbd99/68376d7577835e84176cc3e5_Blog%20Post%20Image_Malibu%20Is%20Open%5B63%5D.webp). The restaurant has a low gable with simple dark framed lettering and diamond sash, with an open pergola across the walkway. Rail-mounted lamps and picnic tops are visible in the foreground.
* [Malibu Pier Sign](https://commons.wikimedia.org/wiki/File:Malibu_Pier_Sign.jpg) supplied the stepped outline and three lines of lettering. The game suspends the cabinet above a two-post opening to keep the route accessible. The photographed sign stands to one side on three posts. Lighting represents a working installation.
* [Pier looking south](https://commons.wikimedia.org/wiki/File:Pier_looking_south.jpg), [Malibu Pier 02](https://commons.wikimedia.org/wiki/File:Malibu_Pier_02.jpg) and [2012 upper deck](https://commons.wikimedia.org/wiki/File:Malibu_beach_and_pier_2012_09.jpg) show the paired white towers, shallow hipped roofs, upper bridge and rail-mounted lamps. [Underside](https://commons.wikimedia.org/wiki/File:Malibu_beach_and_pier_2012_08.jpg) shows pier bents, alternating braces and closely spaced joists.
* The photographs inform original geometry and drawn signs. No photo pixels, web requests, commercial models or new texture files are used in gameplay. The original OSM-derived axis and existing Poly Haven scans retain the credits and terms in [DATA](../DATA.md) and [ASSETS](../ASSETS.md). The terminal tenants, stock, umbrellas and service areas are fictional. Structure dimensions, furnishings, finish, flag motion and night lighting are estimates from different years. New shore façades, picnic tops, connecting gallery and pergola are scenery. The existing Daybreak and Tide & Tackle counters remain interactive.

## Reuse and verification

The pier layout holds structural footprints in metres. Both drawing and collision consume the same building and post positions. The wall routine can face either axis and either side. The clipped lookout, twin pavilions and hipped roofs share a section builder. The upper gallery, balconies and pergola use the same rail detail. The truss and fixture generators place members in the pier frame. The timber and bench finishes reuse the existing scans. A different pier needs its own layout, width transitions, hierarchy of buildings and fit to the shore. The decorative pergola and stock displays have fitted dimensions, so checking clearances and signage from the intended cameras is still important.

Run the following commands from the repository root.

```sh
node lab/pierLayout.mjs
node lab/pacificDream.mjs
REVIEW=/tmp/wanderlust-pier node lab/pierStudy.mjs
```

The footprint test mirrors, moves and reorders the layout, then compares the contact field. The visual fixture also walks a radius through the centre every 10 cm, samples all promenade legs, and verifies vehicle exclusion and both counter contacts. It records WebGL errors and renderer submissions across six poses. To run the longer drink purchase, seating and save scenario, use `node lab/pier.mjs`.

The [earlier fixture](pierStudy/before/metrics.json) and [updated fixture](pierStudy/after/metrics.json) recorded zero WebGL errors across all six poses. The street view rose from 39 to 41 draw calls and 137,470 to 174,014 submitted triangles. The view toward the pavilions rose from 127 to 128 calls and 414,982 to 450,628 triangles. All views added one or two calls and roughly 36,000 submitted triangles. Combined gzip size of the pier modules rose from 11,853 to 20,892 bytes before production minification. These numbers measure this isolated fixture. They do not measure gameplay frame rate or hardware performance.
