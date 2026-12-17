# Dewey Street to Bubuey's

[Open the four matched views](/court.html) or [inspect the café bill](court/menu.png). The guest room takes its furniture cues from the listing. The garden façade and alley walls are interpretations. The gallery and aerial references in [DATA.md](../DATA.md) informed the court, parking, materials and planting. The wider neighbourhood retains the mapped street network and generated buildings. This is a local set of improvements, with no claim of surveyed façades or photogrammetry.

## What changed on screen

Chromium WebGL 2 with software rendering at 1200 × 760. These counts include the scene around the camera. They describe draw cost and do not predict laptop frame rates.

| Camera | Calls before | Calls after | Triangles before | Triangles after |
|---|---:|---:|---:|---:|
| Berkeley Street | 379 | 374 | 1,307,422 | 1,366,765 |
| Terrace | 308 | 335 | 1,004,466 | 1,132,949 |
| Desk | 352 | 359 | 1,254,864 | 1,278,708 |
| Dewey Street | 257 | 265 | 1,083,458 | 1,108,034 |

The terrace adds the most geometry. It includes a seated regular with a laptop, four tables, wall detail and foliage. The production JS went from 45,375.07 to 45,397.96 kB and from 29,055.83 to 29,064.90 kB gzipped. The standalone file grew from 45,997,492 to 46,021,746 bytes. Comparison images are separate from the playable build.

## Reproduce

- Run `node lab/daytime.mjs` for order options, repeat purchases, paid stop migration, a changed seating layout, invalid spacing, both directions of a tight turn and red-light braking at 24 and 60 simulation steps per second.
- Run `MORNING=1 node lab/north.mjs` for the drive from the rental to breakfast and the highway. The test reached 60 mph, stopped for Pier Avenue and reached the northbound route with $29.87, one receipt and no recoveries. This single run covers the opening drive. Traffic timing can vary.
- Run `APPROACH=1 node lab/north.mjs` for the isolated Pier Avenue walk phase and release.
- Run `PATIO=1 node lab/north.mjs` for table service, billing, a single sip, save, resume and return to the car with two sips remaining.
- For the four fixed views, run `mkdir -p /tmp/wanderlust-court` then `REVIEW=/tmp/wanderlust-court COURT=1 node lab/north.mjs`. Review against the PNGs in lab/court before updating the pairs. Run `node lab/companionReview.mjs --court` after the production build to assemble the gallery.
