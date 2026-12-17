# Open-spandrel bridges

Bixby Creek and Rocky Creek now share a concrete arch generator. The road still owns the pavement, six-metre strip edges, traffic, collision envelope and driveable elevation. A bridge replaces the generic panels only within the bridge's strip range. The generator follows those strip edges in 3D, including the game road's curved entry at Bixby. Coordinates in the portable form are metres along the deck relative to the channel, right of the centreline, and above pavement.

## Visual study

I reviewed the following reference photographs. Only links are provided here. No image pixels from this study were added to the geometry or textures.

* The [aerial face of Bixby](https://commons.wikimedia.org/wiki/File:Bixby_Bridge_Big_Sur_drone.jpg) shows the relative scale of the two towers, ten interior spandrel columns, asymmetrical approaches and broad arch opening. The casting uses eleven bays across the main span.
* The [reverse view](https://commons.wikimedia.org/wiki/File:Big_Sur_bridge,_Monterey_County.jpg) shows the transverse wall between the legs of each tower, opening directly beneath the road, vertical setbacks and formwork weathering. Diliff's [north approach](https://commons.wikimedia.org/wiki/File:Bixby_Creek_Bridge,_California,_USA_-_May_2013.jpg) shows the shallow cap above the parapet and close rhythm of the railing openings.
* The [Rocky Creek photograph](https://commons.wikimedia.org/wiki/File:Rocky-Creek-Bridge-only.jpg) shows the repeating arched apertures, the space between the two thin ribs, transverse ties and rectangular piers with widened heads. The smaller crossing uses a different column spacing, rib size, arch rise, tower width and window spacing.

[Bixby Bridge](https://en.wikipedia.org/wiki/Bixby_Bridge#Description) reports a 360 ft main span, 4.5 ft wide ribs, and depth from 5 ft at the crown to 9 ft at the springing. These are modeled as 110, 1.372, 1.524 and 2.743 m respectively. The [Rocky Creek reference](https://en.wikipedia.org/wiki/Rocky_Creek_Bridge_(California)) reports a 239 ft main arch, modeled at 73 m. The other dimensions, rib profiles, estimated spacing, tower details, coatings, weathering and pier depths are interpretations. Footings extend into the existing terrain field.

The full structures follow the map's playing surfaces. The map intervals measure 243 m and 131 m, compared with published total lengths of about 218 m and 151.5 m. The outer slab edges end at the nearest rendered six-metre station. The game's 8.64 m pavement includes shoulders and retains its original width through both bridges. Bixby's published road width is 7.3 m. Neither the curvature nor the end abutments have been independently surveyed. Original road clearance, control and bridge access rules are retained. The small railing apertures are visual openings.

## Assets and use

All structure geometry and formwork effects are original code. The skin reuses [Concrete Floor 02](https://polyhaven.com/a/concrete_floor_02) by Rob Tuytel under CC0, already registered in [DATA.md](../DATA.md). The scanned colour and normal maps are shared via src/textiles.js. UVs are face-local metres. Grain, broader stains, horizontal lift lines, surface wear, and rain darkening derive from the shader. There is no new model download, network request or per-span texture allocation.

Set the bridge row and structural dimensions in src/builder/passage.json. The bridge station must match the mapped span in highland.json. The channel centre is an independent station. The compiler validates dimensions and derives the tower, approach and column axes. src/bridgeForm.js emits local faces independently of Three.js. src/bridgeGeometry.js maps those faces into indexed, metre-scale geometry near a local origin, and src/viaduct.js streams it. Reusing the form requires local elevations, a six-metre road mesh and matching road width. A different deck width or structural family needs a separate fit and tests.

## Reproduce and review

Run `node lab/bridgeForms.mjs` to check both real route anchors and a relocated, rotated synthetic span. It exercises all geometry, foundation reach, normals, finite attributes, index ranges, minimum clearance, invalid dimensions and reduced-detail budgets. `node lab/miles.mjs` covers route and bridge records.

`REVIEW=lab/arches node lab/archReview.mjs` renders the material, rails and silhouette in Chromium. This isolated straight test stand preserves road grade while omitting the terrain, asphalt, cars and bend. The footings intentionally remain visible. All six views rendered in one draw each without WebGL errors. To compare the game at fixed camera poses, run `REVIEW=/tmp/arch-views node lab/benchmarks/capture.mjs gorge road bixby`. Ground and lighting are separate passes in that comparison.

| Structure | Close triangles | Distant triangles | Isolated shader views |
| --- | ---: | ---: | --- |
| Bixby Creek | 50,316 | 15,660 | [Side](arches/bixby-side.webp) · [Railing](arches/bixby-rail.webp) · [Distant](arches/bixby-far.webp) |
| Rocky Creek | 31,844 | 10,860 | [Side](arches/rocky-side.webp) · [Railing](arches/rocky-rail.webp) · [Distant](arches/rocky-far.webp) |

Counts above use the route geometry test. The number of cross-ties varies with the ground. The isolated shader stand has slightly taller piers. The bridge uses one indexed mesh per visible level. The reduced version uses simpler panels and fewer rib segments beyond 370 m from the channel, or 190 m in economy mode. No frame-rate claims are made from the software renderer.
