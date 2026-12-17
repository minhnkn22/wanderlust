# Light through the Model Y glass

The mounted eye is shared by the reflective glass and the interior light pass. The car can be hundreds of kilometres from the coordinate origin. Subtracting the car position on the CPU before evaluating a driver's ray reduces unstable reflections on the dash and door at those distances.

## Compare the same seat

Each pair uses the same route station, clock time and camera angles. The updated images include concurrent revisions to the landscape and solar position. Differences in the sunlight direction and scenery are recorded in the capture reports. Use these frames to assess the complete driving view, with the unit fixtures below isolating individual cabin behaviours.

| Place and local hour | Earlier capture | Updated capture |
| --- | --- | --- |
| Malibu, road station 16,120 m, 16.62 h | [Before](vehicles/lightBefore/beach.jpg) | [Afternoon sun](vehicles/light/beach.jpg) |
| Route station 44,112 m, 08.14 h | [Before](vehicles/lightBefore/morning.jpg) | [Morning](vehicles/light/morning.jpg) |
| Route station 44,112 m, 20.1 h | [Before](vehicles/lightBefore/night.jpg) | [Night](vehicles/light/night.jpg) |

During the day, inspect the soft grille reflection at the lower edge of the windscreen and how the sun hits the wheel, sleeve and dash. At night, look for the warm trim spill on the doors, a much fainter reflected line across the passenger window and the dimmer map. At the same hour try **Tab → Visor**, roll down the driver window with **J**, and look toward the side window. The reflection follows the moving pane. The rear camera keeps its dedicated live feed.

## How it works

* Each pane uses the existing mesh. A view ray reflected about its normal samples the sky cube through approximate apertures, intersects the brow, grille and door trim, and projects onto the actual touchscreen transform. The side glass can show a faint moving image of the panel's map and speed canvas. The separate backup feed isn't duplicated in that faint reflection. The bonded edge pattern and wipe residue live in glass coordinates. Scattered sunlight takes the existing sun shadow and cloud cover into account. Added highlights are capped so road and lane markings remain visible.
* Each shaded interior surface tests the local direction of sunlight against glazing and the animated visor hinges. Applying transmission before the directional light response preserves direct illumination from reading lights and the screen. Indirect fill depends on height and proximity to the windows. The screen dims at night. These are fitted effects, with no per-frame reflection camera or additional shadow atlas.
* The brow and wheel reuse the local suede and leather scan maps described in [the asset register](../ASSETS.md). The red channel of their packed texture supplies ambient occlusion. The existing weave drives relief under the carbon trim finish. All new code is original. No new external assets or image downloads are needed.
* The panes approximate selected reflections. They don't ray trace vehicles, occupants or nearby buildings. The glazing coefficients, contact darkening, visor extents, screen response and dash geometry are visual estimates. The recipe uses vehicle-local metres, +X toward the passenger in this left-hand-drive cabin, +Y upward and −Z forward. A different shell needs its own glass bounds and bench fitting.

## Reproduce

Run `node lab/driverOptics.mjs` and `node lab/cabin.mjs`. The fixtures check a relocated camera hundreds of kilometres from the origin, a rotated shell, a moved screen and visor, sun direction, daylight response, wiper phase and camera separation. Then use `REVIEW=/tmp/driver-light node lab/driverLight.mjs` for the three full game frames at 1024 × 600 in headless Chromium. The test records GL failures and checks browser errors. Select one pose with `LENS=night`. Compare [before submissions](vehicles/lightBefore/report.json) and [current submissions](vehicles/light/report.json). Counters include the initial mirror, shadow, weather and postprocessing work. Traffic and changing scenery can alter the counts. The light pass samples existing textures and increases shader work per pixel. These software WebGL captures do not benchmark consumer hardware.
