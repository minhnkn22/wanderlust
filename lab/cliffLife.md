# West Cliff offshore life

The [offshore recipe](../src/builder/cliffLife.json) adds eight moored sailboats and four dolphin paths. The [survey](cliffSurvey.md) supplies the reference points, shoreline and surf areas. Steamer Lane uses a mapped point, while Mitchell’s Cove uses an estimated break centre. Placement, weather response, animal paths and rider choreography are scenery choices. Players see them from shore. Sightings, surf conditions and moorings are illustrative.

## Reuse

* [Motion](../src/cliffMotion.js) runs in seconds and local east/south metres. To add a supported site, supply its survey and enter its ID in the offshore recipe. A mooring row has the landmark ID, east and south offsets, yaw in radians and hull scale. A pod row has the same first four fields and a positive phase offset. Its swim path spans 114 m. Leave clearance for other pods, reefs and wave fronts.
* The shared surf list drives both the [wave surface](../src/cliffBreak.js) and the rider. The current wave family travels approximately northward. Each rider approaches a crest, paddles, rises, traverses the face then lies down to paddle out. Board heights interpolate the same cross section the renderer draws. Small differences remain from mesh spacing, foam jitter and the moving pitch of a board. The audio source follows the nearest point of shore, with delay from three-dimensional distance and stereo pan from the camera, using the existing Web Audio mix, rain and cabin treatment.
* [Rendering](../src/cliffLife.js) uses the existing Michelle crowd skeleton, Three.js meshoptimizer, the 2.32 m board with twelve longitudinal sections, the sloop from headlands, the dolphin from marineLife and the existing instanced gull flock. Surface tailoring and balance motion are original to this game. The actor faces positive local Z and the sloop bows toward negative local X. The Adobe Mixamo and meshoptimizer terms remain in [DATA.md](../DATA.md). The original rig stays embedded in gameplay only. No new model, audio download, library, subscription or network dependency.
* The recipe adds 608 bytes of JSON before compression. At the active break there are up to four riders on full detail or two on reduced detail. The pod and rider rigs are reused at the next site. The reduced view omits the second gull flock. Night suppresses the wildlife and riders.

## Verification

Run `node lab/cliffLife.mjs` for the full route and a shifted fixture with reversed break order. A 120 second trace at 20 Hz per rider measured 7.63 m minimum separation and 6.02 m/s peak horizontal speed. Each site also checks mooring and dolphin clearance, wave continuity and stereo polarity after turning.

Run `REVIEW=../scratch/lineup node lab/cliffLifeView.mjs` for WebGL checks and optional images. The test renders an isolated scene using a flat sea proxy. At 910 by 512 in headless Chromium, the fixed Steamer Lane view measured 12 calls and 28,194 triangles in full detail, and 6 calls and 5,676 triangles in reduced detail. These counts include the two sea triangles and exclude the wave, rock and terrain pass subsequently added for visual inspection. They do not measure game frame rate or represent a finished coastline screenshot.

## West Cliff path

[Pedestrian groups](../src/builder/cliffWalks.json) use an ID, metres along the road and a group type. Place centres at least 65 m from either end and 210 m apart. Types include friends with a jogger, a pair passing each other, a board carrier with companions and a dog walker. The 14 groups represent 32 scheduled passers-by or 25 at reduced detail. These are ambient visitors. The route, sizes of groups and clothing are illustrative.

[Path motion](../src/cliffWalks.js) reuses local schedules, offsets the groups seaward of the road, leaves room for the benches at −8.3 m and yields a lane to the approaching player. Speeds follow road stationing so the outer jogger can briefly run faster on tight bends. [Rendering](../src/cliffPathLife.js) borrows skinned rigs, clothing and gear from the wharf. Foot placement uses the sidewalk profile within 16 m. Visitors return to a shared pool beyond 100 m or 67 m at reduced detail and at night.

Run `node lab/cliffWalks.mjs` to check offsets, continuity, shore and bench clearance, player lane reservations, order independence and bad input. The WebGL test above visits all 14 stations twice. It retained five rigs at full or four at reduced detail without further growth on the second loop. The isolated museum sidewalk view measured 30 calls and 41,230 triangles at full or 24 calls and 38,497 triangles at reduced detail, including the sea proxy.
