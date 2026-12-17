# California coast guide and traveler review

[Fixed views](/malibu.html) use the game camera. Compare the side part, the previous male portrait and the two female portraits, then check the highway, the minimized guide and the bridge. The original studio captures are in lab/fitting. The current views are in lab/guide. The live café gallery remains online only.

## Controls

New profiles begin in the studio. Use 8 to edit a saved character for free. Each of the two default sets has three faces. Open and Nonbinary retain all six. Hair and clothing are shared, with preset-specific previews. Existing saves keep their selected face. Selecting Man or Woman again applies that default.

On the road, a card opens for 12 seconds at a first visit. Point at it to hold the timer. Pin a story to read while driving, expand a photograph, or minimize the guide with the right chevron. Use the right-hand tab or the semicolon key to reopen it. The header opens the contents and automatic opening preference. Directions sets a destination, leaving the choice of whether to engage G to the player. Roadbook opens the existing travel notes. A visit checkmark records proximity only. It leaves paid orders and game checkpoints alone. U hides the guide along with the driving interface.

## Reproduction

* Run `node lab/frames.mjs` for closed root seams, forehead coverage, hair length, body frames and 84 zero-balance wardrobe combinations. Run `REVIEW=lab/guide npm run lab:creator` for 1300 × 810 front, side and rear captures, the filtered faces, sculpting, saved player and plate. The male portrait took 15 calls and 108,286 triangles. The longer hair preset took 15 calls and 136,590 triangles. The 109,542-byte preview sheet uses the actual renderer.
* Run `node lab/guide.mjs` to validate the 52 article anchors, 57 credited image references, priorities, duplicate rejection, revisit behavior and a moved venue fixture. Run `npm run lab:guide` for the patio, highway entry, pier, Bixby and Fort Point. Set REVIEW to an empty local directory to capture the scenes. Keep live third-party photos out of the published gallery. Rebuild the gallery after the production build using `node lab/chapterReview.mjs`.
* The fixed 1200 × 760 approach took 312 calls and 1,857,985 triangles. The minimised view took 272 calls and 1,751,914 triangles. These are different frames. The DOM guide adds no mesh to the scene. Software WebGL checks do not measure laptop performance.
* `npm run lab:morning` exercises the guest room, breakfast parking, patio, payment and highway entry. There was one automatic recovery and no restore. `SPINE=1 node lab/north.mjs` exercised the two district transitions in both directions and the Golden Gate arrival. The middle uses an accelerated cruise and needs simulation with 576,416 ticks and 39 service events. Traffic, controls and graphics were not rendered continuously for those miles. The 456-mile test odometer includes local driving.
* Run `LOGIC_ONLY=1 npm test` and `npm run build`. The single-file build was 54,297,482 bytes. All 49 local image files matched their embedded data. The offline smoke test blocked additional network requests and reached the guest room with 60 local map blocks.

The route is a playable interpretation. Some photographs are regional context or historical views. The models and streets are not survey replicas. Hair is a head-attached mesh without strand physics. Long sections can intersect the shoulders when turning. Body and facial animation remain stylized. The guide is curated and local, with external sources linked for reading. It does not fetch live menus, hours or road conditions.
