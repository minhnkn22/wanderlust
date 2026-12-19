# Malibu One · Counter handoff and rearward view

19 December 2026 · Comparison with `1eb1ac4`. Each image pair shows the original on the left and the revised pose on the right. The [run record](../records/runs/people/malibu-contact.log) includes raw distances in metres and draw counts.

## Counter

At Bubuey's the staff rig bent toward the customer, but its visible Rocketbox avatar was playing a standing clip. The reaching arm alone could not span the last part of the counter. The exact gap varied with the phase of the idle clip. The earlier report put the box and cup 117 and 116 mm short. A fixed two-item ticket here reproduced the same fault at 95 and 131 mm.

The shared [handoff](../src/handoff.js) now bends both the generated rig and the worn avatar about the spine by up to 0.52 rad before solving the arm. It reuses the existing root-space bone rotation, rendered product definitions, box pinch and cup wrap. The clerk closes before lifting at 16% of the action, sets the item down by 80%, relaxes the fingers independently of the wrist, then lifts and draws back the hand. The captured idle restores the spine each frame. The original pickup positions, till, ticket duration, inventory and receipt logic remain in charge.

| Product | Largest measured miss while carrying, before | After | Hand clearance at 90% |
| --- | ---: | ---: | ---: |
| Breakfast box | 95.1 mm | <1 mm | 210 mm |
| Cold brew | 131.5 mm | <1 mm | 196 mm |

The lab steps the live `store.serve` order in fortieths of each item's duration. It compares the arm's reach residual and the resulting hand pose with the grip point on the actual stationary or moving mesh. It also checks the same wallet and inventory through withdrawal, a single combined charge, one of each item delivered and both pickup meshes cleared. The fingers underneath the box and exact skin contact with the worktop are not measured. A separate sweep of 100 idle times spaced 160 ms apart put each solver target within 1 mm at set-down for Sunny. Other clerks and counter designs remain unmeasured.

![Breakfast box at set-down and withdrawal, followed by the cup at the same two times](../lab/people/malibu-counter.webp)

## Driver

The exact 180° sightline between the headrests was already clear. The problem appeared on the way there. Turning left slid the eye rightward so it looked back at the open collar. The [seat](../src/cabinSystems.js) now keeps the eye over the near shoulder on that part of the turn, then returns it to the existing rear sightline. The adjustment is zero looking forward, up to 60° left, and on the rightward arc. It does not change the body, head scale, arm lengths, wheel, near plane, exterior view or lean-out camera. The headrest naturally crosses the view during the turn.

The [camera check](../lab/avatarContact.mjs) projects the top of the neck through the actual driver camera from −180° through +180° in 3° steps, looking 0.35 rad below the usual pitch. Both defaults previously showed that point from +81° through +156°. Both clear it in all 121 samples. The test also projects both wrists looking down, switches outside to check the head and hair return, then verifies both grips after returning inside. The wheel sweep kept elbow motion under 4 cm per frame. The built body still took over with the avatar disabled or its download blocked.

The sweep runs in its own scene. Inserting 121 extra frames into the existing seated sequence changed its sample times. In exploratory runs the woman fitting her arms after an avatar swap reached 1.06× and the man's bite crossed the 25° lateral wrist limit. The original timed sequence and the separate sweep passed with the existing limits. Fit and wrist alignment at arbitrary clip times remain open.

![Turning left at 2.42 radians, first the woman and then the man](../lab/people/malibu-shoulder.webp)

![Directly behind for both avatars, followed by looking down at the wheel for both](../lab/people/malibu-rear.webp)

## Reproduction and cost

Use Node 24 and a Playwright browser. The baseline used the same stepped scenes and cameras with the four original modules, recording the expected failures of the new contact assertions. The revised run used a served copy of the coordinator's integration. In the driver-only branch of `play.js`, replace the two existing rearward X and Z offsets with `driverSeat.lookBack(seat, orbit)` and remove the old local `back`. The checked-in test expects this call in the assembled game. The worker checkout leaves that shared source to the coordinator.

```sh
CONTACT_REVIEW=dist/contact dev-server run --name wander-contact -- npm run lab:cabin-hands
dev-server run --name wander-avatar-hands -- npm run lab:hands
dev-server run --name wander-avatar-transitions -- npm run lab:get-out
node lab/cabin.mjs
```

Headless Chrome 159 on Apple M2, 1200 × 760, fixed simulation frames, Cinematic graphics, density set to zero in the new scenes. The counter uses a 33° camera in clerk space. Cabin views use the game's perspective at mile 314.55. Counts include all passes in the requested draw. Captures in the lab are reduced for comparison.

| View | Before, calls / triangles | After, calls / triangles |
| --- | ---: | ---: |
| Box down | 382 / 1,293,130 | 382 / 1,293,130 |
| Box released | 338 / 1,292,370 | 338 / 1,292,370 |
| Coffee down | 337 / 1,292,710 | 337 / 1,292,710 |
| Coffee released | 336 / 1,289,950 | 336 / 1,289,950 |
| Female driver turning left | 341 / 954,101 | 335 / 949,349 |
| Male driver turning left | 307 / 969,244 | 301 / 964,492 |
| Female driver rear / down | 296 / 954,505 and 367 / 1,038,008 | Same |
| Male driver rear / down | 311 / 989,516 and 353 / 1,003,300 | Same |

The four changed game modules grew by 1,373 source bytes, or 568 bytes summed after gzipping them individually with Node. This excludes the coordinator's call site and does not measure a production bundle. No new runtime assets, shaders, dependencies or network requests. The lean, withdrawal and eye path are hand-tuned for the current art. The samples do not establish frame rate, continuous clearance at extreme camera settings or fidelity across all possible clip timings.
