# Cannery Row and Point Piños

These are exterior studies. Each complex uses a measured street plan, approximate massing and original detail. Visitors can walk up from the public side. The factory bridges and upper floors are scenery. The display glazing uses the existing room shader, so furnishings are illustrative. The former sardine works, aquarium, hotel and station do not have explorable interiors in this pass.

## Reconstructing the plans

Use the [Monterey survey](baySurvey.md) and the building layer of OpenFreeMap edition 20261122_124456_pt, tiles 14/2644/6398 and 14/2642/6397–6398. The plan data is derived from © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), available under [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Keep the data and attribution available with the survey.

Project building corners to east/south metres in [the bay frame](../src/builder/bayFrame.json). Use the first red bridge centre near (1070, −4663) as origin. Rotate the projected vectors clockwise on a north-up map into the local axes using `localAt` with angle 34.2 degrees, +X out to sea and +Z down the row. The aquarium pin then lies at (28.293, −234.593). The mapped crossing centrelines are approximately 0, −74.4 and −202.4 m along Z. As the road curves at David Avenue the packed rectangles pull back to preserve the walkway. Piers, loading courts and small wings are simplified.

At Point Piños use the centre of the 11.4 × 9.2 m keeper's house near (−1904, −6577). The reservation pin lies 63 m to the east. Align the porch toward the approach with angle 1.17 radians. [The plans](../src/bayFootprint.js) contain local rectangles for the buildings and flagpole. The same records drive mesh placement and ground contacts. The measured positions of two small outbuildings are approximate. Their uses, roof pitches and finishes are inferred.

## Reference comparisons

These pages guided proportions and palette. The photographs remain external. No photo pixels, imported models or logos are included.

- [Street view](https://commons.wikimedia.org/wiki/File:Cannery_Row_2_(15398349067).jpg) and [Monterey Canning Company](https://commons.wikimedia.org/wiki/File:DSC28374,_Cannery_Row,_Monterey,_California,_USA_(6294726555).jpg) show the red span, successive hotel bridge, sawtooth parapet, lettering, fine sash divisions and storefront signs. Shop placards are decorative interpretations. The third crossing uses an inferred aquarium sign.
- [Former Hovden Cannery](https://commons.wikimedia.org/wiki/File:Monterey_Bay_Aquarium_exterior_August_2016.jpg) and [waterfront](https://commons.wikimedia.org/wiki/File:Monterey_Bay_Aquarium_(4131549576).jpg) show the stack proportions, industrial glazing, rooftop monitor, squared bays, old Portola lettering, cantilevers and piles. The gable roundel and exhibit banners are original designs.
- [Light station](https://commons.wikimedia.org/wiki/File:Point_Pinos_Lighthouse.jpg) and [approach](https://commons.wikimedia.org/wiki/File:Point_Pinos_Lighthouse_CA.jpg) show the white siding, two chimneys, projecting porch, dormers, dome and circular gallery. [Station description](https://en.wikipedia.org/wiki/Point_Pinos_Lighthouse) gives a 13 m height and a white occulting light with a four-second period. Our lamp has a smoothed one-second eclipse. The white siding and the red roofline clearances were revised against these references after the initial fixed views.

## Reuse and measurement

[The renderer](../src/bayLandmarks.js) reuses Three.js batches, Poly Haven concrete, scanned sidewalk, façade shader, room glass, wind-driven pennant and triangle height sampling. A common projection handles both sides of a street, bridges, end walls and lighthouse sashes. The kit packs all lettering into one canvas. Sparse window reveals and single-faced fine rails replace closed boxes. Lower detail drops secondary trim and subdivisions. The new [signal lamp](../src/lanternEye.js) supports each station's timing curve. Santa Cruz keeps its existing five-second flash. Three source files including the shared lamp total 33.8 kB before bundling. No new dependency or external runtime fetch is required.

Run `node lab/bayLandmarks.mjs` at the project root. Set REVIEW to a directory to retain the 1000 × 640 frames for both quality levels. The fixed viewpoints isolate the landmarks on a neutral plane. The script exercises 20,190 contact samples across the actual plans, a translated fixture and street and sidewalk clearances. It checks both phases of the signal and daylight suppression. Run `node lab/cliffLight.mjs` for the Santa Cruz regression. The integrated cameras are bayRow, bayMuseum and bayLight in the benchmark set.

These counts include the shadow pass and exclude the neutral test plane. The playtest route adds pavement, buildings, street furniture, traffic, wildlife, foliage and the sky. These numbers do not measure frame rate. Use `CONTACTS_ONLY=1 node lab/bayLandmarks.mjs` to exercise the plans alone.

| Fixed view | Calls | Triangles | Reduced calls | Reduced triangles |
| --- | ---: | ---: | ---: | ---: |
| Canning Company approach | 18 | 43,494 | 17 | 27,376 |
| Clement | 17 | 43,454 | 16 | 28,468 |
| Aquarium | 7 | 22,914 | 7 | 15,208 |
| Light station | 8 | 9,186 | 8 | 5,628 |
| Illuminated lantern | 9 | 9,188 | 9 | 5,630 |
