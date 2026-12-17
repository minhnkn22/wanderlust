# Navigating from neighborhood streets to the highway

Run `node lab/blockReturn.mjs` from the project root. No WebGL or network is needed.

The same block graph supplies the HUD and Auto. Each gate refers to the existing highway junction and one surveyed side road. A search from each end of the car’s current edge ranks reachable gates by travel distance, with a penalty for turning around or moving back down the highway. The HUD can draw this estimate before Auto takes control. Once a route is selected, use its checked points to show any detour.

The planner tracks a point several metres ahead on the selected centerline and emits constant-curvature segments in the same format as parking recovery. It tries alternate lane offsets, another junction and a three-point turn where there is room. Long reversing is a fallback. Footprint checks sample at most 40 cm apart. The first few metres permit rejoining from the curb while still checking the caller’s collision model. The planner checks the final approach before accepting a route. Near 22 m from the junction, the side-road controller takes over for the stop line, signal and merge. The steering and clearance values are driving approximations for the current vehicle envelope.

## Coverage

- A translated, rotated and reordered two-corner loop exercises forward travel, a blocked road, a three-point turn, an alternative gate, blocked exits and a disconnected edge.
- Each live edge is tested at 10%, 50% and 90% of its length, facing both directions, with a small yaw error near each endpoint. The road test checks three points along the body with 1.02 m clearance on paved surfaces and populates every potential curb bay from the parking generator.
- Every plan is replayed at 60 Hz with a 10.75 m/s forward limit, gear pauses and a 130-second guard. Distance and endpoint must agree with the geometric plan within 1 mm. The endpoint must resolve to the chosen arm and permit the existing approach to the stop line.
- The checks cover the local return and handoff. The downstream signal and highway merge have separate coverage in `lab/sideReturn.mjs`. Moving traffic, streamed scenery and frame timing still need live playtesting.

## Parallel parking

Wide local streets reuse the side-road parking generator, its deterministic seeded layout and the existing parked-car models. These are inferred parking locations. They do not represent an inventory of actual parking restrictions. Local roads need at least 10.4 m of width. Bay centers stay at least 18 m from either end so a 4.8 m car leaves over 15 m clear for turns. Cars follow the local deck elevation. Visibility uses the player’s world position, and collision queries use a spatial index independent of which street is on screen.

The test checks placement after reordering the graph, clearance from junctions and the road center, visibility and collision identity, and moving a parked car. The Auto checks include the accepted block bays alongside all potential highway junction bays.
