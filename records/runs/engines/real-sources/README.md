# A real car, real sound and never stuck · evidence

23 December 2026, M2 mini, Godot 4.7.2, Atum World 03566d9, on its main branch through [#19](https://github.com/anka-ventures-labs/atum-world/pull/19).

![The Model Y from four sides](outside.webp)

![The driver's seat by day and night](inside.webp)

![Another car shoved aside in 1.6 seconds](shove.webp)

## Checks

- Car: 4.812 m long, 2.146 m wide over the mirrors, 1.614 m high. From four eye positions no ray leaves the closed cabin except through glass.
- Boarding, both characters: no hand, arm or leg passes through the body, and none presses more than 25 mm into padding.
- Road: ramming traffic keeps at least 0.91 of the speed. Of 150 runs into walls 16 needed the fade, and 7 of 60 times the self-driving car was stranded. Its longest way out took 55 s.
- Clean build, native suite, 116 npm checks (9 browser checks left to CI), 15 standard views in full quality and Economy, Mac display guard, Atum World's suite.

The last full run on the final code failed one test, `mirror_glass`. It opens
the whole place, but the runner's light copy has no scenery, so it could only
pass when started by hand. The runner now gives it the built project, where it
passes. Every other test, both picture sets and the Mac display guard passed.

## Frame time

Milliseconds, means without vertical sync, 0.3.2 against this build in turns on the same Mac. It was shared, so treat 1 ms as noise. Economy is three runs each, one at night; full quality is the steadier rounds.

| View | 0.3.2 | Now | Economy 0.3.2 | Economy now |
| --- | --- | --- | --- | --- |
| Driver's seat, day | 27.2 to 27.7 | 28.7 to 29.0 | 21.2 to 21.3 | 23.2 to 24.6 |
| Driver's seat, night | 23.0 to 23.8 | 24.3 to 25.2 | 19.9 | 22.1 |
| Café | 20.1 to 20.5 | 21.0 to 21.5 | 15.4 to 15.6 | 15.7 to 16.7 |
| Pier | 22.8 to 23.0 | 23.8 to 24.1 | 19.5 to 19.6 | 19.8 to 21.1 |

The driver's seat first cost 3.6 ms more. Replacing one part's material at a time put it in the interior's own shader, which worked out each window twice and again for the sun. Doing that once took 2 ms back without changing the picture: at the wheel, 999 of 1,000 pixels are within 1 of 255. The metal backs of signs had also been given to 981 contact shadows, which doubled the café's draw calls. That is fixed.

Lighter copies of the car for its shadow and mirrors were tried and dropped: a fifth of the triangles saved 0.3 ms.

## Independent review

One review of Wanderlust `5873767` and Atum World `ba590f9` by a different model. It found eleven faults, all confirmed and fixed, each with a test unless noted:

| Found | Now |
| --- | --- |
| Taking the wheel during a self-made recovery left the car driving itself for up to 5 m | It stops at once |
| F or E pressed as the reset fades could move the parked car or walk the player through it | Keys wait for the picture |
| A shoved car could drive on through the pier's signpost, 0.7 m deep | It backs out and drives on |
| A reset beside the stop could announce an arrival across the road | It starts 60 m before the stop. Checking this also showed the car queueing behind the lane it had already left |
| A shove passed on by a second car could reach someone on foot | They count as solid |
| An older scenery cache drew the browser's car inside the new one | The build refuses it (no test) |
| Passing cars played on during a pause, and a muted bump was heard later | Both silent |
| The engine's passing-car player remembered every car that ever left | Forgets them |
| Rebuilding the car needed an unlisted package | Only when solving cameras again (no test) |
| A sound bank could be older than its recipe | The bank carries the recipe's hash and the build compares it |
| A tiny gap could hang the sound packer | Refused |

It also found the evidence thinner than claimed. Runs that started in an impossible place were skipped, so 126 and 49 were counted as 150 and 60: now every run counts, which is why more fades are reported than before. The blades are followed over the real glass, the mirrors' pictures, night binding and edge views are tested again, tyre sizes and wheelbase are measured, and padding has a depth limit.

A second look at the fixes alone found five gaps, also fixed and tested: a knocked car pinned in the pier's bay or half across the lane stayed for good, the two roadside stops still accepted an arrival mid-road, a destination changed in the same instant kept the old plan, and silenced cars were remembered. Every stop is now reached from both sides, starting from the wrong place just before it.

## Limits

- The bodies of the other cars are unchanged, and a shoved car neither rolls nor dents.
- No tyre lettering, rear screen or fitted boot. The lower console is approximate.
- The man's sleeve sinks into the door when his arm rests on the ledge.
- Nobody has judged the sound by ear but the recordings' own levels; the recordings are not from Malibu.
