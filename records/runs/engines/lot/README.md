# The car park beside the pier

What this led to is in [the notes](../../../../docs/godot-car-park.md).

![Before, left, and after](places.webp)

Same cameras, same hours: along the pavement, back east, to the pier, from above, in the rain and at night. An M2 Mac mini, Godot 4.7.2, Metal.

## Cost

Middle of three measurements of 20 frames each, at 1280 x 720 as the picture lab draws it, without other traffic.

| Look at | Before | After |
| --- | --- | --- |
| Driving up to it | 17.1 ms | 17.5 ms |
| Standing among the cars | 16.3 ms | 19.6 ms |
| Back from the pier | 18.4 ms | 22.3 ms |
| Under a lamp at night | 15.6 ms | 18.2 ms |

Hiding one part at a time, from the pier: ten whole cars 2.7 ms, the light copies of the other cars 1.5 ms, ground and paint less than the measurement wobbles. 250 m further along the road the
copies cost 0.8 ms. It was more until they got bounds, because they were drawn wherever one looked.

The built game grew by the light copies, 3.5 MB, the car park, 1.1 MB, and the finely cut ground along its outline, 2 MB. Of the 15 fixed views only the two on the pier changed by more than 0.05 of 255 on average, and in both it is the car park.

## Tests

`car_park` steps on 2,000 spots of the ground and compares it with the sand below, drives through with pedals and wheel, in at the pier and out at the other end, tries kerb, edge, posts and each
parked car, walks in twelve directions from as many places, pushes another car off the road, loads a trip from before the car park, and looks at the lamps by day and night.

## Independent review

It held the batch for three faults. A walker could edge into a parked car along its side, because anything that led away from its middle was allowed. At the edge to the beach one stood on nothing for a
hair's breadth and jumped up by half a metre. And getting in and out at the pier failed its test, since the small world of the tests had the lowered sand without the car park on it: the road owns the
car park's ground now, before anything is drawn.

It also found that another car pushed off the road, or a car in an older trip, stood at the height of the road, that the self-driving kept its last height on the way back to the lane, that a bake counted
as fresh after some changes of the plan, that 38 buried triangles of the pier's legs were gone, and four smaller things in the engine's tool and in these notes. All fixed. Tests hold the
walkers, the pushed car, the older trip and the engine's tool. The way back to the lane, the freshness of a bake and the pier's legs have none.

A second look found that two of the repairs were not good enough: at both ends of the car park the old pavement was gone for up to a metre beyond it, and the legs were still cut. The bake now cuts
triangles small along the outline, takes away only what would show, and lets the sand sink gently from the edge. It also found that a survey lost its points on the outside of a sharp corner. The walks
cross both ends now, and what a bake has lost was compared triangle by triangle.

The walks in the test then found a gap of 12 cm between the road's edge and the car park, a dark ragged line in the first pictures, in which one stepped down 31 cm to the sand below. The car park runs
2 cm under the road now.
