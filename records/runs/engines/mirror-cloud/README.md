# Mirror and cloud map · 22 December 2026

Before is the upper half of each picture, after the lower half. M2 Metal, offscreen, Cinematic, engine pin c0286f0.

**[Cloud map](sky.webp).** The sky shader finds cloud by how little colour a pixel has. The day map was a quality 94 WebP, which stores colour in coarse blocks. Across the upper 900 rows, mean coverage steps on 16-pixel boundaries were 2.04 times those elsewhere. The CC0 original measures 1.005. Quality 98 with sharp chroma still measured 2.07. The lossless map matches the original exactly and adds 2.2 MB to a 588 MB app. Decoded texture memory is unchanged. The browser game keeps its smaller file. Rebuild with `art/pacific/cloud-map.sh`.

**[Mirrors](mirror.webp).** The capture harness refreshed each mirror once on arrival, before the scenery had settled, then held that picture. The mirror cameras were correct. Play refreshes mirrors continuously, so this mostly affected review images. A brief unsettled frame after fast travel remains possible and was not measured. Captures now refresh mirrors after settling.

All 15 views passed `verify_views.py` with no Metal errors. The rebuilt PAC1 pack differs only in its cloud map slot.

**Open: capture repeatability.** Carbon Beach differed by 4.2% mean absolute error between two runs of identical code and data, with paler sand and an extra lounger. Coast and boardwalk varied by just over 1%. The change here differs from its own control by 0.4% or less in the six views compared. Compare new work with a control from the same session until the cause is found.
