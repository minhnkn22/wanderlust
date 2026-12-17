# The Pacific Dream

The optional Start the drive button puts the current traveler on Highway 1 at route metre 450. Use Directions to keep your position. The direct /?pacific preview starts with the default traveler and does not update automatic progress. Standard profile saves still work from the Travel menu. /?dream starts on the pier.

## Measured route

The integration test runs the live traffic, foot controller, inventory, streamed scenery and clock with 100 ms simulation steps. It suppresses presentation between samples. The highway leg finishes at 17,697.54 m, 8.12 m to the ocean side of the centerline. At the 85 mph setting the car stopped at 4:55 PM. The walk to a table took about 164 game simulation seconds and finished at 5:52 PM. Different cruise settings, traffic and service needs change these times. The earlier photographed arrival used a departure 26 game minutes later.

The route follows the existing highway survey. The new terrain covers the approach to the higher resolution Malibu strip. Vertical blending preserves existing road geometry. The public heights are around 8 m apart at this latitude. The boarding bay, route through the arch, service layout, rides and business details are authored. A direct match to every parcel or live road condition is outside this study.

## Comparison

Fixed cameras, Chromium with software WebGL 2 at 1200 × 760. The counters are renderer submissions including extra views. Traffic, pedestrians and the capture refresh schedule can change their cost. No laptop frame-rate claim. The comparison page’s renderer probe reported WebGPU unavailable in this environment. WebGL 2 remains the default.

| View | Calls | Triangles | GL error |
| --- | ---: | ---: | ---: |
| Landing before | 190 | 761,929 | 0 |
| Landing after | 177 | 703,178 | 0 |
| Umbrella before | 204 | 938,139 | 0 |
| Umbrella after | 221 | 867,514 | 0 |
| West rail before | 268 | 1,159,852 | 0 |
| West rail after | 286 | 1,073,064 | 0 |
| Tide & Tackle | 233 | 886,677 | 0 |
| Director | 300 | 1,751,050 | 0 |
| Cabin with mirrors | 494 | 2,099,706 | 0 |
| Daybreak delivery | 317 | 1,084,478 | 0 |
| Seated meal | 350 | 1,185,387 | 0 |
| Lifted cup | 309 | 1,185,149 | 0 |

The standalone grew from 54,325,271 to 55,007,243 bytes. Vite reported 30.31 MB gzip for the primary JavaScript. The 379,735-byte height field is zlib-compressed and held locally. Baselines are under lab/dream/before. See [the gallery](/malibu.html) for fixed views, followed by earlier studies.

## Reproduce

Restore the development mesh as described in README.md. Run from the project root.

```sh
node lab/pacificDream.mjs
npm run lab:pacific
mkdir -p lab/new-pacific
REVIEW=lab/new-pacific RENDER=1 node lab/north.mjs
REVIEW=lab/new-pacific DREAM=1 node lab/north.mjs
REVIEW=lab/new-pacific SUPPER=1 node lab/north.mjs
LOGIC_ONLY=1 npm test
npm run build
node lab/chapterReview.mjs
```

The pure checks include a translated and rotated table route for every table, a relocated shop with reordered stock, a second grid and both directions for the director. The shop test saves and reloads a float purchase before casting. The order test verifies a $14.00 subtotal plus 10% tip, one delivery and standing up with leftovers. Test starts preserve the default opening.

A full return test took a separate cold brew order, sipped once, walked the waypoints in reverse and boarded the original car at 6:58 PM. The 41 cm default arrival tolerance initially left the traveler just beyond chair range. The final waypoint now requires an interactable table. No purchase is automatic.

The full regression used LOGIC_ONLY=1 for the California suite, which skips its screenshot captures. The dedicated renders above ran separately. The first full-suite run preceded the final glass, material and guided-walk changes. The direct drive, ordering, equipment and camera tests exercise the newer build. Audio levels and laptop frame times still need hardware review.
