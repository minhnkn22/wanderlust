# Bush Street field check

Open [the comparison](bushStreet/index.html) or load `/?district=sf&stop=golden-gate` in the game. The portrait comparison keeps the same relative eye and 50° lens. The wider after view includes the new roof and parking. Run the following from the project root.

```sh
node lab/districtRelief.mjs
node lab/opening.mjs
BUSH=street,curb,lobby,walk,auto node lab/north.mjs
mkdir -p /tmp/bush-views
BUSH=frontage,portrait,climb REVIEW=/tmp/bush-views node lab/north.mjs
```

The original road probe at local (2083.8, −288) had 140 mm of asphalt above the contact surface. Wheel errors reached 134 mm. The new street, sidewalk and lobby probes sample both lowest posed skin vertices in the detached rig. Outdoors they compare against downward intersections at the vertex locations. Indoors the comparison uses the shell's designated floor. Tires use hub height minus rolling radius. Measured absolute differences were under 4 mm for the soles and 1 mm for all four tires at rest. These are spot checks with the default avatar. The walkthrough also tests the step from the road and the drive from the gateway, reverse parking, reception, rest and departure.

| Browser capture, 1200 × 760 | Draw calls | Triangles |
| --- | ---: | ---: |
| Original portrait | 399 | 2,765,302 |
| Updated portrait | 341 | 2,705,758 |
| Updated frontage | 471 | 3,097,366 |
| Updated uphill view | 308 | 2,552,341 |

Counts include other visible scene geometry and change with streaming state. The standalone build grew from 79,532,228 to 79,541,802 bytes. The comparison images are separate. Software WebGL checks visibility and geometry, and gives no representative laptop frame rate.

## Reuse

Districts with elevation grids index the rendered street, pedestrian and ground triangles once. The grid supplies the height behind level thresholds. The street frontage kit supports unrotated lots facing negative X, with cars pointing along negative Z. Since 18 December 2026 the same kit also builds venue-free `streetRuns` on either side of a street that runs along Z; see [the build-out note](cityBuildout.md). Specify `terrace.axis` and `curb` as positive distances from the facade, `grade` as rise per metre, and `span` as half the street length. Frontages are ordered by local Z. Leave the entrance interval open around zero. Trees and occupied parallel bays use offsets in the same frame. Keep a clear approach past the player bay for reverse parking. Test both directions of travel before enabling it at another site. The moved fixture checks reversed slope, interpolated contact and two translated parking motions.
