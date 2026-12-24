# A summer's day on the beach · 24 December 2026

The beach had been measured to the decimetre, sand, stones, wrack and tide, and nobody was on it. An aerial photograph of all of California's coast, taken by NOAA between 26 August and
29 November 2010, shows Malibu on a full day. Now 162 people sit and stand where people sat and stood then, with their parasols, chairs, towels, cool boxes and boards, and eleven are on the pier.

![Before, left, and after](../records/runs/engines/beach-day/places.webp)

![From close by](../records/runs/engines/beach-day/near.webp)

They come in the morning, are most between noon and four, and are gone by half past eight in the evening and in the rain. Nobody comes or goes before your eyes. Nobody walks through them, and a bench seat that is taken cannot be sat on. A trip that was saved where somebody sits by now goes on a step beside them,
and whoever has your bench at the hour of the trip leaves it until you have gone.

| Part | Where | |
| --- | --- | --- |
| Tools | Atum World's `tools/measuring/scattered.py`, `tools/people/gathering.py` | What a photograph shows, and a day made of it |
| People | [`godot/bystanders`](../godot/bystanders), Atum World's `assets/people/chairs` and `lookout` | Microsoft Rocketbox, MIT, with recorded motions |
| Things, comings and goings | Atum World's `props/beach.gd`, `people/gathering.gd` | |
| Place | [`godot/regions/malibu_beach`](../godot/regions/malibu_beach) | `photo.json` and `plan.json`, where to look. `marks.json`, what was found. `day.json`, how that becomes `gathering.json`. `pier.json` |
| Adapter | [`beachgoers.gd`](../godot/malibu/beachgoers.gd) | Finds the drawn sand, keeps people out of houses, stones and water, sets those on the pier at its own rails and benches |

## Measured, read off, chosen

- **Read off the photograph:** where every parasol, towel and board lies, how large it is, which way it is turned and of what colour. Sizes keep to what such a thing can have, and every board is 0.55 m wide, since a board is two pixels across. Who stands, by the shadow. 344 marks, 319 found by the tool and 25 added by eye, twelve of
  which are parasols that stood in a heap or on wet sand. The rainbow parasol's panels and three colours are set by eye.
- **Chosen, by shares and a seed:** what the 218 small dark spots are. The plan's shares are 42 % somebody in a chair, 22 % a towel, 8 % an empty chair, 4 % a cool box and 24 % nothing, which with its seed made 87, 51, 11, 11 and 58. One or two people under most parasols, up to three under a wide one, nobody under three of the 32. Who they are and what they wear.
- **Chosen:** the hours. The photograph shows one midday.
- **Left out:** nine people and 23 things that would sit in the game's houses, stones or surf. The people on the pier stand at its rails and benches, since the game's pier is wider than the real one.
- NOAA's set named 2024 is sharper. It was flown until 2025, and here it shows the beach after the fires of that January, so it is not used.

## Cost

On an M2 in a 1280 x 720 window, all people and things on or off, taken in turns: 0.4 to 1.6 ms a frame, the most in the middle of them at noon, and 0.2 ms for the processor. Setting them down takes 0.9 s of the load. The build grows by 22 MB.

## Still wrong

- Nobody lies on a towel, walks along the water, swims or surfs. Rocketbox has nobody lying down, and people in motion are Atum World's draft #24.
- They wear what one wears on a mild day in town. There are no swimming things among the free bodies.
- Eight bodies for 173 people, six of them sitting and all eight standing: look for twins and you find them, though only one pair is nearer than four metres, and of that one stands and one sits.
- No sound of them yet.

## Again

```sh
cd ~/anka-world
python3 -m tools.measuring.scattered ~/wanderlust/godot/regions/malibu_beach/plan.json ~/wanderlust/godot/regions/malibu_beach/marks.json sheets/
python3 -m tools.people.gathering ~/wanderlust/godot/regions/malibu_beach/day.json ~/wanderlust/godot/regions/malibu_beach/gathering.json
cd ~/wanderlust && node godot/check.mjs PROJECT --only beachgoers
```

The first step reads the photograph over the network and takes 40 seconds.
