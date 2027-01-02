# The modules, and what stands on what

Each folder is a module. It may need others of its own layer and of the layers before it, never one of a later layer, and none ends in a circle. So a tree works without a road, and a place that wants only rooms can
read on past the systems. Whoever changes a module looks who needs it: `python3 tests/circles.py --who`, in the engine's repository. Without `--who` it reads this page and holds to it. To need is to name a file of
another module. Whoever is handed a thing and asks it something, as `audio/car_sound.gd` asks a car how far its windows are down, does not need its module.

A new module gets its row here, `| [name](name/README.md) | What it is |`. Which layer? One that serves whatever stands there, with light, weather, sound, picture, finish, measure, keys or feet, is a basic. One that
is about things of one kind, or of several that have nothing to do with each other, is a thing. One that joins several kinds and keeps them going is a system. What knows a name, a coordinate or a story belongs to the place.

What lies loose beside this page is no module, needs none, and is there for all: `origin.gdshaderinc` for patterns in a world that moves, `finite.gdshaderinc` for places on the horizon that have no value, `smaller.gdshaderinc` for pixel scale, `pictures_pack.gd` for GPU textures, `pictures.gd` for pictures from files, `threads.gd` for work on other threads, `matter.gd` with
`matter.json` for what things are made of, `underfoot.gd`, which says what may be asked of the ground, `blow.gd`, which says what a blow is and how whatever is hit answers, `surroundings.gd` for what paint and glass mirror, `place.gd` for reading mounted place packages with a game's own JSON overlay, and
`lamplight.gdshaderinc` for the light of street lamps on whatever they reach.

## Basics

Light, weather, sound, picture, finish, measure, keys and feet, for whatever stands there.

| Module | Is |
| --- | --- |
| [audio](audio/README.md) | Recordings played where and when the thing happens |
| [camera](camera/README.md) | Follow boom, analytic sight, data-driven multi-mode camera (`view.gd`), architectural cutaway plan (`cutaway.gd`) and opt-in night face light (`face_light.gd`) |
| [display](display/README.md) | Sharp pictures on dense screens, pixel-budget rendering scale and opt-in adaptive quality ladder |
| [dressing](dressing/README.md) | Finishes put on a model by the names of its parts |
| [environment](environment/README.md) | How much sky each spot sees, narrow-street canyon shade and wall bounce (`canyon.gd`), bounced light and lamps in rooms and under roofs, planar mirrors and skyline rings, an eye that adapts, scanned surfaces |
| [interface](interface/README.md) | Keys and their hints, standing spots, marks, languages, lesson cards, saves, photographs, and the screens of a story: choices, cards, papers, menu, settings, and the controls for fingers |
| [interior](interior/README.md) | Light that comes in through glass, and furnished rooms out of a file |
| [journey](journey/README.md) | Needs, scaled clock, wallet, range, rest, notices, and a data-driven line of stops, steps, and contextual lessons |
| [lab](lab/README.md) | Records of a camera, a picture, frame time and memory, missing glyphs, and automated story play-through (`walker.gd`) |
| [lighting](lighting/README.md) | Sun, sky, air and exposure from one model |
| [measuring](measuring/README.md) | What a finger points at, a tape between two points, and whether furniture fits |
| [regard](regard/README.md) | Standing steps, multi-scale feelings, gifts/choices with limits and wear, delayed word-of-mouth, reasons, and hourly schedules/meetings that yield to missions |
| [roomlight](roomlight/README.md) | Light that was baked for a room |
| [spatial](spatial/README.md) | Neighbours in the horizontal plane, safe arrivals and reach through open space |
| [stealth](stealth/README.md) | Senses, guards, group hunts, disguise evaluation, zones, offences and pursuit cooling |
| [walking](walking/README.md) | A body on foot, and its way round things |
| [weather](weather/README.md) | Rain, what it wets, wet-road tyre spray (`spray.gd`), and coastal sea mist |

## Things

What stands, grows, moves or is met, each for itself.

| Module | Is |
| --- | --- |
| [architecture](architecture/README.md) | Frames, panes, walls, lit windows and far merged kit blocks for buildings whose shape is known |
| [breaking](breaking/README.md) | Panes, crates and walls that come apart where they are hit |
| [fighting](fighting/README.md) | Unarmed forms, freeflow strikes and counters, crowd turns and aimed throws |
| [fronts](fronts/README.md) | Fronts and roofs for every building of a town |
| [gestures](gestures/README.md) | What hands do beside driving, walking and sitting: a window, an arm on the sill, cup/food serving, keyed gestures and synchronized two-person gestures |
| [handling](handling/README.md) | Doors, curtains, taps, seats and small things to pick up |
| [horses](horses/README.md) | Procedural horses, mules and oxen, riding, rider seat contacts, reins, carts and road companions |
| [lagoon](lagoon/README.md) | Lakes, canals and pools with sloping shores |
| [kerbside](kerbside/README.md) | Poles, wires, lamps, signs, bins and bridges beside the streets of a town, and its pavement |
| [landscape](landscape/README.md) | Ground from a grid of heights, and far fields, tree lines and villages to the horizon |
| [outlook](outlook/README.md) | The view out of a window high up |
| [paving](paving/README.md) | The level ground of a town: asphalt, pavers, kerbs, lawn and road paint from one table |
| [people](people/README.md) | Skin, hair and clothes, and those who stand, sit and lie about |
| [planting](planting/README.md) | Trees, shrubs and lawn known by place and kind |
| [props](props/README.md) | Benches, lamps, boats, cables and beach things from their dimensions |
| [reacting](reacting/README.md) | People who feel it when they are hit |
| [roadside](roadside/README.md) | What stands along streets, on beaches and in parks, including breakaway fixtures |
| [shore](shore/README.md) | Sand that was walked on, and what the tide left |
| [staging](staging/README.md) | Cut and moving cameras, cast blocking, timed dialogue and portrait lighting |
| [stones](stones/README.md) | Scanned stones laid where a place has them |
| [vegetation](vegetation/README.md) | Wild plants and litter near the eye, from a map of cover |
| [vehicles](vehicles/README.md) | Whole cars, drawn, lit, sprung and driven |
| [water](water/README.md) | The sea, its ripples, and what floats |
| [weapons](weapons/README.md) | Guns, launchers, thrown things and blades |

## Systems

Several kinds of things, joined and kept going.

| Module | Is |
| --- | --- |
| [finish](finish/README.md) | A mapped town that opens with aged ground, weathered fronts, stocked shops, trees and litter |
| [onward](onward/README.md) | A road longer than one place, driven without a stop |
| [place](place/README.md) | One-call host that stands a mounted place package from its own data, with parts switched or replaced by the game |
| [story](story/README.md) | Shared host for data-driven story games: missions, cast, talks with moods and gestures, journal, touch, menus, settings and versioned saves |
| [streets](streets/README.md) | A town out of a map: its lanes, its traffic, the player's car, its car parks and bridges, and the ground under all of them |

## The place

Stands on all of this and is not here: its map, names, story, rules and assets. `starter/` in the engine's repository is one that is ready to be filled.
