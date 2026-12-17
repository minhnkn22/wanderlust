# Highway finish study

The existing roadbook supplies OpenStreetMap road classes and named waterways. Trip chapters classify six landscape types. The existing alignment supplies signed curvature, bridge intervals, entrances and the playable cross section. Source terms for those inputs and the reused Poly Haven scans are in [DATA.md](../DATA.md). No additional images or network calls are required.

## Scope and uncertainty

The active Big Sur corridor runs from 403,200 to 507,200 route metres with 540 m blends. Its designed half-width of 4.32 m includes one 3.45 m lane plus an 0.87 m shoulder. Other highway sections retain the game’s 6.38 m half-width and generally two simulated lanes per direction. The Santa Ynez scene at 200,705 m still shows four lanes. Neither cross section is a lane-by-lane measurement. Mapped motorway tags select a concrete mixture but do not establish actual paving materials, medians or lane counts. The authored terrain and districts are unchanged.

Weathering, work areas, utility covers, reflectors, rumble grooves, access markings, advisory arrows and post locations are inferred art. Nothing in this pass changes road projection, traffic, drivable width, controls, barriers or saved state. A field inventory of lanes, paved shoulders, barriers and signs remains future work. Changing lane counts requires a common transition model for traffic, navigation, road visuals and assistance.

## Reuse and cost

Edit the versioned finish palette in src/builder/roadFinish.json to control district wear, silt load and repair frequency. Route metres increase forward. Positive offsets point right. The shader uses physical width at each deck edge. Age varies over 402 m paving runs. Independent 72 m repair lots hold one descriptor across triangles. Texture phases wrap at 2,304 m to preserve detail near San Francisco. Scans share the existing material and repeat at different scales. Short motifs can still recur.

Three four-component float attributes use 13,824 bytes per full 288 m streaming tile. The road and striping batches each draw once per populated tile. Studs, posts and chevrons join existing geometry. A double-sided warning sign uses 36 triangles, a post 48 and a stud six. Actual frame time depends on view and GPU.

## Checks

Run `node lab/roadFinish.mjs` and `node lab/miles.mjs` from the repository root. The former checks all 2,525 rendered tile intervals for width, seams, finite attributes and repair continuity. It exercises both curve directions at the angle wrap, excludes closed lots and moves a synthetic district with its own palette. Its diagnostic counts only veto repairs on bridges. Rendering also reserves junctions, service pads and pier approaches.

Use a dry chase view, then a wet driver view at the same station and time. Compare Malibu at 15,353 m and the Rincon motorway at 111,000 m for aggregate and panel contrast. Check chevron orientation near 477,681 m at Big Sur River and the deck near 503,725 m. Inspect silt and shoulder wear at 200,705 and 563,054 m, then inspect marking stability around 720,000 m in San Francisco.

The two-sided bend marker tessellates the black wedge into the yellow face. Separate faces only a centimetre apart can intersect when projected hundreds of kilometres from the world origin. The test checks winding and area in 32-bit positions at a remote coordinate.
