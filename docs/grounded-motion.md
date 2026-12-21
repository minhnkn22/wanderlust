# Standing at a step and getting into the car

The third MacBook playtest exposed a concrete slab cutting through an ankle.
At station 17740 and offset −8.90 m the old quarter-metre lateral sample put
the body at −0.091 m. The new 5 cm grid reads +0.123 m. It costs 4,420,362
bytes uncompressed instead of 893,354. Rebuild footing from the actual
sections. The save layout stays unchanged.

A shoe can straddle the edge even with a correct centre sample. Each leg
samples the supporting part of the sole against the road surface, using the
higher support. Lower the pelvis toward the lower support and bend the other
leg, keeping the animated shoe orientation. Vertical travel between samples
is limited to 2.25 m/s. This targets the roadside band, not cliffs, stairs
or moving vehicles. A toe can overhang the lip, and a fast crossing can
still have transient clipping. The footprints are estimates, not shoe scans.

Shift now asks for a run at 3.35 m/s even at zero water, food or energy.
The existing full pace of 4.38 m/s returns smoothly by eight units in each
reserve. This intentionally differs from the old exhaustion lockout.
The door clip retains its contact poses. Its middle transfer has different
timing inward and outward, with a head lead, alternating foot lift on the
turn and a camera following the rise from the seat. The base clip is still
reversible and the turning foot is not locked to the pavement.

[The PCH photo comparison](godot-motion-feel.md) informed the lighter dry
asphalt. This is a proxy for weathering, not a calibrated local albedo.
The midday fill is cooler, with tighter contact occlusion. A trial reducing
exposure also darkened Carbon sand beyond tolerance (14.49), so it was
discarded. The retained Metal replay gave 8.69 for that patch and 3.25 for
pier sand. No new assets, passes or reference images were introduced.

Run node godot/check.mjs on the rebuilt project. The locomotion and avatars
cases cover depleted Shift and two avatars standing across two edges.
In a scratch project run Godot with --path pointing at the project, --script
pointing at godot/tests/ground_views.gd and -- --capture-trial followed by
an empty output directory. Use boarding_reel.gd the same way for motion.
The headless sweep found no sinking in 2,554 surface samples, with up to
3 cm of clearance and one tall obstacle still traversable. Neither this
nor the fixed poses establishes continuous skin contact or visual parity.

## Landward kerb review

The first pass let the padded heel pull both shoes 119 mm above the street
at 16872, +6.33. The revised load samples are the ankle and instep. The
back rim can retain existing support, never raise it. Both avatars now
stay at +0.019 m facing either way in this test. The jump gather releases
the lift and settling picks it up gradually. Reset the pivot lift at the
end of alignment so a slow frame cannot hold the foot up through entry.
These are discrete pose checks. Toes may still intersect a vertical face
when looking straight into a step.

## Playable comparison 5ebb092

The [retained measurements](../records/runs/engines/grounded-motion/results.log)
and [15 view costs](../records/runs/engines/grounded-motion/render-cost.json)
come from the M2 mini. The exported app passed signature verification and
rendered all 15 views. The generated project passed 40 native checks. The
additional avatars test crossed station 17830 walking and running, both ways
on both rigs, with at most 38 mm of root height change per 60 Hz update.
Station 17740 is a standing test only because lateral travel is obstructed.
The moving trials used simulated key events in a Metal window. Dry asphalt
mean luma at (80,600)–(410,705) in the 1280×720 road frame went from 83
to 116. The 528-frame boarding replay completed on the generated project.
Worst frame intervals reached 81 ms on foot and 112 ms driving. These are
short capped runs, not sustained performance estimates. The laptop copy was
verified by code signature and package data hash, not launched remotely.
The on-device playtest is still needed. No browser files or saves changed.
