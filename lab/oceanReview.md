# Pacific water review

The 27 knots in `src/builder/pacificWater.json` are art direction. The second field refers to an existing local guide photo in `src/assets/journey`. See DATA.md for provenance. Exposure, rocky shore, suspended sediment and cold water are relative visual controls in the range 0–1. Actual weather, water temperature, bathymetry and swell observations are unavailable here.

I compared the guide images for Malibu, Dume, Zuma, Matador, Mugu, Ventura, Pismo, Morro, Ragged Point, Bixby, Point Lobos and Half Moon Bay. The useful differences are the pale sand and long broken runs of surf at Zuma and Ventura, sun paths on open water at Pismo, the dark offshore blue near Morro, sheltered green water edged by bright foam at Bixby and Lobos, and a cooler shelf in the north.

## Reuse

Supply the same ordered station samples, ocean labels and optional signed coastal rasters for another route. The shader receives four continuously blended visual controls. It uses a 65 × 65 RG texture sampled on a world grid at 32 m from the existing survey's ocean label. A distance transform gives the nearest shoreline, and a confidence channel lets gaps fall back to the route tangent. The working texture is 8,450 bytes and recentres every 128 m. Its finite resolution smooths small inlets. Existing signed reserve maps provide finer breaks at five coves. Malibu's beach map gets final say over its surf. The faster graphics mode bypasses both additional maps and two layers of ripple sampling. All modes use the same water draw. Spindrift is shaded on the surface. Spray particles and simulation of submerged rocks are outside this pass.

## Checks

Run `node lab/ocean.test.mjs` for profile continuity, relocated geometry, missing cells, photo links and streaming stability. Run `node shoreline.test.mjs` for maximum wave height against the road surface.

Run `REVIEW=/tmp node lab/oceanReview.mjs` using Playwright and Chromium, optionally setting CHROMIUM_PATH. This renders the production water and sky together in isolation. PNGs include a night and a daylight bluff, a pair of frames 1.8 seconds apart on the Malibu sand, a reserve at Zuma, late light on the sand and the lighter graphics setting in weather. Land, traffic and the grading pass are absent so the full shoreline mask is visible, even in places that would be hidden under land in the game. Check regressing white sheets, a hard seam at the end of the water mesh, motion at the swash line, solar and lunar paths, and flashes on northern turns with large world coordinates.
