# The Golden Journey

## Play

Use **T → Explore the coast → The Golden Journey**. A page can pin an ordinary route or start Autopilot. The optional Bubuey’s outing follows a new café payment with a drive to the pier. It leaves you on the approach road. Walk to the midway, return to your car and choose the next stop. With no special outing selected, **G** from Dewey continues to Highway 1 after breakfast.

The kitchen order button reserves a meal in the existing shopping plan. Payment happens at the till. A needs stop may also buy water or coffee. The name of the dish travels with a serving until the last bite. A star records a purchase, while the visit check records proximity. Manual pinning is available without buying anything. Every stop is optional.

Photograph a stop with **7** to download the usual PNG. The album retains a small JPEG and the first visit time and weather. The selected photo can be compared with its credited regional reference. One thumbnail per page keeps the combined image payload below 648,000 characters. The normal trip uses the existing local save and inherits its device storage limits. Shareable day trips such as [Grant Avenue](../?journey=grant) leave the normal autosave alone.

## Evidence and scope

[Twenty fixed views](../gold.html) include six city scenes and fourteen previously unsampled highway regions. Captures use the existing game with a deterministic clock, the same 1280 × 720 cameras, conditions, field of view and quality. The lab hides the driver and car for these scenery comparisons. Across those pairs the mean draw calls went from 159.55 to 161.70. Mean submitted triangles went from 488,996 to 497,468. The largest increase was 69,840 triangles in the gate view. The single-file game grew from 72,868,360 to 73,237,232 bytes. Galleries are separate downloads. No physical laptop frame rate was measured.

The [coverage ledger](../coverage.html) counts 135 comparisons in 35 regions. A pair can establish a visible change at one lens. Unchanged or nearly unchanged samples are useful evidence of remaining gaps. The reference caption says when a photograph is from elsewhere. The simulated Lombard block still needs its steep hill. North Beach needs denser façades and the skyline. Beyond the focal blocks, some cities still read as sparse countryside. Regional kitchens share a service-station building. The route does not visit a surveyed copy of each restaurant.

No engine change was needed. The district builder already supplies venues, paths, terrain, camera review and wayfinding. Sign canvases, the existing geometry and planting batches, service layout, checkout, plate queue, travel guide and saves supply the other parts. The same data can now connect an existing stop to a new album, guide, meal and next destination. New special architecture still requires authored geometry, measured placement and review. [Sources and credits](../DATA.md#golden-journey)

## Reproduce

- Run `node lab/golden.mjs`, `node lab/guide.mjs` and `node lab/woodland.test.mjs` for shifted and reversed fixtures, photo references, ordering and placement rules.
- Run `npm run lab:album` to exercise the Travel UI, drive to the Malibu kitchen, buy the dish, save, reload and choose the gate. The browser test uses a controlled clock.
- Run `MORNING=1 node lab/north.mjs` and `MORNING=1 PIER_BREAKFAST=1 node lab/north.mjs` to compare the normal highway opening with the pier detour.
- Run `LOGIC_ONLY=1 npm test` for regressions. The classic clock fixture disables live reload during testing.
- Run `npm run build` and `ALBUM=1 node lab/benchmarks/portable.mjs palisades` for the self-contained document. Package the game with both galleries using `python3 lab/goldenBundle.py`. Recreate just the gallery with `npm run lab:gold`.
