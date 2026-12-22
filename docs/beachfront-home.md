# Carbon Beach Studio · native preview

Press F5 before using a fresh scene shortcut. 6 starts a new morning at 07:15 with the Model Y at the dune trail. Use E beside a fixture, 4 to sip and F9 to reload the manual slot. A normal trip can reach the same apartment without a preset. From Moonbucks select The dune trail with T and press G. Step out with F, walk around the car through the guardrail opening, turn left on the sand and follow the road about 21 m to the cedar door. The slider opens automatically. Walk straight through to the terrace.

The beachfront unit is fictional. No real residence was surveyed or entered. A clear patch beside the current dune path is used instead of dismantling the sealed roadside façades. Local Y up, negative Z toward the view. Its site ID, angle, floor, parking reference and placement are supplied by the route compiler. The room recipe supplies collision solids and action locations. The view adds decorative geometry. A rotated and relocated copy is exercised headless. This is one studio type. Multi-unit occupancy, upper storeys, a full furnishing catalog and layout editing are open work.

The unit reuses the existing CC0 oak, Japanese cedar and cotton maps credited in DATA.md, and three of the game's own California Light views as framed prints. The six map files and three prints total 656,052 bytes. No new download or dependency. Native primitives, rounded upholstery, triplanar textures and four local lights furnish the rooms. The terrace has an open central passage. A small off-axis viewport reflects the bathroom at close range, with the player's head and body on a mirror-only layer in the first-person interior. Furniture and doors use the existing walking controls. Large solids block movement, small props do not. The automatic door is visual. The camera uses first person close to the home.

The sofa and terrace chair use the shared sit and stand behavior. Home coffee uses the existing sips, carrying and caffeine system. Meals, water, sleep, shower and restroom are instantaneous stat or time actions. There are no new cooking, showering, sleep or appliance animations. This prototype does not track groceries. The two home switches are optional fields in native v1 saves. A legacy player standing on the new furniture resumes inside by the entrance. Browser saves are separate.

Regenerate route.json with godot/route.mjs before reusing a test project. The native build stages the home scans and art. The home test exercises both routes from the road, furniture, interactions, seats, legacy recovery, manual and automatic saves. Use godot/tests/apartment_views.gd and home_reel.gd with --capture-trial and a new frame directory. The stills include both mirror poses. The silent film combines controlled camera views and a walk down the aisle at 30 fps. These do not measure real-time play speed.

## Test record

The [studio record](../records/runs/engines/studio) includes twelve controlled images. The first ten use detached cameras with the player hidden. The last two use the real camera and each player in the mirror. The generated room uses a 512 × 400 reflection when looking towards the bathroom wall and no active mirror pass outside it. The 32-entry native runner passed. The independent two-process test studio_resume.gd also verified a manual kitchen save and a timed automatic terrace save. Use the test only with a disposable profile. Run it with write and read as sequential user arguments.

The first 15-view package pass kept the previous scene counters in 14 poses. The wheel view added 186 draw calls and 29,666 primitives. Bedroom and bathroom poses have higher cost than the lounge in the test scenes. The interior suppresses near-camera rain, but has no room-specific acoustics. Lighting, materials and furniture proportions are art-directed estimates. Bath and bedroom are part of one studio with an open passage. The wall artwork uses the retained pier, gold and blue images from the California Light study.


## Independent review

Opus found no blocking issues at 627598e and confirmed access, collision, seats, home save restoration and the moved layout. First person is forced near the door, so third-person transitions can cut. Door motion is cosmetic. The 15 cm threshold is traversed in one step. Sleep advances time of day without a calendar. The reflection assumes the current Rocketbox body and head parts. A future rig without the body slot needs an adapter.

The first wet drive reached the pier with 72 wiper cycles. Metal reported three fence timeouts. Of 4,258 intervals, 16 exceeded 100 ms, with p95 20.64 ms and worst 1,699.52 ms. The worst gap occurred at route metre 16,775 after the studio had left the visible range. Attribution is unresolved.

The repeat reached the pier in 77.16 seconds with no Metal timeout. It still had 5 of 4,290 intervals above 100 ms, p95 20.86 ms and a 1,153.92 ms maximum. Neither run demonstrates smooth play.
