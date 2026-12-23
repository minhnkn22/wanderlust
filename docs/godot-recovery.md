# Never stuck

The car and driver are meant to feel a little invincible, as in the browser game.

- **Other cars** are shoved aside, and off to one side even when hit square on. The first blow costs a little speed; pushing on does not.
  A pushed car coasts, turns, pushes whatever it meets, flashes both indicators, and later
  steers back into its lane or, once out of sight, is replaced.
- **Rails, walls and posts** turn the car along them. A post dead ahead is rounded.
- **R** always works: the picture fades, the car stands in the nearest clear lane (or the
  driver on clear floor), and the picture returns.
- **Self-driving** gets itself out. Held for 3.2 seconds (8 behind a standing car), it plans a few short arcs back to
  its lane, or round what blocks it. After three failures, or 13 seconds on one try, it fades to a clear place.

`recovery.gd` decides when; Atum World's `contact.gd` and `way_back.gd` do the geometry.
Neither knows this road. Both ask the game what is solid.

Taking the wheel, or X, T or F, ends such a plan at once. A fade never puts the self-driving
car closer than 60 m before its stop, so it still has room to come out of the lane, and it has
arrived only once it stands in the bay, or in its own lane where there is none. Behind the closing picture keys do nothing. A car
knocked beside a post or wall flashes its indicators, backs out by the same planner and drives
on. If it has no room to turn, it is replaced once nobody is looking. No shoved car is pushed onto someone on foot.

[recovery.gd](../godot/tests/recovery.gd) rams a queue of three, drives into walls 150 times
from odd angles, and strands the self-driving car 60 times. On 23 December ramming kept 91% of
the speed at the least, 16 of 150 wall runs and 7 of 60 stranded runs needed the fade, and the
longest recovery took 55 seconds. Run one part with `ONLY=bully`, `reset`, `stops`, `walls` or
`assisted`.

**Limits.** Shoved cars are flat rectangles: they do not roll, climb or dent. The thump is the
recorded car door pitched down, not a recorded collision.
