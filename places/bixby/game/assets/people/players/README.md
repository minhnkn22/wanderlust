# Two people to play

`pf`, a woman in a tank top and jeans, and `pm`, a man in a blazer and chinos. Whole bodies with skeletons, for whoever is played and seen from an arm's length. `people/player.gd` moves them: standing, walking, running, sitting, at the wheel, and into and out of a car.

```gdscript
you.open("res://assets/people/players/pf")
you.step(dt, {"how": "foot", "at": feet, "speed": speed, "floor": height})
```

| | |
| --- | --- |
| Each | 2 MB, some 19 MB of graphics memory, three surfaces and a soft shadow under the soles |
| Origin | On the floor between the feet, metres, facing +Z in the file and -Z once `player.gd` has turned them |
| Moves | Seven recorded motions, planted feet, hands on a wheel, eyelids |
| `gestures.bin` | What an arm does besides, for `addons/anka_world/gestures`: 11 kB |

- Bodies, faces, clothes and motions are the real scans and recordings of [Microsoft Rocketbox](https://github.com/microsoft/Microsoft-Rocketbox). The clothes were given other colours.
- The way they sit and hold the wheel was fitted to the Model Y of `assets/cars/model_y`. Another cabin needs its own.
- They are lit by the engine's ordinary materials, so that they look the same in a browser. Skin and hair are simpler than those of `people/person.gd`.

How to make another: [PLAYER.md](../../../addons/anka_world/people/PLAYER.md).
