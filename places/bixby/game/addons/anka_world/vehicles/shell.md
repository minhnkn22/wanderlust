# Vertical loads on a free chassis

Fit the car with a `Wreck` through `Car.wear()`. Set `adaptive` and `weighted` on
`FreeChassis` before calling `take()`. Leave `weighted` off for the existing
instantaneous roof response. The four corners of the lower rails retain their
upward bends, so a car dropped on an offset ledge can finish twisted.

Read `shell_load.roof` for the deepest pressed roof column in metres,
`shell_load.floor_crush` for maximum rail lift in metres and
`shell_load.twist` for front minus rear rail angle in radians. The angle
comes from residual damage. An undamaged car on uneven suspension has zero
residual twist. `hits` counts accepted vertical pulses since repair or restore.

## Where the motion comes from

* Jolt supplies contact positions, normals and impulses. The existing chassis
  selects one closing strike and locks out immediate rebounds. For a chiefly
  vertical strike `shell_load.gd` consumes that event once, excluding contacts
  on the spherical tyre stops. The ordinary metal press skips it. Jolt keeps
  control of velocity and spin throughout.
* The input work comes from normal closing speed and the effective mass at
  the impact point. Where Jolt reports an appreciable normal impulse, half
  the impulse times closing speed caps that work. The footprint spans the
  aligned metal contacts on the same target. All tuning below is estimated.
* Set aside 1.45 kJ for elastic recovery. Allocate 76% of the balance to roof
  crush or 54% to rail bending. Distribute that work over 72 ms with a smooth
  rise and fall. Limit the car to four live pulses and one combined vertical
  grid rebuild per physics tick. A single pulse takes five ticks at 60 Hz.
* Roof loads use the car's existing `Wreck` grid sampled from its model. The
  default roof resistance per metre of width starts at 30 kN/m and rises
  by 400 kN/m² of crush. Footprint half-width ranges from 0.38 to 1.26 m.
  The stroke ceiling rises smoothly from the previous peak to 76% of the
  upper hull height over the same interval. This limits narrow impacts to
  the travel the cab collider can actually represent, 671 mm on the Defender.
* An underbody strike divides work among the front and rear ends of two
  rails by contact location. Each end starts at 42 kN, hardens by 1.15 MN/m
  and stops after 160 mm. Integrating this force over the extra stroke keeps
  the same result across different time steps. Interpolate between the ends
  across 76% of body width and length and taper the lift towards the roof.

The rendered body, wheel and glass checks and convex collision skin sample
the same displacement field. Coarse hulls can miss very local creases. A
chiefly horizontal contact still uses its existing face. The chassis remains
one rigid body. There are no articulated rails or calibrated rollover injury
predictions. The settings above have yet to be fitted to measured roof and
underfloor drop tests.

`Wreck.state()` adds `rails` only for a bent floor. Old saves restore with
straight rails. The street blocks F5 until active
contact work ends. Direct state capture during a pulse retains the
deformation already applied.
Repair or restore discards any unspent pulse and resets the event count.

## Checks and cost

Run `godot --headless --path . --fixed-fps 60 --script tests/anka_shell11.gd`.
The test uses mirrored synthetic loads, Jolt rays before and after deformation,
repair and save data, a Model Y tyre landing and Defender drops onto an offset
block and an inverted roof. Append `-- timing` for rotating measurements.

On a shared Linux host with Godot 4.7.2 headless, 19 warm Model Y samples per
case gave the following ranges. The roof cases spend the same 17.14 kJ of
plastic work. Times include wreck, car and hull updates, excluding Jolt
stepping and drawing. Machine load affects these figures.

| Case | Total ms, median (range) | Busiest tick ms, median (range) |
| --- | --- | --- |
| One roof press | 3.08 (2.84–4.41) | 3.08 (2.84–4.41) |
| Progressive roof | 14.99 (13.56–20.34) | 3.24 (2.75–7.28) |
| Progressive floor | 12.40 (11.30–22.65) | 2.65 (2.41–6.56) |
