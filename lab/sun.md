# Santa Monica to Point Mugu

Use Travel and open the outings list. The two routes beneath the mile slider
also work as direct starts. `?coast=north` begins near the Santa Monica
highway entrance in the afternoon and heads to Point Mugu. `?coast=south`
starts beyond the rock in the morning and aims for Santa Monica. Add
`&view=driver` to start behind the wheel. Query starts leave the normal
trip snapshot alone. Starting a drive from the menu in a regular session
counts as travel in that session.

## Evidence

Matched WebGL captures in Chromium with software rendering, 1280 × 720.
The same fixed lens, station, view, time and seed are used for each pair.
Calls and triangles are frame counters. No device frame rate was measured.
Open `dist/sun.html` for the photographs, credits and image sliders.

| Camera | Calls before | Calls after | Triangles before | Triangles after |
|---|---:|---:|---:|---:|
| bayRun | 187 | 187 | 1,033,953 | 935,933 |
| topanga | 182 | 130 | 704,096 | 664,614 |
| lasTunas | 173 | 148 | 552,982 | 485,413 |
| surfLine | 290 | 290 | 1,409,774 | 1,409,774 |
| corral | 184 | 132 | 574,406 | 524,012 |
| zumalight | 132 | 132 | 475,468 | 478,376 |
| castlerock | 179 | 214 | 1,185,102 | 1,139,058 |
| county | 135 | 177 | 567,552 | 593,938 |
| thorn | 181 | 181 | 513,096 | 545,592 |
| muguBend | 143 | 137 | 876,289 | 888,789 |
| bayReturn | 162 | 162 | 480,988 | 519,574 |
| grazing | 164 | 164 | 439,636 | 481,338 |
| surSouth | 119 | 161 | 386,660 | 414,150 |
| Mean | 172 | 170 | 707,692 | 698,505 |

The first trial put a group of near-range scanned shrubs on every exposed
bank. That increased the Mugu frame to 1,089,835 triangles. The final banks
instead use the existing shared foliage atlas. The cost still varies with
the view, including shadow draws. The blade and hillside shading use existing
texture samples. The gallery is separate from game loading.

## How to extend the study

1. Add half-open road intervals in metres to `src/builder/sunCoast.json`.
   Keep intentional gaps for authored frontages. Inspect the shoulder, land
   cover and sight lines in each direction. Terrain and the cross-section
   still come from the existing world data.
2. Run `node lab/coastBands.mjs` for moved and reordered intervals, grade
   checks, sea datum, barriers, planting bounds and clearance.
3. Run `npm run test:coast` for both direct starts. Each test runs the opening
   with the game loop and then steps the real steering controller, consumption
   and road clock at 40 ms intervals. It isolates these from streaming and
   traffic after the first 72 frames. Arrival means the highway station, not
   an assisted hike or an urban parking test.
4. Capture named views with `node lab/benchmarks/capture.mjs` and the camera
   IDs in `lab/benchmarks/sun.json`. Preserve the existing matched baseline.
   Rebuild the study with `npm run lab:sun`.

## Open work

Eight existing photographs inform colour, material and silhouette. The Mugu
road photograph provides a direct landmark comparison. The rest show nearby
or regional context. The placement of individual plants, the barrier runs,
beach development and cliff detail are inferred. El Matador exposed a datum
mismatch and extreme building bases. The coarse terrain now uses the reserve
road height and unbuildable background lots are skipped before contact.
Purpose-built hillside architecture and a full lane survey remain open.
Only one inland and one Big Sur frame are included as transfer checks.

## Build size and controller results

The single-file game grew from 73,237,232 to 73,245,571 bytes, an increase
of 8,339 bytes. The production JS chunk is 63.21 MB (40.31 MB gzip).
The 13-pair field study is 10.05 MiB and loads independently.

The route fixture ended within 0.41 m northbound and 0.36 m southbound,
with 65.44% and 65.21% battery respectively. Neither run reversed direction.
The test leaves the traffic loop after its opening sample. Extended live
traffic endurance and integrated laptop GPU performance remain unverified.
