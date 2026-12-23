# A real car, real sound and never stuck · evidence

23 December 2026, M2 mini, Godot 4.7.2, Atum World ba590f9.

![The Model Y from four sides](outside.webp)

![The driver's seat by day and night](inside.webp)

![Another car shoved aside in 1.6 seconds](shove.webp)

## Checks

- Car: 4.812 m long, 2.146 m wide over the mirrors, 1.614 m high. From four eye positions no ray leaves the closed cabin except through glass.
- Boarding, both characters: no hand, arm or leg passes through the body beyond the padding's own give.
- Road: ramming traffic keeps at least 0.91 of the speed. The self-driving car got out of every planted trap without a fade, the longest in 34.7 s.
- Clean build, native suite, 116 npm checks (9 browser checks left to CI), 15 standard views in full quality and Economy, Mac display guard, Atum World's suite.

## Frame time

Milliseconds, means without vertical sync, 0.3.2 against this build in turns on the same Mac. It was shared, so treat 1 ms as noise. Economy is three runs each; full quality is the steadier rounds.

| View | 0.3.2 | Now | Economy 0.3.2 | Economy now |
| --- | --- | --- | --- | --- |
| Driver's seat, day | 27.2 to 27.7 | 28.7 to 29.0 | 21.2 to 21.3 | 23.2 to 24.6 |
| Driver's seat, night | 23.0 to 23.8 | 24.3 to 25.2 | 19.9 | 22.1 |
| Café | 20.1 to 20.5 | 21.0 to 21.5 | 15.4 to 15.6 | 15.7 to 16.7 |
| Pier | 22.8 to 23.0 | 23.8 to 24.1 | 19.5 to 19.6 | 19.8 to 21.1 |

The driver's seat first cost 3.6 ms more. Replacing one part's material at a time put it in the interior's own shader, which worked out each window twice and again for the sun. Doing that once took 2 ms back without changing the picture: at the wheel, 999 of 1,000 pixels are within 1 of 255. The metal backs of signs had also been given to 981 contact shadows, which doubled the café's draw calls. That is fixed.

Lighter copies of the car for its shadow and mirrors were tried and dropped: a fifth of the triangles saved 0.3 ms.

## Limits

- The bodies of the other cars are unchanged, and a shoved car neither rolls nor dents.
- No tyre lettering, rear screen or fitted boot. The lower console is approximate.
- The man's sleeve sinks into the door when his arm rests on the ledge.
- Nobody has judged the sound by ear but the recordings' own levels; the recordings are not from Malibu.
