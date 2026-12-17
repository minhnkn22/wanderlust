# Wanderlust • Fitting and the Berkeley patio

Open the [comparison gallery](/malibu.html) and use the arrow keys. Studio and Before show the change to portrait presentation. Use Same tank A and B for a controlled comparison of the two default builds. Both use the same camera angle, garment and fabric color. The baseline images in lab/chapter are retained. The new 1300 × 810 studio and 1200 × 760 site captures are in lab/fitting. Regenerate the page after a production build with `node lab/chapterReview.mjs`.

## Fitting

The old clothes carried the same underlying chest across presets. MPFB body sections now drive the pattern. Shoulder anchors change along with the torso. The male and female presets use separate profiles, with a blended starting point for Open and Nonbinary. The player still shares an animation rig across profiles. The largest remaining limitations are hairline and cloth intersections, the stylized face materials and the wrist seam. The thumbnails show standard looks. Rotate the live character for the current dye, body and facial settings.

* `node lab/frames.mjs` checks front projection and width for all six styles. It sweeps three sizes on four profiles for symmetry and finite coordinates. It checks 7 haircuts × 6 outfits × 2 creation states at a zero balance with tints and eyewear.
* `REVIEW=lab/fitting node lab/creator.mjs` covers changing presets and names, editing an existing save, keeping FRANK on the car and sound on by default. Portraits measured 16 draw calls and 95,102 / 108,606 triangles. The two side views in the tank measured 19 calls each and 93,652 / 108,612 triangles.
* The section data costs 1,115 bytes. The thumbnail sheet costs 59,676 bytes. The self-contained build measured 48,561,738 bytes. With other requests blocked the packaged game reached the guest room with 60 embedded map blocks. These are Chromium software-renderer measurements. No laptop frame rate was measured.

## Morning route

* `node lab/daytime.mjs` checks the 44 menu entries, tables in the real and moved fixtures and rejection of overlapping stations. See [site reference and interpretation](../DATA.md#body-fitting-and-patio-study).
* `PATIO=1 node lab/north.mjs` checks service, the return walk and save continuity. The automated order charged once and kept two sips. Over 95 samples the server moved 13.01 m with 12.97 m projected forward. Sill height and foot placement follow the trip through the door.
* `REVIEW=lab/fitting VALET=1 PATIO=1 node lab/north.mjs` captures the approach, bay and seated camera. The guest bay measured 385 calls and 1,655,901 triangles. The patio measured 288 calls and 1,497,592 triangles.
* `npm run lab:morning` drove from the guest house to breakfast and Highway 1 with one automatic recovery, 60 mph peak town speed and zero restores. The return check pushed a parked car clear without entering a solid. Tight spaces allow a lateral slide when diagonal routes are blocked. This is a gameplay concession.
