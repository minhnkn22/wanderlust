# kerbside

What a street shows between its houses and its lanes. The things themselves are drawn by `tools/kerbside`: this folder
holds what a game needs to show them.

| File | Is |
| --- | --- |
| `pavement.gdshader` | A pavement of concrete scored into squares along the street, each with a tone of its own, with stains and gum, on a scanned surface. For the finish `pavement` of a town by `streets/town.gd`: `town.materials = {"pavement": material}`. Tell it `along`, the street's direction in the town's metres, and `kerb`, where the first score lies across it |
| `street.gd` | What `tools/kerbside/street.py` built beside the streets of a town: `open(folder, footing)` shows it and makes trunks, posts and walls hard, `night(share)` lights its lamps, `lamps` says where they shine, `rehearse(eye)` belongs behind a curtain |
| `wire.gdshader` | A wire that stays a point and a half broad however far off, and fades instead of getting thinner. It has no pictures |

No place, name or size of a town is in here.
