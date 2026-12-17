# Residential frontages

Small low-rise buildings with pitched roofs on quieter blocks can now have a domestic entrance. The same façade axes, glass, room shader, surveyed outline and roof are used throughout. Garden paths can read the door offset from the same plan.

## Evidence and interpretation

The footprint is the existing town survey. The district comes from the route book. A domestic use is a visual inference restricted by size, setback, construction family and distance from the through route. Observed tenants, generated shops, accents, industrial shells and buildings without a supported roof keep their existing frontages. There are no inferred tenant names or map pins. Exterior doors and stoops are scenery. No private rooms or new walking surfaces are implied.

The Santa Cruz reference in `lab/benchmarks/photos/cruzMission.webp` informed the pale contrasting joinery, divided upper lights, siding and diamond-shaped glazing. Tile arches, clay rolls, timber posts, shutter colors and door hardware are original regional interpretations. No photographs or third-party meshes ship with this recipe.

## Reuse

Assign the district's alcove key to a profile in `src/builder/houseFront.json`. A profile selects trim, painted doors, shutters and gable details. The stable building finish and wall family determine bay spacing, window shape and roof material. The generator accepts route distance in metres and returns a door measured from the wall midpoint, positive to the right when seen from the street. The render adapter receives local axes in metres with height above threshold and depth toward the street. It fits details into the existing near batches, retaining the normal inexpensive shell at distance.

Run `node lab/houseFront.mjs` from the project root. The test covers the accepted lots, moved and reordered geometry, excluded uses, opening counts, finite vertex colors, physical bounds and the 2.6 m reserved strip back from the curb. In the current survey 178 façades qualify using district draw 0.5. They average 363 triangles for the main elevation, peaking at 674. Source plus recipe is about 11.5 kB before bundling. This adds no separate mesh per home, texture requests or per-frame controller.

For an oblique comparison use the street by lot `ms-7dd986c8ea4b9b` in Pismo and `ms-8b248934dff790` in Santa Cruz. Check that the porch points toward the street, the window dressing follows the panes, and the corner trim and ridge stay attached on the near-to-far transition.
