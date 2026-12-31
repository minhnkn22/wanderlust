# Wheel travel and contact

Set `adaptive`, `dynamics6`, `weighted` and `structural` on a free chassis before
`take()`. Set `road_mask` for driving surfaces and `yield_mask` for additional
solid supports such as the concrete kerb. Do not include the car layer.
Omitting `structural` retains the 11.0 suspension. Earlier drives also keep
their original tyre stops and ray queries.

Each wheel has its own vertical velocity and displacement. The normal tyre
load supplies the grip budget to the existing slip and braking calculations.
The spring and damper transmit a different force to Jolt while the hub moves.
The mesh, tyre contact plane and release pose follow the moving wheel. Damage
changes the mount position, travel, alignment and damping. A detached wheel
uses its release velocity and runs as a separate rigid body. A stationary save
retains structural and mechanical damage. The suspension settles again on
load, discarding transient oscillations.

| Field on a wheel | Units and use |
| --- | --- |
| `compression` | Signed spring travel in m, positive on compression |
| `hub_speed` | Rate of compression in m/s, positive towards the body |
| `travel` | Vertical mesh correction in m, including damaged links and ride-height compensation |
| `deflection` | Estimated contact-patch flattening in m |
| `load` / `transmitted` | Mean tyre and suspension force in N over the last tick |
| `shoulder` | Selected sample distance ahead of the hub as a fraction of radius, negative behind |
| `bottomed` | Compression limit reached this tick |

`wheel_load.stops` counts arrivals at the compression limit across all corners.
Resting on a stop does not repeat the event every tick.

## Calculation and assumptions

* The [University of Michigan quarter-car reference, report UMTRI-2010-24, figure 6](https://deepblue.lib.umich.edu/bitstream/handle/2027.42/175857/UMTRI-2010-24.pdf?isAllowed=y&sequence=1#page=23)
  describes the one-corner sprung and unsprung masses used for road-profile
  studies. Its reference tyre stiffness per sprung mass is 653 s⁻².
  As a scale check, dividing 9.81 m/s² by the existing 15 mm estimated
  static tyre deflection gives 654 s⁻² here, normalized to the entire corner
  mass. The reference is a road-roughness model. The crash parameters below
  are estimates for gameplay without measured suspension curves.
* Three rays sample the wheel centre and half a radius ahead and behind it.
  Each outer sample uses the remaining height of the circular tyre profile.
  The highest support wins, producing one load even on a flat floor. A leading
  contact tilts the effective normal against the direction of approach.
  The wheel pivot height, tread radius and track are taken from the car sheet.
* The moving mass is the existing 31 kg wheel estimate plus 12 kg for the
  moving share of the hub, brake and links. Bound the total to 7–16% of
  quarter vehicle mass. This mass is already included in Jolt's chassis.
  The relative equation uses the difference between the tyre and suspension
  forces per quarter mass, divided by that fraction. The spring's ride rate
  is 92 s⁻², with compression and rebound damping rates of 18 and 21 s⁻¹.
  Both wheels on an axle read the previous tick for the anti-roll term.
* At 60 Hz four semi-implicit substeps use the point velocity to estimate the
  remaining contact travel. Local tyre and damper slopes limit the velocity
  increment. Tyres stiffen beyond 30 mm compression, or 17 mm when flat.
  The bump stop begins at 66 mm. At 125 mm the hub transfers its excess
  vertical impulse to the body and stops. Full extension is 135 mm. The
  solid Jolt stop leaves another 48 mm for tyre compliance. The normal tyre
  and suspension acceleration caps are 102 and 92 m/s² per corner.
* The wheel has one vertical suspension coordinate and integrated tread
  speed. Jolt handles overall translation and rotation. The model omits
  joint geometry, lateral unsprung motion and individual wheel-body collision
  pairs until detachment. Fast travel can miss a narrow obstacle between
  rays. The reduced force calculation applies only while the tyre touches
  a support. It approximates momentum exchange during wheel lift and hard
  impacts. A tyre can briefly clip a sharp ledge. No matched-camera road
  measurements or target-device timings are available.

## Reproduce and measure

Run `godot --headless --path . --fixed-fps 60 --script tests/anka_wheel12.gd`.
The invented 402 kg corner checks static balance, free extension, a sudden
step, a sustained hard stop and recovery. The Jolt vehicles test acceleration
and braking, mirrored kerbs on two layers and a banked landing alongside
11.0. The previous checkout fails the missing unsprung model check.

In the isolated 11 m/s pass over a 120 mm step the Defender's left front
spring compressed 92.38 mm and its opposite side reached 7.20 mm in the
entry interval. A mirrored pass compressed 92.43 mm. The visible wheel
centre reached 77.38 mm above its nominal pivot. The wheel briefly unloaded
and returned. A separate 6° drop compressed the front spring 117 mm and
gave 0.516 m/s peak upward chassis speed versus 0.604 m/s with 11.0.

Append `-- timing` to time four free cars rolling at 9 m/s on flat ground.
Each run discards ten warmup ticks, then measures 100 physics-frame intervals.
Three runs per mode in order 11, 12, 12, 11, 11, 12 on shared Linux with
Godot 4.7.2 headless gave these ranges in milliseconds. They include simulation
and scheduling across all four cars, excluding rendering and car setup.

| Settings | Median | p95 | Maximum |
| --- | ---: | ---: | ---: |
| 11.0 | 1.90–2.03 | 5.67–6.30 | 16.08–23.88 |
| 12.0 | 1.73–2.54 | 3.23–20.52 | 25.01–27.60 |

The measurements overlap, with large scheduling outliers during other
jobs. The new maximum is 12 ray queries per four-wheel car versus four.
